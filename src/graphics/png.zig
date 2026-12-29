//! Pure-Zig PNG Encoder (RGBA8, zero external dependencies).
//! Produces valid, lossless PNG files directly from the headless RGBA framebuffer
//! for visual regression testing and AI-agent UI inspection.

const std = @import("std");
const builtin = @import("builtin");

extern "c" fn kui_io_write_file(path: [*:0]const u8, data: [*]const u8, len: usize) c_int;

pub fn encodeRgbaPng(allocator: std.mem.Allocator, width: u32, height: u32, rgba: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);

    // PNG signature
    try out.appendSlice(allocator, &[_]u8{ 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A });

    // IHDR chunk
    var ihdr: [13]u8 = undefined;
    std.mem.writeInt(u32, ihdr[0..4], width, .big);
    std.mem.writeInt(u32, ihdr[4..8], height, .big);
    ihdr[8] = 8; // bit depth
    ihdr[9] = 6; // color type RGBA
    ihdr[10] = 0; // compression
    ihdr[11] = 0; // filter
    ihdr[12] = 0; // interlace
    try appendChunk(&out, allocator, "IHDR", &ihdr);

    // Raw scanlines (filter byte 0 + row RGBA) wrapped in stored zlib blocks
    const row_bytes = @as(usize, width) * 4;
    const raw_len = (@as(usize, height)) * (1 + row_bytes);
    const raw = try allocator.alloc(u8, raw_len);
    defer allocator.free(raw);
    for (0..height) |y| {
        const dst_off = y * (1 + row_bytes);
        raw[dst_off] = 0;
        const src_off = y * row_bytes;
        if (src_off + row_bytes <= rgba.len) {
            @memcpy(raw[dst_off + 1 .. dst_off + 1 + row_bytes], rgba[src_off .. src_off + row_bytes]);
        } else {
            @memset(raw[dst_off + 1 .. dst_off + 1 + row_bytes], 0);
        }
    }

    var idat: std.ArrayListUnmanaged(u8) = .empty;
    defer idat.deinit(allocator);
    // Zlib header (CMF=0x78, FLG=0x01: no dict, fastest)
    try idat.appendSlice(allocator, &[_]u8{ 0x78, 0x01 });
    var offset: usize = 0;
    const max_block: usize = 65535;
    while (offset < raw.len) {
        const chunk_len = @min(max_block, raw.len - offset);
        const is_final: u8 = if (offset + chunk_len >= raw.len) 1 else 0;
        try idat.append(allocator, is_final);
        const len16: u16 = @intCast(chunk_len);
        const nlen16: u16 = ~len16;
        var hdr: [4]u8 = undefined;
        std.mem.writeInt(u16, hdr[0..2], len16, .little);
        std.mem.writeInt(u16, hdr[2..4], nlen16, .little);
        try idat.appendSlice(allocator, &hdr);
        try idat.appendSlice(allocator, raw[offset .. offset + chunk_len]);
        offset += chunk_len;
    }
    var adler_bytes: [4]u8 = undefined;
    std.mem.writeInt(u32, &adler_bytes, adler32(raw), .big);
    try idat.appendSlice(allocator, &adler_bytes);
    try appendChunk(&out, allocator, "IDAT", idat.items);

    // IEND chunk
    try appendChunk(&out, allocator, "IEND", &.{});
    return out.toOwnedSlice(allocator);
}

pub fn saveRgbaPngFile(allocator: std.mem.Allocator, path: []const u8, width: u32, height: u32, rgba: []const u8) !void {
    if (builtin.os.tag == .freestanding) return error.UnsupportedPlatform;
    const bytes = try encodeRgbaPng(allocator, width, height, rgba);
    defer allocator.free(bytes);
    if (path.len >= 1023) return error.NameTooLong;
    var pbuf: [1024]u8 = undefined;
    @memcpy(pbuf[0..path.len], path);
    pbuf[path.len] = 0;
    if (kui_io_write_file(pbuf[0..path.len :0].ptr, bytes.ptr, bytes.len) == 0) return error.IoError;
}

fn appendChunk(out: *std.ArrayListUnmanaged(u8), allocator: std.mem.Allocator, kind: *const [4]u8, payload: []const u8) !void {
    var len_buf: [4]u8 = undefined;
    std.mem.writeInt(u32, &len_buf, @intCast(payload.len), .big);
    try out.appendSlice(allocator, &len_buf);
    try out.appendSlice(allocator, kind);
    try out.appendSlice(allocator, payload);
    var crc = std.hash.Crc32.init();
    crc.update(kind);
    crc.update(payload);
    var crc_buf: [4]u8 = undefined;
    std.mem.writeInt(u32, &crc_buf, crc.final(), .big);
    try out.appendSlice(allocator, &crc_buf);
}

fn adler32(data: []const u8) u32 {
    var s1: u32 = 1;
    var s2: u32 = 0;
    for (data) |b| {
        s1 = (s1 + b) % 65521;
        s2 = (s2 + s1) % 65521;
    }
    return (s2 << 16) | s1;
}
