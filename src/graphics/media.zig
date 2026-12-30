//! Native Image & Video Frame Texture Blitter (PNG/JPEG/BMP/GIF via stb_image + zero-copy frame upload).
//! Renders RGBA8 textures with aspect-ratio fitting, rounded-corner SDF clipping, and HiDPI scaling.

const std = @import("std");
const builtin = @import("builtin");
const Color = @import("../core/color.zig").Color;
const tree_mod = @import("../core/tree.zig");
const Node = tree_mod.Node;
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;

const has_stbi = builtin.os.tag != .freestanding;
extern "c" fn kui_img_load(path: [*:0]const u8, out_w: *c_int, out_h: *c_int) ?[*]u8;
extern "c" fn kui_img_free(pixels: ?[*]u8) void;

pub const DecodedImage = struct {
    rgba: []u8,
    w: u32,
    h: u32,
};

pub fn decodeImageFile(allocator: std.mem.Allocator, path: []const u8) !?DecodedImage {
    if (!has_stbi or path.len == 0 or path.len >= 1023) return null;
    var pbuf: [1024]u8 = undefined;
    @memcpy(pbuf[0..path.len], path);
    pbuf[path.len] = 0;
    var w: c_int = 0;
    var h: c_int = 0;
    const raw = kui_img_load(pbuf[0..path.len :0].ptr, &w, &h) orelse return null;
    defer kui_img_free(raw);
    if (w <= 0 or h <= 0) return null;
    const nbytes: usize = @intCast(w * h * 4);
    const copy = try allocator.alloc(u8, nbytes);
    @memcpy(copy, raw[0..nbytes]);
    return .{ .rgba = copy, .w = @intCast(w), .h = @intCast(h) };
}

pub fn loadImageFile(allocator: std.mem.Allocator, node: *Node, path: []const u8) !bool {
    const img = (try decodeImageFile(allocator, path)) orelse return false;
    defer allocator.free(img.rgba);
    try node.media_rgba.resize(allocator, img.rgba.len);
    @memcpy(node.media_rgba.items, img.rgba);
    node.media_w = img.w;
    node.media_h = img.h;
    return true;
}

pub fn uploadFrame(allocator: std.mem.Allocator, node: *Node, pixels: [*]const u8, w: u32, h: u32) !bool {
    if (w == 0 or h == 0 or w > 4096 or h > 4096) return false;
    const nbytes: usize = @as(usize, w) * @as(usize, h) * 4;
    try node.media_rgba.resize(allocator, nbytes);
    @memcpy(node.media_rgba.items, pixels[0..nbytes]);
    node.media_w = w;
    node.media_h = h;
    return true;
}

pub fn beginMediaDrag(curr: *Node, x: i32, y: i32) void {
    curr.drag_start_x = x;
    curr.drag_start_y = y;
    curr.drag_pan_x = curr.media_pan_x;
    curr.drag_pan_y = curr.media_pan_y;
}

pub fn handleMediaDrag(app: anytype, act: *Node, x: i32, y: i32, node_id: tree_mod.NodeId) void {
    const dx = @as(f32, @floatFromInt(x - act.drag_start_x));
    const dy = @as(f32, @floatFromInt(y - act.drag_start_y));
    const scale_w = @max(120.0, act.rect.w * act.media_zoom * 0.5);
    const scale_h = @max(120.0, act.rect.h * act.media_zoom * 0.5);
    const lim = std.math.clamp((act.media_zoom - 1.0) / act.media_zoom * 100.0, 0.0, 95.0);
    act.media_pan_x = std.math.clamp(act.drag_pan_x + (dx / scale_w) * 100.0, -lim, lim);
    act.media_pan_y = std.math.clamp(act.drag_pan_y + (dy / scale_h) * 100.0, -lim, lim);
    app.needs_present = true;
    app.fireEvent(act.on_change_cb, .change, node_id);
}

pub fn tryMediaWheel(app: anytype, hit: tree_mod.NodeId, delta: i32) bool {
    const img_node = app.tree.get(hit) orelse return false;
    if (img_node.kind != .image or img_node.on_change_cb == 0 or img_node.disabled) return false;
    const step: f32 = if (delta > 0) 0.25 else -0.25;
    const next_z = std.math.clamp(img_node.media_zoom + step, 1.0, 6.0);
    if (next_z == img_node.media_zoom) return true;
    img_node.media_zoom = next_z;
    if (next_z <= 1.01) {
        img_node.media_pan_x = 0.0;
        img_node.media_pan_y = 0.0;
    } else {
        const lim = std.math.clamp((next_z - 1.0) / next_z * 100.0, 0.0, 95.0);
        img_node.media_pan_x = std.math.clamp(img_node.media_pan_x, -lim, lim);
        img_node.media_pan_y = std.math.clamp(img_node.media_pan_y, -lim, lim);
    }
    app.needs_present = true;
    app.fireEvent(img_node.on_change_cb, .change, hit);
    return true;
}

pub fn renderMediaNode(node: *const Node, surf: *Surface, clip: Rect) void {
    const st = node.computed;
    surf.drawSoftShadow(node.rect, st.border_radius, st.shadow.offset_x, st.shadow.offset_y, st.shadow.blur, st.shadow.color, st.opacity, clip);
    const bg = if (st.background.a > 0) st.background else Color.rgba(10, 14, 24, 255);
    surf.drawRoundedBox(node.rect, st.border_radius, bg, null, st.border_width, st.border_color, st.opacity, clip);

    if (node.media_w == 0 or node.media_h == 0 or node.media_rgba.items.len < @as(usize, node.media_w) * @as(usize, node.media_h) * 4) return;

    const inner = Rect{
        .x = node.rect.x + st.border_width,
        .y = node.rect.y + st.border_width,
        .w = @max(1.0, node.rect.w - st.border_width * 2.0),
        .h = @max(1.0, node.rect.h - st.border_width * 2.0),
    };
    const src_aspect = @as(f32, @floatFromInt(node.media_w)) / @as(f32, @floatFromInt(node.media_h));
    const dst_aspect = inner.w / inner.h;
    var draw_r = inner;
    if (src_aspect > dst_aspect) {
        draw_r.h = inner.w / src_aspect;
        draw_r.y = inner.y + (inner.h - draw_r.h) * 0.5;
    } else {
        draw_r.w = inner.h * src_aspect;
        draw_r.x = inner.x + (inner.w - draw_r.w) * 0.5;
    }

    const zoom = std.math.clamp(node.media_zoom, 0.25, 8.0);
    if (zoom != 1.0 or node.media_pan_x != 0.0 or node.media_pan_y != 0.0) {
        const base_cx = draw_r.x + draw_r.w * 0.5;
        const base_cy = draw_r.y + draw_r.h * 0.5;
        draw_r.w *= zoom;
        draw_r.h *= zoom;
        const pan_dx = (node.media_pan_x / 100.0) * draw_r.w * 0.5;
        const pan_dy = (node.media_pan_y / 100.0) * draw_r.h * 0.5;
        draw_r.x = base_cx - draw_r.w * 0.5 + pan_dx;
        draw_r.y = base_cy - draw_r.h * 0.5 + pan_dy;
    }

    const s = surf.scale;
    const p_rect = surf.scaleRect(draw_r);
    const p_box = surf.scaleRect(inner);
    const p_clip = surf.scaleRect(clip);
    const bounds = Rect.intersect(Rect.intersect(p_rect, p_box), p_clip);
    if (bounds.w <= 0 or bounds.h <= 0) return;

    const r = @min(st.border_radius * s, @min(p_box.w, p_box.h) * 0.5);
    const cx = p_box.x + p_box.w * 0.5;
    const cy = p_box.y + p_box.h * 0.5;
    const hx = p_box.w * 0.5;
    const hy = p_box.h * 0.5;

    const x0: i32 = @max(0, @as(i32, @intFromFloat(@floor(bounds.x))));
    const y0: i32 = @max(0, @as(i32, @intFromFloat(@floor(bounds.y))));
    const x1: i32 = @min(@as(i32, @intCast(surf.width)), @as(i32, @intFromFloat(@ceil(bounds.x + bounds.w))));
    const y1: i32 = @min(@as(i32, @intCast(surf.height)), @as(i32, @intFromFloat(@ceil(bounds.y + bounds.h))));
    const sw_f: f32 = @floatFromInt(node.media_w - 1);
    const sh_f: f32 = @floatFromInt(node.media_h - 1);

    var py: i32 = y0;
    while (py < y1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        const v = std.math.clamp((fy - p_rect.y) / @max(1.0, p_rect.h), 0.0, 1.0);
        const sy: usize = @intFromFloat(@round(v * sh_f));
        const row_off = sy * @as(usize, node.media_w);
        var px: i32 = x0;
        while (px < x1) : (px += 1) {
            const fx = @as(f32, @floatFromInt(px)) + 0.5;
            if (r > 0.5) {
                const qx = @abs(fx - cx) - (hx - r);
                const qy = @abs(fy - cy) - (hy - r);
                const ox = @max(qx, 0.0);
                const oy = @max(qy, 0.0);
                const d = @sqrt(ox * ox + oy * oy) + @min(@max(qx, qy), 0.0) - r;
                if (d > 0.5) continue;
            }
            const u = std.math.clamp((fx - p_rect.x) / @max(1.0, p_rect.w), 0.0, 1.0);
            const sx: usize = @intFromFloat(@round(u * sw_f));
            const idx = (row_off + sx) * 4;
            const col = Color.rgba(
                node.media_rgba.items[idx + 0],
                node.media_rgba.items[idx + 1],
                node.media_rgba.items[idx + 2],
                node.media_rgba.items[idx + 3],
            );
            surf.blendPixel(px, py, col.withOpacity(st.opacity));
        }
    }
}
