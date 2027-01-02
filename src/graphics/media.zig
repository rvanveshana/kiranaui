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
    const dx = @as(f32, @floatFromInt(x -| act.drag_start_x));
    const dy = @as(f32, @floatFromInt(y -| act.drag_start_y));
    const z = std.math.clamp(act.media_zoom, 1.0, 8.0);
    const scale_w = @max(120.0, act.rect.w * z * 0.5);
    const scale_h = @max(120.0, act.rect.h * z * 0.5);
    const lim = std.math.clamp((z - 1.0) / z * 100.0, 0.0, 95.0);
    const next_x = act.drag_pan_x + (dx / scale_w) * 100.0;
    const next_y = act.drag_pan_y + (dy / scale_h) * 100.0;
    act.media_pan_x = if (std.math.isFinite(next_x)) std.math.clamp(next_x, -lim, lim) else 0.0;
    act.media_pan_y = if (std.math.isFinite(next_y)) std.math.clamp(next_y, -lim, lim) else 0.0;
    app.tree.markNodeVisualDirty(node_id);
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
    app.tree.markNodeVisualDirty(hit);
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
    const sw_u: usize = @intCast(node.media_w);
    const sh_u: usize = @intCast(node.media_h);
    const sw_f: f32 = @floatFromInt(sw_u - 1);
    const sh_f: f32 = @floatFromInt(sh_u - 1);
    const inv_rw: f32 = 1.0 / @max(1.0, p_rect.w);
    const inv_rh: f32 = 1.0 / @max(1.0, p_rect.h);
    const pixels = node.media_rgba.items;

    var py: i32 = y0;
    while (py < y1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        const v_pos = std.math.clamp((fy - p_rect.y) * inv_rh, 0.0, 1.0) * sh_f;
        const sy0: usize = @min(sh_u - 1, @as(usize, @intFromFloat(@max(0.0, @floor(v_pos)))));
        const sy1: usize = @min(sh_u - 1, sy0 + 1);
        const wy1: f32 = std.math.clamp(v_pos - @as(f32, @floatFromInt(sy0)), 0.0, 1.0);
        const wy0: f32 = 1.0 - wy1;
        const row0 = sy0 * sw_u;
        const row1 = sy1 * sw_u;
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
            const u_pos = std.math.clamp((fx - p_rect.x) * inv_rw, 0.0, 1.0) * sw_f;
            const sx0: usize = @min(sw_u - 1, @as(usize, @intFromFloat(@max(0.0, @floor(u_pos)))));
            const sx1: usize = @min(sw_u - 1, sx0 + 1);
            const wx1: f32 = std.math.clamp(u_pos - @as(f32, @floatFromInt(sx0)), 0.0, 1.0);
            const wx0: f32 = 1.0 - wx1;
            const w00 = wx0 * wy0;
            const w10 = wx1 * wy0;
            const w01 = wx0 * wy1;
            const w11 = wx1 * wy1;
            const o00 = (row0 + sx0) * 4;
            const o10 = (row0 + sx1) * 4;
            const o01 = (row1 + sx0) * 4;
            const o11 = (row1 + sx1) * 4;
            const fr = @as(f32, @floatFromInt(pixels[o00])) * w00 + @as(f32, @floatFromInt(pixels[o10])) * w10 + @as(f32, @floatFromInt(pixels[o01])) * w01 + @as(f32, @floatFromInt(pixels[o11])) * w11;
            const fg = @as(f32, @floatFromInt(pixels[o00 + 1])) * w00 + @as(f32, @floatFromInt(pixels[o10 + 1])) * w10 + @as(f32, @floatFromInt(pixels[o01 + 1])) * w01 + @as(f32, @floatFromInt(pixels[o11 + 1])) * w11;
            const fb = @as(f32, @floatFromInt(pixels[o00 + 2])) * w00 + @as(f32, @floatFromInt(pixels[o10 + 2])) * w10 + @as(f32, @floatFromInt(pixels[o01 + 2])) * w01 + @as(f32, @floatFromInt(pixels[o11 + 2])) * w11;
            const fa = @as(f32, @floatFromInt(pixels[o00 + 3])) * w00 + @as(f32, @floatFromInt(pixels[o10 + 3])) * w10 + @as(f32, @floatFromInt(pixels[o01 + 3])) * w01 + @as(f32, @floatFromInt(pixels[o11 + 3])) * w11;
            const cr: u8 = @intFromFloat(std.math.clamp(fr, 0.0, 255.0));
            const cg: u8 = @intFromFloat(std.math.clamp(fg, 0.0, 255.0));
            const cb: u8 = @intFromFloat(std.math.clamp(fb, 0.0, 255.0));
            const ca: u8 = @intFromFloat(std.math.clamp(fa, 0.0, 255.0));
            surf.blendPixel(px, py, Color.rgba(cr, cg, cb, ca).withOpacity(st.opacity));
        }
    }
}
