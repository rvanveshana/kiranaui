//! TrueType/OpenType Font Engine (`stb_truetype`) with embedded Noto Sans Regular & Bold,
//! user-loadable `.ttf`/`.otf` fonts, multi-script Unicode fallback chain, glyph atlas cache,
//! proportional measurement, word wrapping, and automatic ellipsis.

const std = @import("std");
const builtin = @import("builtin");
const Color = @import("../core/color.zig").Color;
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;
const style_mod = @import("../core/style.zig");
const shaper = @import("shaper.zig");

const use_ttf = builtin.os.tag != .freestanding;

extern "c" fn kui_tt_init(data: [*]const u8) ?*anyopaque;
extern "c" fn kui_tt_destroy(handle: ?*anyopaque) void;
extern "c" fn kui_tt_ascent_px(handle: ?*anyopaque, px_height: f32) f32;
extern "c" fn kui_tt_has_glyph(handle: ?*anyopaque, codepoint: c_int) c_int;
extern "c" fn kui_tt_rasterize(handle: ?*anyopaque, codepoint: c_int, px_height: f32, out_w: *c_int, out_h: *c_int, out_xoff: *c_int, out_yoff: *c_int, out_advance: *f32) ?[*]u8;
extern "c" fn kui_tt_rasterize_glyph(handle: ?*anyopaque, glyph_index: c_int, px_height: f32, out_w: *c_int, out_h: *c_int, out_xoff: *c_int, out_yoff: *c_int, out_advance: *f32) ?[*]u8;
extern "c" fn kui_tt_free_bitmap(bmp: ?[*]u8) void;
extern "c" fn kui_io_read_file(path: [*:0]const u8, out_len: *usize) ?[*]u8;
extern "c" fn kui_io_free(ptr: ?*anyopaque) void;

const embedded_noto_regular = @embedFile("noto_regular");
const embedded_noto_bold = @embedFile("noto_bold");

const GlyphKey = struct {
    font_idx: u16,
    codepoint: u21,
    px_size: u16,
    is_gid: bool = false,
};

const CachedGlyph = struct {
    w: i32 = 0,
    h: i32 = 0,
    xoff: i32 = 0,
    yoff: i32 = 0,
    advance: f32 = 0,
    last_used: u64 = 0,
    bitmap: []u8 = &.{},
};

const FontFace = struct {
    name: []u8,
    data: []const u8,
    owned_c_buf: ?[*]u8 = null,
    bold: bool = false,
    handle: ?*anyopaque = null,
    shaper_face: shaper.ShaperFace = .{},
};

pub const FontEngine = struct {
    allocator: std.mem.Allocator,
    faces: std.ArrayListUnmanaged(FontFace) = .empty,
    fallbacks: std.ArrayListUnmanaged(u16) = .empty,
    cache: std.AutoHashMapUnmanaged(GlyphKey, CachedGlyph) = .empty,
    cache_bytes: usize = 0,
    max_cache_bytes: usize = 8 * 1024 * 1024, // 8 MB bounded glyph LRU cache
    cache_tick: u64 = 0,
    default_regular: u16 = 0,
    default_bold: u16 = 0,

    pub fn init(allocator: std.mem.Allocator) FontEngine {
        var eng = FontEngine{ .allocator = allocator };
        if (use_ttf) {
            eng.default_regular = eng.addEmbeddedFont("Noto Sans", embedded_noto_regular, false) catch 0;
            eng.default_bold = eng.addEmbeddedFont("Noto Sans", embedded_noto_bold, true) catch eng.default_regular;
        }
        return eng;
    }

    pub fn deinit(self: *FontEngine) void {
        var it = self.cache.valueIterator();
        while (it.next()) |g| {
            if (g.bitmap.len > 0) self.allocator.free(g.bitmap);
        }
        self.cache.deinit(self.allocator);
        for (self.faces.items) |*f| {
            f.shaper_face.deinit();
            if (use_ttf) {
                kui_tt_destroy(f.handle);
                if (f.owned_c_buf) |buf| kui_io_free(buf);
            }
            self.allocator.free(f.name);
        }
        self.faces.deinit(self.allocator);
        self.fallbacks.deinit(self.allocator);
    }

    pub fn addEmbeddedFont(self: *FontEngine, name: []const u8, data: []const u8, bold: bool) !u16 {
        if (!use_ttf) return 0;
        const h = kui_tt_init(data.ptr) orelse return error.InvalidFont;
        errdefer kui_tt_destroy(h);
        const owned_name = try self.allocator.dupe(u8, name);
        errdefer self.allocator.free(owned_name);
        const idx: u16 = @intCast(self.faces.items.len);
        var sf = shaper.ShaperFace.init(data, bold);
        errdefer sf.deinit();
        try self.faces.append(self.allocator, .{ .name = owned_name, .data = data, .bold = bold, .handle = h, .shaper_face = sf });
        return idx;
    }

    pub fn loadFontFile(self: *FontEngine, name: []const u8, path: []const u8, bold: bool) !u16 {
        if (!use_ttf) return error.UnsupportedPlatform;
        if (path.len >= 1023) return error.NameTooLong;
        var pbuf: [1024]u8 = undefined;
        @memcpy(pbuf[0..path.len], path);
        pbuf[path.len] = 0;
        var len: usize = 0;
        const raw = kui_io_read_file(pbuf[0..path.len :0].ptr, &len) orelse return error.FileNotFound;
        errdefer kui_io_free(raw);
        const h = kui_tt_init(raw) orelse return error.InvalidFont;
        errdefer kui_tt_destroy(h);
        const owned_name = try self.allocator.dupe(u8, name);
        errdefer self.allocator.free(owned_name);
        const idx: u16 = @intCast(self.faces.items.len);
        var sf = shaper.ShaperFace.init(raw[0..len], bold);
        errdefer sf.deinit();
        try self.faces.append(self.allocator, .{ .name = owned_name, .data = raw[0..len], .owned_c_buf = raw, .bold = bold, .handle = h, .shaper_face = sf });
        return idx;
    }

    pub fn setDefaultFont(self: *FontEngine, name: []const u8) bool {
        var found = false;
        for (self.faces.items, 0..) |f, i| {
            if (std.ascii.eqlIgnoreCase(f.name, name)) {
                if (!found) {
                    self.default_regular = @intCast(i);
                    self.default_bold = @intCast(i);
                    found = true;
                }
                if (f.bold) self.default_bold = @intCast(i) else self.default_regular = @intCast(i);
            }
        }
        return found;
    }

    pub fn addFallbackFont(self: *FontEngine, name: []const u8) bool {
        for (self.faces.items, 0..) |f, i| {
            if (std.ascii.eqlIgnoreCase(f.name, name) and !f.bold) {
                self.fallbacks.append(self.allocator, @intCast(i)) catch return false;
                return true;
            }
        }
        return false;
    }

    fn resolvePrimaryFont(self: *const FontEngine, family: []const u8, bold: bool) u16 {
        if (family.len > 0) {
            var it = std.mem.splitScalar(u8, family, ',');
            while (it.next()) |seg| {
                const want = std.mem.trim(u8, seg, " \t\"'");
                var fallback_match: ?u16 = null;
                for (self.faces.items, 0..) |f, i| {
                    if (std.ascii.eqlIgnoreCase(f.name, want)) {
                        if (f.bold == bold) return @intCast(i);
                        if (fallback_match == null) fallback_match = @intCast(i);
                    }
                }
                if (fallback_match) |m| return m;
            }
        }
        return if (bold) self.default_bold else self.default_regular;
    }

    pub fn findGlyphFont(self: *const FontEngine, primary: u16, cp: u21) u16 {
        if (!use_ttf or self.faces.items.len == 0) return primary;
        if (primary < self.faces.items.len and kui_tt_has_glyph(self.faces.items[primary].handle, @intCast(cp)) != 0) return primary;
        for (self.fallbacks.items) |fb| {
            if (fb < self.faces.items.len and kui_tt_has_glyph(self.faces.items[fb].handle, @intCast(cp)) != 0) return fb;
        }
        return primary;
    }

    fn evictOldestGlyphs(self: *FontEngine) void {
        const count = self.cache.count();
        if (count == 0) return;
        const target_remove = @max(@as(usize, 1), count / 4);
        var removed: usize = 0;
        while (removed < target_remove) : (removed += 1) {
            var oldest_key: ?GlyphKey = null;
            var oldest_tick: u64 = std.math.maxInt(u64);
            var it = self.cache.iterator();
            while (it.next()) |e| {
                if (e.value_ptr.last_used < oldest_tick) {
                    oldest_tick = e.value_ptr.last_used;
                    oldest_key = e.key_ptr.*;
                }
            }
            const k = oldest_key orelse break;
            if (self.cache.fetchRemove(k)) |kv| {
                if (kv.value.bitmap.len > 0) {
                    self.cache_bytes -|= kv.value.bitmap.len;
                    self.allocator.free(kv.value.bitmap);
                }
            }
        }
    }

    pub fn getGlyphInternal(self: *FontEngine, font_idx: u16, cp: u21, px_size: u16, is_gid: bool) CachedGlyph {
        if (!use_ttf or font_idx >= self.faces.items.len) {
            return .{ .advance = @as(f32, @floatFromInt(px_size)) * 0.55 };
        }
        self.cache_tick +|= 1;
        const key = GlyphKey{ .font_idx = font_idx, .codepoint = cp, .px_size = px_size, .is_gid = is_gid };
        if (self.cache.getPtr(key)) |hit| {
            hit.last_used = self.cache_tick;
            return hit.*;
        }
        if (self.cache_bytes >= self.max_cache_bytes or self.cache.count() >= 4096) {
            self.evictOldestGlyphs();
        }

        const face = &self.faces.items[font_idx];
        var w: c_int = 0;
        var h: c_int = 0;
        var xoff: c_int = 0;
        var yoff: c_int = 0;
        var adv: f32 = 0;
        const raw_bmp = if (is_gid)
            kui_tt_rasterize_glyph(face.handle, @intCast(cp), @floatFromInt(px_size), &w, &h, &xoff, &yoff, &adv)
        else
            kui_tt_rasterize(face.handle, @intCast(cp), @floatFromInt(px_size), &w, &h, &xoff, &yoff, &adv);
        var entry = CachedGlyph{ .w = w, .h = h, .xoff = xoff, .yoff = yoff, .advance = adv, .last_used = self.cache_tick };
        if (raw_bmp) |bmp| {
            defer kui_tt_free_bitmap(bmp);
            if (w > 0 and h > 0) {
                const len: usize = @intCast(w * h);
                if (self.allocator.alloc(u8, len)) |copy| {
                    @memcpy(copy, bmp[0..len]);
                    entry.bitmap = copy;
                    self.cache_bytes += len;
                } else |_| {}
            }
        }
        self.cache.put(self.allocator, key, entry) catch {};
        return entry;
    }

    fn getGlyph(self: *FontEngine, font_idx: u16, cp: u21, px_size: u16) CachedGlyph {
        return self.getGlyphInternal(font_idx, cp, px_size, false);
    }

    pub fn lineHeight(self: *const FontEngine, font_size: f32) f32 {
        _ = self;
        return @ceil(font_size * 1.32);
    }

    pub fn measureLineWidth(self: *FontEngine, line: []const u8, font_size: f32, bold: bool, family: []const u8) f32 {
        if (line.len == 0) return 0;
        const px: u16 = @intFromFloat(std.math.clamp(@round(font_size), 8.0, 128.0));
        const primary = self.resolvePrimaryFont(family, bold);
        if (shaper.needsComplexShaping(line)) return shaper.measureComplexLine(self, primary, line, px);
        var width: f32 = 0;
        var utf8 = shaper.SafeUtf8Iter{ .bytes = line };
        while (utf8.next()) |cp| {
            width += self.getGlyph(self.findGlyphFont(primary, cp), cp, px).advance;
        }
        return width;
    }

    pub fn measureText(self: *FontEngine, text: []const u8, font_size: f32, bold: bool, family: []const u8, max_w: ?f32) struct { w: f32, h: f32 } {
        if (text.len == 0) return .{ .w = 0, .h = self.lineHeight(font_size) };
        const lh = self.lineHeight(font_size);
        var max_line_w: f32 = 0;
        var lines: usize = 0;
        var raw_lines = std.mem.splitScalar(u8, text, '\n');
        while (raw_lines.next()) |raw_line| {
            if (max_w) |limit| {
                if (limit > 10.0) {
                    var cur_w: f32 = 0;
                    var words = std.mem.splitScalar(u8, raw_line, ' ');
                    const space_w = self.measureLineWidth(" ", font_size, bold, family);
                    var first = true;
                    while (words.next()) |word| {
                        const ww = self.measureLineWidth(word, font_size, bold, family);
                        const add = if (first) ww else (space_w + ww);
                        if (!first and cur_w + add > limit) {
                            max_line_w = @max(max_line_w, cur_w);
                            lines += 1;
                            cur_w = ww;
                        } else {
                            cur_w += add;
                            first = false;
                        }
                    }
                    max_line_w = @max(max_line_w, cur_w);
                    lines += 1;
                    continue;
                }
            }
            const lw = self.measureLineWidth(raw_line, font_size, bold, family);
            max_line_w = @max(max_line_w, lw);
            lines += 1;
        }
        return .{ .w = @ceil(max_line_w), .h = @as(f32, @floatFromInt(@max(@as(usize, 1), lines))) * lh };
    }

    pub fn drawText(
        self: *FontEngine,
        surf: *Surface,
        text: []const u8,
        rect_in: Rect,
        font_size_in: f32,
        bold: bool,
        family: []const u8,
        col: Color,
        align_mode: style_mod.TextAlign,
        wrap: bool,
        ellipsis: bool,
        opacity: f32,
        clip_in: Rect,
        masked: bool,
    ) void {
        if (text.len == 0 or col.a == 0) return;
        const s = surf.scale;
        const font_size = font_size_in * s;
        const rect = surf.scaleRect(rect_in);
        const clip = surf.scaleRect(clip_in);
        const px: u16 = @intFromFloat(std.math.clamp(@round(font_size), 8.0, 256.0));
        const primary = self.resolvePrimaryFont(family, bold);
        const lh = self.lineHeight(font_size);
        const ascent_px: f32 = if (use_ttf and primary < self.faces.items.len)
            kui_tt_ascent_px(self.faces.items[primary].handle, @floatFromInt(px))
        else
            font_size * 0.8;

        const measured = self.measureText(text, font_size, bold, family, if (wrap) rect.w else null);
        var pen_y = if (!wrap and measured.h < rect.h) rect.y + (rect.h - measured.h) * 0.5 else rect.y;

        var raw_lines = std.mem.splitScalar(u8, text, '\n');
        while (raw_lines.next()) |raw_line| {
            if (wrap and rect.w > 10.0) {
                var line_buf: [512]u8 = undefined;
                var line_len: usize = 0;
                var words = std.mem.splitScalar(u8, raw_line, ' ');
                while (words.next()) |word| {
                    const sep_len: usize = if (line_len == 0) 0 else 1;
                    if (line_len + sep_len + word.len < line_buf.len) {
                        const prev_len = line_len;
                        if (sep_len == 1) line_buf[line_len] = ' ';
                        @memcpy(line_buf[line_len + sep_len .. line_len + sep_len + word.len], word);
                        const cand = line_buf[0 .. line_len + sep_len + word.len];
                        if (prev_len > 0 and self.measureLineWidth(cand, font_size, bold, family) > rect.w) {
                            self.drawSingleLine(surf, line_buf[0..prev_len], rect, pen_y + ascent_px, px, primary, col, align_mode, false, opacity, clip, masked);
                            pen_y += lh;
                            const wcopy = @min(word.len, line_buf.len);
                            @memcpy(line_buf[0..wcopy], word[0..wcopy]);
                            line_len = wcopy;
                        } else {
                            line_len = cand.len;
                        }
                    }
                }
                if (line_len > 0) {
                    self.drawSingleLine(surf, line_buf[0..line_len], rect, pen_y + ascent_px, px, primary, col, align_mode, false, opacity, clip, masked);
                    pen_y += lh;
                }
            } else {
                self.drawSingleLine(surf, raw_line, rect, pen_y + ascent_px, px, primary, col, align_mode, ellipsis, opacity, clip, masked);
                pen_y += lh;
            }
        }
    }

    fn drawSingleLine(
        self: *FontEngine,
        surf: *Surface,
        line: []const u8,
        rect: Rect,
        baseline_y: f32,
        px: u16,
        primary: u16,
        col: Color,
        align_mode: style_mod.TextAlign,
        ellipsis: bool,
        opacity: f32,
        clip: Rect,
        masked: bool,
    ) void {
        if (!masked and shaper.needsComplexShaping(line)) {
            const total_w = shaper.measureComplexLine(self, primary, line, px);
            const draw_w = @min(total_w, rect.w);
            const sx = switch (align_mode) {
                .left => rect.x,
                .center => rect.x + @max(0.0, (rect.w - draw_w) * 0.5),
                .right => rect.x + @max(0.0, rect.w - draw_w),
            };
            shaper.drawComplexLine(self, surf, primary, line, px, sx, baseline_y, col, opacity, clip, blitGlyph);
            return;
        }
        var total_w: f32 = 0;
        var it1 = shaper.SafeUtf8Iter{ .bytes = line };
        while (it1.next()) |raw_cp| {
            const cp: u21 = if (masked) '*' else raw_cp;
            total_w += self.getGlyph(self.findGlyphFont(primary, cp), cp, px).advance;
        }
        const need_ellipsis = ellipsis and rect.w > 12.0 and total_w > rect.w;
        const ell_w = if (need_ellipsis) self.getGlyph(primary, '.', px).advance * 3.0 else 0.0;
        const draw_w = @min(total_w, rect.w);
        var pen_x = switch (align_mode) {
            .left => rect.x,
            .center => rect.x + @max(0.0, (rect.w - draw_w) * 0.5),
            .right => rect.x + @max(0.0, rect.w - draw_w),
        };
        const max_x = rect.x + rect.w - ell_w;

        var it2 = shaper.SafeUtf8Iter{ .bytes = line };
        while (it2.next()) |raw_cp| {
            const cp: u21 = if (masked) '*' else raw_cp;
            const g = self.getGlyph(self.findGlyphFont(primary, cp), cp, px);
            if (need_ellipsis and pen_x + g.advance > max_x) {
                for (0..3) |_| {
                    const dg = self.getGlyph(primary, '.', px);
                    blitGlyph(surf, dg, pen_x, baseline_y, col, opacity, clip);
                    pen_x += dg.advance;
                }
                return;
            }
            blitGlyph(surf, g, pen_x, baseline_y, col, opacity, clip);
            pen_x += g.advance;
        }
    }
};

fn blitGlyph(surf: *Surface, g: CachedGlyph, pen_x: f32, baseline_y: f32, col: Color, opacity: f32, clip: Rect) void {
    if (g.bitmap.len == 0 or g.w <= 0 or g.h <= 0) return;
    const gx0: i32 = @as(i32, @intFromFloat(@round(pen_x))) + g.xoff;
    const gy0: i32 = @as(i32, @intFromFloat(@round(baseline_y))) + g.yoff;
    const gw: usize = @intCast(g.w);
    const gh: usize = @intCast(g.h);
    const clip_x0: i32 = @intFromFloat(@floor(clip.x));
    const clip_y0: i32 = @intFromFloat(@floor(clip.y));
    const clip_x1: i32 = @intFromFloat(@ceil(clip.x + clip.w));
    const clip_y1: i32 = @intFromFloat(@ceil(clip.y + clip.h));

    for (0..gh) |ry| {
        const ty = gy0 + @as(i32, @intCast(ry));
        if (ty < clip_y0 or ty >= clip_y1) continue;
        const row_off = ry * gw;
        for (0..gw) |rx| {
            const alpha = g.bitmap[row_off + rx];
            if (alpha == 0) continue;
            const tx = gx0 + @as(i32, @intCast(rx));
            if (tx < clip_x0 or tx >= clip_x1) continue;
            const a_f = (@as(f32, @floatFromInt(alpha)) / 255.0) * opacity;
            surf.blendPixel(tx, ty, col.withOpacity(a_f));
        }
    }
}
