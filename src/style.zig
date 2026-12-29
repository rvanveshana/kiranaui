//! Modern CSS-like Style model, CSS declaration parser, CSS variables (`var(--name)`),
//! and pseudo-state style overlays (`:hover`, `:active`, `:focus`).

const std = @import("std");
const Color = @import("color.zig").Color;

pub const Display = enum { flex, grid, block, none };
pub const FlexDirection = enum { row, column };
pub const FlexWrap = enum { nowrap, wrap };
pub const JustifyContent = enum { start, center, end, space_between, space_around };
pub const AlignItems = enum { start, center, end, stretch };
pub const AlignSelf = enum { auto, start, center, end, stretch };
pub const TextAlign = enum { left, center, right };
pub const Overflow = enum { visible, hidden, scroll };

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
    accent_color: Color = Color.rgba(59, 130, 246, 255),
    placeholder_color: Color = Color.rgba(148, 163, 184, 255),
    border_width: f32 = 0,
    border_color: Color = Color.transparent,
    border_bottom_width: f32 = 0,
    border_bottom_color: Color = Color.transparent,
    border_radius: f32 = 0,
    shadow: BoxShadow = .{},
    font_size: f32 = 16,
    font_bold: bool = false,
    text_align: TextAlign = .left,
    opacity: f32 = 1.0,
};

pub const VarLookup = struct {
    ctx: *const anyopaque,
    getFn: *const fn (*const anyopaque, []const u8) ?[]const u8,

    pub fn get(self: VarLookup, name: []const u8) ?[]const u8 {
        return self.getFn(self.ctx, name);
    }
};

/// Parses semicolon-separated CSS declarations into `style`, resolving `var(--token)` via `vars`.
pub fn applyCss(style: *Style, css: []const u8, vars: ?VarLookup) void {
    var decls = std.mem.splitScalar(u8, css, ';');
    while (decls.next()) |raw_decl| {
        const decl = std.mem.trim(u8, raw_decl, " \t\r\n");
        if (decl.len == 0) continue;
        const colon = std.mem.indexOfScalar(u8, decl, ':') orelse continue;
        const prop = std.mem.trim(u8, decl[0..colon], " \t\r\n");
        const val_raw = std.mem.trim(u8, decl[colon + 1 ..], " \t\r\n");
        const val = resolveVar(val_raw, vars);
        applyDeclaration(style, prop, val, vars);
    }
}

fn resolveVar(raw: []const u8, vars: ?VarLookup) []const u8 {
    if (vars) |lookup| {
        if (std.mem.startsWith(u8, raw, "var(") and raw.len > 5 and raw[raw.len - 1] == ')') {
            const inner = std.mem.trim(u8, raw[4 .. raw.len - 1], " \t");
            if (std.mem.indexOfScalar(u8, inner, ',')) |comma| {
                const name = std.mem.trim(u8, inner[0..comma], " \t");
                const fallback = std.mem.trim(u8, inner[comma + 1 ..], " \t");
                return lookup.get(name) orelse fallback;
            }
            return lookup.get(inner) orelse raw;
        }
    }
    return raw;
}

fn parsePx(raw: []const u8) ?f32 {
    const s = std.mem.trim(u8, raw, " \t");
    if (s.len == 0) return null;
    const num = if (std.mem.endsWith(u8, s, "px")) s[0 .. s.len - 2] else s;
    return std.fmt.parseFloat(f32, num) catch null;
}

fn parsePct(raw: []const u8) ?f32 {
    const s = std.mem.trim(u8, raw, " \t");
    if (s.len > 1 and s[s.len - 1] == '%') {
        return std.fmt.parseFloat(f32, s[0 .. s.len - 1]) catch null;
    }
    return null;
}

fn parseEdges(raw: []const u8) ?Edges {
    var parts: [4]f32 = .{ 0, 0, 0, 0 };
    var count: usize = 0;
    var it = std.mem.tokenizeAny(u8, raw, " \t");
    while (it.next()) |tok| {
        if (count >= 4) break;
        parts[count] = parsePx(tok) orelse return null;
        count += 1;
    }
    return switch (count) {
        1 => Edges.all(parts[0]),
        2 => Edges.symmetric(parts[0], parts[1]),
        4 => .{ .top = parts[0], .right = parts[1], .bottom = parts[2], .left = parts[3] },
        else => null,
    };
}

fn applyDeclaration(style: *Style, prop: []const u8, val: []const u8, vars: ?VarLookup) void {
    if (std.ascii.eqlIgnoreCase(prop, "display")) {
        if (std.ascii.eqlIgnoreCase(val, "flex")) style.display = .flex else if (std.ascii.eqlIgnoreCase(val, "grid")) style.display = .grid else if (std.ascii.eqlIgnoreCase(val, "block")) style.display = .block else if (std.ascii.eqlIgnoreCase(val, "none")) style.display = .none;
    } else if (std.ascii.eqlIgnoreCase(prop, "flex-direction")) {
        if (std.ascii.eqlIgnoreCase(val, "row")) style.flex_direction = .row else if (std.ascii.eqlIgnoreCase(val, "column")) style.flex_direction = .column;
    } else if (std.ascii.eqlIgnoreCase(prop, "flex-wrap")) {
        if (std.ascii.eqlIgnoreCase(val, "wrap")) style.flex_wrap = .wrap else style.flex_wrap = .nowrap;
    } else if (std.ascii.eqlIgnoreCase(prop, "justify-content")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.justify_content = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.justify_content = .end else if (std.ascii.eqlIgnoreCase(val, "space-between")) style.justify_content = .space_between else if (std.ascii.eqlIgnoreCase(val, "space-around")) style.justify_content = .space_around else style.justify_content = .start;
    } else if (std.ascii.eqlIgnoreCase(prop, "align-items")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.align_items = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.align_items = .end else if (std.ascii.eqlIgnoreCase(val, "stretch")) style.align_items = .stretch else style.align_items = .start;
    } else if (std.ascii.eqlIgnoreCase(prop, "align-self")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.align_self = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.align_self = .end else if (std.ascii.eqlIgnoreCase(val, "stretch")) style.align_self = .stretch else if (std.ascii.eqlIgnoreCase(val, "flex-start") or std.ascii.eqlIgnoreCase(val, "start")) style.align_self = .start else style.align_self = .auto;
    } else if (std.ascii.eqlIgnoreCase(prop, "overflow") or std.ascii.eqlIgnoreCase(prop, "overflow-y")) {
        if (std.ascii.eqlIgnoreCase(val, "scroll") or std.ascii.eqlIgnoreCase(val, "auto")) style.overflow = .scroll else if (std.ascii.eqlIgnoreCase(val, "hidden")) style.overflow = .hidden else style.overflow = .visible;
    } else if (std.ascii.eqlIgnoreCase(prop, "grid-template-columns") or std.ascii.eqlIgnoreCase(prop, "grid-columns")) {
        if (std.fmt.parseInt(u16, val, 10)) |cols| {
            style.grid_columns = cols;
        } else |_| {
            var count: u16 = 0;
            var it = std.mem.tokenizeAny(u8, val, " \t");
            while (it.next() != null) count += 1;
            if (count > 0) style.grid_columns = count;
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "gap")) {
        if (parsePx(val)) |v| style.gap = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "padding")) {
        if (parseEdges(val)) |e| style.padding = e;
    } else if (std.ascii.eqlIgnoreCase(prop, "padding-top")) {
        if (parsePx(val)) |v| style.padding.top = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "padding-right")) {
        if (parsePx(val)) |v| style.padding.right = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "padding-bottom")) {
        if (parsePx(val)) |v| style.padding.bottom = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "padding-left")) {
        if (parsePx(val)) |v| style.padding.left = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "margin")) {
        if (parseEdges(val)) |e| style.margin = e;
    } else if (std.ascii.eqlIgnoreCase(prop, "margin-top")) {
        if (parsePx(val)) |v| style.margin.top = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "margin-right")) {
        if (parsePx(val)) |v| style.margin.right = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "margin-bottom")) {
        if (parsePx(val)) |v| style.margin.bottom = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "margin-left")) {
        if (parsePx(val)) |v| style.margin.left = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "width")) {
        if (parsePct(val)) |p| {
            style.width_pct = p;
            style.width = null;
        } else if (parsePx(val)) |v| {
            style.width = v;
            style.width_pct = null;
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "height")) {
        if (parsePct(val)) |p| {
            style.height_pct = p;
            style.height = null;
        } else if (parsePx(val)) |v| {
            style.height = v;
            style.height_pct = null;
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "min-width")) {
        if (parsePx(val)) |v| style.min_width = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "min-height")) {
        if (parsePx(val)) |v| style.min_height = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "max-width")) {
        if (parsePx(val)) |v| style.max_width = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "max-height")) {
        if (parsePx(val)) |v| style.max_height = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "flex") or std.ascii.eqlIgnoreCase(prop, "flex-grow")) {
        if (std.fmt.parseFloat(f32, val)) |v| style.flex_grow = v else |_| {}
    } else if (std.ascii.eqlIgnoreCase(prop, "flex-shrink")) {
        if (std.fmt.parseFloat(f32, val)) |v| style.flex_shrink = v else |_| {}
    } else if (std.ascii.eqlIgnoreCase(prop, "background") or std.ascii.eqlIgnoreCase(prop, "background-color")) {
        if (std.mem.startsWith(u8, val, "linear-gradient(") and val[val.len - 1] == ')') {
            var it = std.mem.splitScalar(u8, val[16 .. val.len - 1], ',');
            var c1: ?Color = null;
            var c2: ?Color = null;
            while (it.next()) |seg| {
                const col_str = resolveVar(std.mem.trim(u8, seg, " \t"), vars);
                if (Color.parseCss(col_str)) |parsed| {
                    if (c1 == null) c1 = parsed else c2 = parsed;
                }
            }
            if (c1) |start_c| style.background = start_c;
            style.gradient_end = c2;
        } else if (Color.parseCss(val)) |c| {
            style.background = c;
            style.gradient_end = null;
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "color")) {
        if (Color.parseCss(val)) |c| style.color = c;
    } else if (std.ascii.eqlIgnoreCase(prop, "accent-color")) {
        if (Color.parseCss(val)) |c| style.accent_color = c;
    } else if (std.ascii.eqlIgnoreCase(prop, "placeholder-color")) {
        if (Color.parseCss(val)) |c| style.placeholder_color = c;
    } else if (std.ascii.eqlIgnoreCase(prop, "border-radius")) {
        if (parsePx(val)) |v| style.border_radius = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "border-width")) {
        if (parsePx(val)) |v| style.border_width = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "border-color")) {
        if (Color.parseCss(val)) |c| style.border_color = c;
    } else if (std.ascii.eqlIgnoreCase(prop, "border")) {
        var it = std.mem.tokenizeAny(u8, val, " \t");
        while (it.next()) |tok| {
            const resolved = resolveVar(tok, vars);
            if (Color.parseCss(resolved)) |c| {
                style.border_color = c;
            } else if (parsePx(resolved)) |w| {
                style.border_width = w;
            }
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "border-bottom")) {
        var it = std.mem.tokenizeAny(u8, val, " \t");
        while (it.next()) |tok| {
            const resolved = resolveVar(tok, vars);
            if (Color.parseCss(resolved)) |c| {
                style.border_bottom_color = c;
            } else if (parsePx(resolved)) |w| {
                style.border_bottom_width = w;
            }
        }
    } else if (std.ascii.eqlIgnoreCase(prop, "box-shadow")) {
        var nums: [3]f32 = .{ 0, 0, 0 };
        var ncount: usize = 0;
        var it = std.mem.tokenizeAny(u8, val, " \t");
        while (it.next()) |tok| {
            const resolved = resolveVar(tok, vars);
            if (Color.parseCss(resolved)) |c| {
                style.shadow.color = c;
            } else if (ncount < 3) {
                if (parsePx(resolved)) |v| {
                    nums[ncount] = v;
                    ncount += 1;
                }
            }
        }
        style.shadow.offset_x = nums[0];
        style.shadow.offset_y = nums[1];
        style.shadow.blur = nums[2];
    } else if (std.ascii.eqlIgnoreCase(prop, "font-size")) {
        if (parsePx(val)) |v| style.font_size = std.math.clamp(v, 8.0, 96.0);
    } else if (std.ascii.eqlIgnoreCase(prop, "font-weight")) {
        style.font_bold = std.ascii.eqlIgnoreCase(val, "bold") or (std.fmt.parseInt(u16, val, 10) catch 400) >= 600;
    } else if (std.ascii.eqlIgnoreCase(prop, "text-align")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.text_align = .center else if (std.ascii.eqlIgnoreCase(val, "right")) style.text_align = .right else style.text_align = .left;
    } else if (std.ascii.eqlIgnoreCase(prop, "opacity")) {
        if (std.fmt.parseFloat(f32, val)) |v| style.opacity = std.math.clamp(v, 0.0, 1.0) else |_| {}
    }
}
