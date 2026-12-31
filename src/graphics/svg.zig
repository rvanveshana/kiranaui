//! Pure-Zig SVG Vector Icon Parser & Anti-Aliased Rasterizer.
//! Supports `<svg viewBox>`, `<path d="M/m/L/l/H/h/V/v/C/c/Q/q/Z/z">`, `<circle>`,
//! `<rect>`, `<line>`, `<polyline>`, `<polygon>`, `fill`, `stroke`, `stroke-width`, and `currentColor`.

const std = @import("std");
const Color = @import("../core/color.zig").Color;
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;

const ViewBox = struct {
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 24,
    h: f32 = 24,
};

pub fn renderSvg(surf: *Surface, svg_xml: []const u8, dest: Rect, current_color: Color, opacity: f32, clip: Rect) void {
    if (svg_xml.len == 0 or dest.w <= 0 or dest.h <= 0) return;
    var vb = ViewBox{};
    var default_stroke_w: f32 = 2.0;

    var pos: usize = 0;
    while (std.mem.indexOfScalarPos(u8, svg_xml, pos, '<')) |lt| {
        const gt = std.mem.indexOfScalarPos(u8, svg_xml, lt + 1, '>') orelse break;
        pos = gt + 1;
        const tag_body = std.mem.trim(u8, svg_xml[lt + 1 .. gt], " \t\r\n/");
        if (tag_body.len == 0 or tag_body[0] == '!' or tag_body[0] == '?') continue;

        const space_idx = std.mem.indexOfAny(u8, tag_body, " \t\r\n") orelse tag_body.len;
        const tag_name = tag_body[0..space_idx];
        const attrs = if (space_idx < tag_body.len) tag_body[space_idx..] else "";

        if (std.ascii.eqlIgnoreCase(tag_name, "svg")) {
            if (getAttr(attrs, "viewBox")) |vb_str| parseViewBox(vb_str, &vb);
            if (getAttr(attrs, "stroke-width")) |sw| default_stroke_w = parseF32(sw) orelse 2.0;
            continue;
        }

        const scale = @min(dest.w / @max(1.0, vb.w), dest.h / @max(1.0, vb.h));
        const ox = dest.x + (dest.w - vb.w * scale) * 0.5 - vb.x * scale;
        const oy = dest.y + (dest.h - vb.h * scale) * 0.5 - vb.y * scale;
        const stroke_w = (if (getAttr(attrs, "stroke-width")) |sw| parseF32(sw) orelse default_stroke_w else default_stroke_w) * scale;
        const stroke_col = resolveSvgColor(getAttr(attrs, "stroke"), current_color, true).withOpacity(opacity);
        const fill_col = resolveSvgColor(getAttr(attrs, "fill"), current_color, false).withOpacity(opacity);

        if (std.ascii.eqlIgnoreCase(tag_name, "line")) {
            const x1 = ox + (parseAttrF32(attrs, "x1") orelse 0) * scale;
            const y1 = oy + (parseAttrF32(attrs, "y1") orelse 0) * scale;
            const x2 = ox + (parseAttrF32(attrs, "x2") orelse 0) * scale;
            const y2 = oy + (parseAttrF32(attrs, "y2") orelse 0) * scale;
            surf.drawLine(x1, y1, x2, y2, @max(1.0, stroke_w), stroke_col, clip);
        } else if (std.ascii.eqlIgnoreCase(tag_name, "circle")) {
            const cx = ox + (parseAttrF32(attrs, "cx") orelse 0) * scale;
            const cy = oy + (parseAttrF32(attrs, "cy") orelse 0) * scale;
            const r = (parseAttrF32(attrs, "r") orelse 0) * scale;
            surf.drawCircle(cx, cy, r, fill_col, @max(0.0, stroke_w), stroke_col, clip);
        } else if (std.ascii.eqlIgnoreCase(tag_name, "rect")) {
            const rx_x = ox + (parseAttrF32(attrs, "x") orelse 0) * scale;
            const rx_y = oy + (parseAttrF32(attrs, "y") orelse 0) * scale;
            const rw = (parseAttrF32(attrs, "width") orelse 0) * scale;
            const rh = (parseAttrF32(attrs, "height") orelse 0) * scale;
            const rad = (parseAttrF32(attrs, "rx") orelse 0) * scale;
            surf.drawRoundedBox(.{ .x = rx_x, .y = rx_y, .w = rw, .h = rh }, rad, fill_col, null, stroke_w, stroke_col, 1.0, clip);
        } else if (std.ascii.eqlIgnoreCase(tag_name, "polyline") or std.ascii.eqlIgnoreCase(tag_name, "polygon")) {
            if (getAttr(attrs, "points")) |pts| {
                const close_poly = std.ascii.eqlIgnoreCase(tag_name, "polygon");
                renderPoints(surf, pts, ox, oy, scale, @max(1.0, stroke_w), stroke_col, fill_col, close_poly, clip);
            }
        } else if (std.ascii.eqlIgnoreCase(tag_name, "path")) {
            if (getAttr(attrs, "d")) |d| {
                renderPath(surf, d, ox, oy, scale, @max(1.0, stroke_w), stroke_col, fill_col, clip);
            }
        }
    }
}

fn resolveSvgColor(attr: ?[]const u8, current: Color, default_on: bool) Color {
    const raw = attr orelse return if (default_on) current else Color.transparent;
    if (std.ascii.eqlIgnoreCase(raw, "none")) return Color.transparent;
    if (std.ascii.eqlIgnoreCase(raw, "currentColor")) return current;
    return Color.parseCss(raw) orelse (if (default_on) current else Color.transparent);
}

fn getAttr(attrs: []const u8, name: []const u8) ?[]const u8 {
    var i: usize = 0;
    while (i < attrs.len) {
        while (i < attrs.len and (attrs[i] == ' ' or attrs[i] == '\t' or attrs[i] == '\r' or attrs[i] == '\n')) i += 1;
        const kstart = i;
        while (i < attrs.len and attrs[i] != '=' and attrs[i] != ' ' and attrs[i] != '\t') i += 1;
        const key = attrs[kstart..i];
        while (i < attrs.len and (attrs[i] == ' ' or attrs[i] == '\t')) i += 1;
        if (i >= attrs.len or attrs[i] != '=') continue;
        i += 1;
        while (i < attrs.len and (attrs[i] == ' ' or attrs[i] == '\t')) i += 1;
        if (i >= attrs.len) break;
        const quote = attrs[i];
        if (quote != '"' and quote != '\'') continue;
        i += 1;
        const vstart = i;
        while (i < attrs.len and attrs[i] != quote) i += 1;
        const val = attrs[vstart..i];
        if (i < attrs.len) i += 1;
        if (std.ascii.eqlIgnoreCase(key, name)) return val;
    }
    return null;
}

fn parseF32(s: []const u8) ?f32 {
    return std.fmt.parseFloat(f32, std.mem.trim(u8, s, " \t\r\n")) catch null;
}

fn parseAttrF32(attrs: []const u8, name: []const u8) ?f32 {
    return parseF32(getAttr(attrs, name) orelse return null);
}

fn parseViewBox(s: []const u8, vb: *ViewBox) void {
    var vals: [4]f32 = .{ 0, 0, 24, 24 };
    var idx: usize = 0;
    var it = std.mem.tokenizeAny(u8, s, " ,\t");
    while (it.next()) |tok| {
        if (idx >= 4) break;
        vals[idx] = parseF32(tok) orelse 0;
        idx += 1;
    }
    if (idx == 4) vb.* = .{ .x = vals[0], .y = vals[1], .w = vals[2], .h = vals[3] };
}

fn nextNum(s: []const u8, pos: *usize) ?f32 {
    while (pos.* < s.len and (s[pos.*] == ' ' or s[pos.*] == ',' or s[pos.*] == '\t' or s[pos.*] == '\r' or s[pos.*] == '\n')) pos.* += 1;
    if (pos.* >= s.len) return null;
    const start = pos.*;
    if (s[pos.*] == '-' or s[pos.*] == '+') pos.* += 1;
    var saw_dot = false;
    while (pos.* < s.len) {
        const ch = s[pos.*];
        if (ch >= '0' and ch <= '9') {
            pos.* += 1;
        } else if (ch == '.' and !saw_dot) {
            saw_dot = true;
            pos.* += 1;
        } else break;
    }
    if (pos.* == start) return null;
    return std.fmt.parseFloat(f32, s[start..pos.*]) catch null;
}

fn renderPoints(surf: *Surface, pts: []const u8, ox: f32, oy: f32, scale: f32, sw: f32, stroke: Color, fill: Color, closed: bool, clip: Rect) void {
    var px: [64]f32 = undefined;
    var py: [64]f32 = undefined;
    var n: usize = 0;
    var pos: usize = 0;
    while (n < 64) {
        const x = nextNum(pts, &pos) orelse break;
        const y = nextNum(pts, &pos) orelse break;
        px[n] = ox + x * scale;
        py[n] = oy + y * scale;
        n += 1;
    }
    if (n < 2) return;
    if (closed and fill.a > 0 and n >= 3) fillPolygon(surf, px[0..n], py[0..n], fill, clip);
    if (stroke.a > 0) {
        for (0..n - 1) |i| surf.drawLine(px[i], py[i], px[i + 1], py[i + 1], sw, stroke, clip);
        if (closed) surf.drawLine(px[n - 1], py[n - 1], px[0], py[0], sw, stroke, clip);
    }
}

fn renderPath(surf: *Surface, d: []const u8, ox: f32, oy: f32, scale: f32, sw: f32, stroke: Color, fill: Color, clip: Rect) void {
    var pos: usize = 0;
    var cmd: u8 = 0;
    var cx: f32 = 0;
    var cy: f32 = 0;
    var sx: f32 = 0;
    var sy: f32 = 0;
    var poly_x: [128]f32 = undefined;
    var poly_y: [128]f32 = undefined;
    var poly_n: usize = 0;

    while (pos < d.len) {
        while (pos < d.len and (d[pos] == ' ' or d[pos] == ',' or d[pos] == '\t' or d[pos] == '\r' or d[pos] == '\n')) pos += 1;
        if (pos >= d.len) break;
        const ch = d[pos];
        if ((ch >= 'A' and ch <= 'Z') or (ch >= 'a' and ch <= 'z')) {
            cmd = ch;
            pos += 1;
        }
        switch (cmd) {
            'M', 'm' => {
                const x = nextNum(d, &pos) orelse break;
                const y = nextNum(d, &pos) orelse break;
                cx = if (cmd == 'm') cx + x else x;
                cy = if (cmd == 'm') cy + y else y;
                sx = cx;
                sy = cy;
                poly_n = 0;
                if (poly_n < 128) {
                    poly_x[poly_n] = ox + cx * scale;
                    poly_y[poly_n] = oy + cy * scale;
                    poly_n += 1;
                }
                cmd = if (cmd == 'm') 'l' else 'L';
            },
            'L', 'l' => {
                const x = nextNum(d, &pos) orelse break;
                const y = nextNum(d, &pos) orelse break;
                const nx = if (cmd == 'l') cx + x else x;
                const ny = if (cmd == 'l') cy + y else y;
                if (stroke.a > 0) surf.drawLine(ox + cx * scale, oy + cy * scale, ox + nx * scale, oy + ny * scale, sw, stroke, clip);
                cx = nx;
                cy = ny;
                if (poly_n < 128) {
                    poly_x[poly_n] = ox + cx * scale;
                    poly_y[poly_n] = oy + cy * scale;
                    poly_n += 1;
                }
            },
            'H', 'h' => {
                const x = nextNum(d, &pos) orelse break;
                const nx = if (cmd == 'h') cx + x else x;
                if (stroke.a > 0) surf.drawLine(ox + cx * scale, oy + cy * scale, ox + nx * scale, oy + cy * scale, sw, stroke, clip);
                cx = nx;
                if (poly_n < 128) {
                    poly_x[poly_n] = ox + cx * scale;
                    poly_y[poly_n] = oy + cy * scale;
                    poly_n += 1;
                }
            },
            'V', 'v' => {
                const y = nextNum(d, &pos) orelse break;
                const ny = if (cmd == 'v') cy + y else y;
                if (stroke.a > 0) surf.drawLine(ox + cx * scale, oy + cy * scale, ox + cx * scale, oy + ny * scale, sw, stroke, clip);
                cy = ny;
                if (poly_n < 128) {
                    poly_x[poly_n] = ox + cx * scale;
                    poly_y[poly_n] = oy + cy * scale;
                    poly_n += 1;
                }
            },
            'Q', 'q' => {
                const x1 = nextNum(d, &pos) orelse break;
                const y1 = nextNum(d, &pos) orelse break;
                const x2 = nextNum(d, &pos) orelse break;
                const y2 = nextNum(d, &pos) orelse break;
                const px1 = if (cmd == 'q') cx + x1 else x1;
                const py1 = if (cmd == 'q') cy + y1 else y1;
                const px2 = if (cmd == 'q') cx + x2 else x2;
                const py2 = if (cmd == 'q') cy + y2 else y2;
                var prev_x = cx;
                var prev_y = cy;
                const steps: usize = 8;
                for (1..steps + 1) |si| {
                    const t = @as(f32, @floatFromInt(si)) / @as(f32, @floatFromInt(steps));
                    const u = 1.0 - t;
                    const nx = u * u * cx + 2.0 * u * t * px1 + t * t * px2;
                    const ny = u * u * cy + 2.0 * u * t * py1 + t * t * py2;
                    if (stroke.a > 0) surf.drawLine(ox + prev_x * scale, oy + prev_y * scale, ox + nx * scale, oy + ny * scale, sw, stroke, clip);
                    prev_x = nx;
                    prev_y = ny;
                    if (poly_n < 128) {
                        poly_x[poly_n] = ox + nx * scale;
                        poly_y[poly_n] = oy + ny * scale;
                        poly_n += 1;
                    }
                }
                cx = px2;
                cy = py2;
            },
            'C', 'c' => {
                const x1 = nextNum(d, &pos) orelse break;
                const y1 = nextNum(d, &pos) orelse break;
                const x2 = nextNum(d, &pos) orelse break;
                const y2 = nextNum(d, &pos) orelse break;
                const x3 = nextNum(d, &pos) orelse break;
                const y3 = nextNum(d, &pos) orelse break;
                const px1 = if (cmd == 'c') cx + x1 else x1;
                const py1 = if (cmd == 'c') cy + y1 else y1;
                const px2 = if (cmd == 'c') cx + x2 else x2;
                const py2 = if (cmd == 'c') cy + y2 else y2;
                const px3 = if (cmd == 'c') cx + x3 else x3;
                const py3 = if (cmd == 'c') cy + y3 else y3;
                var prev_x = cx;
                var prev_y = cy;
                const steps: usize = 10;
                for (1..steps + 1) |si| {
                    const t = @as(f32, @floatFromInt(si)) / @as(f32, @floatFromInt(steps));
                    const u = 1.0 - t;
                    const nx = u * u * u * cx + 3.0 * u * u * t * px1 + 3.0 * u * t * t * px2 + t * t * t * px3;
                    const ny = u * u * u * cy + 3.0 * u * u * t * py1 + 3.0 * u * t * t * py2 + t * t * t * py3;
                    if (stroke.a > 0) surf.drawLine(ox + prev_x * scale, oy + prev_y * scale, ox + nx * scale, oy + ny * scale, sw, stroke, clip);
                    prev_x = nx;
                    prev_y = ny;
                    if (poly_n < 128) {
                        poly_x[poly_n] = ox + nx * scale;
                        poly_y[poly_n] = oy + ny * scale;
                        poly_n += 1;
                    }
                }
                cx = px3;
                cy = py3;
            },
            'Z', 'z' => {
                if (stroke.a > 0) surf.drawLine(ox + cx * scale, oy + cy * scale, ox + sx * scale, oy + sy * scale, sw, stroke, clip);
                if (fill.a > 0 and poly_n >= 3) fillPolygon(surf, poly_x[0..poly_n], poly_y[0..poly_n], fill, clip);
                cx = sx;
                cy = sy;
                poly_n = 0;
            },
            else => {
                if (pos < d.len) pos += 1;
            },
        }
    }
    if (fill.a > 0 and poly_n >= 3) fillPolygon(surf, poly_x[0..poly_n], poly_y[0..poly_n], fill, clip);
}

fn fillPolygon(surf: *Surface, xs: []const f32, ys: []const f32, col: Color, clip: Rect) void {
    const s = surf.scale;
    const pclip = surf.scaleRect(clip);
    var min_y = ys[0] * s;
    var max_y = ys[0] * s;
    for (ys) |y| {
        const sy = y * s;
        min_y = @min(min_y, sy);
        max_y = @max(max_y, sy);
    }
    const y0: i32 = @max(@as(i32, @intFromFloat(@floor(pclip.y))), @as(i32, @intFromFloat(@floor(min_y))));
    const y1: i32 = @min(@as(i32, @intFromFloat(@ceil(pclip.y + pclip.h))), @as(i32, @intFromFloat(@ceil(max_y))));
    var hits: [64]f32 = undefined;
    var py: i32 = y0;
    while (py < y1) : (py += 1) {
        const fy = @as(f32, @floatFromInt(py)) + 0.5;
        var count: usize = 0;
        var j: usize = xs.len - 1;
        for (0..xs.len) |i| {
            const yi = ys[i] * s;
            const yj = ys[j] * s;
            if (((yi <= fy and fy < yj) or (yj <= fy and fy < yi)) and count < 64) {
                const xi = xs[i] * s;
                const xj = xs[j] * s;
                hits[count] = xi + (fy - yi) / (yj - yi) * (xj - xi);
                count += 1;
            }
            j = i;
        }
        std.mem.sort(f32, hits[0..count], {}, std.sort.asc(f32));
        var k: usize = 0;
        while (k + 1 < count) : (k += 2) {
            const x0: i32 = @max(@as(i32, @intFromFloat(@floor(pclip.x))), @as(i32, @intFromFloat(@floor(hits[k]))));
            const x1: i32 = @min(@as(i32, @intFromFloat(@ceil(pclip.x + pclip.w))), @as(i32, @intFromFloat(@ceil(hits[k + 1]))));
            var px: i32 = x0;
            while (px < x1) : (px += 1) surf.blendPixel(px, py, col);
        }
    }
}
