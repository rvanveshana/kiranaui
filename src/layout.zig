//! Pure-Zig CSS Flexbox & Grid layout solver.
//! Computes exact `(x, y, w, h)` rectangles for the entire retained scene graph.

const std = @import("std");
const tree_mod = @import("tree.zig");
const Tree = tree_mod.Tree;
const NodeId = tree_mod.NodeId;
const font = @import("font.zig");

pub fn computeLayout(tree: *Tree, viewport_w: f32, viewport_h: f32) void {
    if (tree.root == tree_mod.invalid_node) return;
    layoutNode(tree, tree.root, 0, 0, viewport_w, viewport_h, true);
}

fn intrinsicSize(tree: *const Tree, id: NodeId, avail_w: f32, avail_h: f32) struct { w: f32, h: f32 } {
    const node = tree.getConst(id) orelse return .{ .w = 0, .h = 0 };
    const st = node.computed;
    if (st.display == .none) return .{ .w = 0, .h = 0 };

    const explicit_w: ?f32 = if (st.width) |w| w else if (st.width_pct) |p| avail_w * (p / 100.0) else null;
    const explicit_h: ?f32 = if (st.height) |h| h else if (st.height_pct) |p| avail_h * (p / 100.0) else null;

    var content_w: f32 = 0;
    var content_h: f32 = 0;

    if (node.text.items.len > 0) {
        const tm = font.measureText(node.text.items, st.font_size);
        content_w = @max(content_w, tm.w);
        content_h = @max(content_h, tm.h);
    }

    if (node.children.items.len > 0) {
        const inner_avail_w = @max(0.0, (explicit_w orelse avail_w) - st.padding.left - st.padding.right);
        const inner_avail_h = @max(0.0, (explicit_h orelse avail_h) - st.padding.top - st.padding.bottom);
        if (st.display == .grid and st.grid_columns > 0) {
            const cols: usize = st.grid_columns;
            const rows: usize = (node.children.items.len + cols - 1) / cols;
            var max_cell_h: f32 = 0;
            const cell_w = @max(0.0, (inner_avail_w - st.gap * @as(f32, @floatFromInt(cols -| 1))) / @as(f32, @floatFromInt(cols)));
            for (node.children.items) |cid| {
                const cs = intrinsicSize(tree, cid, cell_w, inner_avail_h);
                max_cell_h = @max(max_cell_h, cs.h);
            }
            content_w = @max(content_w, inner_avail_w);
            content_h = @max(content_h, @as(f32, @floatFromInt(rows)) * max_cell_h + st.gap * @as(f32, @floatFromInt(rows -| 1)));
        } else if (st.flex_direction == .row) {
            var sum_w: f32 = 0;
            var max_h: f32 = 0;
            var vis_count: usize = 0;
            for (node.children.items) |cid| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.display == .none) continue;
                const cs = intrinsicSize(tree, cid, inner_avail_w, inner_avail_h);
                sum_w += cs.w + c.computed.margin.left + c.computed.margin.right;
                max_h = @max(max_h, cs.h + c.computed.margin.top + c.computed.margin.bottom);
                vis_count += 1;
            }
            if (vis_count > 1) sum_w += st.gap * @as(f32, @floatFromInt(vis_count - 1));
            content_w = @max(content_w, sum_w);
            content_h = @max(content_h, max_h);
        } else {
            var max_w: f32 = 0;
            var sum_h: f32 = 0;
            var vis_count: usize = 0;
            for (node.children.items) |cid| {
                const c = tree.getConst(cid) orelse continue;
                if (c.computed.display == .none) continue;
                const cs = intrinsicSize(tree, cid, inner_avail_w, inner_avail_h);
                max_w = @max(max_w, cs.w + c.computed.margin.left + c.computed.margin.right);
                sum_h += cs.h + c.computed.margin.top + c.computed.margin.bottom;
                vis_count += 1;
            }
            if (vis_count > 1) sum_h += st.gap * @as(f32, @floatFromInt(vis_count - 1));
            content_w = @max(content_w, max_w);
            content_h = @max(content_h, sum_h);
        }
    }

    const total_w = @max(st.min_width, explicit_w orelse (content_w + st.padding.left + st.padding.right + st.border_width * 2.0));
    const total_h = @max(st.min_height, explicit_h orelse (content_h + st.padding.top + st.padding.bottom + st.border_width * 2.0));
    return .{ .w = total_w, .h = total_h };
}

fn layoutNode(tree: *Tree, id: NodeId, x: f32, y: f32, w: f32, h: f32, is_root: bool) void {
    const node = tree.get(id) orelse return;
    const st = node.computed;
    if (st.display == .none) {
        node.rect = .{};
        return;
    }

    const final_w = if (is_root) (st.width orelse w) else w;
    const final_h = if (is_root) (st.height orelse h) else h;
    node.rect = .{ .x = x, .y = y, .w = final_w, .h = final_h };

    const child_count = node.children.items.len;
    if (child_count == 0) return;

    const inner_x = x + st.padding.left + st.border_width;
    const inner_y = y + st.padding.top + st.border_width;
    const inner_w = @max(0.0, final_w - st.padding.left - st.padding.right - st.border_width * 2.0);
    const inner_h = @max(0.0, final_h - st.padding.top - st.padding.bottom - st.border_width * 2.0);

    // Snapshot child IDs to avoid slice invalidation.
    var stack_ids: [128]NodeId = undefined;
    const child_ids = if (child_count <= stack_ids.len) blk: {
        @memcpy(stack_ids[0..child_count], node.children.items);
        break :blk stack_ids[0..child_count];
    } else node.children.items;

    if (st.display == .grid and st.grid_columns > 0) {
        const cols: usize = st.grid_columns;
        const cell_w = @max(0.0, (inner_w - st.gap * @as(f32, @floatFromInt(cols -| 1))) / @as(f32, @floatFromInt(cols)));
        var row_y = inner_y;
        var idx: usize = 0;
        while (idx < child_ids.len) : (idx += cols) {
            const row_end = @min(idx + cols, child_ids.len);
            var row_h: f32 = 0;
            for (child_ids[idx..row_end]) |cid| {
                const cs = intrinsicSize(tree, cid, cell_w, inner_h);
                row_h = @max(row_h, cs.h);
            }
            for (child_ids[idx..row_end], 0..) |cid, col| {
                const cx = inner_x + @as(f32, @floatFromInt(col)) * (cell_w + st.gap);
                layoutNode(tree, cid, cx, row_y, cell_w, row_h, false);
            }
            row_y += row_h + st.gap;
        }
        return;
    }

    const is_row = st.flex_direction == .row;
    var vis_count: usize = 0;
    var total_main: f32 = 0;
    var total_grow: f32 = 0;
    var base_w: [128]f32 = undefined;
    var base_h: [128]f32 = undefined;

    for (child_ids, 0..) |cid, i| {
        const c = tree.getConst(cid) orelse continue;
        if (c.computed.display == .none) continue;
        const sz = intrinsicSize(tree, cid, inner_w, inner_h);
        if (i < 128) {
            base_w[i] = sz.w;
            base_h[i] = sz.h;
        }
        total_main += if (is_row) (sz.w + c.computed.margin.left + c.computed.margin.right) else (sz.h + c.computed.margin.top + c.computed.margin.bottom);
        total_grow += c.computed.flex_grow;
        vis_count += 1;
    }
    if (vis_count == 0) return;

    const gaps_total = st.gap * @as(f32, @floatFromInt(vis_count -| 1));
    const avail_main = if (is_row) inner_w else inner_h;
    const free_space = @max(0.0, avail_main - total_main - gaps_total);

    var cursor: f32 = if (is_row) inner_x else inner_y;
    var extra_gap: f32 = 0;
    if (total_grow == 0) {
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
        if (c.computed.display == .none) continue;
        const cst = c.computed;
        var cw = if (i < 128) base_w[i] else intrinsicSize(tree, cid, inner_w, inner_h).w;
        var ch = if (i < 128) base_h[i] else intrinsicSize(tree, cid, inner_w, inner_h).h;

        if (total_grow > 0 and cst.flex_grow > 0) {
            const share = free_space * (cst.flex_grow / total_grow);
            if (is_row) cw += share else ch += share;
        }

        if (is_row) {
            const avail_cross = @max(0.0, inner_h - cst.margin.top - cst.margin.bottom);
            if (st.align_items == .stretch and cst.height == null and cst.height_pct == null) ch = avail_cross;
            const cy = inner_y + cst.margin.top + switch (st.align_items) {
                .start, .stretch => @as(f32, 0),
                .center => (avail_cross - ch) * 0.5,
                .end => avail_cross - ch,
            };
            const cx = cursor + cst.margin.left;
            layoutNode(tree, cid, cx, cy, cw, ch, false);
            cursor += cst.margin.left + cw + cst.margin.right + st.gap + extra_gap;
        } else {
            const avail_cross = @max(0.0, inner_w - cst.margin.left - cst.margin.right);
            if (st.align_items == .stretch and cst.width == null and cst.width_pct == null) cw = avail_cross;
            const cx = inner_x + cst.margin.left + switch (st.align_items) {
                .start, .stretch => @as(f32, 0),
                .center => (avail_cross - cw) * 0.5,
                .end => avail_cross - cw,
            };
            const cy = cursor + cst.margin.top;
            layoutNode(tree, cid, cx, cy, cw, ch, false);
            cursor += cst.margin.top + ch + cst.margin.bottom + st.gap + extra_gap;
        }
    }
}
