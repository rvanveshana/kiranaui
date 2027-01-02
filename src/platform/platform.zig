//! OS-agnostic platform surface, cursor, clipboard, frameless chrome, native dialogs, and input event abstraction.

const std = @import("std");
const builtin = @import("builtin");
const win32_dialogs = @import("win32_dialogs.zig");

pub const CursorKind = enum(u8) {
    arrow = 0,
    hand = 1,
    ibeam = 2,
    size_we = 3,
};

pub const KeyMod = struct {
    pub const none: u8 = 0;
    pub const ctrl: u8 = 1;
    pub const shift: u8 = 2;
    pub const alt: u8 = 4;
    pub const super: u8 = 8;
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
    f1 = 23,
    f2 = 24,
    f3 = 25,
    f4 = 26,
    f5 = 27,
    f6 = 28,
    f7 = 29,
    f8 = 30,
    f9 = 31,
    f10 = 32,
    f11 = 33,
    f12 = 34,
};

pub const InputEvent = union(enum) {
    pointer_move: struct { x: i32, y: i32 },
    pointer_down: struct { x: i32, y: i32 },
    pointer_up: struct { x: i32, y: i32 },
    pointer_right_up: struct { x: i32, y: i32 },
    pointer_wheel: struct { x: i32, y: i32, delta: i32 },
    char_input: struct { codepoint: u32, mods: u8 = 0 },
    special_key: struct { key: SpecialKey, mods: u8 = 0 },
    resized: struct { w: u32, h: u32 },
    dpi_changed: f32,
    paint_requested,
    close_requested,
    window_destroyed,
};

pub const DragQueryFn = *const fn (?*anyopaque, i32, i32) bool;

pub const Window = if (builtin.os.tag == .windows) @import("win32.zig").Win32Window else HeadlessWindow;

pub fn wakeupWindow(win_opt: *?Window) void {
    if (comptime builtin.os.tag != .windows) return;
    if (win_opt.*) |*w| win32_dialogs.wakeupWindow(w.hwnd);
}

pub fn pickFolder(allocator: std.mem.Allocator, win_opt: *?Window, title: []const u8) !?[]u8 {
    if (comptime builtin.os.tag != .windows) return null;
    const hwnd = if (win_opt.*) |*w| w.hwnd else null;
    return win32_dialogs.pickFolder(allocator, hwnd, title);
}

pub fn pickFile(allocator: std.mem.Allocator, win_opt: *?Window, title: []const u8) !?[]u8 {
    if (comptime builtin.os.tag != .windows) return null;
    const hwnd = if (win_opt.*) |*w| w.hwnd else null;
    return win32_dialogs.pickFile(allocator, hwnd, title);
}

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
    pub fn presentBgraRect(_: *HeadlessWindow, _: []const u8, _: u32, _: u32, _: i32, _: i32, _: i32, _: i32) void {}
};
