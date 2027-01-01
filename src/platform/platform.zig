//! OS-agnostic platform surface, cursor, clipboard, frameless chrome, and input event abstraction.

const builtin = @import("builtin");

pub const CursorKind = enum(u8) {
    arrow = 0,
    hand = 1,
    ibeam = 2,
    size_we = 3,
};

pub const SpecialKey = enum(i64) {
    none = 0,
    left = 1,
    right = 2,
    home = 3,
    end = 4,
    delete = 5,
    tab = 6,
    enter = 7,
    escape = 8,
    backspace = 9,
    up = 10,
    down = 11,
    ctrl_a = 12,
    ctrl_c = 13,
    ctrl_v = 14,
    ctrl_x = 15,
    zoom_in = 16,
    zoom_out = 17,
    zoom_reset = 18,
    shift_left = 19,
    shift_right = 20,
    shift_home = 21,
    shift_end = 22,
};

pub const InputEvent = union(enum) {
    pointer_move: struct { x: i32, y: i32 },
    pointer_down: struct { x: i32, y: i32 },
    pointer_up: struct { x: i32, y: i32 },
    pointer_right_up: struct { x: i32, y: i32 },
    pointer_wheel: struct { x: i32, y: i32, delta: i32 },
    char_input: u32,
    special_key: SpecialKey,
    resized: struct { w: u32, h: u32 },
    dpi_changed: f32,
    paint_requested,
    close_requested,
    window_destroyed,
};

pub const DragQueryFn = *const fn (?*anyopaque, i32, i32) bool;

pub const Window = if (builtin.os.tag == .windows) @import("win32.zig").Win32Window else HeadlessWindow;

pub const HeadlessWindow = struct {
    width: u32 = 800,
    height: u32 = 600,
    dpi_scale: f32 = 1.0,
    frameless: bool = false,
    maximized: bool = false,
    is_open: bool = false,

    pub fn open(_: []const u8, w: u32, h: u32, frameless: bool) !HeadlessWindow {
        return .{ .width = w, .height = h, .frameless = frameless, .is_open = false };
    }
    pub fn close(self: *HeadlessWindow) void {
        self.is_open = false;
    }
    pub fn setTitle(_: *HeadlessWindow, _: []const u8) void {}
    pub fn setIconRgba(_: *HeadlessWindow, _: []const u8, _: u32, _: u32) void {}
    pub fn setCursor(_: *HeadlessWindow, _: CursorKind) void {}
    pub fn setDragQuery(_: *HeadlessWindow, _: ?*anyopaque, _: ?DragQueryFn) void {}
    pub fn minimize(_: *HeadlessWindow) void {}
    pub fn toggleMaximize(self: *HeadlessWindow) void {
        self.maximized = !self.maximized;
    }
    pub fn isMaximized(self: *const HeadlessWindow) bool {
        return self.maximized;
    }
    pub fn getClipboard(_: *HeadlessWindow, _: []u8) usize {
        return 0;
    }
    pub fn setClipboard(_: *HeadlessWindow, _: []const u8) void {}
    pub fn pollEvent(_: *HeadlessWindow) ?InputEvent {
        return null;
    }
    pub fn waitForEvents(_: *HeadlessWindow, _: u32) void {}
    pub fn presentBgra(_: *HeadlessWindow, _: []const u8, _: u32, _: u32) void {}
};
