//! KiranaUI Application controller: owns the retained scene graph, CSS theme variables,
//! layout/render pipeline, framebuffer, OS blank surface, and universal C callback dispatch.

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

    pub fn setCssVar(self: *App, name: []const u8, val: []const u8) !void {
        if (self.css_vars.getEntry(name)) |e| {
            self.allocator.free(e.value_ptr.*);
            e.value_ptr.* = try self.allocator.dupe(u8, val);
        } else {
            const k = try self.allocator.dupe(u8, name);
            errdefer self.allocator.free(k);
            const v = try self.allocator.dupe(u8, val);
            try self.css_vars.put(self.allocator, k, v);
        }
        self.tree.dirty = true;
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
        return self.framebuffer.items;
    }

    fn fireEvent(self: *App, cb_id: i64, ev_kind: tree_mod.EventKind, node_id: tree_mod.NodeId) void {
        if (cb_id == 0) return;
        if (self.callback) |cb| cb(cb_id, @backingInt(ev_kind), @intCast(node_id));
    }

    /// Dispatches pointer action: 0 = move, 1 = down, 2 = up. Returns hit node ID.
    pub fn dispatchPointer(self: *App, x: i32, y: i32, action: i64) tree_mod.NodeId {
        if (self.tree.dirty) self.ensureLayout();
        const hit = self.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
        if (action == 0) {
            if (self.tree.hovered_node != hit) {
                if (self.tree.get(self.tree.hovered_node)) |prev| prev.hovered = false;
                self.tree.hovered_node = hit;
                if (self.tree.get(hit)) |curr| {
                    curr.hovered = true;
                    self.fireEvent(curr.on_hover_cb, .hover, hit);
                }
                self.tree.dirty = true;
            }
        } else if (action == 1) {
            if (self.tree.get(self.tree.active_node)) |prev| prev.active = false;
            self.tree.active_node = hit;
            if (self.tree.get(self.tree.focused_node)) |prev_f| prev_f.focused = false;
            self.tree.focused_node = hit;
            if (self.tree.get(hit)) |curr| {
                curr.active = true;
                curr.focused = true;
            }
            self.tree.dirty = true;
        } else if (action == 2) {
            const pressed = self.tree.active_node;
            if (self.tree.get(pressed)) |prev| prev.active = false;
            self.tree.active_node = tree_mod.invalid_node;
            if (pressed != tree_mod.invalid_node and pressed == hit) {
                if (self.tree.get(hit)) |curr| {
                    self.fireEvent(curr.on_click_cb, .click, hit);
                }
            }
            self.tree.dirty = true;
        }
        return hit;
    }

    pub fn dispatchKey(self: *App, codepoint: u32) void {
        const fid = self.tree.focused_node;
        const node = self.tree.get(fid) orelse return;
        if (node.kind != .input) return;
        if (codepoint == 8) { // Backspace
            if (node.text.items.len > 0) _ = node.text.pop();
        } else if (codepoint >= 32 and codepoint < 127) {
            node.text.append(self.allocator, @intCast(codepoint)) catch return;
        } else return;
        self.tree.dirty = true;
        self.fireEvent(node.on_change_cb, .change, fid);
    }

    pub fn openWindow(self: *App) !void {
        if (self.window != null) return;
        self.window = try platform.Window.open(self.title, self.width, self.height);
    }

    /// Processes pending OS window events and presents a fresh frame. Returns false when closed.
    pub fn step(self: *App) bool {
        if (self.window == null) return false;
        const win = &self.window.?;
        while (win.pollEvent()) |ev| switch (ev) {
            .pointer_move => |p| _ = self.dispatchPointer(p.x, p.y, 0),
            .pointer_down => |p| _ = self.dispatchPointer(p.x, p.y, 1),
            .pointer_up => |p| _ = self.dispatchPointer(p.x, p.y, 2),
            .char_input => |cp| self.dispatchKey(cp),
            .resized => |sz| {
                self.width = sz.w;
                self.height = sz.h;
                self.tree.dirty = true;
            },
            .close_requested => return false,
        };
        if (!win.is_open) return false;
        const rgba = self.renderFrame() catch return false;
        win.presentRgba(rgba, self.width, self.height);
        return true;
    }
};
