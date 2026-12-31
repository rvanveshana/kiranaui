//! OpenType Complex Script Shaper (`shaper.zig`) for Kannada, Devanagari, Tamil, Telugu,
//! Malayalam, Bengali, Arabic & other Indic/RTL scripts.
//! Uses built-in Win32 Uniscribe (`usp10.dll` + `gdi32.dll`) on Windows with exact TTF
//! internal family-name extraction and EM-to-pixel calibration matching `stb_truetype`.

const std = @import("std");
const builtin = @import("builtin");

pub const is_windows = builtin.os.tag == .windows;

pub const ShapedGlyph = struct {
    glyph_id: u16,
    advance: f32,
    x_off: f32,
    y_off: f32,
};

pub const SafeUtf8Iter = struct {
    bytes: []const u8,
    pos: usize = 0,

    pub fn next(self: *SafeUtf8Iter) ?u21 {
        if (self.pos >= self.bytes.len) return null;
        const b0 = self.bytes[self.pos];
        const n = std.unicode.utf8ByteSequenceLength(b0) catch {
            self.pos += 1;
            return 0xFFFD;
        };
        if (self.pos + n > self.bytes.len) {
            self.pos += 1;
            return 0xFFFD;
        }
        const cp = std.unicode.utf8Decode(self.bytes[self.pos .. self.pos + n]) catch {
            self.pos += 1;
            return 0xFFFD;
        };
        self.pos += n;
        return cp;
    }
};

pub fn needsComplexShaping(text: []const u8) bool {
    var it = SafeUtf8Iter{ .bytes = text };
    while (it.next()) |cp| {
        if (cp >= 0x0590 and cp <= 0x1FFF) return true; // Hebrew, Arabic, Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada, Malayalam, Sinhala, Thai, Myanmar, etc.
        if (cp >= 0x200C and cp <= 0x200D) return true; // ZWNJ / ZWJ
    }
    return false;
}

pub const ShaperFace = struct {
    mem_font_handle: ?*anyopaque = null,
    family_utf16: [64:0]u16 = @splat(0),
    family_len: usize = 0,
    bold: bool = false,
    em_to_vmetrics: f32 = 1.0,

    pub fn init(ttf_data: []const u8, bold: bool) ShaperFace {
        var sf = ShaperFace{ .bold = bold };
        if (comptime !is_windows) return sf;
        var num_fonts: u32 = 0;
        sf.mem_font_handle = AddFontMemResourceEx(ttf_data.ptr, @intCast(ttf_data.len), null, &num_fonts);
        sf.family_len = extractTtfFamilyUtf16(ttf_data, &sf.family_utf16);
        sf.em_to_vmetrics = extractEmToVMetrics(ttf_data);
        return sf;
    }

    pub fn deinit(self: *ShaperFace) void {
        if (comptime !is_windows) return;
        if (self.mem_font_handle) |h| {
            _ = RemoveFontMemResourceEx(h);
            self.mem_font_handle = null;
        }
    }
};

pub fn shapeRun(face: *const ShaperFace, text: []const u8, px_height: f32, out_glyphs: []ShapedGlyph) ?usize {
    if (comptime !is_windows) return null;
    if (face.family_len == 0 or text.len == 0 or out_glyphs.len == 0) return null;

    var wbuf: [512]u16 = undefined;
    const wlen = std.unicode.utf8ToUtf16Le(&wbuf, text) catch return null;
    if (wlen == 0) return 0;

    const hdc = CreateCompatibleDC(null) orelse return null;
    defer _ = DeleteDC(hdc);

    const gdi_px: c_int = @max(@as(c_int, 8), @as(c_int, @intFromFloat(@round(px_height * face.em_to_vmetrics))));
    const weight: c_int = if (face.bold) 700 else 400;
    const hfont = CreateFontW(-gdi_px, 0, 0, 0, weight, 0, 0, 0, 1, 0, 0, 0, 0, &face.family_utf16) orelse return null;
    defer _ = DeleteObject(hfont);
    const old_obj = SelectObject(hdc, hfont);
    defer if (old_obj) |o| {
        _ = SelectObject(hdc, o);
    };

    var items: [64]SCRIPT_ITEM = undefined;
    var item_count: c_int = 0;
    if (ScriptItemize(&wbuf, @intCast(wlen), 62, null, null, &items, &item_count) != 0) return null;
    if (item_count <= 0) return 0;

    var sc: ?*anyopaque = null;
    defer _ = ScriptFreeCache(&sc);

    var total_out: usize = 0;
    const n_items: usize = @intCast(item_count);
    for (0..n_items) |i| {
        const start: usize = @intCast(items[i].iCharPos);
        const end: usize = @intCast(items[i + 1].iCharPos);
        if (end <= start or end > wlen) continue;
        const run_len: c_int = @intCast(end - start);

        var glyphs: [512]u16 = undefined;
        var log_clust: [512]u16 = undefined;
        var sva: [512]u16 = undefined;
        var glyph_count: c_int = 0;
        var sa = items[i].a;

        if (ScriptShape(hdc, &sc, wbuf[start..].ptr, run_len, 512, &sa, &glyphs, &log_clust, &sva, &glyph_count) != 0) return null;
        if (glyph_count <= 0) continue;

        var advances: [512]c_int = undefined;
        var goffsets: [512]GOFFSET = undefined;
        var abc: ABC = .{ .abcA = 0, .abcB = 0, .abcC = 0 };
        if (ScriptPlace(hdc, &sc, &glyphs, glyph_count, &sva, &sa, &advances, &goffsets, &abc) != 0) return null;

        const gc: usize = @intCast(glyph_count);
        for (0..gc) |g| {
            if (total_out >= out_glyphs.len) break;
            out_glyphs[total_out] = .{
                .glyph_id = glyphs[g],
                .advance = @floatFromInt(advances[g]),
                .x_off = @floatFromInt(goffsets[g].du),
                .y_off = -@as(f32, @floatFromInt(goffsets[g].dv)),
            };
            total_out += 1;
        }
    }
    return total_out;
}

fn rdBe16(data: []const u8, off: usize) u16 {
    if (off + 2 > data.len) return 0;
    return std.mem.readInt(u16, data[off..][0..2], .big);
}
fn rdBe32(data: []const u8, off: usize) u32 {
    if (off + 4 > data.len) return 0;
    return std.mem.readInt(u32, data[off..][0..4], .big);
}
fn rdBeI16(data: []const u8, off: usize) i16 {
    if (off + 2 > data.len) return 0;
    return std.mem.readInt(i16, data[off..][0..2], .big);
}

fn findTable(data: []const u8, tag: *const [4]u8) ?struct { off: usize, len: usize } {
    if (data.len < 12) return null;
    const ntables = rdBe16(data, 4);
    for (0..ntables) |i| {
        const rec = 12 + i * 16;
        if (rec + 16 > data.len) break;
        if (std.mem.eql(u8, data[rec .. rec + 4], tag)) {
            const off = rdBe32(data, rec + 8);
            const len = rdBe32(data, rec + 12);
            if (off + len <= data.len) return .{ .off = off, .len = len };
        }
    }
    return null;
}

fn extractEmToVMetrics(data: []const u8) f32 {
    const head = findTable(data, "head") orelse return 1.0;
    const hhea = findTable(data, "hhea") orelse return 1.0;
    if (head.len < 20 or hhea.len < 8) return 1.0;
    const upm: f32 = @floatFromInt(rdBe16(data, head.off + 18));
    const asc: f32 = @floatFromInt(rdBeI16(data, hhea.off + 4));
    const desc: f32 = @floatFromInt(rdBeI16(data, hhea.off + 6));
    const span = asc - desc;
    if (upm > 0 and span > 0) return std.math.clamp(upm / span, 0.5, 1.5);
    return 1.0;
}

fn extractTtfFamilyUtf16(data: []const u8, out: *[64:0]u16) usize {
    const tbl = findTable(data, "name") orelse return 0;
    if (tbl.len < 6) return 0;
    const count = rdBe16(data, tbl.off + 2);
    const str_off = tbl.off + rdBe16(data, tbl.off + 4);
    for (0..count) |i| {
        const rec = tbl.off + 6 + i * 12;
        if (rec + 12 > data.len) break;
        const pid = rdBe16(data, rec);
        const eid = rdBe16(data, rec + 2);
        const nid = rdBe16(data, rec + 6);
        const slen = rdBe16(data, rec + 8);
        const soff = str_off + rdBe16(data, rec + 10);
        if (nid == 1 and pid == 3 and (eid == 1 or eid == 10) and soff + slen <= data.len) {
            const chars = @min(slen / 2, 63);
            for (0..chars) |c| out[c] = rdBe16(data, soff + c * 2);
            out[chars] = 0;
            return chars;
        }
    }
    return 0;
}

const SCRIPT_ANALYSIS = extern struct { bits: u16, state: u16 };
const SCRIPT_ITEM = extern struct { iCharPos: c_int, a: SCRIPT_ANALYSIS };
const GOFFSET = extern struct { du: c_long, dv: c_long };
const ABC = extern struct { abcA: c_int, abcB: c_uint, abcC: c_int };

extern "gdi32" fn AddFontMemResourceEx(pFileView: *const anyopaque, cjSize: u32, pvResrved: ?*anyopaque, pNumFonts: *u32) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn RemoveFontMemResourceEx(h: *anyopaque) callconv(.winapi) c_int;
extern "gdi32" fn CreateCompatibleDC(hdc: ?*anyopaque) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn DeleteDC(hdc: *anyopaque) callconv(.winapi) c_int;
extern "gdi32" fn CreateFontW(cHeight: c_int, cWidth: c_int, cEscapement: c_int, cOrientation: c_int, cWeight: c_int, bItalic: u32, bUnderline: u32, bStrikeOut: u32, iCharSet: u32, iOutPrecision: u32, iClipPrecision: u32, iQuality: u32, iPitchAndFamily: u32, pszFaceName: [*:0]const u16) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn SelectObject(hdc: *anyopaque, h: *anyopaque) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn DeleteObject(ho: *anyopaque) callconv(.winapi) c_int;
extern "usp10" fn ScriptItemize(pwcInChars: [*]const u16, cInChars: c_int, cMaxItems: c_int, psControl: ?*const anyopaque, psState: ?*const anyopaque, pItems: [*]SCRIPT_ITEM, pcItems: *c_int) callconv(.winapi) i32;
extern "usp10" fn ScriptShape(hdc: *anyopaque, psc: *?*anyopaque, pwcChars: [*]const u16, cChars: c_int, cMaxGlyphs: c_int, psa: *SCRIPT_ANALYSIS, pwOutGlyphs: [*]u16, pwLogClust: [*]u16, psva: [*]u16, pcGlyphs: *c_int) callconv(.winapi) i32;
extern "usp10" fn ScriptPlace(hdc: *anyopaque, psc: *?*anyopaque, pwGlyphs: [*]const u16, cGlyphs: c_int, psva: [*]const u16, psa: *SCRIPT_ANALYSIS, piAdvance: [*]c_int, pGoffset: [*]GOFFSET, pABC: *ABC) callconv(.winapi) i32;
extern "usp10" fn ScriptFreeCache(psc: *?*anyopaque) callconv(.winapi) i32;

pub fn nextFontRun(engine: anytype, primary: u16, line: []const u8, pos: *usize) ?struct { slice: []const u8, font_idx: u16, complex: bool } {
    if (pos.* >= line.len) return null;
    const start = pos.*;
    var first_font: u16 = primary;
    var first_complex = false;
    var has_first = false;
    var cur = start;
    while (cur < line.len) {
        const nbytes = std.unicode.utf8ByteSequenceLength(line[cur]) catch 1;
        const end = @min(line.len, cur + nbytes);
        const cp = std.unicode.utf8Decode(line[cur..end]) catch ' ';
        const is_cx = (cp >= 0x0590 and cp <= 0x1FFF) or (cp >= 0x200C and cp <= 0x200D);
        // Keep spaces/punctuation inside an active complex run only if font supports them; otherwise split cleanly
        const f = if (cp == ' ' and has_first and first_complex) first_font else engine.findGlyphFont(primary, cp);
        if (!has_first) {
            first_font = f;
            first_complex = is_cx;
            has_first = true;
        } else if (f != first_font or (is_cx != first_complex and cp != ' ')) {
            break;
        }
        cur = end;
    }
    pos.* = cur;
    return .{ .slice = line[start..cur], .font_idx = first_font, .complex = first_complex };
}

pub fn measureComplexLine(engine: anytype, primary: u16, line: []const u8, px: u16) f32 {
    var total_w: f32 = 0;
    var pos: usize = 0;
    var shaped: [512]ShapedGlyph = undefined;
    while (nextFontRun(engine, primary, line, &pos)) |run| {
        if (run.complex and run.font_idx < engine.faces.items.len) {
            if (shapeRun(&engine.faces.items[run.font_idx].shaper_face, run.slice, @floatFromInt(px), &shaped)) |cnt| {
                for (shaped[0..cnt]) |sg| total_w += sg.advance;
                continue;
            }
        }
        var it = SafeUtf8Iter{ .bytes = run.slice };
        while (it.next()) |cp| {
            total_w += engine.getGlyphInternal(run.font_idx, cp, px, false).advance;
        }
    }
    return total_w;
}

pub fn drawComplexLine(
    engine: anytype,
    surf: anytype,
    primary: u16,
    line: []const u8,
    px: u16,
    start_x: f32,
    baseline_y: f32,
    col: anytype,
    opacity: f32,
    clip: anytype,
    blitFn: anytype,
) void {
    var pen_x = start_x;
    var pos: usize = 0;
    var shaped: [512]ShapedGlyph = undefined;
    while (nextFontRun(engine, primary, line, &pos)) |run| {
        if (run.complex and run.font_idx < engine.faces.items.len) {
            if (shapeRun(&engine.faces.items[run.font_idx].shaper_face, run.slice, @floatFromInt(px), &shaped)) |cnt| {
                for (shaped[0..cnt]) |sg| {
                    const g = engine.getGlyphInternal(run.font_idx, sg.glyph_id, px, true);
                    blitFn(surf, g, pen_x + sg.x_off, baseline_y + sg.y_off, col, opacity, clip);
                    pen_x += sg.advance;
                }
                continue;
            }
        }
        var it = SafeUtf8Iter{ .bytes = run.slice };
        while (it.next()) |cp| {
            const g = engine.getGlyphInternal(run.font_idx, cp, px, false);
            blitFn(surf, g, pen_x, baseline_y, col, opacity, clip);
            pen_x += g.advance;
        }
    }
}
