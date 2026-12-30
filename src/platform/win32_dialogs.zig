//! Native OS File/Folder Dialogs & Thread-Safe Event-Loop Wakeup (`win32_dialogs.zig`).
//! Uses native Win32 Shell32 / ComDlg32 dialogs and PostMessageW on Windows, with clean
//! headless/cross-OS stubs on other targets.

const std = @import("std");
const builtin = @import("builtin");

const is_windows = builtin.os.tag == .windows;

const BROWSEINFOW = extern struct {
    hwndOwner: ?*anyopaque = null,
    pidlRoot: ?*anyopaque = null,
    pszDisplayName: ?[*:0]u16 = null,
    lpszTitle: ?[*:0]const u16 = null,
    ulFlags: u32 = 0,
    lpfn: ?*const anyopaque = null,
    lParam: isize = 0,
    iImage: i32 = 0,
};

const OPENFILENAMEW = extern struct {
    lStructSize: u32 = @sizeOf(OPENFILENAMEW),
    hwndOwner: ?*anyopaque = null,
    hInstance: ?*anyopaque = null,
    lpstrFilter: ?[*:0]const u16 = null,
    lpstrCustomFilter: ?[*:0]u16 = null,
    nMaxCustFilter: u32 = 0,
    nFilterIndex: u32 = 1,
    lpstrFile: ?[*:0]u16 = null,
    nMaxFile: u32 = 0,
    lpstrFileTitle: ?[*:0]u16 = null,
    nMaxFileTitle: u32 = 0,
    lpstrInitialDir: ?[*:0]const u16 = null,
    lpstrTitle: ?[*:0]const u16 = null,
    Flags: u32 = 0,
    nFileOffset: u16 = 0,
    nFileExtension: u16 = 0,
    lpstrDefExt: ?[*:0]const u16 = null,
    lCustData: isize = 0,
    lpfnHook: ?*const anyopaque = null,
    lpTemplateName: ?[*:0]const u16 = null,
    pvReserved: ?*anyopaque = null,
    dwReserved: u32 = 0,
    FlagsEx: u32 = 0,
};

extern "user32" fn PostMessageW(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) i32;
extern "shell32" fn SHBrowseForFolderW(bi: *BROWSEINFOW) callconv(.winapi) ?*anyopaque;
extern "shell32" fn SHGetPathFromIDListW(pidl: *anyopaque, path: [*]u16) callconv(.winapi) i32;
extern "ole32" fn CoTaskMemFree(pv: ?*anyopaque) callconv(.winapi) void;
extern "comdlg32" fn GetOpenFileNameW(ofn: *OPENFILENAMEW) callconv(.winapi) i32;

pub fn wakeupWindow(hwnd: ?*anyopaque) void {
    if (comptime !is_windows) return;
    if (hwnd) |h| {
        _ = PostMessageW(h, 0x8001, 0, 0); // WM_APP + 1 wakes MsgWaitForMultipleObjects
    }
}

pub fn pickFolder(allocator: std.mem.Allocator, hwnd: ?*anyopaque, title: []const u8) !?[]u8 {
    if (comptime !is_windows) return null;
    const wtitle = try std.unicode.utf8ToUtf16LeAllocZ(allocator, title);
    defer allocator.free(wtitle);

    var disp: [260:0]u16 = @splat(0);
    var bi = BROWSEINFOW{
        .hwndOwner = hwnd,
        .pszDisplayName = &disp,
        .lpszTitle = wtitle.ptr,
        .ulFlags = 0x0001 | 0x0040, // BIF_RETURNONLYFSDIRS | BIF_NEWDIALOGSTYLE
    };
    const pidl = SHBrowseForFolderW(&bi) orelse return null;
    defer CoTaskMemFree(pidl);

    var path_w: [1024]u16 = @splat(0);
    if (SHGetPathFromIDListW(pidl, &path_w) == 0) return null;
    const len = std.mem.indexOfScalar(u16, &path_w, 0) orelse path_w.len;
    return try std.unicode.utf16LeToUtf8Alloc(allocator, path_w[0..len]);
}

pub fn pickFile(allocator: std.mem.Allocator, hwnd: ?*anyopaque, title: []const u8) !?[]u8 {
    if (comptime !is_windows) return null;
    const wtitle = try std.unicode.utf8ToUtf16LeAllocZ(allocator, title);
    defer allocator.free(wtitle);

    var file_buf: [1024:0]u16 = @splat(0);
    var ofn = OPENFILENAMEW{
        .hwndOwner = hwnd,
        .lpstrFile = &file_buf,
        .nMaxFile = 1024,
        .lpstrTitle = wtitle.ptr,
        .Flags = 0x00001000 | 0x00000800 | 0x00000008, // FILEMUSTEXIST | PATHMUSTEXIST | NOCHANGEDIR
    };
    if (GetOpenFileNameW(&ofn) == 0) return null;
    const len = std.mem.indexOfScalar(u16, &file_buf, 0) orelse file_buf.len;
    return try std.unicode.utf16LeToUtf8Alloc(allocator, file_buf[0..len]);
}
