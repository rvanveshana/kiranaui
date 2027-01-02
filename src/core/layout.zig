//! Pure-Zig CSS Flexbox, Wrap, Shrink, Grid, Scroll & Absolute Overlay Layout Solver.
//! Uses proportional TrueType font metrics via FontEngine so buttons, labels, and inputs
//! fit cleanly with zero text clipping.

const std = @import("std");
const tree_mod = @import("tree.zig");
const Tree = tree_mod.Tree;
const NodeId = tree_mod.NodeId;
const FontEngine = @import("../graphics/font.zig").FontEngine;

pub fn computeLayout(tree: *Tree, fonts: *FontEngine, viewport_w: f32, viewport_h: f32) void {
    if (tree.root == tree_mod.invalid_node) return;
    layoutNode(tree, fonts, tree.root, 0, 0, viewport_w, viewport_h, viewport_w, viewport_h, true);
}

fn clampDim(val: f32, min_v: f32, max_v: ?f32) f32 {
    const low = @max(min_v, val);
    return if (max_v) |mv| @min(low, mv) else low;
}

fn intrinsicSize(tree: *const Tree, fonts: *FontEngine, id: NodeId, avail_w: f32, avail_h: f32) struct { w: f32, h: f32 } {
    const node = tree.getConst(id) orelse return .{ .w = 0, .h = 0 };
    const st = node.computed;
    if (st.display == .none) return .{ .w = 0, .h = 0 };

    const explicit_w: ?f32 = if (st.width) |w| w else if (st.width_pct) |p| avail_w * (p / 100.0) else null;
    const explicit_h: ?f32 = if (st.height) |h| h else if (st.height_pct) |p| avail_h * (p / 100.0) else null;

    var content_w: f32 = 0;
    var content_h: f32 = 0;

    if (node.kind == .checkbox or node.kind == .radio) {
        content_w = 20;
        content_h = 20;
        if (node.text.items.len > 0) {
            const tm = fonts.measureText(node.text.items, st.font_size, st.font_bold, st.font_family, null);
            content_w += 10 + tm.w;
            content_h = @max(content_h, tm.h);
        }
    } else if (node.kind == .toggle) {
        content_w = 44;
        content_h = 24;
        if (node.text.items.len > 0) {
            const tm = fonts.measureText(node.text.items, st.font_size, st.font_bold, st.font_family, null);
            content_w += 10 + tm.w;
            content_h = @max(content_h, tm.h);
        }
    } else if (node.kind == .slider) {
        content_w = 150;
        content_h = 24;
    } else if (node.kind == .progress) {
        content_w = 150;
        content_h = 10;
    } else if (node.kind == .svg) {
        content_w = 20;
        content_h = 20;
    } else {
        const display_txt = if (node.text.items.len > 0) node.text.items else node.placeholder.items;
        if (display_txt.len > 0) {
            const wrap_limit: ?f32 = if (st.white_space == .normal)
                @max(20.0, (explicit_w orelse avail_w) - st.padding.left - st.padding.right - st.border_width * 2.0)
            else
                null;
            const tm = fonts.measureText(display_txt, st.font_size, st.font_bold, st.font_family, wrap_limit);
            // Add DPI-rounding overhang slack so HiDPI scaled text never clips final characters.
            content_w = @max(content_w, @ceil(tm.w * 1.04) + 5.0);
            content_h = @max(content_h, tm.h);
        }
    }

    if (node.children.items.len > 0) {
        const inner_avail_w = @max(0.0, (explicit_w orelse avail_w) - st.padding.left - st.padding.right - st.border_width * 2.0);
        const inner_avail_h = @max(0.0, (explicit_h orelse avail_h) - st.padding.top - st.padding.bottom - st.border_width * 2.0);
        if (st.display == .grid and st.grid_columns > 0) {
            const cols: usize = st.grid_columns;
            const cell_w = @max(0.0, (inner_avail_w - st.gap * @as(f32, @floatFromInt(cols -| 1))) / @as(f32, @floatFromInt(cols)));
            var total_grid_h: f32 = 0;
            var idx: usize = 0;
            var row_count: usize = 0;
            while (idx < node.children.items.len) : (idx += cols) {
                const row_end = @min(idx + cols, node.children.items.len);
                var row_h: f32 = 0;
                for (node.children.items[idx..row_end]) |cid| {
                    const cs = intrinsicSize(tree, fonts, cid, cell_w, inner_avail_h);
                    row_h = @max(row_h, cs.h);
                }
                total_grid_h += row_h;
                row_count += 1;
            }
            if (row_count > 1) total_grid_h += st.gap * @as(f32, @floatFromInt(row_count - 1));
            content_w = @max(content_w, inner_avail_w);
            content_h = @max(content_h, total_grid_h);
        } else if (st.flex_direction == .row) {
            var fixed_w: f32 = 0;
            var max_h: f32 = 0;
            var vis_count: usize = 0;
            var grow_count: usize = 0;
            for (node.children.items) |cid| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.display == .none or c.computed.position == .absolute) continue;
                vis_count += 1;
                if (c.computed.flex_grow > 0) {
                    grow_count += 1;
                    continue;
                }
                const cs = intrinsicSize(tree, fonts, cid, inner_avail_w, inner_avail_h);
                fixed_w += cs.w + c.computed.margin.left + c.computed.margin.right;
                max_h = @max(max_h, cs.h + c.computed.margin.top + c.computed.margin.bottom);
            }
            const gap_total = if (vis_count > 1) st.gap * @as(f32, @floatFromInt(vis_count - 1)) else 0.0;
            var sum_w = fixed_w;
            if (grow_count > 0) {
                const rem_w = @max(40.0, (inner_avail_w - fixed_w - gap_total) / @as(f32, @floatFromInt(grow_count)));
                for (node.children.items) |cid| {
                    const c = tree.getConst(cid) orelse continue;
                    if (c.computed.display == .none or c.computed.position == .absolute or c.computed.flex_grow <= 0) continue;
                    const cs = intrinsicSize(tree, fonts, cid, rem_w, inner_avail_h);
                    sum_w += cs.w + c.computed.margin.left + c.computed.margin.right;
                    max_h = @max(max_h, cs.h + c.computed.margin.top + c.computed.margin.bottom);
                }
            }
            sum_w += gap_total;
            content_w = @max(content_w, sum_w);
            content_h = @max(content_h, max_h);
        } else {
            var max_w: f32 = 0;
            var sum_h: f32 = 0;
            var vis_count: usize = 0;
            for (node.children.items) |cid| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.display == .none or c.computed.position == .absolute) continue;
                const cs = intrinsicSize(tree, fonts, cid, inner_avail_w, inner_avail_h);
                max_w = @max(max_w, cs.w + c.computed.margin.left + c.computed.margin.right);
                sum_h += cs.h + c.computed.margin.top + c.computed.margin.bottom;
                vis_count += 1;
            }
            if (vis_count > 1) sum_h += st.gap * @as(f32, @floatFromInt(vis_count - 1));
            content_w = @max(content_w, max_w);
            content_h = @max(content_h, sum_h);
        }
    }

    const padded_w = content_w + st.padding.left + st.padding.right + st.border_width * 2.0 + st.border_right_width;
    const padded_h = content_h + st.padding.top + st.padding.bottom + st.border_width * 2.0 + st.border_bottom_width;
    // Buttons automatically guarantee enough width to hold their label + padding without clipping.
    const raw_w = if (node.kind == .button and explicit_w != null) @max(explicit_w.?, padded_w) else (explicit_w orelse padded_w);
    const raw_h = explicit_h orelse padded_h;
    return .{
        .w = clampDim(raw_w, st.min_width, st.max_width),
        .h = clampDim(raw_h, st.min_height, st.max_height),
    };
}

fn layoutAbsoluteChild(tree: *Tree, fonts: *FontEngine, cid: NodeId, parent_x: f32, parent_y: f32, parent_w: f32, parent_h: f32, vw: f32, vh: f32) void {
    const c = tree.getConst(cid) orelse return;
    const cst = c.computed;
    const sz = intrinsicSize(tree, fonts, cid, parent_w, parent_h);
    const cw = if (cst.width_pct) |p| parent_w * (p / 100.0) else if (cst.left != null and cst.right != null) @max(0.0, parent_w - cst.left.? - cst.right.?) else sz.w;
    const ch = if (cst.height_pct) |p| parent_h * (p / 100.0) else if (cst.top != null and cst.bottom != null) @max(0.0, parent_h - cst.top.? - cst.bottom.?) else sz.h;
    const cx = if (cst.left) |l| parent_x + l else if (cst.right) |r| parent_x + parent_w - r - cw else parent_x;
    const cy = if (cst.top) |t| parent_y + t else if (cst.bottom) |b| parent_y + parent_h - b - ch else parent_y;
    layoutNode(tree, fonts, cid, cx, cy, cw, ch, vw, vh, false);
}

fn layoutNode(tree: *Tree, fonts: *FontEngine, id: NodeId, x: f32, y: f32, w: f32, h: f32, vw: f32, vh: f32, is_root: bool) void {
    const node = tree.get(id) orelse return;
    const st = node.computed;
    if (st.display == .none) {
        node.rect = .{};
        return;
    }

    const final_w = clampDim(if (is_root) (st.width orelse w) else w, st.min_width, st.max_width);
    const final_h = clampDim(if (is_root) (st.height orelse h) else h, st.min_height, st.max_height);
    const new_rect = @import("../graphics/surface.zig").Rect{ .x = x, .y = y, .w = final_w, .h = final_h };
    if (!new_rect.eqlApprox(node.prev_rect)) {
        tree.markVisualDirty(node.prev_rect);
        node.rect = new_rect;
        tree.markVisualDirty(node.visualBounds());
        node.prev_rect = new_rect;
    } else {
        node.rect = new_rect;
    }

    const child_count = node.children.items.len;
    if (child_count == 0) {
        node.content_h = 0;
        node.scroll_y = 0;
        return;
    }

    const is_scroll = node.kind == .scroll or st.overflow == .scroll;
    const scrollbar_reserve: f32 = if (is_scroll) 10.0 else 0.0;
    const inner_x = x + st.padding.left + st.border_width;
    const inner_y = y + st.padding.top + st.border_width;
    const inner_w = @max(0.0, final_w - st.padding.left - st.padding.right - st.border_width * 2.0 - st.border_right_width - scrollbar_reserve);
    const inner_h = @max(0.0, final_h - st.padding.top - st.padding.bottom - st.border_width * 2.0 - st.border_bottom_width);

    var stack_ids: [128]NodeId = undefined;
    var heap_ids: ?[]NodeId = null;
    defer if (heap_ids) |buf| tree.allocator.free(buf);
    const child_ids: []const NodeId = if (child_count <= stack_ids.len) blk: {
        @memcpy(stack_ids[0..child_count], node.children.items);
        break :blk stack_ids[0..child_count];
    } else blk: {
        const buf = tree.allocator.dupe(NodeId, node.children.items) catch break :blk node.children.items;
        heap_ids = buf;
        break :blk buf;
    };

    // Layout absolute/overlay children independently from normal flow.
    for (child_ids) |cid| {
        const c = tree.getConst(cid) orelse continue;
        if (c.computed.display != .none and c.computed.position == .absolute) {
            layoutAbsoluteChild(tree, fonts, cid, x, y, final_w, final_h, vw, vh);
        }
    }

    if (st.display == .grid and st.grid_columns > 0) {
        const cols: usize = st.grid_columns;
        const cell_w = @max(0.0, (inner_w - st.gap * @as(f32, @floatFromInt(cols -| 1))) / @as(f32, @floatFromInt(cols)));
        var row_y = inner_y - (if (is_scroll) node.scroll_y else 0);
        const start_y = row_y;
        var idx: usize = 0;
        while (idx < child_ids.len) : (idx += cols) {
            const row_end = @min(idx + cols, child_ids.len);
            var row_h: f32 = 0;
            for (child_ids[idx..row_end]) |cid| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.position == .absolute) continue;
                const cs = intrinsicSize(tree, fonts, cid, cell_w, inner_h);
                row_h = @max(row_h, cs.h);
            }
            for (child_ids[idx..row_end], 0..) |cid, col| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.position == .absolute) continue;
                const cx = inner_x + @as(f32, @floatFromInt(col)) * (cell_w + st.gap);
                layoutNode(tree, fonts, cid, cx, row_y, cell_w, row_h, vw, vh, false);
            }
            row_y += row_h + st.gap;
        }
        if (tree.get(id)) |n_mut| {
            n_mut.content_h = @max(0.0, row_y - start_y - st.gap);
            n_mut.scroll_y = std.math.clamp(n_mut.scroll_y, 0.0, @max(0.0, n_mut.content_h - inner_h));
        }
        return;
    }

    const is_row = st.flex_direction == .row;
    if (is_row and st.flex_wrap == .wrap) {
        var cx = inner_x;
        var cy = inner_y - (if (is_scroll) node.scroll_y else 0);
        const start_y = cy;
        var line_h: f32 = 0;
        for (child_ids) |cid| {
            const c = tree.getConst(cid) orelse continue;
            if (c.computed.display == .none or c.computed.position == .absolute) continue;
            const sz = intrinsicSize(tree, fonts, cid, inner_w, inner_h);
            if (cx > inner_x and cx + sz.w > inner_x + inner_w) {
                cx = inner_x;
                cy += line_h + st.gap;
                line_h = 0;
            }
            layoutNode(tree, fonts, cid, cx + c.computed.margin.left, cy + c.computed.margin.top, sz.w, sz.h, vw, vh, false);
            cx += c.computed.margin.left + sz.w + c.computed.margin.right + st.gap;
            line_h = @max(line_h, sz.h + c.computed.margin.top + c.computed.margin.bottom);
        }
        if (tree.get(id)) |n_mut| {
            n_mut.content_h = @max(0.0, (cy + line_h) - start_y);
            n_mut.scroll_y = std.math.clamp(n_mut.scroll_y, 0.0, @max(0.0, n_mut.content_h - inner_h));
        }
        return;
    }

    var vis_count: usize = 0;
    var total_main: f32 = 0;
    var total_grow: f32 = 0;
    var total_grow_shrink: f32 = 0;
    var total_all_shrink: f32 = 0;
    var stack_bw: [128]f32 = undefined;
    var stack_bh: [128]f32 = undefined;
    var heap_bw: ?[]f32 = null;
    var heap_bh: ?[]f32 = null;
    defer if (heap_bw) |buf| tree.allocator.free(buf);
    defer if (heap_bh) |buf| tree.allocator.free(buf);
    const base_w: []f32 = if (child_ids.len <= stack_bw.len) stack_bw[0..child_ids.len] else blk: {
        const b = tree.allocator.alloc(f32, child_ids.len) catch break :blk stack_bw[0..];
        heap_bw = b;
        break :blk b;
    };
    const base_h: []f32 = if (child_ids.len <= stack_bh.len) stack_bh[0..child_ids.len] else blk: {
        const b = tree.allocator.alloc(f32, child_ids.len) catch break :blk stack_bh[0..];
        heap_bh = b;
        break :blk b;
    };

    for (child_ids, 0..) |cid, i| {
        const c = tree.getConst(cid) orelse continue;
        if (c.computed.display == .none or c.computed.position == .absolute) continue;
        const sz = intrinsicSize(tree, fonts, cid, inner_w, inner_h);
        if (i < base_w.len) {
            base_w[i] = sz.w;
            base_h[i] = sz.h;
        }
        total_main += if (is_row) (sz.w + c.computed.margin.left + c.computed.margin.right) else (sz.h + c.computed.margin.top + c.computed.margin.bottom);
        total_grow += c.computed.flex_grow;
        if (c.computed.flex_grow > 0) total_grow_shrink += c.computed.flex_shrink;
        total_all_shrink += c.computed.flex_shrink;
        vis_count += 1;
    }
    if (vis_count == 0) return;

    const gaps_total = st.gap * @as(f32, @floatFromInt(vis_count -| 1));
    const total_content = total_main + gaps_total;
    if (!is_row) {
        if (tree.get(id)) |n_mut| {
            n_mut.content_h = total_content;
            n_mut.scroll_y = if (is_scroll) std.math.clamp(n_mut.scroll_y, 0.0, @max(0.0, total_content - inner_h)) else 0;
        }
    }
    const scroll_offset: f32 = if (is_scroll and !is_row) tree.getConst(id).?.scroll_y else 0.0;
    const avail_main = if (is_row) inner_w else inner_h;
    const free_space = @max(0.0, avail_main - total_content);
    const overflow_main = @max(0.0, total_content - avail_main);

    var cursor: f32 = if (is_row) inner_x else (inner_y - scroll_offset);
    var extra_gap: f32 = 0;
    if (total_grow == 0 and !is_scroll) {
        switch (st.justify_content) {
            .start => {},
            .center => cursor += free_space * 0.5,
            .end => cursor += free_space,
            .space_between => if (vis_count > 1) {
                extra_gap = free_space / @as(f32, @floatFromInt(vis_count - 1));
            },
            .space_around => {
                const slot = free_space / @as(f32, @floatFromInt(vis_count));
                cursor += slot * 0.5;
                extra_gap = slot;
            },
        }
    }

    for (child_ids, 0..) |cid, i| {
        const c = tree.getConst(cid) orelse continue;
        if (c.computed.display == .none or c.computed.position == .absolute) continue;
        const cst = c.computed;
        var cw = if (i < base_w.len) base_w[i] else intrinsicSize(tree, fonts, cid, inner_w, inner_h).w;
        var ch = if (i < base_h.len) base_h[i] else intrinsicSize(tree, fonts, cid, inner_w, inner_h).h;

        if (!is_scroll) {
            if (total_grow > 0 and cst.flex_grow > 0 and free_space > 0) {
                const share = free_space * (cst.flex_grow / total_grow);
                if (is_row) cw += share else ch += share;
            } else if (overflow_main > 0 and cst.flex_shrink > 0) {
                if (total_grow_shrink > 0) {
                    if (cst.flex_grow > 0) {
                        const cut = overflow_main * (cst.flex_shrink / total_grow_shrink);
                        if (is_row) cw = @max(cst.min_width, cw - cut) else ch = @max(cst.min_height, ch - cut);
                    }
                } else if (is_row and total_all_shrink > 0) {
                    const cut = overflow_main * (cst.flex_shrink / total_all_shrink);
                    cw = @max(cst.min_width, cw - cut);
                }
            }
        }

        const effective_align: @import("style.zig").AlignItems = switch (cst.align_self) {
            .auto => st.align_items,
            .start => .start,
            .center => .center,
            .end => .end,
            .stretch => .stretch,
        };

        if (is_row) {
            if (cw + 1.0 < (if (i < base_w.len) base_w[i] else cw) and cst.height == null and cst.height_pct == null) {
                ch = intrinsicSize(tree, fonts, cid, cw, inner_h).h;
            }
            const avail_cross = @max(0.0, inner_h - cst.margin.top - cst.margin.bottom);
            if (effective_align == .stretch and cst.height == null and cst.height_pct == null) ch = avail_cross;
            const cy = inner_y + cst.margin.top + switch (effective_align) {
                .start, .stretch => @as(f32, 0),
                .center => (avail_cross - ch) * 0.5,
                .end => avail_cross - ch,
            };
            layoutNode(tree, fonts, cid, cursor + cst.margin.left, cy, cw, ch, vw, vh, false);
            cursor += cst.margin.left + cw + cst.margin.right + st.gap + extra_gap;
        } else {
            const avail_cross = @max(0.0, inner_w - cst.margin.left - cst.margin.right);
            if (effective_align == .stretch and cst.width == null and cst.width_pct == null) cw = avail_cross;
            const cx = inner_x + cst.margin.left + switch (effective_align) {
                .start, .stretch => @as(f32, 0),
                .center => (avail_cross - cw) * 0.5,
                .end => avail_cross - cw,
            };
            layoutNode(tree, fonts, cid, cx, cursor + cst.margin.top, cw, ch, vw, vh, false);
            cursor += cst.margin.top + ch + cst.margin.bottom + st.gap + extra_gap;
        }
    }
}
