//! Retained scene graph (`Tree`, `Node`, `Rect`) with hit-testing and interactive pseudo-states.

const std = @import("std");
const style_mod = @import("style.zig");
const Style = style_mod.Style;
const VarLookup = style_mod.VarLookup;

pub const NodeId = u32;
pub const invalid_node: NodeId = 0;

pub const NodeKind = enum(i64) {
    box = 0,
    text = 1,
    button = 2,
    input = 3,
};

pub const EventKind = enum(i64) {
    click = 1,
    hover = 2,
    change = 3,
};

pub const Rect = struct {
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 0,
    h: f32 = 0,

    pub fn contains(self: Rect, px: f32, py: f32) bool {
        return px >= self.x and px < self.x + self.w and py >= self.y and py < self.y + self.h;
    }
};

pub const Node = struct {
    id: NodeId,
    kind: NodeKind,
    parent: NodeId = invalid_node,
    children: std.ArrayListUnmanaged(NodeId) = .empty,
    text: std.ArrayListUnmanaged(u8) = .empty,
    base_css: std.ArrayListUnmanaged(u8) = .empty,
    hover_css: std.ArrayListUnmanaged(u8) = .empty,
    active_css: std.ArrayListUnmanaged(u8) = .empty,
    computed: Style = .{},
    rect: Rect = .{},
    hovered: bool = false,
    active: bool = false,
    focused: bool = false,
    on_click_cb: i64 = 0,
    on_hover_cb: i64 = 0,
    on_change_cb: i64 = 0,

    pub fn deinit(self: *Node, allocator: std.mem.Allocator) void {
        self.children.deinit(allocator);
        self.text.deinit(allocator);
        self.base_css.deinit(allocator);
        self.hover_css.deinit(allocator);
        self.active_css.deinit(allocator);
    }

    pub fn recomputeStyle(self: *Node, vars: ?VarLookup) void {
        var st = Style{};
        if (self.kind == .button) {
            st.justify_content = .center;
            st.align_items = .center;
            st.text_align = .center;
            st.padding = style_mod.Edges.symmetric(10, 18);
            st.border_radius = 8;
        } else if (self.kind == .input) {
            st.padding = style_mod.Edges.symmetric(8, 12);
            st.border_radius = 6;
            st.border_width = 1;
            st.min_height = 36;
        }
        if (self.base_css.items.len > 0) style_mod.applyCss(&st, self.base_css.items, vars);
        if (self.hovered and self.hover_css.items.len > 0) style_mod.applyCss(&st, self.hover_css.items, vars);
        if (self.active and self.active_css.items.len > 0) style_mod.applyCss(&st, self.active_css.items, vars);
        self.computed = st;
    }
};

pub const Tree = struct {
    allocator: std.mem.Allocator,
    nodes: std.ArrayListUnmanaged(Node) = .empty,
    root: NodeId = invalid_node,
    hovered_node: NodeId = invalid_node,
    active_node: NodeId = invalid_node,
    focused_node: NodeId = invalid_node,
    dirty: bool = true,

    pub fn init(allocator: std.mem.Allocator) Tree {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *Tree) void {
        for (self.nodes.items) |*n| n.deinit(self.allocator);
        self.nodes.deinit(self.allocator);
    }

    pub fn createNode(self: *Tree, kind: NodeKind) !NodeId {
        const id: NodeId = @intCast(self.nodes.items.len + 1);
        try self.nodes.append(self.allocator, .{ .id = id, .kind = kind });
        self.dirty = true;
        return id;
    }

    pub fn get(self: *Tree, id: NodeId) ?*Node {
        if (id == invalid_node or id > self.nodes.items.len) return null;
        return &self.nodes.items[id - 1];
    }

    pub fn getConst(self: *const Tree, id: NodeId) ?*const Node {
        if (id == invalid_node or id > self.nodes.items.len) return null;
        return &self.nodes.items[id - 1];
    }

    pub fn appendChild(self: *Tree, parent_id: NodeId, child_id: NodeId) !bool {
        if (parent_id == child_id) return false;
        const parent = self.get(parent_id) orelse return false;
        const child = self.get(child_id) orelse return false;
        try parent.children.append(self.allocator, child_id);
        child.parent = parent_id;
        self.dirty = true;
        return true;
    }

    pub fn clearChildren(self: *Tree, parent_id: NodeId) bool {
        const parent = self.get(parent_id) orelse return false;
        parent.children.clearRetainingCapacity();
        self.dirty = true;
        return true;
    }

    pub fn setText(self: *Tree, id: NodeId, value: []const u8) !bool {
        const n = self.get(id) orelse return false;
        n.text.clearRetainingCapacity();
        try n.text.appendSlice(self.allocator, value);
        self.dirty = true;
        return true;
    }

    pub fn setStyleCss(self: *Tree, id: NodeId, css: []const u8, slot: enum { base, hover, active }) !bool {
        const n = self.get(id) orelse return false;
        const target = switch (slot) {
            .base => &n.base_css,
            .hover => &n.hover_css,
            .active => &n.active_css,
        };
        target.clearRetainingCapacity();
        try target.appendSlice(self.allocator, css);
        self.dirty = true;
        return true;
    }

    pub fn recomputeAllStyles(self: *Tree, vars: ?VarLookup) void {
        for (self.nodes.items) |*n| n.recomputeStyle(vars);
    }

    /// Deepest-first hit test returning the topmost interactive/visible node at `(px, py)`.
    pub fn hitTest(self: *const Tree, px: f32, py: f32) NodeId {
        if (self.root == invalid_node) return invalid_node;
        return self.hitTestSubtree(self.root, px, py);
    }

    fn hitTestSubtree(self: *const Tree, id: NodeId, px: f32, py: f32) NodeId {
        const node = self.getConst(id) orelse return invalid_node;
        if (node.computed.display == .none) return invalid_node;
        if (!node.rect.contains(px, py)) return invalid_node;
        var i: usize = node.children.items.len;
        while (i > 0) {
            i -= 1;
            const hit = self.hitTestSubtree(node.children.items[i], px, py);
            if (hit != invalid_node) return hit;
        }
        return id;
    }
};
