const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const core_mod = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    if (target.result.os.tag == .windows) {
        core_mod.linkSystemLibrary("user32", .{});
        core_mod.linkSystemLibrary("gdi32", .{});
        core_mod.linkSystemLibrary("kernel32", .{});
    }

    // Shared library (kiranaui.dll / libkiranaui.so / libkiranaui.dylib) for KiranaLang, Python, etc.
    const shared_mod = b.createModule(.{
        .root_source_file = b.path("src/c_api.zig"),
        .target = target,
        .optimize = optimize,
    });
    shared_mod.addImport("kiranaui_core", core_mod);
    if (target.result.os.tag == .windows) {
        shared_mod.linkSystemLibrary("user32", .{});
        shared_mod.linkSystemLibrary("gdi32", .{});
        shared_mod.linkSystemLibrary("kernel32", .{});
    }
    const shared_lib = b.addLibrary(.{
        .name = "kiranaui",
        .linkage = .dynamic,
        .root_module = shared_mod,
    });
    b.installArtifact(shared_lib);

    // Static library for C/Zig/Kirana AOT static linking
    const static_lib = b.addLibrary(.{
        .name = "kiranaui_static",
        .linkage = .static,
        .root_module = shared_mod,
    });
    b.installArtifact(static_lib);

    // Install public C99 header
    b.installFile("include/kiranaui.h", "include/kiranaui.h");

    // WebAssembly browser target (`zig build wasm`) — 100% same engine!
    const wasm_target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .freestanding });
    const wasm_core = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = wasm_target,
        .optimize = .ReleaseSmall,
    });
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

    // Unit & rendering tests (`zig build test`)
    const test_mod = b.createModule(.{
        .root_source_file = b.path("tests/engine_test.zig"),
        .target = target,
        .optimize = optimize,
    });
    test_mod.addImport("kiranaui_core", core_mod);
    const unit_tests = b.addTest(.{ .root_module = test_mod });
    const run_tests = b.addRunArtifact(unit_tests);
    b.step("test", "Run KiranaUI engine unit and rendering tests").dependOn(&run_tests.step);
}
