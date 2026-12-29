//! 100% OS-independent 2D vector & SDF software rasterizer.
//! Renders rounded boxes, gradients, borders, soft drop shadows, scissor clipping,
//! and crisp typography identically into an RGBA8 pixel buffer on every OS and WASM.

const std = @import("std");
const Color = @import("color.zig").Color;
const tree_mod = @import("tree.zig");
const Tree = tree_mod.Tree;
const NodeId = tree_mod.NodeId;
const Rect = tree_mod.Rect;
const font = @import("font.zig");

pub const Surface = struct {
    width: u32,
    height: u32,
    rgba: []u8,

    pub fn clear(self: *Surface, col: Color) void {
        var i: usize = 0;
        while (i + 3 < self.rgba.len) : (i += 4) {
            self.rgba[i + 0] = col.r;
            self.rgba[i + 1] = col.g;
            self.rgba[i + 2] = col.b;
            self.rgba[i + 3] = col.a;
        }
    }

    pub fn blendPixel(self: *Surface, x: i32, y: i32, col: Color) void {
        if (col.a == 0) return;
        if (x < 0 or y < 0 or x >= @as(i32, @intCast(self.width)) or y >= @as(i32, @intCast(self.height))) return;
        const idx = (@as(usize, @intCast(y)) * @as(usize, self.width) + @as(usize, @intCast(x))) * 4;
        if (idx + 3 >= self.rgba.len) return;
        const dst = Color.rgba(self.rgba[idx], self.rgba[idx + 1], self.rgba[idx + 2], self.rgba[idx + 3]);
        const out = col.blendOver(dst);
        self.rgba[idx + 0] = out.r;
        self.rgba[idx + 1] = out.g;
        self.rgba[idx + 2] = out.b;
        self.rgba[idx + 3] = out.a;
    }
};

pub fn renderTree(tree: *const Tree, surface: *Surface) void {
    surface.clear(Color.rgba(10, 10, 12, 255));
    if (tree.root == tree_mod.invalid_node) return;
    const clip = Rect{ .x = 0, .y = 0, .w = @floatFromInt(surface.width), .h = @floatFromInt(surface.height) };
    renderNode(tree, tree.root, surface, clip);
}

fn intersectRect(a: Rect, b: Rect) Rect {
    const x1 = @max(a.x, b.x);
    const y1 = @max(a.y, b.y);
    const x2 = @min(a.x + a.w, b.x + b.w);
    const y2 = @min(a.y + a.h, b.y + b.h);
    return .{ .x = x1, .y = y1, .w = @max(0.0, x2 - x1), .h = @max(0.0, y2 - y1) };
}

fn roundedRectSdf(px: f32, py: f32, cx: f32, cy: f32, hx: f32, hy: f32, r: f32) f32 {
    const qx = @abs(px - cx) - (hx - r);
    const qy = @abs(py - cy) - (hy - r);
    const ox = @max(qx, 0.0);
    const oy = @max(qy, 0.0);
    return @sqrt(ox * ox + oy * oy) + @min(@max(qx, qy), 0.0) - r;
}

fn drawRoundedBox(surface: *Surface, rect: Rect, radius: f32, fill: Color, grad_end: ?Color, border_w: f32, border_col: Color, opacity: f32, clip: Rect) void {
    if (rect.w <= 0 or rect.h <= 0) return;
    if (fill.a == 0 and (border_w <= 0 or border_col.a == 0)) return;
    const bounds = intersectRect(rect, clip);
    if (bounds.w <= 0 or bounds.h <= 0) return;

    const r = @min(radius, @min(rect.w, rect.h) * 0.5);
    const cx = rect.x + rect.w * 0.5;
    const cy = rect.y + rect.h * 0.5;
    const hx = rect.w * 0.5;
    const hy = rect.h * 0.5;

    const x0: i32 = @intFromFloat(@floor(bounds.x));
    const y0: i32 = @intFromFloat(@floor(bounds.y));
    const x1: i32 = @intFromFloat(@ceil(bounds.x + bounds.w));
    const y1: i32 = @intFromFloat(@ceil(bounds.y + bounds.h));

    var py: i32 = y0;
    while (py < y1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        const grad_t = std.math.clamp((fy - rect.y) / @max(1.0, rect.h), 0.0, 1.0);
        const row_fill = if (grad_end) |ge| Color.lerp(fill, ge, grad_t) else fill;
        var px: i32 = x0;
        while (px < x1) : (px += 1) {
            const fx = @as(f32, @floatFromInt(px)) + 0.5;
            const d = roundedRectSdf(fx, fy, cx, cy, hx, hy, r);
            if (d >= 0.75) continue;
            const edge_cov = std.math.clamp(0.5 - d, 0.0, 1.0);
            var pixel_col = row_fill;
            if (border_w > 0 and border_col.a > 0 and d > -border_w) {
                const border_t = std.math.clamp(d + border_w, 0.0, 1.0);
                pixel_col = if (row_fill.a == 0) border_col.withOpacity(border_t) else Color.lerp(row_fill, border_col, border_t);
            }
            if (pixel_col.a > 0) {
                surface.blendPixel(px, py, pixel_col.withOpacity(edge_cov * opacity));
            }
        }
    }
}

fn drawSoftShadow(surface: *Surface, rect: Rect, radius: f32, ox: f32, oy: f32, blur: f32, col: Color, opacity: f32, clip: Rect) void {
    if (col.a == 0 or blur <= 0) return;
    const sr = Rect{ .x = rect.x + ox - blur, .y = rect.y + oy - blur, .w = rect.w + blur * 2.0, .h = rect.h + blur * 2.0 };
    const bounds = intersectRect(sr, clip);
    if (bounds.w <= 0 or bounds.h <= 0) return;
    const r = @min(radius, @min(rect.w, rect.h) * 0.5);
    const cx = rect.x + ox + rect.w * 0.5;
    const cy = rect.y + oy + rect.h * 0.5;
    const hx = rect.w * 0.5;
    const hy = rect.h * 0.5;

    const x0: i32 = @intFromFloat(@floor(bounds.x));
    const y0: i32 = @intFromFloat(@floor(bounds.y));
    const x1: i32 = @intFromFloat(@ceil(bounds.x + bounds.w));
    const y1: i32 = @intFromFloat(@ceil(bounds.y + bounds.h));

    var py: i32 = y0;
    while (py < y1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        var px: i32 = x0;
        while (px < x1) : (px += 1) {
            const fx = @as(f32, @floatFromInt(px)) + 0.5;
            const d = roundedRectSdf(fx, fy, cx, cy, hx, hy, r);
            if (d >= blur) continue;
            const t = 1.0 - std.math.clamp((d + blur * 0.25) / (blur * 1.25), 0.0, 1.0);
            surface.blendPixel(px, py, col.withOpacity(t * t * opacity));
        }
    }
}

fn drawText(surface: *Surface, text: []const u8, rect: Rect, font_size: f32, bold: bool, col: Color, align_mode: @import("style.zig").TextAlign, opacity: f32, clip: Rect) void {
    if (text.len == 0 or col.a == 0) return;
    const scale = font_size / 8.0;
    const tm = font.measureText(text, font_size);
    const start_x = switch (align_mode) {
        .left => rect.x,
        .center => rect.x + (rect.w - tm.w) * 0.5,
        .right => rect.x + rect.w - tm.w,
    };
    const start_y = rect.y + (rect.h - tm.h) * 0.5;
    const step_x = 7.0 * scale;
    const step_y = 10.0 * scale;
    const draw_col = col.withOpacity(opacity);

    var pen_x = start_x;
    var pen_y = start_y;
    for (text) |ch| {
        if (ch == '\n') {
            pen_x = start_x;
            pen_y += step_y;
            continue;
        }
        const rows = font.glyphRows(ch);
        const px_size: i32 = @max(1, @as(i32, @intFromFloat(@ceil(scale))));
        for (rows, 0..) |bits, ry| {
            if (bits == 0) continue;
            const gy: i32 = @intFromFloat(@floor(pen_y + @as(f32, @floatFromInt(ry)) * scale));
            for (0..8) |rx| {
                const bit = (bits >> @intCast(7 - rx)) & 1;
                if (bit == 0) continue;
                const gx: i32 = @intFromFloat(@floor(pen_x + @as(f32, @floatFromInt(rx)) * scale));
                const bold_extra: i32 = if (bold) 1 else 0;
                var dy: i32 = 0;
                while (dy < px_size) : (dy += 1) {
                    var dx: i32 = 0;
                    while (dx < px_size + bold_extra) : (dx += 1) {
                        const tx = gx + dx;
                        const ty = gy + dy;
                        if (@as(f32, @floatFromInt(tx)) >= clip.x and @as(f32, @floatFromInt(tx)) < clip.x + clip.w and
                            @as(f32, @floatFromInt(ty)) >= clip.y and @as(f32, @floatFromInt(ty)) < clip.y + clip.h)
                        {
                            surface.blendPixel(tx, ty, draw_col);
                        }
                    }
                }
            }
        }
        pen_x += step_x;
    }
}

fn renderNode(tree: *const Tree, id: NodeId, surface: *Surface, clip: Rect) void {
    const node = tree.getConst(id) orelse return;
    const st = node.computed;
    if (st.display == .none or st.opacity <= 0.0) return;

    drawSoftShadow(surface, node.rect, st.border_radius, st.shadow.offset_x, st.shadow.offset_y, st.shadow.blur, st.shadow.color, st.opacity, clip);
    drawRoundedBox(surface, node.rect, st.border_radius, st.background, st.gradient_end, st.border_width, st.border_color, st.opacity, clip);

    const inner_rect = Rect{
        .x = node.rect.x + st.padding.left + st.border_width,
        .y = node.rect.y + st.padding.top + st.border_width,
        .w = @max(0.0, node.rect.w - st.padding.left - st.padding.right - st.border_width * 2.0),
        .h = @max(0.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0),
    };
    const child_clip = intersectRect(clip, node.rect);

    if (node.text.items.len > 0) {
        drawText(surface, node.text.items, inner_rect, st.font_size, st.font_bold, st.color, st.text_align, st.opacity, child_clip);
    }

    for (node.children.items) |cid| {
        renderNode(tree, cid, surface, child_clip);
    }
}
