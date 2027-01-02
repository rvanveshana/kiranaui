//! Retained UI Scene Node definition, kinds, events, flags, and CSS default style resolver.

const std = @import("std");
const style_mod = @import("style.zig");
const Style = style_mod.Style;
const VarLookup = style_mod.VarLookup;
const Color = @import("color.zig").Color;
const Rect = @import("../graphics/surface.zig").Rect;
const CursorKind = @import("../platform/platform.zig").CursorKind;

pub const NodeId = u64;
pub const invalid_node: NodeId = 0;

pub const slot_bits: u6 = 24;
pub const slot_mask: u64 = (@as(u64, 1) << slot_bits) - 1;
pub const gen_mask: u32 = 0x3FFFFF; // 22-bit generation -> total 46 bits (fits 48-bit VM signed ints)

pub inline fn makeNodeId(slot_1based: usize, gen: u32) NodeId {
    return (@as(u64, gen & gen_mask) << slot_bits) | (@as(u64, @intCast(slot_1based)) & slot_mask);
}

pub inline fn slotNumber(id: NodeId) usize {
    return @intCast(id & slot_mask);
}

pub inline fn slotIndex(id: NodeId) usize {
    const n = slotNumber(id);
    return if (n == 0) 0 else n - 1;
}

pub inline fn nodeGeneration(id: NodeId) u32 {
    return @intCast((id >> slot_bits) & gen_mask);
}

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
    textarea = 9,
    radio = 10,
    svg = 11,
    canvas = 12,
    image = 13,
    video = 14,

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
            9 => .textarea,
            10 => .radio,
            11 => .svg,
            12 => .canvas,
            13 => .image,
            14 => .video,
            else => .box,
        };
    }

    pub fn isFocusable(self: NodeKind) bool {
        return switch (self) {
            .button, .input, .textarea, .checkbox, .radio, .slider, .toggle => true,
            else => false,
        };
    }

    pub fn cursorFor(self: NodeKind, has_click: bool) CursorKind {
        return switch (self) {
            .input, .textarea => .ibeam,
            .slider => .size_we,
            .button, .checkbox, .toggle, .radio => .hand,
            else => if (has_click) .hand else .arrow,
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
    context_menu = 8,
};

pub const StyleSlot = enum { base, hover, active, focus };

pub const Node = struct {
    id: NodeId,
    generation: u32 = 0,
    alive: bool = true,
    style_dirty: bool = true,
    kind: NodeKind,
    parent: NodeId = invalid_node,
    children: std.ArrayListUnmanaged(NodeId) = .empty,
    text: std.ArrayListUnmanaged(u8) = .empty,
    placeholder: std.ArrayListUnmanaged(u8) = .empty,
    test_id: std.ArrayListUnmanaged(u8) = .empty,
    svg_data: std.ArrayListUnmanaged(u8) = .empty,
    base_css: std.ArrayListUnmanaged(u8) = .empty,
    hover_css: std.ArrayListUnmanaged(u8) = .empty,
    active_css: std.ArrayListUnmanaged(u8) = .empty,
    focus_css: std.ArrayListUnmanaged(u8) = .empty,
    computed: Style = .{},
    rect: Rect = .{},
    prev_rect: Rect = .{},
    hovered: bool = false,
    active: bool = false,
    focused: bool = false,
    disabled: bool = false,
    password: bool = false,
    window_drag: bool = false,
    cursor_pos: usize = 0,
    sel_anchor: usize = 0,
    value: i64 = 0,
    min_value: i64 = 0,
    max_value: i64 = 100,
    scroll_y: f32 = 0,
    content_h: f32 = 0,
    media_w: u32 = 0,
    media_h: u32 = 0,
    media_zoom: f32 = 1.0,
    media_pan_x: f32 = 0.0,
    media_pan_y: f32 = 0.0,
    drag_start_x: i32 = 0,
    drag_start_y: i32 = 0,
    drag_pan_x: f32 = 0.0,
    drag_pan_y: f32 = 0.0,
    scrolling_thumb: bool = false,
    media_rgba: std.ArrayListUnmanaged(u8) = .empty,
    on_click_cb: i64 = 0,
    on_hover_cb: i64 = 0,
    on_change_cb: i64 = 0,
    on_submit_cb: i64 = 0,
    on_focus_cb: i64 = 0,
    on_blur_cb: i64 = 0,
    on_context_cb: i64 = 0,

    pub fn reset(self: *Node, id: NodeId, kind: NodeKind) void {
        self.id = id;
        self.alive = true;
        self.style_dirty = true;
        self.kind = kind;
        self.parent = invalid_node;
        self.children.clearRetainingCapacity();
        self.text.clearRetainingCapacity();
        self.placeholder.clearRetainingCapacity();
        self.test_id.clearRetainingCapacity();
        self.svg_data.clearRetainingCapacity();
        self.base_css.clearRetainingCapacity();
        self.hover_css.clearRetainingCapacity();
        self.active_css.clearRetainingCapacity();
        self.focus_css.clearRetainingCapacity();
        self.media_rgba.clearRetainingCapacity();
        self.computed = .{};
        self.rect = .{};
        self.prev_rect = .{};
        self.hovered = false;
        self.active = false;
        self.focused = false;
        self.disabled = false;
        self.password = false;
        self.window_drag = false;
        self.cursor_pos = 0;
        self.sel_anchor = 0;
        self.value = 0;
        self.min_value = 0;
        self.max_value = 100;
        self.scroll_y = 0;
        self.content_h = 0;
        self.media_w = 0;
        self.media_h = 0;
        self.media_zoom = 1.0;
        self.media_pan_x = 0.0;
        self.media_pan_y = 0.0;
        self.drag_start_x = 0;
        self.drag_start_y = 0;
        self.drag_pan_x = 0.0;
        self.drag_pan_y = 0.0;
        self.scrolling_thumb = false;
        self.on_click_cb = 0;
        self.on_hover_cb = 0;
        self.on_change_cb = 0;
        self.on_submit_cb = 0;
        self.on_focus_cb = 0;
        self.on_blur_cb = 0;
        self.on_context_cb = 0;
    }

    pub fn deinit(self: *Node, allocator: std.mem.Allocator) void {
        self.children.deinit(allocator);
        self.text.deinit(allocator);
        self.placeholder.deinit(allocator);
        self.test_id.deinit(allocator);
        self.svg_data.deinit(allocator);
        self.base_css.deinit(allocator);
        self.hover_css.deinit(allocator);
        self.active_css.deinit(allocator);
        self.focus_css.deinit(allocator);
        self.media_rgba.deinit(allocator);
    }

    pub fn isInteractive(self: *const Node) bool {
        return self.kind.isFocusable() or self.on_click_cb != 0 or self.on_hover_cb != 0 or self.on_context_cb != 0 or (self.kind == .image and self.on_change_cb != 0);
    }

    pub fn hasSelection(self: *const Node) bool {
        return self.sel_anchor != self.cursor_pos;
    }

    pub fn selStart(self: *const Node) usize {
        return @min(@min(self.sel_anchor, self.cursor_pos), self.text.items.len);
    }

    pub fn selEnd(self: *const Node) usize {
        return @min(@max(self.sel_anchor, self.cursor_pos), self.text.items.len);
    }

    /// Returns visual bounds expanded by any drop shadow so dirty-rect repaints never clip shadows.
    pub fn visualBounds(self: *const Node) Rect {
        const sh = self.computed.shadow;
        if (sh.color.a == 0 or (sh.blur <= 0 and sh.offset_x == 0 and sh.offset_y == 0)) return self.rect;
        const pad = sh.blur * 1.5 + 2.0;
        const x1 = @min(self.rect.x, self.rect.x + sh.offset_x - pad);
        const y1 = @min(self.rect.y, self.rect.y + sh.offset_y - pad);
        const x2 = @max(self.rect.x + self.rect.w, self.rect.x + self.rect.w + sh.offset_x + pad);
        const y2 = @max(self.rect.y + self.rect.h, self.rect.y + self.rect.h + sh.offset_y + pad);
        return .{ .x = x1, .y = y1, .w = @max(0.0, x2 - x1), .h = @max(0.0, y2 - y1) };
    }

    pub fn hasDefaultInteractiveStyle(self: *const Node) bool {
        return self.kind == .button or self.on_click_cb != 0;
    }

    fn shiftColor(c: Color, delta: i16) Color {
        if (c.a == 0) {
            return if (delta > 0) Color.rgba(255, 255, 255, 26) else Color.rgba(255, 255, 255, 14);
        }
        const r: u8 = @intCast(@max(0, @min(255, @as(i16, c.r) + delta)));
        const g: u8 = @intCast(@max(0, @min(255, @as(i16, c.g) + delta)));
        const b: u8 = @intCast(@max(0, @min(255, @as(i16, c.b) + delta)));
        return Color.rgba(r, g, b, c.a);
    }

    pub fn recomputeStyle(self: *Node, vars: ?VarLookup) void {
        if (!self.alive or !self.style_dirty) return;
        self.style_dirty = false;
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
                st.padding = style_mod.Edges.symmetric(9, 16);
                st.border_radius = 8;
            },
            .input => {
                st.padding = style_mod.Edges.symmetric(8, 12);
                st.border_radius = 8;
                st.border_width = 1;
                st.border_color = Color.rgba(63, 63, 70, 255);
                st.min_height = 38;
            },
            .textarea => {
                st.padding = style_mod.Edges.all(10);
                st.border_radius = 8;
                st.border_width = 1;
                st.border_color = Color.rgba(63, 63, 70, 255);
                st.min_height = 88;
                st.white_space = .normal;
            },
            .checkbox, .radio => {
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
            .scroll => st.overflow = .scroll,
            .svg => {
                st.width = 20;
                st.height = 20;
            },
            .canvas, .image, .video => {
                st.min_width = 80;
                st.min_height = 60;
            },
            else => {},
        }
        if (self.base_css.items.len > 0) style_mod.applyCss(&st, self.base_css.items, vars);
        if (self.hovered and !self.disabled) {
            if (self.hover_css.items.len > 0) {
                style_mod.applyCss(&st, self.hover_css.items, vars);
            } else if (self.hasDefaultInteractiveStyle()) {
                st.background = shiftColor(st.background, 20);
                if (st.border_width > 0) {
                    st.border_color = st.accent_color;
                } else {
                    st.border_width = 1;
                    st.border_color = Color.rgba(st.accent_color.r, st.accent_color.g, st.accent_color.b, 150);
                }
            }
        }
        if (self.focused and !self.disabled) {
            if (self.focus_css.items.len > 0) {
                style_mod.applyCss(&st, self.focus_css.items, vars);
            } else if (self.kind == .input or self.kind == .textarea) {
                st.border_color = st.accent_color;
                st.border_width = @max(st.border_width, 2);
            }
        }
        if (self.active and !self.disabled) {
            if (self.active_css.items.len > 0) {
                style_mod.applyCss(&st, self.active_css.items, vars);
            } else if (self.hasDefaultInteractiveStyle()) {
                st.background = shiftColor(st.background, -18);
                st.opacity *= 0.90;
            }
        }
        if (self.disabled) st.opacity *= 0.45;
        self.computed = st;
    }
};
