//! Minimal 1% Win32 blank-surface framebuffer & raw input shim.
//! Features Per-Monitor DPI, zero-copy BGRA presentation, WaitMessage 0.00% idle CPU,
//! frameless browser-style chrome (WM_NCCALCSIZE + WM_NCHITTEST + DWM shadow + Aero Snap),
//! smart cursors, right-click context menu, zoom shortcuts, and Win32 clipboard.

const std = @import("std");
const platform = @import("platform.zig");
const win32_icon = @import("win32_icon.zig");
const InputEvent = platform.InputEvent;
const SpecialKey = platform.SpecialKey;
const CursorKind = platform.CursorKind;
const DragQueryFn = platform.DragQueryFn;

pub const Win32Window = struct {
    hwnd: ?*anyopaque = null,
    width: u32 = 800,
    height: u32 = 600,
    dpi_scale: f32 = 1.0,
    frameless: bool = false,
    is_open: bool = false,
    cursor: CursorKind = .arrow,
    icon_big: ?*anyopaque = null,
    icon_small: ?*anyopaque = null,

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
    const MARGINS = extern struct { left: i32, right: i32, top: i32, bottom: i32 };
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
    extern "kernel32" fn GetProcAddress(mod: ?*anyopaque, name: [*:0]const u8) callconv(.winapi) ?*anyopaque;
    extern "kernel32" fn GlobalAlloc(flags: u32, bytes: usize) callconv(.winapi) ?*anyopaque;
    extern "kernel32" fn GlobalLock(mem: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "kernel32" fn GlobalUnlock(mem: ?*anyopaque) callconv(.winapi) i32;
    extern "kernel32" fn GlobalFree(mem: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetProcessDPIAware() callconv(.winapi) i32;
    extern "user32" fn SetCapture(hwnd: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn ReleaseCapture() callconv(.winapi) i32;
    extern "user32" fn GetDpiForWindow(hwnd: ?*anyopaque) callconv(.winapi) u32;
    extern "user32" fn GetDpiForSystem() callconv(.winapi) u32;
    extern "user32" fn GetSystemMetrics(index: i32) callconv(.winapi) i32;
    extern "user32" fn IsZoomed(hwnd: ?*anyopaque) callconv(.winapi) i32;
    extern "user32" fn GetWindowRect(hwnd: ?*anyopaque, rect: *RECT) callconv(.winapi) i32;
    extern "user32" fn LoadCursorW(inst: ?*anyopaque, name: usize) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetCursor(cursor: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn GetKeyState(vk: i32) callconv(.winapi) i16;
    extern "user32" fn RegisterClassExW(wc: *const WNDCLASSEXW) callconv(.winapi) u16;
    extern "user32" fn AdjustWindowRectEx(rect: *RECT, style: u32, menu: i32, ex: u32) callconv(.winapi) i32;
    extern "user32" fn CreateWindowExW(ex: u32, cls: [*:0]const u16, title: [*:0]const u16, style: u32, x: i32, y: i32, w: i32, h: i32, parent: ?*anyopaque, menu: ?*anyopaque, inst: ?*anyopaque, param: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetWindowTextW(hwnd: ?*anyopaque, text: [*:0]const u16) callconv(.winapi) i32;
    extern "user32" fn DestroyWindow(hwnd: ?*anyopaque) callconv(.winapi) i32;
    extern "user32" fn ShowWindow(hwnd: ?*anyopaque, cmd: i32) callconv(.winapi) i32;
    extern "user32" fn ScreenToClient(hwnd: ?*anyopaque, pt: *POINT) callconv(.winapi) i32;
    extern "user32" fn ValidateRect(hwnd: ?*anyopaque, rect: ?*const RECT) callconv(.winapi) i32;
    extern "user32" fn PeekMessageW(msg: *MSG, hwnd: ?*anyopaque, fmin: u32, fmax: u32, remove: u32) callconv(.winapi) i32;
    extern "user32" fn MsgWaitForMultipleObjects(count: u32, handles: ?*const anyopaque, wait_all: i32, ms: u32, mask: u32) callconv(.winapi) u32;
    extern "user32" fn TranslateMessage(msg: *const MSG) callconv(.winapi) i32;
    extern "user32" fn DispatchMessageW(msg: *const MSG) callconv(.winapi) isize;
    extern "user32" fn DefWindowProcW(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize;
    extern "user32" fn GetDC(hwnd: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn ReleaseDC(hwnd: ?*anyopaque, hdc: ?*anyopaque) callconv(.winapi) i32;
    extern "user32" fn OpenClipboard(hwnd: ?*anyopaque) callconv(.winapi) i32;
    extern "user32" fn CloseClipboard() callconv(.winapi) i32;
    extern "user32" fn EmptyClipboard() callconv(.winapi) i32;
    extern "user32" fn GetClipboardData(fmt: u32) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetClipboardData(fmt: u32, mem: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "gdi32" fn StretchDIBits(hdc: ?*anyopaque, dx: i32, dy: i32, dw: i32, dh: i32, sx: i32, sy: i32, sw: i32, sh: i32, bits: *const anyopaque, bmi: *const BITMAPINFO, usage: u32, rop: u32) callconv(.winapi) i32;
    extern "dwmapi" fn DwmExtendFrameIntoClientArea(hwnd: ?*anyopaque, margins: *const MARGINS) callconv(.winapi) i32;

    const max_q: usize = 512;
    var q_buf: [max_q]InputEvent = undefined;
    var q_head: usize = 0;
    var q_tail: usize = 0;
    var high_surrogate: u16 = 0;
    var class_registered: bool = false;
    var active_cursor: CursorKind = .arrow;
    var active_frameless: bool = false;
    var drag_ctx: ?*anyopaque = null;
    var drag_query: ?DragQueryFn = null;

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

    fn cursorHandle(kind: CursorKind) ?*anyopaque {
        const id: usize = switch (kind) {
            .arrow => 32512,
            .ibeam => 32513,
            .size_we => 32644,
            .hand => 32649,
        };
        return LoadCursorW(null, id);
    }

    fn hitTestFrameless(hwnd: ?*anyopaque, lp: isize) isize {
        var wr = RECT{ .left = 0, .top = 0, .right = 0, .bottom = 0 };
        _ = GetWindowRect(hwnd, &wr);
        const sx = lowI16(lp);
        const sy = highI16(lp);
        const zoomed = IsZoomed(hwnd) != 0;
        if (!zoomed) {
            const b: i32 = 6;
            const on_l = sx >= wr.left and sx < wr.left + b;
            const on_r = sx <= wr.right and sx > wr.right - b;
            const on_t = sy >= wr.top and sy < wr.top + b;
            const on_b = sy <= wr.bottom and sy > wr.bottom - b;
            if (on_t and on_l) return 13; // HTTOPLEFT
            if (on_t and on_r) return 14; // HTTOPRIGHT
            if (on_b and on_l) return 16; // HTBOTTOMLEFT
            if (on_b and on_r) return 17; // HTBOTTOMRIGHT
            if (on_l) return 10; // HTLEFT
            if (on_r) return 11; // HTRIGHT
            if (on_t) return 12; // HTTOP
            if (on_b) return 15; // HTBOTTOM
        }
        if (drag_query) |qf| {
            var pt = POINT{ .x = sx, .y = sy };
            _ = ScreenToClient(hwnd, &pt);
            if (qf(drag_ctx, pt.x, pt.y)) return 2; // HTCAPTION (native drag + snap + dblclick max)
        }
        return 1; // HTCLIENT
    }

    fn wndProc(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize {
        switch (msg) {
            0x0010 => { // WM_CLOSE
                pushEv(.close_requested);
                return 0;
            },
            0x0002 => { // WM_DESTROY
                pushEv(.window_destroyed);
                return 0;
            },
            0x8001 => { // WM_APP + 1 wakeup
                return 0;
            },
            0x0083 => { // WM_NCCALCSIZE: remove native OS titlebar when frameless
                if (active_frameless and wp != 0) {
                    if (IsZoomed(hwnd) != 0) {
                        const frame = GetSystemMetrics(32) + GetSystemMetrics(92); // SM_CXSIZEFRAME + SM_CXPADDEDBORDER
                        const r: *RECT = @ptrFromInt(@as(usize, @bitCast(lp)));
                        r.left += frame;
                        r.top += frame;
                        r.right -= frame;
                        r.bottom -= frame;
                    }
                    return 0;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0084 => { // WM_NCHITTEST
                if (active_frameless) return hitTestFrameless(hwnd, lp);
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x000F => {
                _ = ValidateRect(hwnd, null);
                pushEv(.paint_requested);
                return 0;
            },
            0x0020 => {
                if ((lp & 0xffff) == 1) {
                    _ = SetCursor(cursorHandle(active_cursor));
                    return 1;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0200 => {
                pushEv(.{ .pointer_move = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0201 => {
                _ = SetCapture(hwnd);
                pushEv(.{ .pointer_down = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0202 => {
                _ = ReleaseCapture();
                pushEv(.{ .pointer_up = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0215, 0x001F => { // WM_CAPTURECHANGED / WM_CANCELMODE: release any active drag cleanly
                pushEv(.{ .pointer_up = .{ .x = -1, .y = -1 } });
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0205 => { // WM_RBUTTONUP -> context menu
                pushEv(.{ .pointer_right_up = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x020A => {
                var pt = POINT{ .x = lowI16(lp), .y = highI16(lp) };
                _ = ScreenToClient(hwnd, &pt);
                pushEv(.{ .pointer_wheel = .{ .x = pt.x, .y = pt.y, .delta = hiWordUsize(wp) } });
                return 0;
            },
            0x0100 => {
                const ctrl_down = (GetKeyState(0x11) < 0);
                if (ctrl_down) {
                    const csk: SpecialKey = switch (wp) {
                        'A' => .ctrl_a,
                        'C' => .ctrl_c,
                        'V' => .ctrl_v,
                        'X' => .ctrl_x,
                        0xBB, 0x6B => .zoom_in,
                        0xBD, 0x6D => .zoom_out,
                        0x30, 0x60 => .zoom_reset,
                        else => .none,
                    };
                    if (csk != .none) {
                        pushEv(.{ .special_key = csk });
                        return 0;
                    }
                }
                const shift_down = (GetKeyState(0x10) < 0);
                const sk: SpecialKey = switch (wp) {
                    0x25 => if (shift_down) .shift_left else .left,
                    0x26 => .up,
                    0x27 => if (shift_down) .shift_right else .right,
                    0x28 => .down,
                    0x24 => if (shift_down) .shift_home else .home,
                    0x23 => if (shift_down) .shift_end else .end,
                    0x2E => .delete,
                    0x08 => .backspace,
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
            0x0102 => {
                const unit: u32 = @truncate(wp);
                if (unit >= 0xD800 and unit <= 0xDBFF) {
                    high_surrogate = @intCast(unit);
                    return 0;
                }
                if (unit >= 0xDC00 and unit <= 0xDFFF) {
                    if (high_surrogate != 0) {
                        const cp: u32 = 0x10000 + ((@as(u32, high_surrogate - 0xD800) << 10) | (unit - 0xDC00));
                        high_surrogate = 0;
                        pushEv(.{ .char_input = cp });
                    }
                    return 0;
                }
                high_surrogate = 0;
                const ctrl_down = (GetKeyState(0x11) < 0);
                if (ctrl_down and unit >= 1 and unit <= 26) {
                    // Ctrl+A/C/V/X are already dispatched as SpecialKeys in WM_KEYDOWN;
                    // skip 8/9/13 (BS/TAB/CR) so Ctrl+H/I/M don't mutate text fields.
                    if (unit != 1 and unit != 3 and unit != 22 and unit != 24 and unit != 8 and unit != 9 and unit != 13) {
                        pushEv(.{ .char_input = unit });
                    }
                } else if (unit >= 32) {
                    pushEv(.{ .char_input = unit });
                }
                return 0;
            },
            0x0005 => {
                const nw: u32 = @intCast(@max(1, lowI16(lp)));
                const nh: u32 = @intCast(@max(1, highI16(lp)));
                pushEv(.{ .resized = .{ .w = nw, .h = nh } });
                return 0;
            },
            0x02E0 => {
                const new_dpi: f32 = @floatFromInt(@max(@as(u32, 96), @as(u32, @truncate(wp & 0xffff))));
                pushEv(.{ .dpi_changed = new_dpi / 96.0 });
                return 0;
            },
            else => return DefWindowProcW(hwnd, msg, wp, lp),
        }
    }

    fn enableDpiAwareness() void {
        const SetCtxFn = *const fn (?*anyopaque) callconv(.winapi) i32;
        const u32_name = std.unicode.utf8ToUtf16LeStringLiteral("user32.dll");
        if (GetModuleHandleW(u32_name)) |mod| {
            if (GetProcAddress(mod, "SetProcessDpiAwarenessContext")) |raw| {
                const f: SetCtxFn = @ptrCast(@alignCast(raw));
                const per_monitor_v2: ?*anyopaque = @ptrFromInt(@as(usize, @bitCast(@as(isize, -4))));
                if (f(per_monitor_v2) != 0) return;
            }
        }
        _ = SetProcessDPIAware();
    }

    pub fn open(title: []const u8, w: u32, h: u32, frameless: bool) !Win32Window {
        enableDpiAwareness();
        q_head = 0;
        q_tail = 0;
        high_surrogate = 0;
        active_frameless = frameless;
        const inst = GetModuleHandleW(null);
        const cls_name = std.unicode.utf8ToUtf16LeStringLiteral("KiranaUISurfaceV3");
        if (!class_registered) {
            var wc = WNDCLASSEXW{
                .style = 0x0008, // CS_DBLCLKS
                .lpfnWndProc = wndProc,
                .hInstance = inst,
                .hCursor = cursorHandle(.arrow),
                .lpszClassName = cls_name,
            };
            _ = RegisterClassExW(&wc);
            class_registered = true;
        }
        var title_w: [256:0]u16 = undefined;
        const tlen = std.unicode.utf8ToUtf16Le(&title_w, title[0..@min(title.len, 250)]) catch 0;
        title_w[tlen] = 0;
        const sys_dpi = GetDpiForSystem();
        const init_scale: f32 = if (sys_dpi >= 96) @as(f32, @floatFromInt(sys_dpi)) / 96.0 else 1.0;
        const phys_w: u32 = @max(1, @as(u32, @intFromFloat(@round(@as(f32, @floatFromInt(w)) * init_scale))));
        const phys_h: u32 = @max(1, @as(u32, @intFromFloat(@round(@as(f32, @floatFromInt(h)) * init_scale))));
        const style: u32 = if (frameless) (0x80000000 | 0x00040000 | 0x00020000 | 0x00010000 | 0x00080000) else 0x00CF0000;
        var rect = RECT{ .left = 0, .top = 0, .right = @intCast(phys_w), .bottom = @intCast(phys_h) };
        if (!frameless) _ = AdjustWindowRectEx(&rect, style, 0, 0);
        const hwnd = CreateWindowExW(0, cls_name, title_w[0..tlen :0], style, 60, 40, rect.right - rect.left, rect.bottom - rect.top, null, null, inst, null) orelse return error.WindowCreateFailed;
        if (frameless) {
            const m = MARGINS{ .left = 0, .right = 0, .top = 0, .bottom = 1 };
            _ = DwmExtendFrameIntoClientArea(hwnd, &m);
        }
        const icon_big = win32_icon.createDefaultIcon(32);
        const icon_small = win32_icon.createDefaultIcon(16);
        win32_icon.applyWindowIcons(hwnd, icon_big, icon_small);
        _ = ShowWindow(hwnd, 5);
        const dpi = GetDpiForWindow(hwnd);
        const scale: f32 = if (dpi >= 96) @as(f32, @floatFromInt(dpi)) / 96.0 else init_scale;
        return .{ .hwnd = hwnd, .width = phys_w, .height = phys_h, .dpi_scale = scale, .frameless = frameless, .is_open = true, .icon_big = icon_big, .icon_small = icon_small };
    }

    pub fn setIconRgba(self: *Win32Window, rgba: []const u8, w: u32, h: u32) void {
        const nb = win32_icon.createFromRgba(rgba, w, h, 32) orelse return;
        const ns = win32_icon.createFromRgba(rgba, w, h, 16) orelse {
            win32_icon.destroyIcon(nb);
            return;
        };
        win32_icon.applyWindowIcons(self.hwnd, nb, ns);
        win32_icon.destroyIcon(self.icon_big);
        win32_icon.destroyIcon(self.icon_small);
        self.icon_big = nb;
        self.icon_small = ns;
    }

    pub fn setDragQuery(_: *Win32Window, ctx: ?*anyopaque, qfn: ?DragQueryFn) void {
        drag_ctx = ctx;
        drag_query = qfn;
    }

    pub fn minimize(self: *Win32Window) void {
        if (self.hwnd) |h| _ = ShowWindow(h, 6); // SW_MINIMIZE
    }

    pub fn toggleMaximize(self: *Win32Window) void {
        const h = self.hwnd orelse return;
        _ = ShowWindow(h, if (IsZoomed(h) != 0) 9 else 3); // SW_RESTORE : SW_MAXIMIZE
    }

    pub fn isMaximized(self: *const Win32Window) bool {
        const h = self.hwnd orelse return false;
        return IsZoomed(h) != 0;
    }

    pub fn setTitle(self: *Win32Window, title: []const u8) void {
        const hwnd = self.hwnd orelse return;
        var title_w: [256:0]u16 = undefined;
        const tlen = std.unicode.utf8ToUtf16Le(&title_w, title[0..@min(title.len, 250)]) catch 0;
        title_w[tlen] = 0;
        _ = SetWindowTextW(hwnd, title_w[0..tlen :0]);
    }

    pub fn setCursor(self: *Win32Window, kind: CursorKind) void {
        if (self.cursor == kind) return;
        self.cursor = kind;
        active_cursor = kind;
        _ = SetCursor(cursorHandle(kind));
    }

    pub fn getClipboard(self: *Win32Window, out_buf: []u8) usize {
        if (OpenClipboard(self.hwnd) == 0) return 0;
        defer _ = CloseClipboard();
        const handle = GetClipboardData(13) orelse return 0;
        const ptr = GlobalLock(handle) orelse return 0;
        defer _ = GlobalUnlock(handle);
        const wptr: [*:0]const u16 = @ptrCast(@alignCast(ptr));
        return std.unicode.utf16LeToUtf8(out_buf, std.mem.span(wptr)) catch 0;
    }

    pub fn setClipboard(self: *Win32Window, text: []const u8) void {
        if (OpenClipboard(self.hwnd) == 0) return;
        defer _ = CloseClipboard();
        _ = EmptyClipboard();
        var wbuf: [4096]u16 = undefined;
        const wlen = std.unicode.utf8ToUtf16Le(&wbuf, text[0..@min(text.len, 2000)]) catch return;
        const hmem = GlobalAlloc(0x0002, (wlen + 1) * 2) orelse return;
        const ptr = GlobalLock(hmem) orelse {
            _ = GlobalFree(hmem);
            return;
        };
        const dst: [*]u16 = @ptrCast(@alignCast(ptr));
        @memcpy(dst[0..wlen], wbuf[0..wlen]);
        dst[wlen] = 0;
        _ = GlobalUnlock(hmem);
        if (SetClipboardData(13, hmem) == null) {
            _ = GlobalFree(hmem);
        }
    }

    pub fn close(self: *Win32Window) void {
        if (self.hwnd) |h| {
            _ = DestroyWindow(h);
            self.hwnd = null;
        }
        win32_icon.destroyIcon(self.icon_big);
        win32_icon.destroyIcon(self.icon_small);
        self.icon_big = null;
        self.icon_small = null;
        drag_ctx = null;
        drag_query = null;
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
        if (ev == .window_destroyed) self.is_open = false;
        if (ev == .resized) {
            self.width = ev.resized.w;
            self.height = ev.resized.h;
        }
        if (ev == .dpi_changed) self.dpi_scale = ev.dpi_changed;
        return ev;
    }

    pub fn waitForEvents(_: *Win32Window, timeout_ms: u32) void {
        _ = MsgWaitForMultipleObjects(0, null, 0, timeout_ms, 0x04FF);
    }

    pub fn presentBgra(self: *Win32Window, bgra: []const u8, w: u32, h: u32) void {
        const hwnd = self.hwnd orelse return;
        const hdc = GetDC(hwnd) orelse return;
        defer _ = ReleaseDC(hwnd, hdc);
        var bmi = BITMAPINFO{
            .bmiHeader = .{ .biWidth = @intCast(w), .biHeight = -@as(i32, @intCast(h)) },
        };
        _ = StretchDIBits(hdc, 0, 0, @intCast(w), @intCast(h), 0, 0, @intCast(w), @intCast(h), bgra.ptr, &bmi, 0, 0x00CC0020);
    }
};
