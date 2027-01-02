//! C99 ABI exports for KiranaUI Studio Primitives:
//! Global keyboard shortcut hook, close interception, thread-safe UI wakeup, and OS dialogs.
//! All platform-specific calls route through `core.platform` for drop-in cross-OS portability.

const std = @import("std");
const core = @import("kiranaui_core");
const App = core.app.App;
const platform = core.platform;

fn toApp(raw: ?*anyopaque) ?*App {
    const p = raw orelse return null;
    return @ptrCast(@alignCast(p));
}

fn cSpan(ptr: ?[*:0]const u8) []const u8 {
    return if (ptr) |p| std.mem.span(p) else "";
}

pub export fn kui_app_set_key_handler(raw: ?*anyopaque, cb_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.on_global_key_cb = cb_id;
    return 1;
}

pub export fn kui_app_on_key(raw: ?*anyopaque, cb_id: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    return kui_app_set_key_handler(raw, cb_id);
}

pub export fn kui_app_set_close_handler(raw: ?*anyopaque, cb_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.on_close_req_cb = cb_id;
    return 1;
}

pub export fn kui_app_on_close_request(raw: ?*anyopaque, cb_id: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    return kui_app_set_close_handler(raw, cb_id);
}

pub export fn kui_app_set_idle_ms(raw: ?*anyopaque, timeout_ms: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (timeout_ms < 0) {
        a.idle_wait_ms = 0xFFFFFFFF;
    } else {
        a.idle_wait_ms = @intCast(@min(timeout_ms, std.math.maxInt(u32)));
    }
    return 1;
}

pub export fn kui_app_set_idle_timeout(raw: ?*anyopaque, timeout_ms: i64, unused: i64) callconv(.c) i64 {
    _ = unused;
    return kui_app_set_idle_ms(raw, timeout_ms);
}

pub export fn kui_app_wakeup(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.wakeup_pending.store(true, .release);
    platform.wakeupWindow(&a.window);
    return 1;
}

pub export fn kui_app_pick_folder(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dialog_result.clearRetainingCapacity();
    const picked = (platform.pickFolder(a.allocator, &a.window, cSpan(title)) catch return 0) orelse return 0;
    defer a.allocator.free(picked);
    a.dialog_result.appendSlice(a.allocator, picked) catch return 0;
    a.dialog_result.append(a.allocator, 0) catch return 0;
    return @intCast(picked.len);
}

pub export fn kui_app_pick_file(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dialog_result.clearRetainingCapacity();
    const picked = (platform.pickFile(a.allocator, &a.window, cSpan(title)) catch return 0) orelse return 0;
    defer a.allocator.free(picked);
    a.dialog_result.appendSlice(a.allocator, picked) catch return 0;
    a.dialog_result.append(a.allocator, 0) catch return 0;
    return @intCast(picked.len);
}

pub export fn kui_app_get_dialog_result(raw: ?*anyopaque) callconv(.c) [*:0]const u8 {
    const a = toApp(raw) orelse return "";
    if (a.dialog_result.items.len == 0) return "";
    return @ptrCast(a.dialog_result.items.ptr);
}

pub export fn kui_app_dialog_result(raw: ?*anyopaque, unused: i64) callconv(.c) [*:0]const u8 {
    _ = unused;
    return kui_app_get_dialog_result(raw);
}
