//! Retained scene graph (`Tree`) with node slot recycling, z-index aware hit-testing,
//! window drag-region queries, scroll containers, and focus traversal.

const std = @import("std");
const style_mod = @import("style.zig");
const VarLookup = style_mod.VarLookup;
pub const node_mod = @import("node.zig");
pub const NodeId = node_mod.NodeId;
pub const invalid_node = node_mod.invalid_node;
pub const NodeKind = node_mod.NodeKind;
pub const EventKind = node_mod.EventKind;
pub const StyleSlot = node_mod.StyleSlot;
pub const Node = node_mod.Node;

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
        const parent_const = self.getConst(parent_id) orelse return false;
        const child = self.get(child_id) orelse return false;
        if (child.parent == parent_id) return false;
        // Reject cycles: child_id cannot be an ancestor of parent_id
        var anc = parent_const.parent;
        var depth: usize = 0;
        while (anc != invalid_node and depth < 512) : (depth += 1) {
            if (anc == child_id) return false;
            anc = (self.getConst(anc) orelse break).parent;
        }
        if (child.parent != invalid_node) _ = self.removeChild(child.parent, child_id);
        const parent = self.get(parent_id) orelse return false;
        for (parent.children.items) |existing| {
            if (existing == child_id) return false;
        }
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
        for (parent.children.items) |cid| if (self.get(cid)) |c| {
            c.parent = invalid_node;
        };
        parent.children.clearRetainingCapacity();
        self.dirty = true;
        return true;
    }

    pub fn clearAndDestroyChildren(self: *Tree, parent_id: NodeId) bool {
        _ = self.get(parent_id) orelse return false;
        while (self.nodes.items[parent_id - 1].children.pop()) |cid| {
            if (cid != invalid_node and cid <= self.nodes.items.len) {
                self.nodes.items[cid - 1].parent = invalid_node;
                self.destroySubtree(cid);
            }
        }
        self.dirty = true;
        return true;
    }

    pub fn destroySubtree(self: *Tree, id: NodeId) void {
        const node = self.get(id) orelse return;
        if (node.parent != invalid_node) _ = self.removeChild(node.parent, id);
        if (self.root == id) self.root = invalid_node;
        if (self.hovered_node == id) self.hovered_node = invalid_node;
        if (self.active_node == id) self.active_node = invalid_node;
        if (self.focused_node == id) self.focused_node = invalid_node;
        while (self.nodes.items[id - 1].children.pop()) |cid| {
            self.nodes.items[cid - 1].parent = invalid_node;
            self.destroySubtree(cid);
        }
        self.nodes.items[id - 1].media_rgba.deinit(self.allocator);
        self.nodes.items[id - 1].media_rgba = .empty;
        self.nodes.items[id - 1].media_w = 0;
        self.nodes.items[id - 1].media_h = 0;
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
        while (n.cursor_pos > 0 and n.cursor_pos < n.text.items.len and (n.text.items[n.cursor_pos] & 0xC0) == 0x80) : (n.cursor_pos -= 1) {}
        n.sel_anchor = @min(n.sel_anchor, n.text.items.len);
        while (n.sel_anchor > 0 and n.sel_anchor < n.text.items.len and (n.text.items[n.sel_anchor] & 0xC0) == 0x80) : (n.sel_anchor -= 1) {}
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

    pub fn setTestId(self: *Tree, id: NodeId, value: []const u8) !bool {
        const n = self.get(id) orelse return false;
        n.test_id.clearRetainingCapacity();
        try n.test_id.appendSlice(self.allocator, value);
        return true;
    }

    pub fn setSvg(self: *Tree, id: NodeId, svg_xml: []const u8) !bool {
        const n = self.get(id) orelse return false;
        n.svg_data.clearRetainingCapacity();
        try n.svg_data.appendSlice(self.allocator, svg_xml);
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

    /// Returns true if the logical point sits over a frameless window drag region
    /// and NOT over an interactive child control (button, input, menu, etc.).
    pub fn isDragPoint(self: *const Tree, lx: f32, ly: f32) bool {
        var cur = self.hitTest(lx, ly);
        var depth: usize = 0;
        while (cur != invalid_node and depth < 32) : (depth += 1) {
            const n = self.getConst(cur) orelse break;
            if (n.isInteractive()) return false;
            if (n.window_drag) return true;
            cur = n.parent;
        }
        return false;
    }

    pub fn sortOverlaysByZ(self: *const Tree, overlays: []NodeId) void {
        var i: usize = 1;
        while (i < overlays.len) : (i += 1) {
            const key_id = overlays[i];
            const key_z = if (self.getConst(key_id)) |n| n.computed.z_index else 0;
            var j: usize = i;
            while (j > 0) : (j -= 1) {
                const prev_z = if (self.getConst(overlays[j - 1])) |n| n.computed.z_index else 0;
                if (prev_z <= key_z) break;
                overlays[j] = overlays[j - 1];
            }
            overlays[j] = key_id;
        }
    }

    pub fn hitTest(self: *const Tree, px: f32, py: f32) NodeId {
        if (self.root == invalid_node) return invalid_node;
        var overlays: [32]NodeId = undefined;
        var ov_count: usize = 0;
        self.collectOverlays(self.root, &overlays, &ov_count);
        self.sortOverlaysByZ(overlays[0..ov_count]);
        var oi: usize = ov_count;
        while (oi > 0) {
            oi -= 1;
            const hit = self.hitTestSubtree(overlays[oi], px, py, true);
            if (hit != invalid_node) return hit;
        }
        return self.hitTestSubtree(self.root, px, py, false);
    }

    pub fn collectOverlays(self: *const Tree, id: NodeId, out: *[32]NodeId, count: *usize) void {
        const n = self.getConst(id) orelse return;
        if (n.computed.display == .none) return;
        if (n.computed.z_index > 0 and count.* < out.len) {
            out[count.*] = id;
            count.* += 1;
            return;
        }
        for (n.children.items) |cid| self.collectOverlays(cid, out, count);
    }

    fn hitTestSubtree(self: *const Tree, id: NodeId, px: f32, py: f32, inside_overlay: bool) NodeId {
        const node = self.getConst(id) orelse return invalid_node;
        if (node.computed.display == .none) return invalid_node;
        if (!inside_overlay and node.computed.z_index > 0) return invalid_node;
        if (!node.rect.contains(px, py)) return invalid_node;
        var i: usize = node.children.items.len;
        while (i > 0) {
            i -= 1;
            const hit = self.hitTestSubtree(node.children.items[i], px, py, inside_overlay);
            if (hit != invalid_node) return hit;
        }
        return id;
    }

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

    pub fn setHoverChain(self: *Tree, hit: NodeId) void {
        var p_cur = self.hovered_node;
        var p_d: usize = 0;
        while (p_cur != invalid_node and p_d < 32) : (p_d += 1) {
            const pn = self.get(p_cur) orelse break;
            pn.hovered = false;
            p_cur = pn.parent;
        }
        self.hovered_node = hit;
        var n_cur = hit;
        var n_d: usize = 0;
        while (n_cur != invalid_node and n_d < 32) : (n_d += 1) {
            const nn = self.get(n_cur) orelse break;
            if (!nn.disabled) nn.hovered = true;
            n_cur = nn.parent;
        }
    }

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
