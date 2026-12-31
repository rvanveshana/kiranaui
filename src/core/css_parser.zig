//! Modern CSS declaration parser supporting Flexbox, Grid, positioning, z-index,
//! borders, gradients, shadows, typography, wrapping, ellipsis, and `var(--token)` resolution.

const std = @import("std");
const Color = @import("color.zig").Color;
const style_mod = @import("style.zig");
const Style = style_mod.Style;
const Edges = style_mod.Edges;
const VarLookup = style_mod.VarLookup;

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

fn nextParenToken(s: []const u8, pos: *usize) ?[]const u8 {
    while (pos.* < s.len and (s[pos.*] == ' ' or s[pos.*] == '\t')) pos.* += 1;
    if (pos.* >= s.len) return null;
    const start = pos.*;
    var depth: usize = 0;
    while (pos.* < s.len) : (pos.* += 1) {
        const ch = s[pos.*];
        if (ch == '(') {
            depth += 1;
        } else if (ch == ')' and depth > 0) {
            depth -= 1;
        } else if (depth == 0 and (ch == ' ' or ch == '\t')) {
            break;
        }
    }
    return s[start..pos.*];
}

fn nextParenCommaSegment(s: []const u8, pos: *usize) ?[]const u8 {
    if (pos.* > s.len) return null;
    if (pos.* == s.len) return null;
    const start = pos.*;
    var depth: usize = 0;
    while (pos.* < s.len) : (pos.* += 1) {
        const ch = s[pos.*];
        if (ch == '(') {
            depth += 1;
        } else if (ch == ')' and depth > 0) {
            depth -= 1;
        } else if (depth == 0 and ch == ',') {
            const seg = s[start..pos.*];
            pos.* += 1;
            return seg;
        }
    }
    return s[start..pos.*];
}

fn parseBorderShorthand(val: []const u8, vars: ?VarLookup, out_w: *f32, out_c: *Color) void {
    var pos: usize = 0;
    while (nextParenToken(val, &pos)) |tok| {
        const resolved = resolveVar(tok, vars);
        if (Color.parseCss(resolved)) |c| {
            out_c.* = c;
        } else if (parsePx(resolved)) |w| {
            out_w.* = w;
        }
    }
}

fn applyDeclaration(style: *Style, prop: []const u8, val: []const u8, vars: ?VarLookup) void {
    if (std.ascii.eqlIgnoreCase(prop, "display")) {
        if (std.ascii.eqlIgnoreCase(val, "flex")) style.display = .flex else if (std.ascii.eqlIgnoreCase(val, "grid")) style.display = .grid else if (std.ascii.eqlIgnoreCase(val, "block")) style.display = .block else if (std.ascii.eqlIgnoreCase(val, "none")) style.display = .none;
    } else if (std.ascii.eqlIgnoreCase(prop, "position")) {
        style.position = if (std.ascii.eqlIgnoreCase(val, "absolute") or std.ascii.eqlIgnoreCase(val, "fixed")) .absolute else .relative;
    } else if (std.ascii.eqlIgnoreCase(prop, "top")) {
        if (parsePx(val)) |v| style.top = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "right")) {
        if (parsePx(val)) |v| style.right = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "bottom")) {
        if (parsePx(val)) |v| style.bottom = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "left")) {
        if (parsePx(val)) |v| style.left = v;
    } else if (std.ascii.eqlIgnoreCase(prop, "z-index")) {
        if (std.fmt.parseInt(i32, val, 10)) |v| style.z_index = v else |_| {}
    } else if (std.ascii.eqlIgnoreCase(prop, "flex-direction")) {
        if (std.ascii.eqlIgnoreCase(val, "row")) style.flex_direction = .row else if (std.ascii.eqlIgnoreCase(val, "column")) style.flex_direction = .column;
    } else if (std.ascii.eqlIgnoreCase(prop, "flex-wrap")) {
        style.flex_wrap = if (std.ascii.eqlIgnoreCase(val, "wrap")) .wrap else .nowrap;
    } else if (std.ascii.eqlIgnoreCase(prop, "justify-content")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.justify_content = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.justify_content = .end else if (std.ascii.eqlIgnoreCase(val, "space-between")) style.justify_content = .space_between else if (std.ascii.eqlIgnoreCase(val, "space-around")) style.justify_content = .space_around else style.justify_content = .start;
    } else if (std.ascii.eqlIgnoreCase(prop, "align-items")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.align_items = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.align_items = .end else if (std.ascii.eqlIgnoreCase(val, "stretch")) style.align_items = .stretch else style.align_items = .start;
    } else if (std.ascii.eqlIgnoreCase(prop, "align-self")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.align_self = .center else if (std.ascii.eqlIgnoreCase(val, "flex-end") or std.ascii.eqlIgnoreCase(val, "end")) style.align_self = .end else if (std.ascii.eqlIgnoreCase(val, "stretch")) style.align_self = .stretch else if (std.ascii.eqlIgnoreCase(val, "flex-start") or std.ascii.eqlIgnoreCase(val, "start")) style.align_self = .start else style.align_self = .auto;
    } else if (std.ascii.eqlIgnoreCase(prop, "overflow") or std.ascii.eqlIgnoreCase(prop, "overflow-y")) {
        if (std.ascii.eqlIgnoreCase(val, "scroll") or std.ascii.eqlIgnoreCase(val, "auto")) style.overflow = .scroll else if (std.ascii.eqlIgnoreCase(val, "hidden")) style.overflow = .hidden else style.overflow = .visible;
    } else if (std.ascii.eqlIgnoreCase(prop, "grid-template-columns") or std.ascii.eqlIgnoreCase(prop, "grid-columns")) {
        if (val.len > 8 and std.ascii.startsWithIgnoreCase(val, "repeat(") and val[val.len - 1] == ')') {
            const inner = std.mem.trim(u8, val[7 .. val.len - 1], " \t");
            const comma = std.mem.indexOfScalar(u8, inner, ',') orelse inner.len;
            const n_str = std.mem.trim(u8, inner[0..comma], " \t");
            if (std.fmt.parseInt(u16, n_str, 10)) |cols| {
                if (cols > 0) style.grid_columns = cols;
            } else |_| {}
        } else if (std.fmt.parseInt(u16, val, 10)) |cols| {
            if (cols > 0) style.grid_columns = cols;
        } else |_| {
            var count: u16 = 0;
            var pos: usize = 0;
            while (nextParenToken(val, &pos) != null) count += 1;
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
            const inner = val[16 .. val.len - 1];
            var pos: usize = 0;
            var c1: ?Color = null;
            var c2: ?Color = null;
            while (nextParenCommaSegment(inner, &pos)) |seg| {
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
        parseBorderShorthand(val, vars, &style.border_width, &style.border_color);
    } else if (std.ascii.eqlIgnoreCase(prop, "border-bottom")) {
        parseBorderShorthand(val, vars, &style.border_bottom_width, &style.border_bottom_color);
    } else if (std.ascii.eqlIgnoreCase(prop, "border-right")) {
        parseBorderShorthand(val, vars, &style.border_right_width, &style.border_right_color);
    } else if (std.ascii.eqlIgnoreCase(prop, "box-shadow")) {
        var nums: [3]f32 = .{ 0, 0, 0 };
        var ncount: usize = 0;
        var pos: usize = 0;
        while (nextParenToken(val, &pos)) |tok| {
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
    } else if (std.ascii.eqlIgnoreCase(prop, "font-family")) {
        style.font_family = std.mem.trim(u8, val, " \t\"'");
    } else if (std.ascii.eqlIgnoreCase(prop, "text-align")) {
        if (std.ascii.eqlIgnoreCase(val, "center")) style.text_align = .center else if (std.ascii.eqlIgnoreCase(val, "right")) style.text_align = .right else style.text_align = .left;
    } else if (std.ascii.eqlIgnoreCase(prop, "white-space")) {
        style.white_space = if (std.ascii.eqlIgnoreCase(val, "normal") or std.ascii.eqlIgnoreCase(val, "wrap")) .normal else .nowrap;
    } else if (std.ascii.eqlIgnoreCase(prop, "text-overflow")) {
        style.text_overflow = if (std.ascii.eqlIgnoreCase(val, "ellipsis")) .ellipsis else .clip;
    } else if (std.ascii.eqlIgnoreCase(prop, "opacity")) {
        if (std.fmt.parseFloat(f32, val)) |v| style.opacity = std.math.clamp(v, 0.0, 1.0) else |_| {}
    }
}
