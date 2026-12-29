//! Minimal 1% OS blank-surface framebuffer & raw input shim.
//! ZERO OS widgets or native controls — opens only a blank OS pixel surface and forwards
//! raw pointer/wheel/keyboard/resize events to the 99% OS-independent KiranaUI engine.

const std = @import("std");
const builtin = @import("builtin");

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
};

pub const InputEvent = union(enum) {
    pointer_move: struct { x: i32, y: i32 },
    pointer_down: struct { x: i32, y: i32 },
    pointer_up: struct { x: i32, y: i32 },
    pointer_wheel: struct { x: i32, y: i32, delta: i32 },
    char_input: u32,
    special_key: SpecialKey,
    resized: struct { w: u32, h: u32 },
    paint_requested,
    close_requested,
};

pub const Window = if (builtin.os.tag == .windows) Win32Window else HeadlessWindow;

const HeadlessWindow = struct {
    width: u32 = 800,
    height: u32 = 600,
    is_open: bool = false,

    pub fn open(_: []const u8, w: u32, h: u32) !HeadlessWindow {
        return .{ .width = w, .height = h, .is_open = true };
    }
    pub fn close(self: *HeadlessWindow) void {
        self.is_open = false;
    }
    pub fn setTitle(_: *HeadlessWindow, _: []const u8) void {}
    pub fn pollEvent(_: *HeadlessWindow) ?InputEvent {
        return null;
    }
    pub fn waitBriefly(_: *HeadlessWindow, _: u32) void {}
    pub fn presentRgba(_: *HeadlessWindow, _: []const u8, _: u32, _: u32) void {}
};

const Win32Window = struct {
    hwnd: ?*anyopaque = null,
    width: u32 = 800,
    height: u32 = 600,
    is_open: bool = false,
    bgra_scratch: std.ArrayListUnmanaged(u8) = .empty,

    const WNDCLASSEXW = extern struct {
        cbSize: u32 = @sizeOf(WNDCLASSEXW),
        style: u32 = 0,
        lpfnWndProc: *const fn (?*anyopaque, u32, usize, isize) callconv(.winapi) isize,
        cbClsExtra: i32 = 0,
        cbWndExtra: i32 = 0,
        hInstance: ?*anyopaque = null,
        hIcon: ?*anyopaque = null,
        hCursor: ?*anyopaque = null,
        hbrBackground: ?*anyopaque = null,
        lpszMenuName: ?[*:0]const u16 = null,
        lpszClassName: [*:0]const u16,
        hIconSm: ?*anyopaque = null,
    };

    const POINT = extern struct { x: i32, y: i32 };
    const RECT = extern struct { left: i32, top: i32, right: i32, bottom: i32 };
    const MSG = extern struct {
        hwnd: ?*anyopaque,
        message: u32,
        wParam: usize,
        lParam: isize,
        time: u32,
        pt: POINT,
        lPrivate: u32,
    };
    const BITMAPINFOHEADER = extern struct {
        biSize: u32 = @sizeOf(BITMAPINFOHEADER),
        biWidth: i32,
        biHeight: i32,
        biPlanes: u16 = 1,
        biBitCount: u16 = 32,
        biCompression: u32 = 0,
        biSizeImage: u32 = 0,
        biXPelsPerMeter: i32 = 0,
        biYPelsPerMeter: i32 = 0,
        biClrUsed: u32 = 0,
        biClrImportant: u32 = 0,
    };
    const BITMAPINFO = extern struct {
        bmiHeader: BITMAPINFOHEADER,
        bmiColors: [1]u32 = .{0},
    };

    extern "kernel32" fn GetModuleHandleW(name: ?[*:0]const u16) callconv(.winapi) ?*anyopaque;
    extern "kernel32" fn Sleep(ms: u32) callconv(.winapi) void;
    extern "user32" fn LoadCursorW(inst: ?*anyopaque, name: usize) callconv(.winapi) ?*anyopaque;
    extern "user32" fn RegisterClassExW(wc: *const WNDCLASSEXW) callconv(.winapi) u16;
    extern "user32" fn AdjustWindowRectEx(rect: *RECT, style: u32, menu: i32, ex: u32) callconv(.winapi) i32;
    extern "user32" fn CreateWindowExW(ex: u32, cls: [*:0]const u16, title: [*:0]const u16, style: u32, x: i32, y: i32, w: i32, h: i32, parent: ?*anyopaque, menu: ?*anyopaque, inst: ?*anyopaque, param: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetWindowTextW(hwnd: ?*anyopaque, text: [*:0]const u16) callconv(.winapi) i32;
    extern "user32" fn DestroyWindow(hwnd: ?*anyopaque) callconv(.winapi) i32;
    extern "user32" fn ShowWindow(hwnd: ?*anyopaque, cmd: i32) callconv(.winapi) i32;
    extern "user32" fn ScreenToClient(hwnd: ?*anyopaque, pt: *POINT) callconv(.winapi) i32;
    extern "user32" fn ValidateRect(hwnd: ?*anyopaque, rect: ?*const RECT) callconv(.winapi) i32;
    extern "user32" fn PeekMessageW(msg: *MSG, hwnd: ?*anyopaque, fmin: u32, fmax: u32, remove: u32) callconv(.winapi) i32;
    extern "user32" fn TranslateMessage(msg: *const MSG) callconv(.winapi) i32;
    extern "user32" fn DispatchMessageW(msg: *const MSG) callconv(.winapi) isize;
    extern "user32" fn DefWindowProcW(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize;
    extern "user32" fn GetDC(hwnd: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn ReleaseDC(hwnd: ?*anyopaque, hdc: ?*anyopaque) callconv(.winapi) i32;
    extern "gdi32" fn StretchDIBits(hdc: ?*anyopaque, dx: i32, dy: i32, dw: i32, dh: i32, sx: i32, sy: i32, sw: i32, sh: i32, bits: *const anyopaque, bmi: *const BITMAPINFO, usage: u32, rop: u32) callconv(.winapi) i32;

    const max_q: usize = 512;
    var q_buf: [max_q]InputEvent = undefined;
    var q_head: usize = 0;
    var q_tail: usize = 0;
    var class_registered: bool = false;

    fn pushEv(ev: InputEvent) void {
        const next = (q_tail + 1) % max_q;
        if (next != q_head) {
            q_buf[q_tail] = ev;
            q_tail = next;
        }
    }

    fn lowI16(lp: isize) i32 {
        return @as(i16, @truncate(lp & 0xffff));
    }
    fn highI16(lp: isize) i32 {
        return @as(i16, @truncate((lp >> 16) & 0xffff));
    }
    fn hiWordUsize(wp: usize) i32 {
        return @as(i16, @truncate(@as(isize, @bitCast(wp)) >> 16));
    }

    fn wndProc(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize {
        switch (msg) {
            0x0010, 0x0002 => { // WM_CLOSE, WM_DESTROY
                pushEv(.close_requested);
                return 0;
            },
            0x000F => { // WM_PAINT
                _ = ValidateRect(hwnd, null);
                pushEv(.paint_requested);
                return 0;
            },
            0x0200 => { // WM_MOUSEMOVE
                pushEv(.{ .pointer_move = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0201 => { // WM_LBUTTONDOWN
                pushEv(.{ .pointer_down = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0202 => { // WM_LBUTTONUP
                pushEv(.{ .pointer_up = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x020A => { // WM_MOUSEWHEEL
                var pt = POINT{ .x = lowI16(lp), .y = highI16(lp) };
                _ = ScreenToClient(hwnd, &pt);
                const wheel_delta = hiWordUsize(wp);
                pushEv(.{ .pointer_wheel = .{ .x = pt.x, .y = pt.y, .delta = wheel_delta } });
                return 0;
            },
            0x0100 => { // WM_KEYDOWN
                const sk: SpecialKey = switch (wp) {
                    0x25 => .left,
                    0x27 => .right,
                    0x24 => .home,
                    0x23 => .end,
                    0x2E => .delete,
                    0x09 => .tab,
                    0x0D => .enter,
                    0x1B => .escape,
                    else => .none,
                };
                if (sk != .none) {
                    pushEv(.{ .special_key = sk });
                    return 0;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0102 => { // WM_CHAR
                const cp: u32 = @truncate(wp);
                if (cp == 8 or (cp >= 32 and cp < 127)) {
                    pushEv(.{ .char_input = cp });
                }
                return 0;
            },
            0x0005 => { // WM_SIZE
                const nw: u32 = @intCast(@max(1, lowI16(lp)));
                const nh: u32 = @intCast(@max(1, highI16(lp)));
                pushEv(.{ .resized = .{ .w = nw, .h = nh } });
                return 0;
            },
            else => return DefWindowProcW(hwnd, msg, wp, lp),
        }
    }

    pub fn open(title: []const u8, w: u32, h: u32) !Win32Window {
        const inst = GetModuleHandleW(null);
        const cls_name = std.unicode.utf8ToUtf16LeStringLiteral("KiranaUISurface");
        if (!class_registered) {
            var wc = WNDCLASSEXW{
                .lpfnWndProc = wndProc,
                .hInstance = inst,
                .hCursor = LoadCursorW(null, 32512), // IDC_ARROW
                .lpszClassName = cls_name,
            };
            _ = RegisterClassExW(&wc);
            class_registered = true;
        }
        var title_w: [256:0]u16 = undefined;
        const tlen = std.unicode.utf8ToUtf16Le(&title_w, title[0..@min(title.len, 250)]) catch 0;
        title_w[tlen] = 0;
        const ws_overlapped_window: u32 = 0x00CF0000;
        var rect = RECT{ .left = 0, .top = 0, .right = @intCast(w), .bottom = @intCast(h) };
        _ = AdjustWindowRectEx(&rect, ws_overlapped_window, 0, 0);
        const win_w = rect.right - rect.left;
        const win_h = rect.bottom - rect.top;
        const hwnd = CreateWindowExW(0, cls_name, title_w[0..tlen :0], ws_overlapped_window, 100, 100, win_w, win_h, null, null, inst, null) orelse return error.WindowCreateFailed;
        _ = ShowWindow(hwnd, 5);
        return .{ .hwnd = hwnd, .width = w, .height = h, .is_open = true };
    }

    pub fn setTitle(self: *Win32Window, title: []const u8) void {
        const hwnd = self.hwnd orelse return;
        var title_w: [256:0]u16 = undefined;
        const tlen = std.unicode.utf8ToUtf16Le(&title_w, title[0..@min(title.len, 250)]) catch 0;
        title_w[tlen] = 0;
        _ = SetWindowTextW(hwnd, title_w[0..tlen :0]);
    }

    pub fn close(self: *Win32Window) void {
        if (self.hwnd) |h| {
            _ = DestroyWindow(h);
            self.hwnd = null;
        }
        self.bgra_scratch.deinit(std.heap.smp_allocator);
        self.is_open = false;
    }

    pub fn pollEvent(self: *Win32Window) ?InputEvent {
        var msg: MSG = undefined;
        while (PeekMessageW(&msg, null, 0, 0, 1) != 0) {
            _ = TranslateMessage(&msg);
            _ = DispatchMessageW(&msg);
        }
        if (q_head == q_tail) return null;
        const ev = q_buf[q_head];
        q_head = (q_head + 1) % max_q;
        if (ev == .close_requested) self.is_open = false;
        if (ev == .resized) {
            self.width = ev.resized.w;
            self.height = ev.resized.h;
        }
        return ev;
    }

    pub fn waitBriefly(_: *Win32Window, ms: u32) void {
        Sleep(ms);
    }

    pub fn presentRgba(self: *Win32Window, rgba: []const u8, w: u32, h: u32) void {
        const hwnd = self.hwnd orelse return;
        const hdc = GetDC(hwnd) orelse return;
        defer _ = ReleaseDC(hwnd, hdc);

        self.bgra_scratch.resize(std.heap.smp_allocator, rgba.len) catch return;
        var i: usize = 0;
        while (i + 3 < rgba.len) : (i += 4) {
            self.bgra_scratch.items[i + 0] = rgba[i + 2];
            self.bgra_scratch.items[i + 1] = rgba[i + 1];
            self.bgra_scratch.items[i + 2] = rgba[i + 0];
            self.bgra_scratch.items[i + 3] = rgba[i + 3];
        }
        var bmi = BITMAPINFO{
            .bmiHeader = .{
                .biWidth = @intCast(w),
                .biHeight = -@as(i32, @intCast(h)), // top-down DIB
            },
        };
        _ = StretchDIBits(hdc, 0, 0, @intCast(w), @intCast(h), 0, 0, @intCast(w), @intCast(h), self.bgra_scratch.items.ptr, &bmi, 0, 0x00CC0020);
    }
};
