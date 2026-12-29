//! Pure-Zig Vector Canvas Command Interpreter for Native Charts, Sparklines & Custom Graphics.
//! Executes normalized (0..1000) semicolon-delimited vector commands onto any Surface at native HiDPI.

const std = @import("std");
const Color = @import("../core/color.zig").Color;
const style_mod = @import("../core/style.zig");
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;
const FontEngine = @import("font.zig").FontEngine;

fn parseF32(s: []const u8) f32 {
    return std.fmt.parseFloat(f32, s) catch 0.0;
}

fn parseCol(s: []const u8, fallback: Color) Color {
    return Color.parseCss(s) orelse fallback;
}

fn nx(rect: Rect, v: f32) f32 {
    return rect.x + (v / 1000.0) * rect.w;
}

fn ny(rect: Rect, v: f32) f32 {
    return rect.y + (v / 1000.0) * rect.h;
}

pub fn renderCanvas(surf: *Surface, fonts: *FontEngine, commands: []const u8, rect: Rect, default_col: Color, opacity: f32, clip: Rect) void {
    if (commands.len == 0 or rect.w <= 1.0 or rect.h <= 1.0) return;
    const scale_min = @min(rect.w, rect.h) / 1000.0;
    var cmds = std.mem.splitScalar(u8, commands, ';');
    while (cmds.next()) |raw_cmd| {
        const cmd = std.mem.trim(u8, raw_cmd, " \t\r\n");
        if (cmd.len == 0) continue;
        var toks: [12][]const u8 = undefined;
        var tc: usize = 0;
        var it = std.mem.tokenizeAny(u8, cmd, " \t");
        while (it.next()) |tok| {
            if (tc < toks.len) {
                toks[tc] = tok;
                tc += 1;
            }
        }
        if (tc == 0) continue;
        const op = toks[0];
        if (std.mem.eql(u8, op, "line") and tc >= 7) {
            const x1 = nx(rect, parseF32(toks[1]));
            const y1 = ny(rect, parseF32(toks[2]));
            const x2 = nx(rect, parseF32(toks[3]));
            const y2 = ny(rect, parseF32(toks[4]));
            const thick = @max(1.0, parseF32(toks[5]));
            const col = parseCol(toks[6], default_col);
            const op_a = if (tc >= 8) parseF32(toks[7]) else 1.0;
            surf.drawLine(x1, y1, x2, y2, thick, col.withOpacity(op_a * opacity), clip);
        } else if (std.mem.eql(u8, op, "rect") and tc >= 7) {
            const x = nx(rect, parseF32(toks[1]));
            const y = ny(rect, parseF32(toks[2]));
            const w = (parseF32(toks[3]) / 1000.0) * rect.w;
            const h = (parseF32(toks[4]) / 1000.0) * rect.h;
            const r = parseF32(toks[5]);
            const col = parseCol(toks[6], default_col);
            const op_a = if (tc >= 8) parseF32(toks[7]) else 1.0;
            surf.drawRoundedBox(.{ .x = x, .y = y, .w = w, .h = h }, r, col, null, 0, Color.transparent, op_a * opacity, clip);
        } else if (std.mem.eql(u8, op, "circle") and tc >= 5) {
            const cx = nx(rect, parseF32(toks[1]));
            const cy = ny(rect, parseF32(toks[2]));
            const r = parseF32(toks[3]);
            const fill = parseCol(toks[4], default_col);
            const sw = if (tc >= 6) parseF32(toks[5]) else 0.0;
            const scol = if (tc >= 7) parseCol(toks[6], Color.white) else Color.transparent;
            surf.drawCircle(cx, cy, r, fill.withOpacity(opacity), sw, scol.withOpacity(opacity), clip);
        } else if (std.mem.eql(u8, op, "area") and tc >= 7) {
            const x1 = nx(rect, parseF32(toks[1]));
            const y1 = ny(rect, parseF32(toks[2]));
            const x2 = nx(rect, parseF32(toks[3]));
            const y2 = ny(rect, parseF32(toks[4]));
            const by = ny(rect, parseF32(toks[5]));
            const col = parseCol(toks[6], default_col);
            const op_a = if (tc >= 8) parseF32(toks[7]) else 0.28;
            surf.drawAreaSegment(x1, y1, x2, y2, by, col, op_a * opacity, clip);
        } else if (std.mem.eql(u8, op, "arc") and tc >= 8) {
            const cx = nx(rect, parseF32(toks[1]));
            const cy = ny(rect, parseF32(toks[2]));
            const ro = parseF32(toks[3]) * scale_min;
            const ri = parseF32(toks[4]) * scale_min;
            const s_deg = parseF32(toks[5]);
            const e_deg = parseF32(toks[6]);
            const col = parseCol(toks[7], default_col);
            surf.drawArcWedge(cx, cy, ro, ri, s_deg, e_deg, col.withOpacity(opacity), clip);
        } else if (std.mem.eql(u8, op, "text") and tc >= 6) {
            const x = nx(rect, parseF32(toks[1]));
            const y = ny(rect, parseF32(toks[2]));
            const fsz = std.math.clamp(parseF32(toks[3]), 9.0, 48.0);
            const col = parseCol(toks[4], default_col);
            const align_m: style_mod.TextAlign = if (std.mem.eql(u8, toks[5], "c")) .center else if (std.mem.eql(u8, toks[5], "r")) .right else .left;
            // Reconstruct label text from original command slice after the 6th token
            const lbl_start = @intFromPtr(toks[5].ptr) - @intFromPtr(cmd.ptr) + toks[5].len;
            const lbl = if (lbl_start < cmd.len) std.mem.trim(u8, cmd[lbl_start..], " \t") else "";
            if (lbl.len > 0) {
                const bw: f32 = if (align_m == .center) 160.0 else 120.0;
                const bx: f32 = if (align_m == .center) x - bw * 0.5 else if (align_m == .right) x - bw else x;
                const tr = Rect{ .x = bx, .y = y - fsz * 0.65, .w = bw, .h = fsz * 1.4 };
                fonts.drawText(surf, lbl, tr, fsz, false, "", col, align_m, false, false, opacity, clip, false);
            }
        }
    }
}
