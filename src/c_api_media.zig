//! Extended C99 ABI exports for Image/Video Frame media nodes, text clipboard/selection actions,
//! and live scene-node telemetry (for PageRouter zero-bloat verification).

const std = @import("std");
const core = @import("kiranaui_core");
const App = core.app.App;

fn toApp(raw: ?*anyopaque) ?*App {
    const p = raw orelse return null;
    return @ptrCast(@alignCast(p));
}

fn cSpan(ptr: ?[*:0]const u8) []const u8 {
    return if (ptr) |p| std.mem.span(p) else "";
}

export fn kui_node_load_image(raw: ?*anyopaque, node_id: i64, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    const ok = core.media.loadImageFile(a.allocator, n, cSpan(path)) catch return 0;
    if (ok) {
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return if (ok) 1 else 0;
}

export fn kui_media_prepare(raw: ?*anyopaque, node_id: i64, width: i64, height: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0 or width <= 0 or height <= 0 or width > 4096 or height > 4096) return 0;
    a.pending_media_node = @intCast(node_id);
    a.pending_media_w = @intCast(width);
    a.pending_media_h = @intCast(height);
    return 1;
}

export fn kui_media_upload_rgba(raw: ?*anyopaque, pixels: ?[*]const u8, byte_len: usize) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const ptr = pixels orelse return 0;
    const n = a.tree.get(a.pending_media_node) orelse return 0;
    const need: usize = @as(usize, a.pending_media_w) * @as(usize, a.pending_media_h) * 4;
    if (need == 0 or byte_len < need) return 0;
    const ok = core.media.uploadFrame(a.allocator, n, ptr, a.pending_media_w, a.pending_media_h) catch return 0;
    if (ok) {
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return if (ok) 1 else 0;
}

export fn kui_app_live_node_count(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    var count: i64 = 0;
    for (a.tree.nodes.items) |*n| {
        if (n.alive) count += 1;
    }
    return count;
}

export fn kui_node_text_action(raw: ?*anyopaque, node_id: i64, action: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    return if (core.events.performTextAction(a, @intCast(node_id), action)) 1 else 0;
}

export fn kui_app_set_icon(raw: ?*anyopaque, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const img = (core.media.decodeImageFile(a.allocator, cSpan(path)) catch return 0) orelse return 0;
    defer a.allocator.free(img.rgba);
    a.setIconRgba(img.rgba, img.w, img.h) catch return 0;
    return 1;
}
