//! 100% OS-independent 2D vector & SDF software rasterizer.
//! Renders opaque fast-path rects, anti-aliased rounded boxes, gradients, borders,
//! soft drop shadows, scissor clipping, scrollbars, and native interactive controls
//! (inputs + carets, checkboxes, toggles, sliders, progress bars) identically on all OSes & WASM.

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
        if (col.a == 255) {
            self.rgba[idx + 0] = col.r;
            self.rgba[idx + 1] = col.g;
            self.rgba[idx + 2] = col.b;
            self.rgba[idx + 3] = 255;
            return;
        }
        const dst = Color.rgba(self.rgba[idx], self.rgba[idx + 1], self.rgba[idx + 2], self.rgba[idx + 3]);
        const out = col.blendOver(dst);
        self.rgba[idx + 0] = out.r;
        self.rgba[idx + 1] = out.g;
        self.rgba[idx + 2] = out.b;
        self.rgba[idx + 3] = out.a;
    }

    pub fn fillSolidRect(self: *Surface, rect: Rect, col: Color, clip: Rect) void {
        if (col.a == 0) return;
        const bounds = intersectRect(rect, clip);
        if (bounds.w <= 0 or bounds.h <= 0) return;
        const x0: i32 = @max(0, @as(i32, @intFromFloat(@floor(bounds.x))));
        const y0: i32 = @max(0, @as(i32, @intFromFloat(@floor(bounds.y))));
        const x1: i32 = @min(@as(i32, @intCast(self.width)), @as(i32, @intFromFloat(@ceil(bounds.x + bounds.w))));
        const y1: i32 = @min(@as(i32, @intCast(self.height)), @as(i32, @intFromFloat(@ceil(bounds.y + bounds.h))));
        var py: i32 = y0;
        while (py < y1) : (py += 1) {
            if (col.a == 255) {
                const row_base = @as(usize, @intCast(py)) * @as(usize, self.width);
                var px: i32 = x0;
                while (px < x1) : (px += 1) {
                    const idx = (row_base + @as(usize, @intCast(px))) * 4;
                    self.rgba[idx + 0] = col.r;
                    self.rgba[idx + 1] = col.g;
                    self.rgba[idx + 2] = col.b;
                    self.rgba[idx + 3] = 255;
                }
            } else {
                var px: i32 = x0;
                while (px < x1) : (px += 1) self.blendPixel(px, py, col);
            }
        }
    }
};

pub fn renderTree(tree: *const Tree, surface: *Surface) void {
    const bg = if (tree.getConst(tree.root)) |r|
        (if (r.computed.background.a == 255) r.computed.background else Color.rgba(10, 10, 12, 255))
    else
        Color.rgba(10, 10, 12, 255);
    surface.clear(bg);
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

    // Fast path for unrounded solid boxes without gradient or border.
    if (radius <= 0.0 and grad_end == null and (border_w <= 0.0 or border_col.a == 0)) {
        surface.fillSolidRect(rect, fill.withOpacity(opacity), clip);
        return;
    }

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
            if (d >= blur or d < -2.0) continue;
            const t = 1.0 - std.math.clamp((d + blur * 0.25) / (blur * 1.25), 0.0, 1.0);
            surface.blendPixel(px, py, col.withOpacity(t * t * opacity));
        }
    }
}

fn drawLineSegment(surface: *Surface, x0: f32, y0: f32, x1: f32, y1: f32, thickness: f32, col: Color, clip: Rect) void {
    const min_x = @min(x0, x1) - thickness;
    const max_x = @max(x0, x1) + thickness;
    const min_y = @min(y0, y1) - thickness;
    const max_y = @max(y0, y1) + thickness;
    const bounds = intersectRect(.{ .x = min_x, .y = min_y, .w = max_x - min_x, .h = max_y - min_y }, clip);
    if (bounds.w <= 0 or bounds.h <= 0) return;

    const dx = x1 - x0;
    const dy = y1 - y0;
    const len_sq = @max(0.0001, dx * dx + dy * dy);
    const half_t = thickness * 0.5;

    const ix0: i32 = @intFromFloat(@floor(bounds.x));
    const iy0: i32 = @intFromFloat(@floor(bounds.y));
    const ix1: i32 = @intFromFloat(@ceil(bounds.x + bounds.w));
    const iy1: i32 = @intFromFloat(@ceil(bounds.y + bounds.h));

    var py: i32 = iy0;
    while (py < iy1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        var px: i32 = ix0;
        while (px < ix1) : (px += 1) {
            const fx = @as(f32, @floatFromInt(px)) + 0.5;
            const t = std.math.clamp(((fx - x0) * dx + (fy - y0) * dy) / len_sq, 0.0, 1.0);
            const px_proj = x0 + t * dx;
            const py_proj = y0 + t * dy;
            const dist = @sqrt((fx - px_proj) * (fx - px_proj) + (fy - py_proj) * (fy - py_proj));
            const cov = std.math.clamp(half_t + 0.5 - dist, 0.0, 1.0);
            if (cov > 0) surface.blendPixel(px, py, col.withOpacity(cov));
        }
    }
}

fn drawText(surface: *Surface, text: []const u8, rect: Rect, font_size: f32, bold: bool, col: Color, align_mode: @import("style.zig").TextAlign, opacity: f32, clip: Rect, masked: bool) void {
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
    for (text) |raw_ch| {
        const ch = if (masked and raw_ch != '\n') '*' else raw_ch;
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

fn renderCheckbox(node: *const tree_mod.Node, surface: *Surface, clip: Rect) void {
    const st = node.computed;
    const box_size: f32 = 20.0;
    const bx = node.rect.x + st.padding.left;
    const by = node.rect.y + (node.rect.h - box_size) * 0.5;
    const box_rect = Rect{ .x = bx, .y = by, .w = box_size, .h = box_size };
    const checked = node.value != 0;
    const fill = if (checked) st.accent_color else Color.transparent;
    const border_c = if (checked) st.accent_color else (if (st.border_color.a > 0) st.border_color else Color.rgba(113, 113, 122, 255));
    drawRoundedBox(surface, box_rect, 5.0, fill, null, 2.0, border_c, st.opacity, clip);
    if (checked) {
        const check_col = Color.white.withOpacity(st.opacity);
        drawLineSegment(surface, bx + 4.5, by + 10.5, bx + 8.5, by + 14.5, 2.2, check_col, clip);
        drawLineSegment(surface, bx + 8.5, by + 14.5, bx + 15.5, by + 6.0, 2.2, check_col, clip);
    }
    if (node.text.items.len > 0) {
        const label_rect = Rect{
            .x = bx + box_size + 10.0,
            .y = node.rect.y,
            .w = @max(0.0, node.rect.w - (box_size + 10.0) - st.padding.left - st.padding.right),
            .h = node.rect.h,
        };
        drawText(surface, node.text.items, label_rect, st.font_size, st.font_bold, st.color, .left, st.opacity, clip, false);
    }
}

fn renderToggle(node: *const tree_mod.Node, surface: *Surface, clip: Rect) void {
    const st = node.computed;
    const tw: f32 = 44.0;
    const th: f32 = 24.0;
    const tx = node.rect.x + st.padding.left;
    const ty = node.rect.y + (node.rect.h - th) * 0.5;
    const on = node.value != 0;
    const track_col = if (on) st.accent_color else Color.rgba(63, 63, 70, 255);
    drawRoundedBox(surface, .{ .x = tx, .y = ty, .w = tw, .h = th }, 12.0, track_col, null, 0, Color.transparent, st.opacity, clip);
    const knob_d: f32 = 18.0;
    const kx = if (on) (tx + tw - knob_d - 3.0) else (tx + 3.0);
    const ky = ty + 3.0;
    drawRoundedBox(surface, .{ .x = kx, .y = ky, .w = knob_d, .h = knob_d }, 9.0, Color.white, null, 0, Color.transparent, st.opacity, clip);
    if (node.text.items.len > 0) {
        const label_rect = Rect{
            .x = tx + tw + 10.0,
            .y = node.rect.y,
            .w = @max(0.0, node.rect.w - (tw + 10.0) - st.padding.left - st.padding.right),
            .h = node.rect.h,
        };
        drawText(surface, node.text.items, label_rect, st.font_size, st.font_bold, st.color, .left, st.opacity, clip, false);
    }
}

fn renderSlider(node: *const tree_mod.Node, surface: *Surface, clip: Rect) void {
    const st = node.computed;
    const range = @max(@as(i64, 1), node.max_value - node.min_value);
    const clamped = std.math.clamp(node.value, node.min_value, node.max_value);
    const ratio: f32 = @as(f32, @floatFromInt(clamped - node.min_value)) / @as(f32, @floatFromInt(range));
    const thumb_r: f32 = 9.0;
    const track_x = node.rect.x + thumb_r;
    const track_w = @max(1.0, node.rect.w - thumb_r * 2.0);
    const track_h: f32 = 6.0;
    const track_y = node.rect.y + (node.rect.h - track_h) * 0.5;
    drawRoundedBox(surface, .{ .x = track_x, .y = track_y, .w = track_w, .h = track_h }, 3.0, st.background, null, 0, Color.transparent, st.opacity, clip);
    const fill_w = track_w * ratio;
    if (fill_w > 0.5) {
        drawRoundedBox(surface, .{ .x = track_x, .y = track_y, .w = fill_w, .h = track_h }, 3.0, st.accent_color, null, 0, Color.transparent, st.opacity, clip);
    }
    const thumb_cx = track_x + fill_w;
    const thumb_cy = node.rect.y + node.rect.h * 0.5;
    const thumb_rect = Rect{ .x = thumb_cx - thumb_r, .y = thumb_cy - thumb_r, .w = thumb_r * 2.0, .h = thumb_r * 2.0 };
    drawRoundedBox(surface, thumb_rect, thumb_r, Color.white, null, 2.0, st.accent_color, st.opacity, clip);
}

fn renderProgress(node: *const tree_mod.Node, surface: *Surface, clip: Rect) void {
    const st = node.computed;
    const range = @max(@as(i64, 1), node.max_value - node.min_value);
    const clamped = std.math.clamp(node.value, node.min_value, node.max_value);
    const ratio: f32 = @as(f32, @floatFromInt(clamped - node.min_value)) / @as(f32, @floatFromInt(range));
    const r = @max(st.border_radius, node.rect.h * 0.5);
    drawRoundedBox(surface, node.rect, r, st.background, null, st.border_width, st.border_color, st.opacity, clip);
    const fill_w = node.rect.w * ratio;
    if (fill_w > 0.5) {
        drawRoundedBox(surface, .{ .x = node.rect.x, .y = node.rect.y, .w = fill_w, .h = node.rect.h }, r, st.accent_color, st.gradient_end, 0, Color.transparent, st.opacity, clip);
    }
}

fn renderNode(tree: *const Tree, id: NodeId, surface: *Surface, clip: Rect) void {
    const node = tree.getConst(id) orelse return;
    const st = node.computed;
    if (st.display == .none or st.opacity <= 0.0) return;

    const child_clip = intersectRect(clip, node.rect);
    if (child_clip.w <= 0 or child_clip.h <= 0) return;

    switch (node.kind) {
        .checkbox => {
            renderCheckbox(node, surface, child_clip);
            return;
        },
        .toggle => {
            renderToggle(node, surface, child_clip);
            return;
        },
        .slider => {
            renderSlider(node, surface, child_clip);
            return;
        },
        .progress => {
            renderProgress(node, surface, child_clip);
            return;
        },
        else => {},
    }

    drawSoftShadow(surface, node.rect, st.border_radius, st.shadow.offset_x, st.shadow.offset_y, st.shadow.blur, st.shadow.color, st.opacity, clip);
    drawRoundedBox(surface, node.rect, st.border_radius, st.background, st.gradient_end, st.border_width, st.border_color, st.opacity, clip);

    if (st.border_bottom_width > 0 and st.border_bottom_color.a > 0) {
        const b_rect = Rect{
            .x = node.rect.x,
            .y = node.rect.y + node.rect.h - st.border_bottom_width,
            .w = node.rect.w,
            .h = st.border_bottom_width,
        };
        surface.fillSolidRect(b_rect, st.border_bottom_color.withOpacity(st.opacity), child_clip);
    }

    const inner_rect = Rect{
        .x = node.rect.x + st.padding.left + st.border_width,
        .y = node.rect.y + st.padding.top + st.border_width,
        .w = @max(0.0, node.rect.w - st.padding.left - st.padding.right - st.border_width * 2.0),
        .h = @max(0.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0),
    };

    if (node.kind == .input) {
        if (node.text.items.len > 0) {
            drawText(surface, node.text.items, inner_rect, st.font_size, st.font_bold, st.color, .left, st.opacity, child_clip, node.password);
        } else if (node.placeholder.items.len > 0) {
            drawText(surface, node.placeholder.items, inner_rect, st.font_size, false, st.placeholder_color, .left, st.opacity, child_clip, false);
        }
        if (node.focused) {
            const scale = st.font_size / 8.0;
            const caret_x = inner_rect.x + @as(f32, @floatFromInt(@min(node.cursor_pos, node.text.items.len))) * (7.0 * scale);
            const caret_h = 10.0 * scale;
            const caret_y = inner_rect.y + (inner_rect.h - caret_h) * 0.5;
            surface.fillSolidRect(.{ .x = caret_x, .y = caret_y, .w = 2.0, .h = caret_h }, st.accent_color, child_clip);
        }
    } else if (node.text.items.len > 0) {
        drawText(surface, node.text.items, inner_rect, st.font_size, st.font_bold, st.color, st.text_align, st.opacity, child_clip, false);
    }

    const next_clip = if (node.kind == .scroll or st.overflow == .scroll or st.overflow == .hidden)
        intersectRect(child_clip, inner_rect)
    else
        child_clip;

    for (node.children.items) |cid| {
        renderNode(tree, cid, surface, next_clip);
    }

    // Draw subtle vertical scrollbar thumb when scroll container overflows.
    if ((node.kind == .scroll or st.overflow == .scroll) and node.content_h > inner_rect.h + 1.0) {
        const track_x = node.rect.x + node.rect.w - 8.0;
        const track_y = node.rect.y + 4.0;
        const track_h = @max(16.0, node.rect.h - 8.0);
        const visible_ratio = std.math.clamp(inner_rect.h / node.content_h, 0.1, 1.0);
        const thumb_h = @max(24.0, track_h * visible_ratio);
        const max_scroll = @max(1.0, node.content_h - inner_rect.h);
        const scroll_ratio = std.math.clamp(node.scroll_y / max_scroll, 0.0, 1.0);
        const thumb_y = track_y + (track_h - thumb_h) * scroll_ratio;
        drawRoundedBox(surface, .{ .x = track_x, .y = thumb_y, .w = 5.0, .h = thumb_h }, 2.5, Color.rgba(148, 163, 184, 140), null, 0, Color.transparent, st.opacity, child_clip);
    }
}
