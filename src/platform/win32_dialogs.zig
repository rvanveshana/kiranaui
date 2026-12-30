//! Modern Native OS File/Folder Dialogs & Thread-Safe Event-Loop Wakeup (`win32_dialogs.zig`).
//! Uses modern Windows COM `IFileOpenDialog` (`FOS_PICKFOLDERS` for Explorer folder picker)
//! and `PostMessageW` wakeup on Windows, with clean headless/cross-OS stubs on other targets.

const std = @import("std");
const builtin = @import("builtin");

const is_windows = builtin.os.tag == .windows;

const GUID = extern struct {
    Data1: u32,
    Data2: u16,
    Data3: u16,
    Data4: [8]u8,
};

// CLSID_FileOpenDialog = {DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7}
const CLSID_FileOpenDialog = GUID{
    .Data1 = 0xDC1C5A9C,
    .Data2 = 0xE88A,
    .Data3 = 0x4DDE,
    .Data4 = .{ 0xA5, 0xA1, 0x60, 0xF8, 0x2A, 0x20, 0xAE, 0xF7 },
};

// IID_IFileOpenDialog = {D57C7288-D4AD-4768-BE02-9D969532D960}
const IID_IFileOpenDialog = GUID{
    .Data1 = 0xD57C7288,
    .Data2 = 0xD4AD,
    .Data3 = 0x4768,
    .Data4 = .{ 0xBE, 0x02, 0x9D, 0x96, 0x95, 0x32, 0xD9, 0x60 },
};

const IShellItemVtbl = extern struct {
    QueryInterface: *const anyopaque,
    AddRef: *const anyopaque,
    Release: *const fn (*IShellItem) callconv(.winapi) u32,
    BindToHandler: *const anyopaque,
    GetParent: *const anyopaque,
    GetDisplayName: *const fn (*IShellItem, u32, *?[*:0]u16) callconv(.winapi) i32,
};

const IShellItem = extern struct {
    lpVtbl: *const IShellItemVtbl,
};

const IFileOpenDialogVtbl = extern struct {
    QueryInterface: *const anyopaque, // 0
    AddRef: *const anyopaque, // 1
    Release: *const fn (*IFileOpenDialog) callconv(.winapi) u32, // 2
    Show: *const fn (*IFileOpenDialog, ?*anyopaque) callconv(.winapi) i32, // 3
    SetFileTypes: *const anyopaque, // 4
    SetFileTypeIndex: *const anyopaque, // 5
    GetFileTypeIndex: *const anyopaque, // 6
    Advise: *const anyopaque, // 7
    Unadvise: *const anyopaque, // 8
    SetOptions: *const fn (*IFileOpenDialog, u32) callconv(.winapi) i32, // 9
    GetOptions: *const fn (*IFileOpenDialog, *u32) callconv(.winapi) i32, // 10
    SetDefaultFolder: *const anyopaque, // 11
    SetFolder: *const anyopaque, // 12
    GetFolder: *const anyopaque, // 13
    GetCurrentSelection: *const anyopaque, // 14
    SetFileName: *const anyopaque, // 15
    GetFileName: *const anyopaque, // 16
    SetTitle: *const fn (*IFileOpenDialog, [*:0]const u16) callconv(.winapi) i32, // 17
    SetOkButtonLabel: *const anyopaque, // 18
    SetFileNameLabel: *const anyopaque, // 19
    GetResult: *const fn (*IFileOpenDialog, *?*IShellItem) callconv(.winapi) i32, // 20
};

const IFileOpenDialog = extern struct {
    lpVtbl: *const IFileOpenDialogVtbl,
};

extern "user32" fn PostMessageW(hwnd: ?*anyopaque, msg: u32, wp: usize, lp: isize) callconv(.winapi) i32;
extern "ole32" fn CoInitializeEx(pvReserved: ?*anyopaque, dwCoInit: u32) callconv(.winapi) i32;
extern "ole32" fn CoUninitialize() callconv(.winapi) void;
extern "ole32" fn CoCreateInstance(
    rclsid: *const GUID,
    pUnkOuter: ?*anyopaque,
    dwClsContext: u32,
    riid: *const GUID,
    ppv: *?*anyopaque,
) callconv(.winapi) i32;
extern "ole32" fn CoTaskMemFree(pv: ?*anyopaque) callconv(.winapi) void;

pub fn wakeupWindow(hwnd: ?*anyopaque) void {
    if (comptime !is_windows) return;
    if (hwnd) |h| {
        _ = PostMessageW(h, 0x8001, 0, 0); // WM_APP + 1 wakes MsgWaitForMultipleObjects
    }
}

fn openModernDialog(allocator: std.mem.Allocator, hwnd: ?*anyopaque, title: []const u8, pick_folders: bool) !?[]u8 {
    if (comptime !is_windows) return null;

    // COINIT_APARTMENTTHREADED (0x2) | COINIT_DISABLE_OLE1DDE (0x4)
    const hr_init = CoInitializeEx(null, 0x2 | 0x4);
    const should_uninit = (hr_init == 0 or hr_init == 1);
    defer if (should_uninit) CoUninitialize();

    var raw_dlg: ?*anyopaque = null;
    // CLSCTX_INPROC_SERVER (0x1) | CLSCTX_LOCAL_SERVER (0x4)
    const hr_create = CoCreateInstance(&CLSID_FileOpenDialog, null, 0x1 | 0x4, &IID_IFileOpenDialog, &raw_dlg);
    if (hr_create < 0 or raw_dlg == null) return null;

    const dlg: *IFileOpenDialog = @ptrCast(@alignCast(raw_dlg.?));
    defer _ = dlg.lpVtbl.Release(dlg);

    var opts: u32 = 0;
    _ = dlg.lpVtbl.GetOptions(dlg, &opts);
    // FOS_FORCEFILESYSTEM (0x40) | FOS_PATHMUSTEXIST (0x800) | FOS_NOCHANGEDIR (0x8)
    opts |= 0x40 | 0x800 | 0x8;
    if (pick_folders) {
        opts |= 0x20; // FOS_PICKFOLDERS
    } else {
        opts |= 0x1000; // FOS_FILEMUSTEXIST
    }
    _ = dlg.lpVtbl.SetOptions(dlg, opts);

    if (title.len > 0) {
        const wtitle = try std.unicode.utf8ToUtf16LeAllocZ(allocator, title);
        defer allocator.free(wtitle);
        _ = dlg.lpVtbl.SetTitle(dlg, wtitle.ptr);
    }

    const hr_show = dlg.lpVtbl.Show(dlg, hwnd);
    if (hr_show < 0) return null; // User cancelled

    var maybe_item: ?*IShellItem = null;
    if (dlg.lpVtbl.GetResult(dlg, &maybe_item) < 0 or maybe_item == null) return null;
    const item = maybe_item.?;
    defer _ = item.lpVtbl.Release(item);

    var raw_path: ?[*:0]u16 = null;
    // SIGDN_FILESYSPATH = 0x80058000
    if (item.lpVtbl.GetDisplayName(item, 0x80058000, &raw_path) < 0 or raw_path == null) return null;
    defer CoTaskMemFree(@ptrCast(raw_path.?));

    const slice_w = std.mem.span(raw_path.?);
    return try std.unicode.utf16LeToUtf8Alloc(allocator, slice_w);
}

pub fn pickFolder(allocator: std.mem.Allocator, hwnd: ?*anyopaque, title: []const u8) !?[]u8 {
    return openModernDialog(allocator, hwnd, title, true);
}

pub fn pickFile(allocator: std.mem.Allocator, hwnd: ?*anyopaque, title: []const u8) !?[]u8 {
    return openModernDialog(allocator, hwnd, title, false);
}
