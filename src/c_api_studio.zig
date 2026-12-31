//! C99 ABI exports for KiranaUI v0.5 Studio Primitives:
//! Global keyboard shortcut hook, thread-safe UI wakeup, and native OS folder/file dialogs.

const std = @import("std");
const builtin = @import("builtin");
const core = @import("kiranaui_core");
const App = core.app.App;
const dialogs = core.win32_dialogs;

fn toApp(raw: ?*anyopaque) ?*App {
    const p = raw orelse return null;
    return @ptrCast(@alignCast(p));
}

fn cSpan(ptr: ?[*:0]const u8) []const u8 {
    return if (ptr) |p| std.mem.span(p) else "";
}

fn appHwnd(a: *App) ?*anyopaque {
    if (comptime builtin.os.tag != .windows) return null;
    if (a.window) |*w| return w.hwnd;
    return null;
}

export fn kui_app_on_key(raw: ?*anyopaque, cb_id: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    const a = toApp(raw) orelse return 0;
    a.on_global_key_cb = cb_id;
    return 1;
}

export fn kui_app_on_close_request(raw: ?*anyopaque, cb_id: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    const a = toApp(raw) orelse return 0;
    a.on_close_req_cb = cb_id;
    return 1;
}

export fn kui_app_set_idle_timeout(raw: ?*anyopaque, timeout_ms: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    const a = toApp(raw) orelse return 0;
    if (timeout_ms < 0) {
        a.idle_wait_ms = 0xFFFFFFFF;
    } else {
        a.idle_wait_ms = @intCast(@min(timeout_ms, std.math.maxInt(u32)));
    }
    return 1;
}

export fn kui_app_wakeup(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.tree.dirty = true;
    a.needs_present = true;
    dialogs.wakeupWindow(appHwnd(a));
    return 1;
}

export fn kui_app_pick_folder(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dialog_result.clearRetainingCapacity();
    const picked = (dialogs.pickFolder(a.allocator, appHwnd(a), cSpan(title)) catch return 0) orelse return 0;
    defer a.allocator.free(picked);
    a.dialog_result.appendSlice(a.allocator, picked) catch return 0;
    a.dialog_result.append(a.allocator, 0) catch return 0;
    return @intCast(picked.len);
}

export fn kui_app_pick_file(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dialog_result.clearRetainingCapacity();
    const picked = (dialogs.pickFile(a.allocator, appHwnd(a), cSpan(title)) catch return 0) orelse return 0;
    defer a.allocator.free(picked);
    a.dialog_result.appendSlice(a.allocator, picked) catch return 0;
    a.dialog_result.append(a.allocator, 0) catch return 0;
    return @intCast(picked.len);
}

export fn kui_app_dialog_result(raw: ?*anyopaque, unused: i64) callconv(.c) [*:0]const u8 {
    _ = unused;
    const a = toApp(raw) orelse return "";
    if (a.dialog_result.items.len == 0) return "";
    return @ptrCast(a.dialog_result.items.ptr);
}
