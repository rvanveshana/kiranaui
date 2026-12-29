//! CSS Style model, enums, edges, shadows, and CSS custom-property lookup.

const Color = @import("color.zig").Color;

pub const Display = enum { flex, grid, block, none };
pub const Position = enum { relative, absolute };
pub const FlexDirection = enum { row, column };
pub const FlexWrap = enum { nowrap, wrap };
pub const JustifyContent = enum { start, center, end, space_between, space_around };
pub const AlignItems = enum { start, center, end, stretch };
pub const AlignSelf = enum { auto, start, center, end, stretch };
pub const TextAlign = enum { left, center, right };
pub const Overflow = enum { visible, hidden, scroll };
pub const WhiteSpace = enum { nowrap, normal };
pub const TextOverflow = enum { clip, ellipsis };

pub const Edges = struct {
    top: f32 = 0,
    right: f32 = 0,
    bottom: f32 = 0,
    left: f32 = 0,

    pub fn all(v: f32) Edges {
        return .{ .top = v, .right = v, .bottom = v, .left = v };
    }
    pub fn symmetric(vert: f32, horiz: f32) Edges {
        return .{ .top = vert, .right = horiz, .bottom = vert, .left = horiz };
    }
};

pub const BoxShadow = struct {
    offset_x: f32 = 0,
    offset_y: f32 = 0,
    blur: f32 = 0,
    color: Color = Color.transparent,
};

pub const Style = struct {
    display: Display = .flex,
    position: Position = .relative,
    top: ?f32 = null,
    right: ?f32 = null,
    bottom: ?f32 = null,
    left: ?f32 = null,
    z_index: i32 = 0,
    flex_direction: FlexDirection = .column,
    flex_wrap: FlexWrap = .nowrap,
    justify_content: JustifyContent = .start,
    align_items: AlignItems = .stretch,
    align_self: AlignSelf = .auto,
    overflow: Overflow = .visible,
    grid_columns: u16 = 0,
    gap: f32 = 0,
    padding: Edges = .{},
    margin: Edges = .{},
    width: ?f32 = null,
    height: ?f32 = null,
    width_pct: ?f32 = null,
    height_pct: ?f32 = null,
    min_width: f32 = 0,
    min_height: f32 = 0,
    max_width: ?f32 = null,
    max_height: ?f32 = null,
    flex_grow: f32 = 0,
    flex_shrink: f32 = 1,
    background: Color = Color.transparent,
    gradient_end: ?Color = null,
    color: Color = Color.rgba(244, 244, 245, 255),
    accent_color: Color = Color.rgba(99, 102, 241, 255),
    placeholder_color: Color = Color.rgba(148, 163, 184, 255),
    border_width: f32 = 0,
    border_color: Color = Color.transparent,
    border_bottom_width: f32 = 0,
    border_bottom_color: Color = Color.transparent,
    border_right_width: f32 = 0,
    border_right_color: Color = Color.transparent,
    border_radius: f32 = 0,
    shadow: BoxShadow = .{},
    font_size: f32 = 15,
    font_bold: bool = false,
    font_family: []const u8 = "",
    text_align: TextAlign = .left,
    white_space: WhiteSpace = .nowrap,
    text_overflow: TextOverflow = .clip,
    opacity: f32 = 1.0,
};

pub const VarLookup = struct {
    ctx: *const anyopaque,
    getFn: *const fn (*const anyopaque, []const u8) ?[]const u8,

    pub fn get(self: VarLookup, name: []const u8) ?[]const u8 {
        return self.getFn(self.ctx, name);
    }
};

pub const applyCss = @import("css_parser.zig").applyCss;
