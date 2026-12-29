//! KiranaUI Application Controller: owns the retained scene graph, TrueType FontEngine,
//! CSS theme variables, dirty-smart event-driven loop, and headless testing hooks.

const std = @import("std");
const style_mod = @import("style.zig");
const tree_mod = @import("tree.zig");
const layout = @import("layout.zig");
const events = @import("events.zig");
const Surface = @import("../graphics/surface.zig").Surface;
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
    tree: tree_mod.Tree,
    fonts: FontEngine,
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
            .fonts = FontEngine.init(allocator),
        };
        try self.framebuffer.resize(allocator, @as(usize, w) * @as(usize, h) * 4);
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

    pub fn loadFont(self: *App, name: []const u8, path: []const u8, bold: bool) !void {
        _ = try self.fonts.loadFontFile(name, path, bold);
        self.tree.dirty = true;
        self.needs_present = true;
    }

    pub fn setDefaultFont(self: *App, name: []const u8) bool {
        const ok = self.fonts.setDefaultFont(name);
        if (ok) {
            self.tree.dirty = true;
            self.needs_present = true;
        }
        return ok;
    }

    pub fn addFallbackFont(self: *App, name: []const u8) bool {
        const ok = self.fonts.addFallbackFont(name);
        if (ok) {
            self.tree.dirty = true;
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

    pub fn ensureLayout(self: *App) void {
        self.tree.recomputeAllStyles(self.varLookup());
        layout.computeLayout(&self.tree, &self.fonts, @floatFromInt(self.width), @floatFromInt(self.height));
        self.tree.dirty = false;
    }

    pub fn renderFrame(self: *App) ![]const u8 {
        const needed = @as(usize, self.width) * @as(usize, self.height) * 4;
        if (self.framebuffer.items.len != needed) try self.framebuffer.resize(self.allocator, needed);
        self.ensureLayout();
        var surf = Surface{ .width = self.width, .height = self.height, .rgba = self.framebuffer.items };
        renderer.renderTree(&self.tree, &self.fonts, &surf);
        self.needs_present = false;
        return self.framebuffer.items;
    }

    pub fn savePng(self: *App, path: []const u8) !void {
        const rgba = try self.renderFrame();
        try png.saveRgbaPngFile(self.allocator, path, self.width, self.height, rgba);
    }

    pub fn dumpTreeJson(self: *App) ![]u8 {
        if (self.tree.dirty) self.ensureLayout();
        return inspector.dumpTreeJson(self.allocator, &self.tree, self.width, self.height);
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
        events.dispatchSpecialKey(self, key);
    }

    pub fn dispatchKey(self: *App, codepoint: u32) void {
        events.dispatchKey(self, codepoint);
    }

    pub fn openWindow(self: *App) !void {
        if (self.window != null) return;
        self.window = try platform.Window.open(self.title, self.width, self.height);
        self.tree.dirty = true;
        self.needs_present = true;
    }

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
                .dpi_changed => {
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
            win.waitForEvents(50);
        }
        return true;
    }
};
