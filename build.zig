const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const core_mod = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    core_mod.addIncludePath(b.path("vendor"));
    core_mod.addCSourceFile(.{ .file = b.path("vendor/stb_impl.c"), .flags = &.{"-O2"} });
    core_mod.addAnonymousImport("noto_regular", .{ .root_source_file = b.path("assets/fonts/NotoSans-Regular.ttf") });
    core_mod.addAnonymousImport("noto_bold", .{ .root_source_file = b.path("assets/fonts/NotoSans-Bold.ttf") });
    if (target.result.os.tag == .windows) {
        core_mod.linkSystemLibrary("user32", .{});
        core_mod.linkSystemLibrary("gdi32", .{});
        core_mod.linkSystemLibrary("kernel32", .{});
        core_mod.linkSystemLibrary("dwmapi", .{});
        core_mod.linkSystemLibrary("shell32", .{});
        core_mod.linkSystemLibrary("ole32", .{});
        core_mod.linkSystemLibrary("comdlg32", .{});
        core_mod.linkSystemLibrary("usp10", .{});
    }

    const shared_mod = b.createModule(.{
        .root_source_file = b.path("src/c_api.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    shared_mod.addImport("kiranaui_core", core_mod);
    if (target.result.os.tag == .windows) {
        shared_mod.linkSystemLibrary("user32", .{});
        shared_mod.linkSystemLibrary("gdi32", .{});
        shared_mod.linkSystemLibrary("kernel32", .{});
        shared_mod.linkSystemLibrary("dwmapi", .{});
        shared_mod.linkSystemLibrary("shell32", .{});
        shared_mod.linkSystemLibrary("ole32", .{});
        shared_mod.linkSystemLibrary("comdlg32", .{});
        shared_mod.linkSystemLibrary("usp10", .{});
    }
    const shared_lib = b.addLibrary(.{
        .name = "kiranaui",
        .linkage = .dynamic,
        .root_module = shared_mod,
    });
    b.installArtifact(shared_lib);

    const static_lib = b.addLibrary(.{
        .name = "kiranaui_static",
        .linkage = .static,
        .root_module = shared_mod,
    });
    b.installArtifact(static_lib);

    b.installFile("include/kiranaui.h", "include/kiranaui.h");

    // WebAssembly browser target (`zig build wasm`)
    const wasm_target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .freestanding });
    const wasm_core = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = wasm_target,
        .optimize = .ReleaseSmall,
    });
    wasm_core.addAnonymousImport("noto_regular", .{ .root_source_file = b.path("assets/fonts/NotoSans-Regular.ttf") });
    wasm_core.addAnonymousImport("noto_bold", .{ .root_source_file = b.path("assets/fonts/NotoSans-Bold.ttf") });
    const wasm_c = b.createModule(.{
        .root_source_file = b.path("src/c_api.zig"),
        .target = wasm_target,
        .optimize = .ReleaseSmall,
    });
    wasm_c.addImport("kiranaui_core", wasm_core);
    const wasm_exe = b.addExecutable(.{
        .name = "kiranaui",
        .root_module = wasm_c,
    });
    wasm_exe.entry = .disabled;
    wasm_exe.rdynamic = true;
    const install_wasm = b.addInstallArtifact(wasm_exe, .{});
    b.step("wasm", "Build KiranaUI WebAssembly renderer module").dependOn(&install_wasm.step);

    const kiranaui_h_tc = b.addTranslateC(.{
        .root_source_file = b.path("include/kiranaui.h"),
        .target = target,
        .optimize = optimize,
    });
    const kiranaui_h_mod = kiranaui_h_tc.createModule();

    const test_mod = b.createModule(.{
        .root_source_file = b.path("tests/engine_test.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    test_mod.addImport("kiranaui_core", core_mod);
    test_mod.addImport("kiranaui_c_api", shared_mod);
    test_mod.addImport("kiranaui_h", kiranaui_h_mod);
    const unit_tests = b.addTest(.{ .root_module = test_mod });
    const run_tests = b.addRunArtifact(unit_tests);
    b.step("test", "Run KiranaUI engine unit and rendering tests").dependOn(&run_tests.step);
}
