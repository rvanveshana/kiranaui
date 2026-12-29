//! Low-level RGBA8 software surface, clip rects, fast opaque fills, SDF rounded boxes,
//! soft drop shadows, anti-aliased lines, and filled/stroked circles.

const std = @import("std");
const Color = @import("../core/color.zig").Color;

pub const Rect = struct {
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 0,
    h: f32 = 0,

    pub fn contains(self: Rect, px: f32, py: f32) bool {
        return px >= self.x and px < self.x + self.w and py >= self.y and py < self.y + self.h;
    }

    pub fn intersect(a: Rect, b: Rect) Rect {
        const x1 = @max(a.x, b.x);
        const y1 = @max(a.y, b.y);
        const x2 = @min(a.x + a.w, b.x + b.w);
        const y2 = @min(a.y + a.h, b.y + b.h);
        return .{ .x = x1, .y = y1, .w = @max(0.0, x2 - x1), .h = @max(0.0, y2 - y1) };
    }
};

pub const Surface = struct {
    width: u32,
    height: u32,
    scale: f32 = 1.0,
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
        const bounds = Rect.intersect(rect, clip);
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

    pub fn drawRoundedBox(self: *Surface, rect: Rect, radius: f32, fill: Color, grad_end: ?Color, border_w: f32, border_col: Color, opacity: f32, clip: Rect) void {
        if (rect.w <= 0 or rect.h <= 0) return;
        if (fill.a == 0 and (border_w <= 0 or border_col.a == 0)) return;
        const bounds = Rect.intersect(rect, clip);
        if (bounds.w <= 0 or bounds.h <= 0) return;
        if (radius <= 0.0 and grad_end == null and (border_w <= 0.0 or border_col.a == 0)) {
            self.fillSolidRect(rect, fill.withOpacity(opacity), clip);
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
                if (pixel_col.a > 0) self.blendPixel(px, py, pixel_col.withOpacity(edge_cov * opacity));
            }
        }
    }

    pub fn drawSoftShadow(self: *Surface, rect: Rect, radius: f32, ox: f32, oy: f32, blur: f32, col: Color, opacity: f32, clip: Rect) void {
        if (col.a == 0 or blur <= 0) return;
        const sr = Rect{ .x = rect.x + ox - blur, .y = rect.y + oy - blur, .w = rect.w + blur * 2.0, .h = rect.h + blur * 2.0 };
        const bounds = Rect.intersect(sr, clip);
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
                self.blendPixel(px, py, col.withOpacity(t * t * opacity));
            }
        }
    }

    pub fn drawLine(self: *Surface, x0: f32, y0: f32, x1: f32, y1: f32, thickness: f32, col: Color, clip: Rect) void {
        if (col.a == 0) return;
        const pad = thickness + 1.5;
        const min_x = @min(x0, x1) - pad;
        const max_x = @max(x0, x1) + pad;
        const min_y = @min(y0, y1) - pad;
        const max_y = @max(y0, y1) + pad;
        const bounds = Rect.intersect(.{ .x = min_x, .y = min_y, .w = max_x - min_x, .h = max_y - min_y }, clip);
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
                if (cov > 0) self.blendPixel(px, py, col.withOpacity(cov));
            }
        }
    }

    pub fn drawCircle(self: *Surface, cx: f32, cy: f32, radius: f32, fill: Color, stroke_w: f32, stroke_col: Color, clip: Rect) void {
        const pad = radius + stroke_w + 1.5;
        const bounds = Rect.intersect(.{ .x = cx - pad, .y = cy - pad, .w = pad * 2.0, .h = pad * 2.0 }, clip);
        if (bounds.w <= 0 or bounds.h <= 0) return;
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
                const dist = @sqrt((fx - cx) * (fx - cx) + (fy - cy) * (fy - cy));
                if (fill.a > 0) {
                    const cov = std.math.clamp(radius + 0.5 - dist, 0.0, 1.0);
                    if (cov > 0) self.blendPixel(px, py, fill.withOpacity(cov));
                }
                if (stroke_w > 0 and stroke_col.a > 0) {
                    const ring_d = @abs(dist - radius);
                    const cov = std.math.clamp(stroke_w * 0.5 + 0.5 - ring_d, 0.0, 1.0);
                    if (cov > 0) self.blendPixel(px, py, stroke_col.withOpacity(cov));
                }
            }
        }
    }
};

fn roundedRectSdf(px: f32, py: f32, cx: f32, cy: f32, hx: f32, hy: f32, r: f32) f32 {
    const qx = @abs(px - cx) - (hx - r);
    const qy = @abs(py - cy) - (hy - r);
    const ox = @max(qx, 0.0);
    const oy = @max(qy, 0.0);
    return @sqrt(ox * ox + oy * oy) + @min(@max(qx, qy), 0.0) - r;
}
