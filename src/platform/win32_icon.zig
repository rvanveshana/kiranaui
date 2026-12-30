//! Win32 Taskbar & Window HICON generator (default KiranaUI brand icon + custom RGBA images).

const std = @import("std");

const BITMAPINFOHEADER = extern struct {
    biSize: u32 = @sizeOf(BITMAPINFOHEADER),
    biWidth: i32,
    biHeight: i32,
    biPlanes: u16 = 1,
    biBitCount: u16 = 32,
    biCompression: u32 = 0,
    biSizeImage: u32 = 0,
    biXPelsPerMeter: i32 = 0,
    biYPelsPerMeter: i32 = 0,
    biClrUsed: u32 = 0,
    biClrImportant: u32 = 0,
};

const BITMAPINFO = extern struct {
    bmiHeader: BITMAPINFOHEADER,
    bmiColors: [1]u32 = .{0},
};

const ICONINFO = extern struct {
    fIcon: i32 = 1,
    xHotspot: u32 = 0,
    yHotspot: u32 = 0,
    hbmMask: ?*anyopaque = null,
    hbmColor: ?*anyopaque = null,
};

extern "gdi32" fn CreateDIBSection(hdc: ?*anyopaque, bmi: *const BITMAPINFO, usage: u32, bits: *?*anyopaque, section: ?*anyopaque, offset: u32) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn CreateBitmap(w: i32, h: i32, planes: u32, bpp: u32, bits: ?*const anyopaque) callconv(.winapi) ?*anyopaque;
extern "gdi32" fn DeleteObject(obj: ?*anyopaque) callconv(.winapi) i32;
extern "user32" fn CreateIconIndirect(info: *const ICONINFO) callconv(.winapi) ?*anyopaque;
extern "user32" fn DestroyIcon(icon: ?*anyopaque) callconv(.winapi) i32;
extern "user32" fn SendMessageW(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) isize;

pub fn destroyIcon(icon: ?*anyopaque) void {
    if (icon) |h| _ = DestroyIcon(h);
}

pub fn applyWindowIcons(hwnd: ?*anyopaque, big: ?*anyopaque, small: ?*anyopaque) void {
    const h = hwnd orelse return;
    if (big) |ib| _ = SendMessageW(h, 0x0080, 1, @intCast(@intFromPtr(ib)));
    if (small) |is| _ = SendMessageW(h, 0x0080, 0, @intCast(@intFromPtr(is)));
}

/// Converts straight RGBA8 pixels into a crisp 32-bit ARGB Win32 HICON.
pub fn createFromRgba(rgba: []const u8, src_w: u32, src_h: u32, dst_size: u32) ?*anyopaque {
    if (src_w == 0 or src_h == 0 or dst_size == 0) return null;
    if (rgba.len < @as(usize, src_w) * @as(usize, src_h) * 4) return null;

    var bmi = BITMAPINFO{
        .bmiHeader = .{
            .biWidth = @intCast(dst_size),
            .biHeight = -@as(i32, @intCast(dst_size)),
        },
    };
    var bits_ptr: ?*anyopaque = null;
    const hbm_color = CreateDIBSection(null, &bmi, 0, &bits_ptr, null, 0) orelse return null;
    defer _ = DeleteObject(hbm_color);
    const dst: [*]u8 = @ptrCast(bits_ptr orelse return null);

    for (0..dst_size) |y| {
        const sy = @min(src_h - 1, @as(u32, @intCast((y * src_h) / dst_size)));
        for (0..dst_size) |x| {
            const sx = @min(src_w - 1, @as(u32, @intCast((x * src_w) / dst_size)));
            const si = (@as(usize, sy) * @as(usize, src_w) + @as(usize, sx)) * 4;
            const di = (y * @as(usize, dst_size) + x) * 4;
            dst[di + 0] = rgba[si + 2]; // B
            dst[di + 1] = rgba[si + 1]; // G
            dst[di + 2] = rgba[si + 0]; // R
            dst[di + 3] = rgba[si + 3]; // A
        }
    }

    const hbm_mask = CreateBitmap(@intCast(dst_size), @intCast(dst_size), 1, 1, null) orelse return null;
    defer _ = DeleteObject(hbm_mask);
    const info = ICONINFO{ .fIcon = 1, .hbmMask = hbm_mask, .hbmColor = hbm_color };
    return CreateIconIndirect(&info);
}

fn pointInTri(px: f32, py: f32, ax: f32, ay: f32, bx: f32, by: f32, cx: f32, cy: f32) bool {
    const d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by);
    const d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy);
    const d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay);
    const has_neg = (d1 < 0) or (d2 < 0) or (d3 < 0);
    const has_pos = (d1 > 0) or (d2 > 0) or (d3 > 0);
    return !(has_neg and has_pos);
}

/// Generates KiranaUI's built-in crisp indigo-violet rounded emblem with a white lightning bolt.
pub fn createDefaultIcon(size: u32) ?*anyopaque {
    var buf: [64 * 64 * 4]u8 = undefined;
    const sz: u32 = @min(size, 64);
    const fsz: f32 = @floatFromInt(sz);
    const half = fsz * 0.5;
    const rad = fsz * 0.24;
    const box_half = half - fsz * 0.04;

    for (0..sz) |yi| {
        for (0..sz) |xi| {
            const fx = @as(f32, @floatFromInt(xi)) + 0.5;
            const fy = @as(f32, @floatFromInt(yi)) + 0.5;
            const qx = @abs(fx - half) - (box_half - rad);
            const qy = @abs(fy - half) - (box_half - rad);
            const dist = @sqrt(@max(qx, 0.0) * @max(qx, 0.0) + @max(qy, 0.0) * @max(qy, 0.0)) + @min(@max(qx, qy), 0.0) - rad;
            const cov = std.math.clamp(0.5 - dist, 0.0, 1.0);
            const idx = (yi * @as(usize, sz) + xi) * 4;
            if (cov <= 0.0) {
                buf[idx..][0..4].* = .{ 0, 0, 0, 0 };
                continue;
            }
            const t = fy / fsz;
            var r: f32 = 99.0 + (79.0 - 99.0) * t;
            var g: f32 = 102.0 + (70.0 - 102.0) * t;
            var b: f32 = 241.0 + (229.0 - 241.0) * t;
            // Subtle top gloss highlight
            if (dist > -1.5) {
                r = @min(255.0, r + 32.0);
                g = @min(255.0, g + 34.0);
                b = @min(255.0, b + 20.0);
            }
            // Crisp white Kirana lightning emblem (normalized 0..1 coordinates)
            const nx = fx / fsz;
            const ny = fy / fsz;
            const in_bolt = pointInTri(nx, ny, 0.56, 0.16, 0.25, 0.54, 0.52, 0.54) or
                pointInTri(nx, ny, 0.48, 0.46, 0.75, 0.46, 0.44, 0.84);
            if (in_bolt) {
                r = 255.0;
                g = 255.0;
                b = 255.0;
            }
            buf[idx + 0] = @intFromFloat(r);
            buf[idx + 1] = @intFromFloat(g);
            buf[idx + 2] = @intFromFloat(b);
            buf[idx + 3] = @intFromFloat(cov * 255.0);
        }
    }
    return createFromRgba(buf[0 .. @as(usize, sz) * @as(usize, sz) * 4], sz, sz, sz);
}
