//! Native SDF + TrueType widget painters: Checkbox, Radio, Toggle, Slider, Progress,
//! Input/TextArea (with proportional caret), SVG icons, and Scrollbars.

const std = @import("std");
const Color = @import("../core/color.zig").Color;
const tree_mod = @import("../core/tree.zig");
const Node = tree_mod.Node;
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;
const FontEngine = @import("font.zig").FontEngine;
const shaper = @import("shaper.zig");
const svg = @import("svg.zig");

pub fn renderCheckbox(node: *const Node, surf: *Surface, fonts: *FontEngine, clip: Rect) void {
    const st = node.computed;
    const box_size: f32 = 19.0;
    const bx = node.rect.x + st.padding.left;
    const by = node.rect.y + (node.rect.h - box_size) * 0.5;
    const checked = node.value != 0;
    const fill = if (checked) st.accent_color else Color.transparent;
    const border_c = if (checked) st.accent_color else (if (st.border_color.a > 0) st.border_color else Color.rgba(113, 113, 122, 255));
    surf.drawRoundedBox(.{ .x = bx, .y = by, .w = box_size, .h = box_size }, 5.0, fill, null, 1.8, border_c, st.opacity, clip);
    if (checked) {
        const check_col = Color.white.withOpacity(st.opacity);
        surf.drawLine(bx + 4.5, by + 10.0, bx + 8.0, by + 13.8, 2.1, check_col, clip);
        surf.drawLine(bx + 8.0, by + 13.8, bx + 14.8, by + 5.8, 2.1, check_col, clip);
    }
    if (node.text.items.len > 0) {
        const label_rect = Rect{
            .x = bx + box_size + 10.0,
            .y = node.rect.y,
            .w = @max(0.0, node.rect.w - (box_size + 10.0) - st.padding.left - st.padding.right),
            .h = node.rect.h,
        };
        fonts.drawText(surf, node.text.items, label_rect, st.font_size, st.font_bold, st.font_family, st.color, .left, false, true, st.opacity, clip, false);
    }
}

pub fn renderRadio(node: *const Node, surf: *Surface, fonts: *FontEngine, clip: Rect) void {
    const st = node.computed;
    const r: f32 = 9.0;
    const cx = node.rect.x + st.padding.left + r;
    const cy = node.rect.y + node.rect.h * 0.5;
    const selected = node.value != 0;
    const ring_col = if (selected) st.accent_color else Color.rgba(113, 113, 122, 255);
    surf.drawCircle(cx, cy, r, Color.transparent, 2.0, ring_col.withOpacity(st.opacity), clip);
    if (selected) {
        surf.drawCircle(cx, cy, 4.5, st.accent_color.withOpacity(st.opacity), 0, Color.transparent, clip);
    }
    if (node.text.items.len > 0) {
        const label_rect = Rect{
            .x = node.rect.x + st.padding.left + r * 2.0 + 10.0,
            .y = node.rect.y,
            .w = @max(0.0, node.rect.w - (r * 2.0 + 10.0) - st.padding.left - st.padding.right),
            .h = node.rect.h,
        };
        fonts.drawText(surf, node.text.items, label_rect, st.font_size, st.font_bold, st.font_family, st.color, .left, false, true, st.opacity, clip, false);
    }
}

pub fn renderToggle(node: *const Node, surf: *Surface, fonts: *FontEngine, clip: Rect) void {
    const st = node.computed;
    const tw: f32 = 42.0;
    const th: f32 = 23.0;
    const tx = node.rect.x + st.padding.left;
    const ty = node.rect.y + (node.rect.h - th) * 0.5;
    const on = node.value != 0;
    const track_col = if (on) st.accent_color else Color.rgba(71, 85, 105, 255);
    surf.drawRoundedBox(.{ .x = tx, .y = ty, .w = tw, .h = th }, 11.5, track_col, null, 0, Color.transparent, st.opacity, clip);
    const knob_d: f32 = 17.0;
    const kx = if (on) (tx + tw - knob_d - 3.0) else (tx + 3.0);
    surf.drawRoundedBox(.{ .x = kx, .y = ty + 3.0, .w = knob_d, .h = knob_d }, 8.5, Color.white, null, 0, Color.transparent, st.opacity, clip);
    if (node.text.items.len > 0) {
        const label_rect = Rect{
            .x = tx + tw + 10.0,
            .y = node.rect.y,
            .w = @max(0.0, node.rect.w - (tw + 10.0) - st.padding.left - st.padding.right),
            .h = node.rect.h,
        };
        fonts.drawText(surf, node.text.items, label_rect, st.font_size, st.font_bold, st.font_family, st.color, .left, false, true, st.opacity, clip, false);
    }
}

pub fn renderSlider(node: *const Node, surf: *Surface, clip: Rect) void {
    const st = node.computed;
    const range = @max(@as(i64, 1), node.max_value - node.min_value);
    const clamped = std.math.clamp(node.value, node.min_value, node.max_value);
    const ratio: f32 = @as(f32, @floatFromInt(clamped - node.min_value)) / @as(f32, @floatFromInt(range));
    const thumb_r: f32 = 8.5;
    const track_x = node.rect.x + thumb_r;
    const track_w = @max(1.0, node.rect.w - thumb_r * 2.0);
    const track_h: f32 = 5.5;
    const track_y = node.rect.y + (node.rect.h - track_h) * 0.5;
    surf.drawRoundedBox(.{ .x = track_x, .y = track_y, .w = track_w, .h = track_h }, 3.0, st.background, null, 0, Color.transparent, st.opacity, clip);
    const fill_w = track_w * ratio;
    if (fill_w > 0.5) {
        surf.drawRoundedBox(.{ .x = track_x, .y = track_y, .w = fill_w, .h = track_h }, 3.0, st.accent_color, null, 0, Color.transparent, st.opacity, clip);
    }
    const thumb_cx = track_x + fill_w;
    const thumb_cy = node.rect.y + node.rect.h * 0.5;
    surf.drawCircle(thumb_cx, thumb_cy, thumb_r, Color.white.withOpacity(st.opacity), 2.0, st.accent_color.withOpacity(st.opacity), clip);
}

pub fn renderProgress(node: *const Node, surf: *Surface, clip: Rect) void {
    const st = node.computed;
    const range = @max(@as(i64, 1), node.max_value - node.min_value);
    const clamped = std.math.clamp(node.value, node.min_value, node.max_value);
    const ratio: f32 = @as(f32, @floatFromInt(clamped - node.min_value)) / @as(f32, @floatFromInt(range));
    const r = @max(st.border_radius, node.rect.h * 0.5);
    surf.drawRoundedBox(node.rect, r, st.background, null, st.border_width, st.border_color, st.opacity, clip);
    const fill_w = node.rect.w * ratio;
    if (fill_w > 0.5) {
        surf.drawRoundedBox(.{ .x = node.rect.x, .y = node.rect.y, .w = fill_w, .h = node.rect.h }, r, st.accent_color, st.gradient_end, 0, Color.transparent, st.opacity, clip);
    }
}

pub fn renderSvgNode(node: *const Node, surf: *Surface, clip: Rect) void {
    const st = node.computed;
    if (st.background.a > 0 or st.border_width > 0) {
        surf.drawRoundedBox(node.rect, st.border_radius, st.background, st.gradient_end, st.border_width, st.border_color, st.opacity, clip);
    }
    const inner = Rect{
        .x = node.rect.x + st.padding.left,
        .y = node.rect.y + st.padding.top,
        .w = @max(0.0, node.rect.w - st.padding.left - st.padding.right),
        .h = @max(0.0, node.rect.h - st.padding.top - st.padding.bottom),
    };
    svg.renderSvg(surf, node.svg_data.items, inner, st.color, st.opacity, clip);
}

fn measureInputSpan(node: *const Node, fonts: *FontEngine, slice: []const u8) f32 {
    const st = node.computed;
    if (node.password) {
        var count: usize = 0;
        var it = shaper.SafeUtf8Iter{ .bytes = slice };
        while (it.next() != null) count += 1;
        return fonts.measureLineWidth("*", st.font_size, st.font_bold, st.font_family) * @as(f32, @floatFromInt(count));
    }
    return fonts.measureLineWidth(slice, st.font_size, st.font_bold, st.font_family);
}

pub fn renderInputContent(node: *const Node, surf: *Surface, fonts: *FontEngine, inner_rect: Rect, clip: Rect) void {
    const st = node.computed;
    const is_multiline = node.kind == .textarea;
    const lh = fonts.lineHeight(st.font_size);

    // Draw selection highlight behind text when focused & selection is non-empty
    if (node.focused and node.hasSelection()) {
        const s0 = node.selStart();
        const s1 = node.selEnd();
        const sel_col = st.accent_color.withOpacity(0.35 * st.opacity);
        if (!is_multiline) {
            const x0 = inner_rect.x + measureInputSpan(node, fonts, node.text.items[0..s0]);
            const x1 = inner_rect.x + measureInputSpan(node, fonts, node.text.items[0..s1]);
            const sh = @min(inner_rect.h, st.font_size * 1.25);
            const sy = inner_rect.y + (inner_rect.h - sh) * 0.5;
            surf.drawRoundedBox(.{ .x = x0, .y = sy, .w = @max(2.0, x1 - x0), .h = sh }, 3.0, sel_col, null, 0, Color.transparent, 1.0, clip);
        } else {
            var line_idx: usize = 0;
            var pos: usize = 0;
            var lines = std.mem.splitScalar(u8, node.text.items, '\n');
            while (lines.next()) |ln| {
                const l_start = pos;
                const l_end = pos + ln.len;
                const ov0 = @max(s0, l_start);
                const ov1 = @min(s1, l_end);
                if (ov1 > ov0) {
                    const x0 = inner_rect.x + measureInputSpan(node, fonts, ln[0 .. ov0 - l_start]);
                    const x1 = inner_rect.x + measureInputSpan(node, fonts, ln[0 .. ov1 - l_start]);
                    const sy = inner_rect.y + @as(f32, @floatFromInt(line_idx)) * lh;
                    surf.drawRoundedBox(.{ .x = x0, .y = sy, .w = @max(2.0, x1 - x0), .h = lh }, 2.0, sel_col, null, 0, Color.transparent, 1.0, clip);
                }
                pos = l_end + 1;
                line_idx += 1;
            }
        }
    }

    if (node.text.items.len > 0) {
        fonts.drawText(surf, node.text.items, inner_rect, st.font_size, st.font_bold, st.font_family, st.color, .left, is_multiline, false, st.opacity, clip, node.password);
    } else if (node.placeholder.items.len > 0) {
        fonts.drawText(surf, node.placeholder.items, inner_rect, st.font_size, false, st.font_family, st.placeholder_color, .left, is_multiline, true, st.opacity, clip, false);
    }

    // Crisp proportional vertical caret aligned cleanly to text height
    if (node.focused) {
        const prefix = node.text.items[0..@min(node.cursor_pos, node.text.items.len)];
        const caret_h = st.font_size * 1.15;
        if (is_multiline) {
            var line_idx: usize = 0;
            var last_nl: usize = 0;
            for (prefix, 0..) |b, i| {
                if (b == '\n') {
                    line_idx += 1;
                    last_nl = i + 1;
                }
            }
            const cur_line = prefix[last_nl..];
            const cw = measureInputSpan(node, fonts, cur_line);
            const caret_y = inner_rect.y + @as(f32, @floatFromInt(line_idx)) * lh + (lh - caret_h) * 0.5;
            surf.fillSolidRect(.{ .x = inner_rect.x + cw, .y = caret_y, .w = 1.5, .h = caret_h }, st.accent_color, clip);
        } else {
            const cw = measureInputSpan(node, fonts, prefix);
            const caret_y = inner_rect.y + (inner_rect.h - caret_h) * 0.5;
            surf.fillSolidRect(.{ .x = inner_rect.x + cw, .y = caret_y, .w = 1.5, .h = caret_h }, st.accent_color, clip);
        }
    }
}

pub fn renderScrollbar(node: *const Node, surf: *Surface, inner_rect: Rect, clip: Rect) void {
    if (node.content_h <= inner_rect.h + 1.0) return;
    const track_x = node.rect.x + node.rect.w - 9.0;
    const track_y = node.rect.y + 4.0;
    const track_h = @max(16.0, node.rect.h - 8.0);
    const visible_ratio = std.math.clamp(inner_rect.h / node.content_h, 0.08, 1.0);
    const thumb_h = @max(28.0, track_h * visible_ratio);
    const max_scroll = @max(1.0, node.content_h - inner_rect.h);
    const scroll_ratio = std.math.clamp(node.scroll_y / max_scroll, 0.0, 1.0);
    const thumb_y = track_y + (track_h - thumb_h) * scroll_ratio;
    surf.drawRoundedBox(.{ .x = track_x, .y = track_y, .w = 7.0, .h = track_h }, 3.5, Color.rgba(148, 163, 184, 32), null, 0, Color.transparent, node.computed.opacity, clip);
    const thumb_col = if (node.scrolling_thumb) Color.rgba(45, 212, 191, 220) else Color.rgba(148, 163, 184, 165);
    surf.drawRoundedBox(.{ .x = track_x, .y = thumb_y, .w = 7.0, .h = thumb_h }, 3.5, thumb_col, null, 0, Color.transparent, node.computed.opacity, clip);
}

pub fn tryScrollbarDown(app: anytype, raw_hit: tree_mod.NodeId, x: i32, y: i32) bool {
    const scroller_id = app.tree.findScrollableAncestor(raw_hit);
    const node = app.tree.get(scroller_id) orelse return false;
    const st = node.computed;
    const inner_h = @max(1.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0);
    if (node.content_h <= inner_h + 1.0) return false;
    const fx: f32 = @floatFromInt(x);
    if (fx < node.rect.x + node.rect.w - 14.0 or fx > node.rect.x + node.rect.w) return false;

    const track_y = node.rect.y + 4.0;
    const track_h = @max(16.0, node.rect.h - 8.0);
    const thumb_h = @max(28.0, track_h * std.math.clamp(inner_h / node.content_h, 0.08, 1.0));
    const max_scroll = @max(1.0, node.content_h - inner_h);
    const thumb_y = track_y + (track_h - thumb_h) * std.math.clamp(node.scroll_y / max_scroll, 0.0, 1.0);
    const fy: f32 = @floatFromInt(y);

    if (fy < thumb_y or fy > thumb_y + thumb_h) {
        const ratio = std.math.clamp((fy - track_y - thumb_h * 0.5) / @max(1.0, track_h - thumb_h), 0.0, 1.0);
        node.scroll_y = ratio * max_scroll;
        app.fireEvent(node.on_change_cb, .change, scroller_id);
    }
    app.tree.active_node = scroller_id;
    node.scrolling_thumb = true;
    node.drag_start_y = y;
    node.drag_pan_y = node.scroll_y;
    app.tree.markNodeVisualDirty(scroller_id);
    app.tree.dirty = true;
    app.needs_present = true;
    return true;
}

pub fn handleScrollbarDrag(app: anytype, node: *Node, scroller_id: tree_mod.NodeId, y: i32) void {
    const st = node.computed;
    const inner_h = @max(1.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0);
    const max_scroll = @max(1.0, node.content_h - inner_h);
    const track_h = @max(16.0, node.rect.h - 8.0);
    const thumb_h = @max(28.0, track_h * std.math.clamp(inner_h / node.content_h, 0.08, 1.0));
    const travel = @max(1.0, track_h - thumb_h);
    const dy: f32 = @floatFromInt(y - node.drag_start_y);
    const next_s = std.math.clamp(node.drag_pan_y + (dy / travel) * max_scroll, 0.0, max_scroll);
    if (next_s != node.scroll_y) {
        node.scroll_y = next_s;
        app.tree.markNodeVisualDirty(scroller_id);
        app.tree.dirty = true;
        app.needs_present = true;
        app.fireEvent(node.on_change_cb, .change, scroller_id);
    }
}
