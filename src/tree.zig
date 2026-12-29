//! Retained scene graph (`Tree`, `Node`, `Rect`) with node slot recycling,
//! hit-testing, scroll containers, focus traversal, and interactive pseudo-states.

const std = @import("std");
const style_mod = @import("style.zig");
const Style = style_mod.Style;
const VarLookup = style_mod.VarLookup;
const Color = @import("color.zig").Color;

pub const NodeId = u32;
pub const invalid_node: NodeId = 0;

pub const NodeKind = enum(i64) {
    box = 0,
    text = 1,
    button = 2,
    input = 3,
    checkbox = 4,
    slider = 5,
    progress = 6,
    scroll = 7,
    toggle = 8,

    pub fn fromInt(v: i64) NodeKind {
        return switch (v) {
            1 => .text,
            2 => .button,
            3 => .input,
            4 => .checkbox,
            5 => .slider,
            6 => .progress,
            7 => .scroll,
            8 => .toggle,
            else => .box,
        };
    }

    pub fn isFocusable(self: NodeKind) bool {
        return switch (self) {
            .button, .input, .checkbox, .slider, .toggle => true,
            else => false,
        };
    }
};

pub const EventKind = enum(i64) {
    click = 1,
    hover = 2,
    change = 3,
    submit = 4,
    focus = 5,
    blur = 6,
    scroll = 7,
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
    alive: bool = true,
    kind: NodeKind,
    parent: NodeId = invalid_node,
    children: std.ArrayListUnmanaged(NodeId) = .empty,
    text: std.ArrayListUnmanaged(u8) = .empty,
    placeholder: std.ArrayListUnmanaged(u8) = .empty,
    base_css: std.ArrayListUnmanaged(u8) = .empty,
    hover_css: std.ArrayListUnmanaged(u8) = .empty,
    active_css: std.ArrayListUnmanaged(u8) = .empty,
    focus_css: std.ArrayListUnmanaged(u8) = .empty,
    computed: Style = .{},
    rect: Rect = .{},
    hovered: bool = false,
    active: bool = false,
    focused: bool = false,
    disabled: bool = false,
    password: bool = false,
    cursor_pos: usize = 0,
    value: i64 = 0,
    min_value: i64 = 0,
    max_value: i64 = 100,
    scroll_y: f32 = 0,
    content_h: f32 = 0,
    on_click_cb: i64 = 0,
    on_hover_cb: i64 = 0,
    on_change_cb: i64 = 0,
    on_submit_cb: i64 = 0,
    on_focus_cb: i64 = 0,
    on_blur_cb: i64 = 0,

    pub fn reset(self: *Node, id: NodeId, kind: NodeKind) void {
        self.id = id;
        self.alive = true;
        self.kind = kind;
        self.parent = invalid_node;
        self.children.clearRetainingCapacity();
        self.text.clearRetainingCapacity();
        self.placeholder.clearRetainingCapacity();
        self.base_css.clearRetainingCapacity();
        self.hover_css.clearRetainingCapacity();
        self.active_css.clearRetainingCapacity();
        self.focus_css.clearRetainingCapacity();
        self.computed = .{};
        self.rect = .{};
        self.hovered = false;
        self.active = false;
        self.focused = false;
        self.disabled = false;
        self.password = false;
        self.cursor_pos = 0;
        self.value = 0;
        self.min_value = 0;
        self.max_value = 100;
        self.scroll_y = 0;
        self.content_h = 0;
        self.on_click_cb = 0;
        self.on_hover_cb = 0;
        self.on_change_cb = 0;
        self.on_submit_cb = 0;
        self.on_focus_cb = 0;
        self.on_blur_cb = 0;
    }

    pub fn deinit(self: *Node, allocator: std.mem.Allocator) void {
        self.children.deinit(allocator);
        self.text.deinit(allocator);
        self.placeholder.deinit(allocator);
        self.base_css.deinit(allocator);
        self.hover_css.deinit(allocator);
        self.active_css.deinit(allocator);
        self.focus_css.deinit(allocator);
    }

    pub fn recomputeStyle(self: *Node, vars: ?VarLookup) void {
        if (!self.alive) return;
        var st = Style{};
        if (vars) |v| {
            if (v.get("--text")) |t| if (Color.parseCss(t)) |c| {
                st.color = c;
            };
            if (v.get("--accent")) |a| if (Color.parseCss(a)) |c| {
                st.accent_color = c;
            };
            if (v.get("--text-muted")) |m| if (Color.parseCss(m)) |c| {
                st.placeholder_color = c;
            };
        }
        switch (self.kind) {
            .button => {
                st.justify_content = .center;
                st.align_items = .center;
                st.text_align = .center;
                st.padding = style_mod.Edges.symmetric(10, 18);
                st.border_radius = 8;
            },
            .input => {
                st.padding = style_mod.Edges.symmetric(8, 12);
                st.border_radius = 8;
                st.border_width = 1;
                st.border_color = Color.rgba(63, 63, 70, 255);
                st.min_height = 38;
            },
            .checkbox => {
                st.min_height = 24;
                st.border_radius = 6;
                st.align_items = .center;
            },
            .toggle => {
                st.min_height = 26;
                st.border_radius = 13;
                st.align_items = .center;
            },
            .slider => {
                st.min_width = 140;
                st.min_height = 26;
                st.background = Color.rgba(63, 63, 70, 255);
                st.border_radius = 4;
            },
            .progress => {
                st.min_width = 120;
                st.min_height = 10;
                st.background = Color.rgba(39, 39, 42, 255);
                st.border_radius = 5;
            },
            .scroll => {
                st.overflow = .scroll;
            },
            else => {},
        }
        if (self.base_css.items.len > 0) style_mod.applyCss(&st, self.base_css.items, vars);
        if (self.hovered and !self.disabled and self.hover_css.items.len > 0) style_mod.applyCss(&st, self.hover_css.items, vars);
        if (self.focused and !self.disabled) {
            if (self.focus_css.items.len > 0) {
                style_mod.applyCss(&st, self.focus_css.items, vars);
            } else if (self.kind == .input) {
                st.border_color = st.accent_color;
                st.border_width = @max(st.border_width, 2);
            }
        }
        if (self.active and !self.disabled and self.active_css.items.len > 0) style_mod.applyCss(&st, self.active_css.items, vars);
        if (self.disabled) st.opacity *= 0.45;
        self.computed = st;
    }
};

pub const StyleSlot = enum { base, hover, active, focus };

pub const Tree = struct {
    allocator: std.mem.Allocator,
    nodes: std.ArrayListUnmanaged(Node) = .empty,
    free_ids: std.ArrayListUnmanaged(NodeId) = .empty,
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
        self.free_ids.deinit(self.allocator);
    }

    pub fn createNode(self: *Tree, kind: NodeKind) !NodeId {
        if (self.free_ids.pop()) |recycled| {
            self.nodes.items[recycled - 1].reset(recycled, kind);
            self.dirty = true;
            return recycled;
        }
        const id: NodeId = @intCast(self.nodes.items.len + 1);
        try self.nodes.append(self.allocator, .{ .id = id, .kind = kind });
        self.dirty = true;
        return id;
    }

    pub fn get(self: *Tree, id: NodeId) ?*Node {
        if (id == invalid_node or id > self.nodes.items.len) return null;
        const n = &self.nodes.items[id - 1];
        return if (n.alive) n else null;
    }

    pub fn getConst(self: *const Tree, id: NodeId) ?*const Node {
        if (id == invalid_node or id > self.nodes.items.len) return null;
        const n = &self.nodes.items[id - 1];
        return if (n.alive) n else null;
    }

    pub fn appendChild(self: *Tree, parent_id: NodeId, child_id: NodeId) !bool {
        if (parent_id == child_id) return false;
        const child = self.get(child_id) orelse return false;
        if (child.parent != invalid_node and child.parent != parent_id) {
            _ = self.removeChild(child.parent, child_id);
        }
        const parent = self.get(parent_id) orelse return false;
        try parent.children.append(self.allocator, child_id);
        self.nodes.items[child_id - 1].parent = parent_id;
        self.dirty = true;
        return true;
    }

    pub fn removeChild(self: *Tree, parent_id: NodeId, child_id: NodeId) bool {
        const parent = self.get(parent_id) orelse return false;
        for (parent.children.items, 0..) |cid, idx| {
            if (cid == child_id) {
                _ = parent.children.orderedRemove(idx);
                if (self.get(child_id)) |c| c.parent = invalid_node;
                self.dirty = true;
                return true;
            }
        }
        return false;
    }

    pub fn clearChildren(self: *Tree, parent_id: NodeId) bool {
        const parent = self.get(parent_id) orelse return false;
        for (parent.children.items) |cid| {
            if (self.get(cid)) |c| c.parent = invalid_node;
        }
        parent.children.clearRetainingCapacity();
        self.dirty = true;
        return true;
    }

    /// Recursively detaches and recycles a node and its entire subtree.
    pub fn destroySubtree(self: *Tree, id: NodeId) void {
        const node = self.get(id) orelse return;
        if (node.parent != invalid_node) {
            _ = self.removeChild(node.parent, id);
        }
        if (self.root == id) self.root = invalid_node;
        if (self.hovered_node == id) self.hovered_node = invalid_node;
        if (self.active_node == id) self.active_node = invalid_node;
        if (self.focused_node == id) self.focused_node = invalid_node;
        while (self.nodes.items[id - 1].children.pop()) |cid| {
            self.nodes.items[cid - 1].parent = invalid_node;
            self.destroySubtree(cid);
        }
        self.nodes.items[id - 1].alive = false;
        self.free_ids.append(self.allocator, id) catch {};
        self.dirty = true;
    }

    pub fn setText(self: *Tree, id: NodeId, value: []const u8) !bool {
        const n = self.get(id) orelse return false;
        if (std.mem.eql(u8, n.text.items, value)) return true;
        n.text.clearRetainingCapacity();
        try n.text.appendSlice(self.allocator, value);
        n.cursor_pos = @min(n.cursor_pos, n.text.items.len);
        self.dirty = true;
        return true;
    }

    pub fn setPlaceholder(self: *Tree, id: NodeId, value: []const u8) !bool {
        const n = self.get(id) orelse return false;
        n.placeholder.clearRetainingCapacity();
        try n.placeholder.appendSlice(self.allocator, value);
        self.dirty = true;
        return true;
    }

    pub fn setStyleCss(self: *Tree, id: NodeId, css: []const u8, slot: StyleSlot) !bool {
        const n = self.get(id) orelse return false;
        const target = switch (slot) {
            .base => &n.base_css,
            .hover => &n.hover_css,
            .active => &n.active_css,
            .focus => &n.focus_css,
        };
        if (std.mem.eql(u8, target.items, css)) return true;
        target.clearRetainingCapacity();
        try target.appendSlice(self.allocator, css);
        self.dirty = true;
        return true;
    }

    pub fn recomputeAllStyles(self: *Tree, vars: ?VarLookup) void {
        for (self.nodes.items) |*n| n.recomputeStyle(vars);
    }

    /// Deepest-first hit test respecting overflow clipping.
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

    /// Finds the nearest scrollable ancestor (including `start_id`) for wheel events.
    pub fn findScrollableAncestor(self: *const Tree, start_id: NodeId) NodeId {
        var cur = start_id;
        var depth: usize = 0;
        while (cur != invalid_node and depth < 64) : (depth += 1) {
            const n = self.getConst(cur) orelse break;
            if (n.kind == .scroll or n.computed.overflow == .scroll) return cur;
            cur = n.parent;
        }
        return invalid_node;
    }

    /// Collects all alive, visible, focusable nodes in depth-first tree order (for Tab cycling).
    pub fn collectFocusable(self: *const Tree, out: *std.ArrayListUnmanaged(NodeId), allocator: std.mem.Allocator) void {
        if (self.root == invalid_node) return;
        self.collectFocusableRec(self.root, out, allocator);
    }

    fn collectFocusableRec(self: *const Tree, id: NodeId, out: *std.ArrayListUnmanaged(NodeId), allocator: std.mem.Allocator) void {
        const node = self.getConst(id) orelse return;
        if (node.computed.display == .none or node.disabled) return;
        if (node.kind.isFocusable()) out.append(allocator, id) catch {};
        for (node.children.items) |cid| self.collectFocusableRec(cid, out, allocator);
    }
};
