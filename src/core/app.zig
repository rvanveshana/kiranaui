//! KiranaUI Application Controller: owns the retained scene graph, TrueType FontEngine,
//! CSS theme variables, dirty-smart event-driven loop, and headless testing hooks.

const std = @import("std");
const style_mod = @import("style.zig");
const tree_mod = @import("tree.zig");
const layout = @import("layout.zig");
const events = @import("events.zig");
const Surface = @import("../graphics/surface.zig").Surface;
const Rect = @import("../graphics/surface.zig").Rect;
const FontEngine = @import("../graphics/font.zig").FontEngine;
const renderer = @import("../graphics/renderer.zig");
const png = @import("../graphics/png.zig");
const inspector = @import("../testing/inspector.zig");
const platform = @import("../platform/platform.zig");

pub const CallbackFn = *const fn (i64, i64, i64) callconv(.c) void;

pub const App = struct {
    allocator: std.mem.Allocator,
    title: []u8,
    width: u32,
    height: u32,
    dpi_scale: f32 = 1.0,
    ui_scale: f32 = 1.0,
    frameless: bool = false,
    last_pointer_x: i32 = 0,
    last_pointer_y: i32 = 0,
    key_modifiers: u8 = 0,
    stop_propagation: bool = false,
    pending_media_node: tree_mod.NodeId = tree_mod.invalid_node,
    pending_media_w: u32 = 0,
    pending_media_h: u32 = 0,
    tree: tree_mod.Tree,
    fonts: FontEngine,
    css_vars: std.StringHashMapUnmanaged([]u8) = .empty,
    framebuffer: std.ArrayListUnmanaged(u8) = .empty,
    fb_initialized: bool = false,
    fb_is_bgra: bool = false,
    last_paint_rect: Rect = .{},
    clipboard_buf: std.ArrayListUnmanaged(u8) = .empty,
    icon_rgba: std.ArrayListUnmanaged(u8) = .empty,
    icon_w: u32 = 0,
    icon_h: u32 = 0,
    on_global_key_cb: i64 = 0,
    on_close_req_cb: i64 = 0,
    idle_wait_ms: u32 = 0xFFFFFFFF,
    dialog_result: std.ArrayListUnmanaged(u8) = .empty,
    json_buf: std.ArrayListUnmanaged(u8) = .empty,
    text_buf: std.ArrayListUnmanaged(u8) = .empty,
    callback: ?CallbackFn = null,
    window: ?platform.Window = null,
    needs_present: bool = true,
    wakeup_pending: std.atomic.Value(bool) = .init(false),

    pub fn create(allocator: std.mem.Allocator, title: []const u8, width: u32, height: u32) !*App {
        const self = try allocator.create(App);
        errdefer allocator.destroy(self);
        const w = @max(1, width);
        const h = @max(1, height);
        const title_copy = try allocator.dupe(u8, title);
        errdefer allocator.free(title_copy);
        var tree = tree_mod.Tree.init(allocator);
        errdefer tree.deinit();
        var fonts = FontEngine.init(allocator);
        errdefer fonts.deinit();
        var fb: std.ArrayListUnmanaged(u8) = .empty;
        errdefer fb.deinit(allocator);
        try fb.resize(allocator, @as(usize, w) * @as(usize, h) * 4);
        self.* = .{
            .allocator = allocator,
            .title = title_copy,
            .width = w,
            .height = h,
            .tree = tree,
            .fonts = fonts,
            .framebuffer = fb,
        };
        return self;
    }

    pub fn destroy(self: *App) void {
        if (self.window) |*win| win.close();
        self.tree.deinit();
        self.fonts.deinit();
        var it = self.css_vars.iterator();
        while (it.next()) |e| {
            self.allocator.free(e.key_ptr.*);
            self.allocator.free(e.value_ptr.*);
        }
        self.css_vars.deinit(self.allocator);
        self.framebuffer.deinit(self.allocator);
        self.clipboard_buf.deinit(self.allocator);
        self.icon_rgba.deinit(self.allocator);
        self.dialog_result.deinit(self.allocator);
        self.json_buf.deinit(self.allocator);
        self.text_buf.deinit(self.allocator);
        self.allocator.free(self.title);
        self.allocator.destroy(self);
    }

    pub fn setIconRgba(self: *App, rgba: []const u8, w: u32, h: u32) !void {
        if (w == 0 or h == 0 or rgba.len < @as(usize, w) * @as(usize, h) * 4) return;
        try self.icon_rgba.resize(self.allocator, @as(usize, w) * @as(usize, h) * 4);
        @memcpy(self.icon_rgba.items, rgba[0..self.icon_rgba.items.len]);
        self.icon_w = w;
        self.icon_h = h;
        if (self.window) |*win| win.setIconRgba(self.icon_rgba.items, w, h);
    }

    pub fn setClipboardText(self: *App, text: []const u8) void {
        self.clipboard_buf.clearRetainingCapacity();
        self.clipboard_buf.appendSlice(self.allocator, text) catch {};
        if (self.window) |*win| win.setClipboard(text);
    }

    pub fn getClipboardText(self: *App, out: []u8) usize {
        if (self.window) |*win| {
            const n = win.getClipboard(out);
            if (n > 0) return n;
        }
        const n = @min(self.clipboard_buf.items.len, out.len);
        if (n > 0) @memcpy(out[0..n], self.clipboard_buf.items[0..n]);
        return n;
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
            const new_val = try self.allocator.dupe(u8, val);
            self.allocator.free(e.value_ptr.*);
            e.value_ptr.* = new_val;
        } else {
            const k = try self.allocator.dupe(u8, name);
            errdefer self.allocator.free(k);
            const v = try self.allocator.dupe(u8, val);
            errdefer self.allocator.free(v);
            try self.css_vars.put(self.allocator, k, v);
        }
        self.tree.markAllStylesDirty();
        self.needs_present = true;
    }

    pub fn loadFont(self: *App, name: []const u8, path: []const u8, bold: bool) !void {
        _ = try self.fonts.loadFontFile(name, path, bold);
        self.tree.invalidateFullRepaint();
        self.needs_present = true;
    }

    pub fn setDefaultFont(self: *App, name: []const u8) bool {
        const ok = self.fonts.setDefaultFont(name);
        if (ok) {
            self.tree.invalidateFullRepaint();
            self.needs_present = true;
        }
        return ok;
    }

    pub fn addFallbackFont(self: *App, name: []const u8) bool {
        const ok = self.fonts.addFallbackFont(name);
        if (ok) {
            self.tree.invalidateFullRepaint();
            self.needs_present = true;
        }
        return ok;
    }

    fn varLookupFn(ctx: *const anyopaque, name: []const u8) ?[]const u8 {
        const self: *const App = @ptrCast(@alignCast(ctx));
        return self.css_vars.get(name);
    }

    pub fn varLookup(self: *const App) style_mod.VarLookup {
        return .{ .ctx = self, .getFn = varLookupFn };
    }

    pub fn effectiveScale(self: *const App) f32 {
        return std.math.clamp(self.dpi_scale * self.ui_scale, 0.5, 4.0);
    }

    pub fn logicalWidth(self: *const App) f32 {
        return @as(f32, @floatFromInt(self.width)) / self.effectiveScale();
    }

    pub fn logicalHeight(self: *const App) f32 {
        return @as(f32, @floatFromInt(self.height)) / self.effectiveScale();
    }

    pub fn setUiScale(self: *App, percent: i64) void {
        const clamped = std.math.clamp(@as(f32, @floatFromInt(percent)) / 100.0, 0.5, 3.0);
        if (clamped != self.ui_scale) {
            self.ui_scale = clamped;
            self.tree.invalidateFullRepaint();
            self.needs_present = true;
        }
    }

    pub fn ensureLayout(self: *App) void {
        self.tree.recomputeAllStyles(self.varLookup());
        layout.computeLayout(&self.tree, &self.fonts, self.logicalWidth(), self.logicalHeight());
        self.tree.dirty = false;
    }

    pub fn renderFrameWithFormat(self: *App, is_bgra: bool) ![]const u8 {
        const needed = @as(usize, self.width) * @as(usize, self.height) * 4;
        var must_full = self.tree.full_repaint or !self.fb_initialized or self.fb_is_bgra != is_bgra;
        if (self.framebuffer.items.len != needed) {
            try self.framebuffer.resize(self.allocator, needed);
            must_full = true;
        }
        if (self.tree.dirty or must_full) self.ensureLayout();
        if (self.tree.full_repaint) must_full = true;

        const viewport = Rect{ .x = 0, .y = 0, .w = self.logicalWidth(), .h = self.logicalHeight() };
        const paint_rect: Rect = if (must_full)
            viewport
        else if (self.tree.dirty_rect) |dr|
            Rect.intersect(viewport, dr)
        else
            .{};

        var surf = Surface{
            .width = self.width,
            .height = self.height,
            .scale = self.effectiveScale(),
            .is_bgra = is_bgra,
            .rgba = self.framebuffer.items,
        };
        if (paint_rect.w > 0 and paint_rect.h > 0) {
            renderer.renderTreeRegion(&self.tree, &self.fonts, &surf, paint_rect);
        }
        self.last_paint_rect = paint_rect;
        self.tree.dirty_rect = null;
        self.tree.full_repaint = false;
        self.fb_initialized = true;
        self.fb_is_bgra = is_bgra;
        self.needs_present = false;
        return self.framebuffer.items;
    }

    pub fn renderFrame(self: *App) ![]const u8 {
        return self.renderFrameWithFormat(false);
    }

    pub fn savePng(self: *App, path: []const u8) !void {
        const rgba = try self.renderFrameWithFormat(false);
        try png.saveRgbaPngFile(self.allocator, path, self.width, self.height, rgba);
    }

    pub fn dumpTreeJson(self: *App) ![]u8 {
        if (self.tree.dirty) self.ensureLayout();
        return inspector.dumpTreeJson(self.allocator, &self.tree, @intFromFloat(@round(self.logicalWidth())), @intFromFloat(@round(self.logicalHeight())));
    }

    pub fn fireEvent(self: *App, cb_id: i64, ev_kind: tree_mod.EventKind, node_id: tree_mod.NodeId) void {
        if (cb_id == 0) return;
        if (self.callback) |cb| cb(cb_id, @backingInt(ev_kind), @intCast(node_id));
    }

    pub fn dispatchPointer(self: *App, x: i32, y: i32, action: i64) tree_mod.NodeId {
        return events.dispatchPointer(self, x, y, action);
    }

    pub fn dispatchWheel(self: *App, x: i32, y: i32, delta: i32) void {
        events.dispatchWheel(self, x, y, delta);
    }

    pub fn dispatchSpecialKey(self: *App, key: platform.SpecialKey) void {
        const focused = self.tree.get(self.tree.focused_node);
        const editing = focused != null and (focused.?.kind == .input or focused.?.kind == .textarea);
        events.dispatchSpecialKey(self, key);
        if (self.on_global_key_cb != 0 and (!editing or key == .escape)) {
            if (self.callback) |cb| cb(self.on_global_key_cb, 9, -@as(i64, @backingInt(key)));
        }
    }

    pub fn dispatchKey(self: *App, codepoint: u32) void {
        const focused = self.tree.get(self.tree.focused_node);
        const editing = focused != null and (focused.?.kind == .input or focused.?.kind == .textarea);
        events.dispatchKey(self, codepoint);
        if (self.on_global_key_cb != 0 and (!editing or codepoint == 11 or codepoint == 27)) {
            if (self.callback) |cb| cb(self.on_global_key_cb, 9, @intCast(codepoint));
        }
    }

    fn dragQueryCallback(ctx: ?*anyopaque, phys_x: i32, phys_y: i32) bool {
        const self: *const App = @ptrCast(@alignCast(ctx orelse return false));
        const s = self.effectiveScale();
        return self.tree.isDragPoint(@as(f32, @floatFromInt(phys_x)) / s, @as(f32, @floatFromInt(phys_y)) / s);
    }

    pub fn openWindow(self: *App) !void {
        if (self.window != null) return;
        var win = try platform.Window.open(self.title, self.width, self.height, self.frameless);
        win.setDragQuery(self, dragQueryCallback);
        if (self.icon_rgba.items.len > 0 and self.icon_w > 0 and self.icon_h > 0) {
            win.setIconRgba(self.icon_rgba.items, self.icon_w, self.icon_h);
        }
        self.width = win.width;
        self.height = win.height;
        self.dpi_scale = win.dpi_scale;
        self.window = win;
        self.tree.invalidateFullRepaint();
        self.needs_present = true;
    }

    pub fn minimizeWindow(self: *App) void {
        if (self.window) |*win| win.minimize();
    }

    pub fn toggleMaximizeWindow(self: *App) void {
        if (self.window) |*win| win.toggleMaximize();
    }

    pub fn closeWindow(self: *App) void {
        if (self.window) |*win| win.close();
    }

    pub fn isMaximized(self: *const App) bool {
        if (self.window) |*win| return win.isMaximized();
        return false;
    }

    pub fn step(self: *App) bool {
        if (self.window == null) return false;
        const win = &self.window.?;
        if (self.wakeup_pending.swap(false, .acq_rel)) {
            self.needs_present = true;
        }
        var had_event = false;
        while (win.pollEvent()) |ev| {
            had_event = true;
            const s = self.effectiveScale();
            switch (ev) {
                .pointer_move => |p| _ = self.dispatchPointer(@intFromFloat(@as(f32, @floatFromInt(p.x)) / s), @intFromFloat(@as(f32, @floatFromInt(p.y)) / s), 0),
                .pointer_down => |p| _ = self.dispatchPointer(@intFromFloat(@as(f32, @floatFromInt(p.x)) / s), @intFromFloat(@as(f32, @floatFromInt(p.y)) / s), 1),
                .pointer_up => |p| _ = self.dispatchPointer(@intFromFloat(@as(f32, @floatFromInt(p.x)) / s), @intFromFloat(@as(f32, @floatFromInt(p.y)) / s), 2),
                .pointer_right_up => |p| _ = events.dispatchContextMenu(self, @intFromFloat(@as(f32, @floatFromInt(p.x)) / s), @intFromFloat(@as(f32, @floatFromInt(p.y)) / s)),
                .pointer_wheel => |w| self.dispatchWheel(@intFromFloat(@as(f32, @floatFromInt(w.x)) / s), @intFromFloat(@as(f32, @floatFromInt(w.y)) / s), w.delta),
                .char_input => |ci| {
                    self.key_modifiers = ci.mods;
                    self.dispatchKey(ci.codepoint);
                },
                .special_key => |sk_ev| {
                    self.key_modifiers = sk_ev.mods;
                    switch (sk_ev.key) {
                        .zoom_in => self.setUiScale(@as(i64, @intFromFloat(@round(self.ui_scale * 100.0))) + 10),
                        .zoom_out => self.setUiScale(@as(i64, @intFromFloat(@round(self.ui_scale * 100.0))) - 10),
                        .zoom_reset => self.setUiScale(100),
                        else => self.dispatchSpecialKey(sk_ev.key),
                    }
                },
                .resized => |sz| {
                    self.width = sz.w;
                    self.height = sz.h;
                    self.tree.invalidateFullRepaint();
                    self.needs_present = true;
                },
                .dpi_changed => |new_scale| {
                    self.dpi_scale = new_scale;
                    self.tree.invalidateFullRepaint();
                    self.needs_present = true;
                },
                .paint_requested => {
                    self.tree.full_repaint = true;
                    self.needs_present = true;
                },
                .close_requested => {
                    if (self.on_close_req_cb != 0) {
                        if (self.callback) |cb| cb(self.on_close_req_cb, 10, 0);
                        self.needs_present = true;
                    } else {
                        win.close();
                        return false;
                    }
                },
                .window_destroyed => {
                    win.is_open = false;
                    return false;
                },
            }
        }
        if (!win.is_open) return false;
        if (self.tree.dirty or self.needs_present) {
            const bgra = self.renderFrameWithFormat(true) catch return false;
            const pr = self.last_paint_rect;
            if (pr.w > 0 and pr.h > 0) {
                const sc = self.effectiveScale();
                const px0: i32 = @intFromFloat(@floor(pr.x * sc));
                const py0: i32 = @intFromFloat(@floor(pr.y * sc));
                const px1: i32 = @intFromFloat(@ceil((pr.x + pr.w) * sc));
                const py1: i32 = @intFromFloat(@ceil((pr.y + pr.h) * sc));
                win.presentBgraRect(bgra, self.width, self.height, px0, py0, px1 - px0, py1 - py0);
            }
        } else if (!had_event) {
            win.waitForEvents(self.idle_wait_ms);
        }
        return true;
    }
};
