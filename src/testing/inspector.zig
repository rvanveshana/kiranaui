//! Headless UI Semantic Tree Inspector for Automated Testing & AI Agents.
//! Dumps the live retained scene graph (test_id, kind, text, value, rect, states,
//! and out-of-bounds/clipping warnings) as structured JSON and supports `findByTestId`.

const std = @import("std");
const tree_mod = @import("../core/tree.zig");
const Tree = tree_mod.Tree;
const NodeId = tree_mod.NodeId;

pub fn findByTestId(tree: *const Tree, test_id: []const u8) NodeId {
    if (test_id.len == 0) return tree_mod.invalid_node;
    for (tree.nodes.items) |*n| {
        if (!n.alive) continue;
        if (std.mem.eql(u8, n.test_id.items, test_id)) return n.id;
    }
    return tree_mod.invalid_node;
}

pub fn dumpTreeJson(allocator: std.mem.Allocator, tree: *const Tree, viewport_w: u32, viewport_h: u32) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    if (tree.root == tree_mod.invalid_node) {
        try out.appendSlice(allocator, "{}");
        return out.toOwnedSlice(allocator);
    }
    try writeNodeJson(&out, allocator, tree, tree.root, @floatFromInt(viewport_w), @floatFromInt(viewport_h), false);
    return out.toOwnedSlice(allocator);
}

fn appendEscaped(out: *std.ArrayListUnmanaged(u8), allocator: std.mem.Allocator, s: []const u8) !void {
    const hex = "0123456789abcdef";
    for (s) |ch| switch (ch) {
        '"' => try out.appendSlice(allocator, "\\\""),
        '\\' => try out.appendSlice(allocator, "\\\\"),
        '\n' => try out.appendSlice(allocator, "\\n"),
        '\r' => try out.appendSlice(allocator, "\\r"),
        '\t' => try out.appendSlice(allocator, "\\t"),
        0x00...0x08, 0x0B, 0x0C, 0x0E...0x1F => {
            try out.appendSlice(allocator, &.{ '\\', 'u', '0', '0', hex[ch >> 4], hex[ch & 0x0F] });
        },
        else => try out.append(allocator, ch),
    };
}

fn appendFmt(out: *std.ArrayListUnmanaged(u8), allocator: std.mem.Allocator, comptime fmt: []const u8, args: anytype) !void {
    const tmp = try std.fmt.allocPrint(allocator, fmt, args);
    defer allocator.free(tmp);
    try out.appendSlice(allocator, tmp);
}

fn writeNodeJson(out: *std.ArrayListUnmanaged(u8), allocator: std.mem.Allocator, tree: *const Tree, id: NodeId, vw: f32, vh: f32, in_scroll: bool) !void {
    const n = tree.getConst(id) orelse {
        try out.appendSlice(allocator, "null");
        return;
    };
    const visible = n.computed.display != .none and n.computed.opacity > 0.0;
    const h_clip = n.rect.x + n.rect.w > vw + 1.0;
    const v_clip = !in_scroll and (n.rect.y + n.rect.h > vh + 1.0);
    const clipped_out = visible and (h_clip or v_clip);
    const child_in_scroll = in_scroll or n.kind == .scroll or n.computed.overflow == .scroll;
    try appendFmt(out, allocator, "{{\"id\":{d},\"kind\":\"{s}\",\"test_id\":\"", .{ n.id, @tagName(n.kind) });
    try appendEscaped(out, allocator, n.test_id.items);
    try out.appendSlice(allocator, "\",\"text\":\"");
    try appendEscaped(out, allocator, n.text.items);
    try out.appendSlice(allocator, "\",\"placeholder\":\"");
    try appendEscaped(out, allocator, n.placeholder.items);
    try appendFmt(out, allocator, "\",\"value\":{d},\"rect\":{{\"x\":{d},\"y\":{d},\"w\":{d},\"h\":{d}}},\"visible\":{},\"focused\":{},\"hovered\":{},\"disabled\":{},\"clipped_viewport\":{},\"children\":[", .{
        n.value,
        @as(i32, @intFromFloat(@round(n.rect.x))),
        @as(i32, @intFromFloat(@round(n.rect.y))),
        @as(i32, @intFromFloat(@round(n.rect.w))),
        @as(i32, @intFromFloat(@round(n.rect.h))),
        visible,
        n.focused,
        n.hovered,
        n.disabled,
        clipped_out,
    });
    for (n.children.items, 0..) |cid, idx| {
        if (idx > 0) try out.append(allocator, ',');
        try writeNodeJson(out, allocator, tree, cid, vw, vh, child_in_scroll);
    }
    try out.appendSlice(allocator, "]}");
}
