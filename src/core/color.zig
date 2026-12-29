//! OS-independent RGBA color representation, CSS color parser, and Porter-Duff alpha blending.

const std = @import("std");

pub const Color = struct {
    r: u8 = 0,
    g: u8 = 0,
    b: u8 = 0,
    a: u8 = 0,

    pub const transparent = Color{ .r = 0, .g = 0, .b = 0, .a = 0 };
    pub const black = Color{ .r = 0, .g = 0, .b = 0, .a = 255 };
    pub const white = Color{ .r = 255, .g = 255, .b = 255, .a = 255 };

    pub fn rgba(r: u8, g: u8, b: u8, a: u8) Color {
        return .{ .r = r, .g = g, .b = b, .a = a };
    }

    pub fn withOpacity(self: Color, opacity: f32) Color {
        const clamped = std.math.clamp(opacity, 0.0, 1.0);
        const na: u8 = @intFromFloat(@as(f32, @floatFromInt(self.a)) * clamped);
        return .{ .r = self.r, .g = self.g, .b = self.b, .a = na };
    }

    pub fn lerp(a_col: Color, b_col: Color, t_raw: f32) Color {
        const t = std.math.clamp(t_raw, 0.0, 1.0);
        const inv = 1.0 - t;
        return .{
            .r = @intFromFloat(@as(f32, @floatFromInt(a_col.r)) * inv + @as(f32, @floatFromInt(b_col.r)) * t),
            .g = @intFromFloat(@as(f32, @floatFromInt(a_col.g)) * inv + @as(f32, @floatFromInt(b_col.g)) * t),
            .b = @intFromFloat(@as(f32, @floatFromInt(a_col.b)) * inv + @as(f32, @floatFromInt(b_col.b)) * t),
            .a = @intFromFloat(@as(f32, @floatFromInt(a_col.a)) * inv + @as(f32, @floatFromInt(b_col.a)) * t),
        };
    }

    pub fn blendOver(src: Color, dst: Color) Color {
        if (src.a == 0) return dst;
        if (src.a == 255) return src;
        const sa: u32 = src.a;
        const inv: u32 = 255 - sa;
        return .{
            .r = @intCast((@as(u32, src.r) * sa + @as(u32, dst.r) * inv) / 255),
            .g = @intCast((@as(u32, src.g) * sa + @as(u32, dst.g) * inv) / 255),
            .b = @intCast((@as(u32, src.b) * sa + @as(u32, dst.b) * inv) / 255),
            .a = @intCast(@min(255, sa + (@as(u32, dst.a) * inv) / 255)),
        };
    }

    pub fn parseCss(raw: []const u8) ?Color {
        const s = std.mem.trim(u8, raw, " \t\r\n");
        if (s.len == 0) return null;
        if (s[0] == '#') return parseHex(s[1..]);
        if (std.mem.startsWith(u8, s, "rgba(") and s[s.len - 1] == ')') return parseRgbFunc(s[5 .. s.len - 1], true);
        if (std.mem.startsWith(u8, s, "rgb(") and s[s.len - 1] == ')') return parseRgbFunc(s[4 .. s.len - 1], false);
        return parseNamed(s);
    }

    fn parseHex(hex: []const u8) ?Color {
        if (hex.len == 3) {
            const r = hexDigit(hex[0]) orelse return null;
            const g = hexDigit(hex[1]) orelse return null;
            const b = hexDigit(hex[2]) orelse return null;
            return .{ .r = r * 17, .g = g * 17, .b = b * 17, .a = 255 };
        }
        if (hex.len == 6 or hex.len == 8) {
            const r = std.fmt.parseInt(u8, hex[0..2], 16) catch return null;
            const g = std.fmt.parseInt(u8, hex[2..4], 16) catch return null;
            const b = std.fmt.parseInt(u8, hex[4..6], 16) catch return null;
            const a = if (hex.len == 8) (std.fmt.parseInt(u8, hex[6..8], 16) catch return null) else 255;
            return .{ .r = r, .g = g, .b = b, .a = a };
        }
        return null;
    }

    fn hexDigit(ch: u8) ?u8 {
        return switch (ch) {
            '0'...'9' => ch - '0',
            'a'...'f' => ch - 'a' + 10,
            'A'...'F' => ch - 'A' + 10,
            else => null,
        };
    }

    fn parseRgbFunc(inner: []const u8, has_alpha: bool) ?Color {
        var it = std.mem.splitScalar(u8, inner, ',');
        const rs = std.mem.trim(u8, it.next() orelse return null, " \t");
        const gs = std.mem.trim(u8, it.next() orelse return null, " \t");
        const bs = std.mem.trim(u8, it.next() orelse return null, " \t");
        const r = std.fmt.parseInt(u8, rs, 10) catch return null;
        const g = std.fmt.parseInt(u8, gs, 10) catch return null;
        const b = std.fmt.parseInt(u8, bs, 10) catch return null;
        var a: u8 = 255;
        if (has_alpha) {
            const as = std.mem.trim(u8, it.next() orelse return null, " \t");
            const af = std.fmt.parseFloat(f32, as) catch return null;
            a = if (af <= 1.0) @intFromFloat(std.math.clamp(af, 0.0, 1.0) * 255.0) else @intFromFloat(std.math.clamp(af, 0.0, 255.0));
        }
        return .{ .r = r, .g = g, .b = b, .a = a };
    }

    fn parseNamed(name: []const u8) ?Color {
        const Entry = struct { k: []const u8, c: Color };
        const table = [_]Entry{
            .{ .k = "transparent", .c = Color.transparent },
            .{ .k = "black", .c = Color.rgba(0, 0, 0, 255) },
            .{ .k = "white", .c = Color.rgba(255, 255, 255, 255) },
            .{ .k = "red", .c = Color.rgba(239, 68, 68, 255) },
            .{ .k = "crimson", .c = Color.rgba(220, 38, 38, 255) },
            .{ .k = "green", .c = Color.rgba(34, 197, 94, 255) },
            .{ .k = "emerald", .c = Color.rgba(16, 185, 129, 255) },
            .{ .k = "blue", .c = Color.rgba(59, 130, 246, 255) },
            .{ .k = "indigo", .c = Color.rgba(99, 102, 241, 255) },
            .{ .k = "amber", .c = Color.rgba(245, 158, 11, 255) },
            .{ .k = "slate", .c = Color.rgba(100, 116, 139, 255) },
            .{ .k = "gray", .c = Color.rgba(113, 113, 122, 255) },
            .{ .k = "zinc", .c = Color.rgba(39, 39, 42, 255) },
        };
        for (table) |e| {
            if (std.ascii.eqlIgnoreCase(name, e.k)) return e.c;
        }
        return null;
    }
};
