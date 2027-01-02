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
const KeyMod = platform.KeyMod;
const DragQueryFn = platform.DragQueryFn;

const WindowState = struct {
    const max_q: usize = 512;
    q_buf: [max_q]InputEvent = undefined,
    q_head: usize = 0,
    q_tail: usize = 0,
    high_surrogate: u16 = 0,
    cursor: CursorKind = .arrow,
    frameless: bool = false,
    releasing_capture: bool = false,
    drag_ctx: ?*anyopaque = null,
    drag_query: ?DragQueryFn = null,

    fn pushEv(self: *WindowState, ev: InputEvent) void {
        const next = (self.q_tail + 1) % max_q;
        if (next != self.q_head) {
            self.q_buf[self.q_tail] = ev;
            self.q_tail = next;
        }
    }

    fn popEv(self: *WindowState) ?InputEvent {
        if (self.q_head == self.q_tail) return null;
        const ev = self.q_buf[self.q_head];
        self.q_head = (self.q_head + 1) % max_q;
        return ev;
    }
};

pub const Win32Window = struct {
    hwnd: ?*anyopaque = null,
    state: ?*WindowState = null,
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
    const MONITORINFO = extern struct {
        cbSize: u32 = @sizeOf(MONITORINFO),
        rcMonitor: RECT = .{ .left = 0, .top = 0, .right = 0, .bottom = 0 },
        rcWork: RECT = .{ .left = 0, .top = 0, .right = 0, .bottom = 0 },
        dwFlags: u32 = 0,
    };
    const MINMAXINFO = extern struct {
        ptReserved: POINT,
        ptMaxSize: POINT,
        ptMaxPosition: POINT,
        ptMinTrackSize: POINT,
        ptMaxTrackSize: POINT,
    };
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
    extern "user32" fn MonitorFromWindow(hwnd: ?*anyopaque, flags: u32) callconv(.winapi) ?*anyopaque;
    extern "user32" fn GetMonitorInfoW(hmon: ?*anyopaque, mi: *MONITORINFO) callconv(.winapi) i32;
    extern "user32" fn LoadCursorW(inst: ?*anyopaque, name: usize) callconv(.winapi) ?*anyopaque;
    extern "user32" fn SetCursor(cursor: ?*anyopaque) callconv(.winapi) ?*anyopaque;
    extern "user32" fn GetKeyState(vk: i32) callconv(.winapi) i16;
    extern "user32" fn RegisterClassExW(wc: *const WNDCLASSEXW) callconv(.winapi) u16;
    extern "user32" fn SetWindowLongPtrW(hwnd: ?*anyopaque, index: i32, new_long: isize) callconv(.winapi) isize;
    extern "user32" fn GetWindowLongPtrW(hwnd: ?*anyopaque, index: i32) callconv(.winapi) isize;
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

    var class_registered: std.atomic.Value(bool) = .init(false);

    const CREATESTRUCTW = extern struct {
        lpCreateParams: ?*anyopaque,
        hInstance: ?*anyopaque,
        hMenu: ?*anyopaque,
        hwndParent: ?*anyopaque,
        cy: i32,
        cx: i32,
        y: i32,
        x: i32,
        style: i32,
        lpszName: ?[*:0]const u16,
        lpszClass: ?[*:0]const u16,
        dwExStyle: u32,
    };

    fn getState(hwnd: ?*anyopaque) ?*WindowState {
        const raw = GetWindowLongPtrW(hwnd, -21); // GWLP_USERDATA
        if (raw == 0) return null;
        return @ptrFromInt(@as(usize, @bitCast(raw)));
    }

    fn currentModifiers() u8 {
        var m: u8 = KeyMod.none;
        if (GetKeyState(0x11) < 0) m |= KeyMod.ctrl; // VK_CONTROL
        if (GetKeyState(0x10) < 0) m |= KeyMod.shift; // VK_SHIFT
        if (GetKeyState(0x12) < 0) m |= KeyMod.alt; // VK_MENU
        if (GetKeyState(0x5B) < 0 or GetKeyState(0x5C) < 0) m |= KeyMod.super; // VK_LWIN/RWIN
        return m;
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

    fn hitTestFrameless(st: *const WindowState, hwnd: ?*anyopaque, lp: isize) isize {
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
        if (st.drag_query) |qf| {
            var pt = POINT{ .x = sx, .y = sy };
            _ = ScreenToClient(hwnd, &pt);
            if (qf(st.drag_ctx, pt.x, pt.y)) return 2; // HTCAPTION (native drag + snap + dblclick max)
        }
        return 1; // HTCLIENT
    }

    fn wndProc(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize {
        if (msg == 0x0081) { // WM_NCCREATE: bind per-window state before WM_NCCALCSIZE fires
            const cs: *const CREATESTRUCTW = @ptrFromInt(@as(usize, @bitCast(lp)));
            if (cs.lpCreateParams) |p| {
                _ = SetWindowLongPtrW(hwnd, -21, @bitCast(@intFromPtr(p)));
            }
            return DefWindowProcW(hwnd, msg, wp, lp);
        }
        const st = getState(hwnd) orelse return DefWindowProcW(hwnd, msg, wp, lp);
        switch (msg) {
            0x0010 => { // WM_CLOSE
                st.pushEv(.close_requested);
                return 0;
            },
            0x0002 => { // WM_DESTROY
                st.pushEv(.window_destroyed);
                return 0;
            },
            0x8001 => { // WM_APP + 1 wakeup
                return 0;
            },
            0x0024 => { // WM_GETMINMAXINFO: respect Windows taskbar work area & enforce min size
                const mmi: *MINMAXINFO = @ptrFromInt(@as(usize, @bitCast(lp)));
                const dpi = GetDpiForWindow(hwnd);
                const scale: f32 = if (dpi >= 48) @as(f32, @floatFromInt(dpi)) / 96.0 else 1.0;
                mmi.ptMinTrackSize.x = @intFromFloat(520.0 * scale);
                mmi.ptMinTrackSize.y = @intFromFloat(360.0 * scale);
                if (st.frameless) {
                    if (MonitorFromWindow(hwnd, 2)) |mon| { // MONITOR_DEFAULTTONEAREST
                        var mi = MONITORINFO{};
                        if (GetMonitorInfoW(mon, &mi) != 0) {
                            mmi.ptMaxPosition.x = mi.rcWork.left - mi.rcMonitor.left;
                            mmi.ptMaxPosition.y = mi.rcWork.top - mi.rcMonitor.top;
                            mmi.ptMaxSize.x = mi.rcWork.right - mi.rcWork.left;
                            mmi.ptMaxSize.y = mi.rcWork.bottom - mi.rcWork.top;
                        }
                    }
                    return 0;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0083 => { // WM_NCCALCSIZE: remove native OS titlebar when frameless; clamp maximized to rcWork
                if (st.frameless and wp != 0) {
                    if (IsZoomed(hwnd) != 0) {
                        const r: *RECT = @ptrFromInt(@as(usize, @bitCast(lp)));
                        if (MonitorFromWindow(hwnd, 2)) |mon| {
                            var mi = MONITORINFO{};
                            if (GetMonitorInfoW(mon, &mi) != 0) {
                                r.* = mi.rcWork;
                                return 0;
                            }
                        }
                        const frame = GetSystemMetrics(32) + GetSystemMetrics(92);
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
                if (st.frameless) return hitTestFrameless(st, hwnd, lp);
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x000F => {
                _ = ValidateRect(hwnd, null);
                st.pushEv(.paint_requested);
                return 0;
            },
            0x0020 => {
                if ((lp & 0xffff) == 1) {
                    _ = SetCursor(cursorHandle(st.cursor));
                    return 1;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0200 => {
                st.pushEv(.{ .pointer_move = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0201 => {
                _ = SetCapture(hwnd);
                st.pushEv(.{ .pointer_down = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x0202 => {
                st.pushEv(.{ .pointer_up = .{ .x = lowI16(lp), .y = highI16(lp) } });
                st.releasing_capture = true;
                _ = ReleaseCapture();
                st.releasing_capture = false;
                return 0;
            },
            0x0215, 0x001F => { // WM_CAPTURECHANGED / WM_CANCELMODE: release drag ONLY on external capture loss
                if (!st.releasing_capture) {
                    st.pushEv(.{ .pointer_up = .{ .x = -1, .y = -1 } });
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0205 => { // WM_RBUTTONUP -> context menu
                st.pushEv(.{ .pointer_right_up = .{ .x = lowI16(lp), .y = highI16(lp) } });
                return 0;
            },
            0x020A => {
                var pt = POINT{ .x = lowI16(lp), .y = highI16(lp) };
                _ = ScreenToClient(hwnd, &pt);
                st.pushEv(.{ .pointer_wheel = .{ .x = pt.x, .y = pt.y, .delta = hiWordUsize(wp) } });
                return 0;
            },
            0x0100, 0x0104 => { // WM_KEYDOWN / WM_SYSKEYDOWN
                const mods = currentModifiers();
                const ctrl_down = (mods & KeyMod.ctrl) != 0;
                const shift_down = (mods & KeyMod.shift) != 0;
                const alt_down = (mods & KeyMod.alt) != 0;
                if (ctrl_down and !alt_down) {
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
                        st.pushEv(.{ .special_key = .{ .key = csk, .mods = mods } });
                        return 0;
                    }
                }
                const sk: SpecialKey = switch (wp) {
                    0x25 => if (shift_down and !ctrl_down and !alt_down) .shift_left else .left,
                    0x26 => .up,
                    0x27 => if (shift_down and !ctrl_down and !alt_down) .shift_right else .right,
                    0x28 => .down,
                    0x24 => if (shift_down and !ctrl_down and !alt_down) .shift_home else .home,
                    0x23 => if (shift_down and !ctrl_down and !alt_down) .shift_end else .end,
                    0x2E => .delete,
                    0x08 => .backspace,
                    0x09 => .tab,
                    0x0D => .enter,
                    0x1B => .escape,
                    0x70 => .f1,
                    0x71 => .f2,
                    0x72 => .f3,
                    0x73 => .f4,
                    0x74 => .f5,
                    0x75 => .f6,
                    0x76 => .f7,
                    0x77 => .f8,
                    0x78 => .f9,
                    0x79 => .f10,
                    0x7A => .f11,
                    0x7B => .f12,
                    else => .none,
                };
                if (sk != .none) {
                    st.pushEv(.{ .special_key = .{ .key = sk, .mods = mods } });
                    return 0;
                }
                // Alt+Letter / Alt+Digit shortcuts (WM_SYSKEYDOWN does not emit normal WM_CHAR)
                if (alt_down and !ctrl_down and ((wp >= 'A' and wp <= 'Z') or (wp >= '0' and wp <= '9'))) {
                    const cp: u32 = if (wp >= 'A' and wp <= 'Z') @intCast(wp + 32) else @intCast(wp);
                    st.pushEv(.{ .char_input = .{ .codepoint = cp, .mods = mods } });
                    return 0;
                }
                return DefWindowProcW(hwnd, msg, wp, lp);
            },
            0x0102 => {
                const mods = currentModifiers();
                const unit: u32 = @truncate(wp);
                if (unit >= 0xD800 and unit <= 0xDBFF) {
                    st.high_surrogate = @intCast(unit);
                    return 0;
                }
                if (unit >= 0xDC00 and unit <= 0xDFFF) {
                    if (st.high_surrogate != 0) {
                        const cp: u32 = 0x10000 + ((@as(u32, st.high_surrogate - 0xD800) << 10) | (unit - 0xDC00));
                        st.high_surrogate = 0;
                        st.pushEv(.{ .char_input = .{ .codepoint = cp, .mods = mods } });
                    }
                    return 0;
                }
                st.high_surrogate = 0;
                const ctrl_down = (mods & KeyMod.ctrl) != 0;
                if (ctrl_down and unit >= 1 and unit <= 26) {
                    if (unit != 1 and unit != 3 and unit != 22 and unit != 24 and unit != 8 and unit != 9 and unit != 13) {
                        st.pushEv(.{ .char_input = .{ .codepoint = unit, .mods = mods } });
                    }
                } else if (unit >= 32) {
                    st.pushEv(.{ .char_input = .{ .codepoint = unit, .mods = mods } });
                }
                return 0;
            },
            0x0005 => {
                const nw: u32 = @intCast(@max(1, lowI16(lp)));
                const nh: u32 = @intCast(@max(1, highI16(lp)));
                st.pushEv(.{ .resized = .{ .w = nw, .h = nh } });
                return 0;
            },
            0x02E0 => {
                const new_dpi: f32 = @floatFromInt(@max(@as(u32, 96), @as(u32, @truncate(wp & 0xffff))));
                st.pushEv(.{ .dpi_changed = new_dpi / 96.0 });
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
        const st = try std.heap.c_allocator.create(WindowState);
        errdefer std.heap.c_allocator.destroy(st);
        st.* = .{ .frameless = frameless };
        const inst = GetModuleHandleW(null);
        const cls_name = std.unicode.utf8ToUtf16LeStringLiteral("KiranaUISurfaceV4");
        if (!class_registered.swap(true, .acq_rel)) {
            var wc = WNDCLASSEXW{
                .style = 0x0008, // CS_DBLCLKS
                .lpfnWndProc = wndProc,
                .hInstance = inst,
                .hCursor = cursorHandle(.arrow),
                .lpszClassName = cls_name,
            };
            _ = RegisterClassExW(&wc);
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
        const hwnd = CreateWindowExW(0, cls_name, title_w[0..tlen :0], style, 60, 40, rect.right - rect.left, rect.bottom - rect.top, null, null, inst, @ptrCast(st)) orelse return error.WindowCreateFailed;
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
        return .{ .hwnd = hwnd, .state = st, .width = phys_w, .height = phys_h, .dpi_scale = scale, .frameless = frameless, .is_open = true, .icon_big = icon_big, .icon_small = icon_small };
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

    pub fn setDragQuery(self: *Win32Window, ctx: ?*anyopaque, qfn: ?DragQueryFn) void {
        if (self.state) |st| {
            st.drag_ctx = ctx;
            st.drag_query = qfn;
        }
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
        if (self.state) |st| st.cursor = kind;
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
            _ = SetWindowLongPtrW(h, -21, 0);
            _ = DestroyWindow(h);
            self.hwnd = null;
        }
        if (self.state) |st| {
            std.heap.c_allocator.destroy(st);
            self.state = null;
        }
        win32_icon.destroyIcon(self.icon_big);
        win32_icon.destroyIcon(self.icon_small);
        self.icon_big = null;
        self.icon_small = null;
        self.is_open = false;
    }

    pub fn pollEvent(self: *Win32Window) ?InputEvent {
        var msg: MSG = undefined;
        while (PeekMessageW(&msg, null, 0, 0, 1) != 0) {
            _ = TranslateMessage(&msg);
            _ = DispatchMessageW(&msg);
        }
        const st = self.state orelse return null;
        const ev = st.popEv() orelse return null;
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
        self.presentBgraRect(bgra, w, h, 0, 0, @intCast(w), @intCast(h));
    }

    pub fn presentBgraRect(self: *Win32Window, bgra: []const u8, fb_w: u32, fb_h: u32, rx: i32, ry: i32, rw: i32, rh: i32) void {
        const hwnd = self.hwnd orelse return;
        if (fb_w == 0 or fb_h == 0 or rw <= 0 or rh <= 0) return;
        const x0 = std.math.clamp(rx, 0, @as(i32, @intCast(fb_w)));
        const y0 = std.math.clamp(ry, 0, @as(i32, @intCast(fb_h)));
        const x1 = std.math.clamp(rx + rw, x0, @as(i32, @intCast(fb_w)));
        const y1 = std.math.clamp(ry + rh, y0, @as(i32, @intCast(fb_h)));
        const cw = x1 - x0;
        const ch = y1 - y0;
        if (cw <= 0 or ch <= 0) return;
        const hdc = GetDC(hwnd) orelse return;
        defer _ = ReleaseDC(hwnd, hdc);
        var bmi = BITMAPINFO{
            .bmiHeader = .{ .biWidth = @intCast(fb_w), .biHeight = -@as(i32, @intCast(fb_h)) },
        };
        // GDI StretchDIBits source Y is bottom-up even for top-down negative-height DIBs.
        const src_y = @as(i32, @intCast(fb_h)) - y1;
        _ = StretchDIBits(hdc, x0, y0, cw, ch, x0, src_y, cw, ch, bgra.ptr, &bmi, 0, 0x00CC0020);
    }
};
