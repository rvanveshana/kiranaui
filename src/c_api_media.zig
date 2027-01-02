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

fn toNodeId(raw: i64) ?core.tree.NodeId {
    if (raw <= 0) return null;
    return @intCast(raw);
}

pub export fn kui_node_load_image(raw: ?*anyopaque, node_id: i64, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    const ok = core.media.loadImageFile(a.allocator, n, cSpan(path)) catch return 0;
    if (ok) {
        a.tree.markNodeVisualDirty(nid);
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return if (ok) 1 else 0;
}

/// Stateless single-call RGBA8 frame upload (preferred over legacy prepare + upload pair).
pub export fn kui_media_upload_frame(raw: ?*anyopaque, node_id: i64, width: i64, height: i64, pixels: ?[*]const u8, byte_len: usize) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ptr = pixels orelse return 0;
    if (width <= 0 or height <= 0 or width > 16384 or height > 16384) return 0;
    const n = a.tree.get(nid) orelse return 0;
    const w_u: u32 = @intCast(width);
    const h_u: u32 = @intCast(height);
    const need: usize = @as(usize, w_u) * @as(usize, h_u) * 4;
    if (need == 0 or byte_len < need) return 0;
    const ok = core.media.uploadFrame(a.allocator, n, ptr, w_u, h_u) catch return 0;
    if (ok) {
        a.tree.markNodeVisualDirty(nid);
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return if (ok) 1 else 0;
}

pub export fn kui_media_prepare(raw: ?*anyopaque, node_id: i64, width: i64, height: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    if (width <= 0 or height <= 0 or width > 16384 or height > 16384) return 0;
    a.pending_media_node = nid;
    a.pending_media_w = @intCast(width);
    a.pending_media_h = @intCast(height);
    return 1;
}

pub export fn kui_media_upload_rgba(raw: ?*anyopaque, pixels: ?[*]const u8, byte_len: usize) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return kui_media_upload_frame(raw, @intCast(a.pending_media_node), a.pending_media_w, a.pending_media_h, pixels, byte_len);
}

/// Clean float-based viewport transform API (zoom in [0.25, 8.0], pan in [-100.0, +100.0] percent).
pub export fn kui_media_set_view(raw: ?*anyopaque, node_id: i64, zoom: f64, pan_x_pct: f64, pan_y_pct: f64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    const z_f: f32 = if (std.math.isFinite(zoom)) @floatCast(zoom) else 1.0;
    const px_f: f32 = if (std.math.isFinite(pan_x_pct)) @floatCast(pan_x_pct) else 0.0;
    const py_f: f32 = if (std.math.isFinite(pan_y_pct)) @floatCast(pan_y_pct) else 0.0;
    n.media_zoom = std.math.clamp(z_f, 0.25, 8.0);
    n.media_pan_x = std.math.clamp(px_f, -100.0, 100.0);
    n.media_pan_y = std.math.clamp(py_f, -100.0, 100.0);
    a.tree.markNodeVisualDirty(nid);
    a.needs_present = true;
    return 1;
}

pub export fn kui_media_set_transform(raw: ?*anyopaque, node_id: i64, zoom_pct: i64, packed_pan: i64) callconv(.c) i64 {
    const px_raw: i64 = @divTrunc(packed_pan, 65536) - 10000;
    const py_raw: i64 = @mod(packed_pan, 65536) - 10000;
    return kui_media_set_view(
        raw,
        node_id,
        @as(f64, @floatFromInt(zoom_pct)) / 100.0,
        @as(f64, @floatFromInt(px_raw)),
        @as(f64, @floatFromInt(py_raw)),
    );
}

pub export fn kui_media_get_transform(raw: ?*anyopaque, node_id: i64, which: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return switch (which) {
        0 => @intFromFloat(@round(n.media_zoom * 100.0)),
        1 => @intFromFloat(@round(n.media_pan_x)),
        2 => @intFromFloat(@round(n.media_pan_y)),
        else => 0,
    };
}

pub export fn kui_app_live_node_count(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    var count: i64 = 0;
    for (a.tree.nodes.items) |*n| {
        if (n.alive) count += 1;
    }
    return count;
}

pub export fn kui_node_text_action(raw: ?*anyopaque, node_id: i64, action: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    return if (core.events.performTextAction(a, nid, action)) 1 else 0;
}

pub export fn kui_app_set_icon(raw: ?*anyopaque, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const img = (core.media.decodeImageFile(a.allocator, cSpan(path)) catch return 0) orelse return 0;
    defer a.allocator.free(img.rgba);
    a.setIconRgba(img.rgba, img.w, img.h) catch return 0;
    return 1;
}
