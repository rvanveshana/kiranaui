//! KiranaUI Application controller: owns the retained scene graph, CSS theme variables,
//! layout/render pipeline, dirty-smart frame scheduling, interactive widget logic
//! (buttons, inputs with caret, checkboxes, toggles, sliders, scroll views), and universal C callbacks.

const std = @import("std");
const style_mod = @import("style.zig");
const tree_mod = @import("tree.zig");
const layout = @import("layout.zig");
const renderer = @import("renderer.zig");
const platform = @import("platform.zig");

pub const CallbackFn = *const fn (i64, i64, i64) callconv(.c) void;

pub const App = struct {
    allocator: std.mem.Allocator,
    title: []u8,
    width: u32,
    height: u32,
    tree: tree_mod.Tree,
    css_vars: std.StringHashMapUnmanaged([]u8) = .empty,
    framebuffer: std.ArrayListUnmanaged(u8) = .empty,
    callback: ?CallbackFn = null,
    window: ?platform.Window = null,
    needs_present: bool = true,

    pub fn create(allocator: std.mem.Allocator, title: []const u8, width: u32, height: u32) !*App {
        const self = try allocator.create(App);
        errdefer allocator.destroy(self);
        const w = @max(1, width);
        const h = @max(1, height);
        self.* = .{
            .allocator = allocator,
            .title = try allocator.dupe(u8, title),
            .width = w,
            .height = h,
            .tree = tree_mod.Tree.init(allocator),
        };
        try self.framebuffer.resize(allocator, @as(usize, w) * @as(usize, h) * 4);
        return self;
    }

    pub fn destroy(self: *App) void {
        if (self.window) |*win| win.close();
        self.tree.deinit();
        var it = self.css_vars.iterator();
        while (it.next()) |e| {
            self.allocator.free(e.key_ptr.*);
            self.allocator.free(e.value_ptr.*);
        }
        self.css_vars.deinit(self.allocator);
        self.framebuffer.deinit(self.allocator);
        self.allocator.free(self.title);
        self.allocator.destroy(self);
    }

    pub fn setTitle(self: *App, new_title: []const u8) !void {
        const copy = try self.allocator.dupe(u8, new_title);
        self.allocator.free(self.title);
        self.title = copy;
        if (self.window) |*win| win.setTitle(new_title);
    }

    pub fn setCssVar(self: *App, name: []const u8, val: []const u8) !void {
        if (self.css_vars.getEntry(name)) |e| {
            if (std.mem.eql(u8, e.value_ptr.*, val)) return;
            self.allocator.free(e.value_ptr.*);
            e.value_ptr.* = try self.allocator.dupe(u8, val);
        } else {
            const k = try self.allocator.dupe(u8, name);
            errdefer self.allocator.free(k);
            const v = try self.allocator.dupe(u8, val);
            try self.css_vars.put(self.allocator, k, v);
        }
        self.tree.dirty = true;
        self.needs_present = true;
    }

    fn varLookupFn(ctx: *const anyopaque, name: []const u8) ?[]const u8 {
        const self: *const App = @ptrCast(@alignCast(ctx));
        return self.css_vars.get(name);
    }

    pub fn varLookup(self: *const App) style_mod.VarLookup {
        return .{ .ctx = self, .getFn = varLookupFn };
    }

    pub fn ensureLayout(self: *App) void {
        self.tree.recomputeAllStyles(self.varLookup());
        layout.computeLayout(&self.tree, @floatFromInt(self.width), @floatFromInt(self.height));
        self.tree.dirty = false;
    }

    pub fn renderFrame(self: *App) ![]const u8 {
        const needed = @as(usize, self.width) * @as(usize, self.height) * 4;
        if (self.framebuffer.items.len != needed) try self.framebuffer.resize(self.allocator, needed);
        self.ensureLayout();
        var surf = renderer.Surface{ .width = self.width, .height = self.height, .rgba = self.framebuffer.items };
        renderer.renderTree(&self.tree, &surf);
        self.needs_present = false;
        return self.framebuffer.items;
    }

    fn fireEvent(self: *App, cb_id: i64, ev_kind: tree_mod.EventKind, node_id: tree_mod.NodeId) void {
        if (cb_id == 0) return;
        if (self.callback) |cb| cb(cb_id, @backingInt(ev_kind), @intCast(node_id));
    }

    fn setFocus(self: *App, target: tree_mod.NodeId) void {
        if (self.tree.focused_node == target) return;
        const prev_id = self.tree.focused_node;
        if (self.tree.get(prev_id)) |prev| {
            prev.focused = false;
            self.fireEvent(prev.on_blur_cb, .blur, prev_id);
        }
        self.tree.focused_node = target;
        if (self.tree.get(target)) |curr| {
            curr.focused = true;
            if (curr.kind == .input) curr.cursor_pos = curr.text.items.len;
            self.fireEvent(curr.on_focus_cb, .focus, target);
        }
        self.tree.dirty = true;
        self.needs_present = true;
    }

    fn updateSliderFromX(self: *App, slider_id: tree_mod.NodeId, px: i32) void {
        const node = self.tree.get(slider_id) orelse return;
        if (node.kind != .slider or node.disabled) return;
        const thumb_r: f32 = 9.0;
        const track_x = node.rect.x + thumb_r;
        const track_w = @max(1.0, node.rect.w - thumb_r * 2.0);
        const ratio = std.math.clamp((@as(f32, @floatFromInt(px)) - track_x) / track_w, 0.0, 1.0);
        const span: f32 = @floatFromInt(@max(@as(i64, 1), node.max_value - node.min_value));
        const new_val: i64 = node.min_value + @as(i64, @intFromFloat(@round(ratio * span)));
        if (new_val != node.value) {
            node.value = new_val;
            self.tree.dirty = true;
            self.needs_present = true;
            self.fireEvent(node.on_change_cb, .change, slider_id);
        }
    }

    fn findInteractiveTarget(self: *const App, hit: tree_mod.NodeId) tree_mod.NodeId {
        var cur = hit;
        var depth: usize = 0;
        while (cur != tree_mod.invalid_node and depth < 32) : (depth += 1) {
            const n = self.tree.getConst(cur) orelse break;
            if (n.kind.isFocusable() or n.on_click_cb != 0 or n.on_hover_cb != 0) return cur;
            cur = n.parent;
        }
        return hit;
    }

    /// Dispatches pointer action: 0 = move, 1 = down, 2 = up. Returns hit node ID.
    pub fn dispatchPointer(self: *App, x: i32, y: i32, action: i64) tree_mod.NodeId {
        if (self.tree.dirty) self.ensureLayout();
        const raw_hit = self.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
        const hit = self.findInteractiveTarget(raw_hit);

        if (action == 0) {
            if (self.tree.active_node != tree_mod.invalid_node) {
                if (self.tree.get(self.tree.active_node)) |act| {
                    if (act.kind == .slider) self.updateSliderFromX(self.tree.active_node, x);
                }
            }
            if (self.tree.hovered_node != hit) {
                if (self.tree.get(self.tree.hovered_node)) |prev| prev.hovered = false;
                self.tree.hovered_node = hit;
                if (self.tree.get(hit)) |curr| {
                    if (!curr.disabled) {
                        curr.hovered = true;
                        self.fireEvent(curr.on_hover_cb, .hover, hit);
                    }
                }
                self.tree.dirty = true;
                self.needs_present = true;
            }
        } else if (action == 1) {
            if (self.tree.get(self.tree.active_node)) |prev| prev.active = false;
            self.tree.active_node = hit;
            if (self.tree.get(hit)) |curr| {
                if (!curr.disabled) {
                    curr.active = true;
                    if (curr.kind.isFocusable()) self.setFocus(hit) else self.setFocus(tree_mod.invalid_node);
                    if (curr.kind == .slider) {
                        self.updateSliderFromX(hit, x);
                    } else if (curr.kind == .input) {
                        const scale = curr.computed.font_size / 8.0;
                        const inner_x = curr.rect.x + curr.computed.padding.left + curr.computed.border_width;
                        const rel = @max(0.0, @as(f32, @floatFromInt(x)) - inner_x);
                        const char_idx: usize = @intFromFloat(@round(rel / @max(1.0, 7.0 * scale)));
                        curr.cursor_pos = @min(char_idx, curr.text.items.len);
                    }
                }
            } else {
                self.setFocus(tree_mod.invalid_node);
            }
            self.tree.dirty = true;
            self.needs_present = true;
        } else if (action == 2) {
            const pressed = self.tree.active_node;
            if (self.tree.get(pressed)) |prev| prev.active = false;
            self.tree.active_node = tree_mod.invalid_node;
            if (pressed != tree_mod.invalid_node and pressed == hit) {
                if (self.tree.get(hit)) |curr| {
                    if (!curr.disabled) {
                        if (curr.kind == .checkbox or curr.kind == .toggle) {
                            curr.value = if (curr.value == 0) 1 else 0;
                            self.fireEvent(curr.on_change_cb, .change, hit);
                        }
                        self.fireEvent(curr.on_click_cb, .click, hit);
                    }
                }
            }
            self.tree.dirty = true;
            self.needs_present = true;
        }
        return hit;
    }

    pub fn dispatchWheel(self: *App, x: i32, y: i32, delta: i32) void {
        if (self.tree.dirty) self.ensureLayout();
        const hit = self.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
        const scroller_id = self.tree.findScrollableAncestor(hit);
        const node = self.tree.get(scroller_id) orelse return;
        const inner_h = @max(0.0, node.rect.h - node.computed.padding.top - node.computed.padding.bottom - node.computed.border_width * 2.0);
        const max_scroll = @max(0.0, node.content_h - inner_h);
        const step_px: f32 = -@as(f32, @floatFromInt(delta)) * 0.35;
        const next_scroll = std.math.clamp(node.scroll_y + step_px, 0.0, max_scroll);
        if (next_scroll != node.scroll_y) {
            node.scroll_y = next_scroll;
            self.tree.dirty = true;
            self.needs_present = true;
        }
    }

    pub fn dispatchSpecialKey(self: *App, key: platform.SpecialKey) void {
        if (key == .tab) {
            var focusables: std.ArrayListUnmanaged(tree_mod.NodeId) = .empty;
            defer focusables.deinit(self.allocator);
            self.tree.collectFocusable(&focusables, self.allocator);
            if (focusables.items.len == 0) return;
            var next_idx: usize = 0;
            for (focusables.items, 0..) |id, i| {
                if (id == self.tree.focused_node) {
                    next_idx = (i + 1) % focusables.items.len;
                    break;
                }
            }
            self.setFocus(focusables.items[next_idx]);
            return;
        }
        if (key == .escape) {
            self.setFocus(tree_mod.invalid_node);
            return;
        }

        const fid = self.tree.focused_node;
        const node = self.tree.get(fid) orelse return;
        if (node.disabled) return;

        if (node.kind == .input) {
            switch (key) {
                .left => {
                    if (node.cursor_pos > 0) node.cursor_pos -= 1;
                    self.needs_present = true;
                },
                .right => {
                    if (node.cursor_pos < node.text.items.len) node.cursor_pos += 1;
                    self.needs_present = true;
                },
                .home => {
                    node.cursor_pos = 0;
                    self.needs_present = true;
                },
                .end => {
                    node.cursor_pos = node.text.items.len;
                    self.needs_present = true;
                },
                .delete => {
                    if (node.cursor_pos < node.text.items.len) {
                        _ = node.text.orderedRemove(node.cursor_pos);
                        self.tree.dirty = true;
                        self.needs_present = true;
                        self.fireEvent(node.on_change_cb, .change, fid);
                    }
                },
                .backspace => self.dispatchKey(8),
                .enter => self.fireEvent(node.on_submit_cb, .submit, fid),
                else => {},
            }
        } else if (key == .enter) {
            if (node.kind == .checkbox or node.kind == .toggle) {
                node.value = if (node.value == 0) 1 else 0;
                self.tree.dirty = true;
                self.needs_present = true;
                self.fireEvent(node.on_change_cb, .change, fid);
            } else if (node.kind == .button) {
                self.fireEvent(node.on_click_cb, .click, fid);
            }
        } else if (node.kind == .slider and (key == .left or key == .right)) {
            const delta: i64 = if (key == .right) 1 else -1;
            const nv = std.math.clamp(node.value + delta, node.min_value, node.max_value);
            if (nv != node.value) {
                node.value = nv;
                self.tree.dirty = true;
                self.needs_present = true;
                self.fireEvent(node.on_change_cb, .change, fid);
            }
        }
    }

    pub fn dispatchKey(self: *App, codepoint: u32) void {
        if (codepoint == 13) {
            self.dispatchSpecialKey(.enter);
            return;
        }
        if (codepoint == 9) {
            self.dispatchSpecialKey(.tab);
            return;
        }
        if (codepoint == 27) {
            self.dispatchSpecialKey(.escape);
            return;
        }
        const fid = self.tree.focused_node;
        const node = self.tree.get(fid) orelse return;
        if (node.kind != .input or node.disabled) return;
        node.cursor_pos = @min(node.cursor_pos, node.text.items.len);
        if (codepoint == 8) { // Backspace
            if (node.cursor_pos > 0) {
                _ = node.text.orderedRemove(node.cursor_pos - 1);
                node.cursor_pos -= 1;
            } else return;
        } else if (codepoint >= 32 and codepoint < 127) {
            node.text.insert(self.allocator, node.cursor_pos, @intCast(codepoint)) catch return;
            node.cursor_pos += 1;
        } else return;
        self.tree.dirty = true;
        self.needs_present = true;
        self.fireEvent(node.on_change_cb, .change, fid);
    }

    pub fn openWindow(self: *App) !void {
        if (self.window != null) return;
        self.window = try platform.Window.open(self.title, self.width, self.height);
        self.tree.dirty = true;
        self.needs_present = true;
    }

    /// Processes pending OS events and repaints ONLY when dirty (near-0% idle CPU).
    pub fn step(self: *App) bool {
        if (self.window == null) return false;
        const win = &self.window.?;
        var had_event = false;
        while (win.pollEvent()) |ev| {
            had_event = true;
            switch (ev) {
                .pointer_move => |p| _ = self.dispatchPointer(p.x, p.y, 0),
                .pointer_down => |p| _ = self.dispatchPointer(p.x, p.y, 1),
                .pointer_up => |p| _ = self.dispatchPointer(p.x, p.y, 2),
                .pointer_wheel => |w| self.dispatchWheel(w.x, w.y, w.delta),
                .char_input => |cp| self.dispatchKey(cp),
                .special_key => |sk| self.dispatchSpecialKey(sk),
                .resized => |sz| {
                    self.width = sz.w;
                    self.height = sz.h;
                    self.tree.dirty = true;
                    self.needs_present = true;
                },
                .paint_requested => self.needs_present = true,
                .close_requested => return false,
            }
        }
        if (!win.is_open) return false;
        if (self.tree.dirty or self.needs_present) {
            const rgba = self.renderFrame() catch return false;
            win.presentRgba(rgba, self.width, self.height);
        } else if (!had_event) {
            win.waitBriefly(4);
        }
        return true;
    }
};
