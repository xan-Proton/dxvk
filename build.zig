const std = @import("std");
const sources = @import("build/sources.zig");
const shaders = @import("build/shaders.zig");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{ .default_target = .{ .cpu_arch = .x86_64, .os_tag = .windows, .abi = .gnu } });
    if (target.result.os.tag != .windows) @panic("xan!DXVK currently builds Windows DLLs");
    const optimize = b.standardOptimizeOption(.{ .preferred_optimize_mode = .ReleaseFast });
    const vk = b.dependency("vulkan", .{}).path("");
    const spv = b.dependency("spirv", .{}).path("");
    const dxbc_src = b.dependency("dxbc", .{}).path("");
    const dxbc_spv = b.dependency("spirv_dxbc", .{}).path("");
    const display = b.dependency("display", .{}).path("");
    const tree = b.addWriteFiles();
    const dxbc = tree.addCopyDirectory(dxbc_src, "dxbc", .{});
    _ = tree.addCopyDirectory(dxbc_spv, "dxbc/submodules/spirv_headers", .{});

    const generated = b.addWriteFiles();
    _ = generated.add("version.h", "#pragma once\n#define DXVK_VERSION \"xan-DXVK-3.2.1\"\n");
    _ = generated.add("buildenv.h", b.fmt("#pragma once\n#define DXVK_TARGET \"{s}\"\n#define DXVK_COMPILER \"zig-clang\"\n#define DXVK_COMPILER_VERSION \"0.17.1\"\n", .{@tagName(target.result.cpu.arch)}));

    const di = b.createModule(.{ .target = target, .optimize = optimize, .link_libc = true });
    di.addIncludePath(display.path(b, "include"));
    di.addIncludePath(display);
    di.addCSourceFiles(.{ .root = display, .files = sources.display, .flags = &.{ "-std=c11", "-fwrapv", "-fno-strict-aliasing", "-D_POSIX_C_SOURCE=200809L", "-Dstatic_array=static" } });
    const pnp = b.addSystemCommand(&.{"python3"});
    pnp.addFileArg(display.path(b, "tool/gen-search-table.py"));
    const pnp_file = b.option([]const u8, "pnp-ids", "Optional hwdata pnp.ids for monitor vendor names");
    if (pnp_file) |file| pnp.addFileArg(.{ .cwd_relative = b.pathResolve(&.{file}) });
    const table = pnp.addOutputFileArg("pnp-id-table.c");
    pnp.addArg("pnp_id_table");
    di.addCSourceFile(.{ .file = table, .flags = &.{ "-std=c11", "-fwrapv", "-fno-strict-aliasing" } });
    const display_lib = b.addLibrary(.{ .name = "display-info", .root_module = di });

    const base = b.createModule(.{ .target = target, .optimize = optimize, .link_libc = true, .link_libcpp = true });
    configure(b, base, vk, spv, dxbc, display, generated.getDirectory());
    addSources(base, b.path(""), sources.util);
    addSources(base, b.path(""), sources.spirv);
    addSources(base, b.path(""), sources.vulkan);
    addSources(base, b.path(""), sources.wsi);
    addSources(base, b.path(""), sources.dxvk);
    base.linkLibrary(display_lib);
    base.linkSystemLibrary("setupapi", .{});
    addShaders(b, base, shaders.dxvk);
    const common = b.addLibrary(.{ .name = "dxvk", .root_module = base });

    const compiler_module = b.createModule(.{ .target = target, .optimize = optimize, .link_libc = true, .link_libcpp = true });
    compiler_module.addCSourceFiles(.{ .root = dxbc, .files = sources.dxbc, .flags = &.{ "-std=c++17", "-fwrapv", "-fno-strict-aliasing", "-DDXBC_SPV_ENABLE_SM3", "-DDXBC_SPV_ENABLE_SM5", "-DDXBC_SPV_ENABLE_SPIRV" } });
    const compiler = b.addLibrary(.{ .name = "dxbc_spv", .root_module = compiler_module });
    inline for (.{ "dxgi", "d3d11" }) |name| {
        const module = b.createModule(.{ .target = target, .optimize = optimize, .link_libc = true, .link_libcpp = true });
        configure(b, module, vk, spv, dxbc, display, generated.getDirectory());
        addSources(module, b.path(""), @field(sources, name));
        module.linkLibrary(common);
        module.linkLibrary(compiler);
        module.linkSystemLibrary("gdi32", .{});
        module.linkSystemLibrary("version", .{});
        if (comptime std.mem.eql(u8, name, "d3d11")) {
            module.linkSystemLibrary("dxgi", .{});
            addShaders(b, module, shaders.d3d11);
        }
        module.addWin32ResourceFile(.{ .file = b.path("src/" ++ name ++ "/version.rc") });
        const dll = b.addLibrary(.{
            .name = name,
            .linkage = .dynamic,
            .root_module = module,
            .win32_module_definition = b.path("src/" ++ name ++ "/" ++ name ++ ".def"),
        });
        b.installArtifact(dll);
    }
}

fn configure(b: *std.Build, module: *std.Build.Module, vk: std.Build.LazyPath, spv: std.Build.LazyPath, dxbc: std.Build.LazyPath, display: std.Build.LazyPath, generated: std.Build.LazyPath) void {
    module.addIncludePath(b.path("include"));
    module.addIncludePath(b.path("src/util"));
    module.addIncludePath(vk.path(b, "include"));
    module.addIncludePath(spv.path(b, "include"));
    module.addIncludePath(dxbc);
    module.addIncludePath(display.path(b, "include"));
    module.addIncludePath(generated);
    module.addCMacro("NOMINMAX", "1");
    module.addCMacro("_WIN32_WINNT", "0x0a00");
    module.addCMacro("DXVK_WSI_WIN32", "1");
}

fn addSources(module: *std.Build.Module, root: std.Build.LazyPath, files: []const []const u8) void {
    for (files) |file| {
        const flags: []const []const u8 = if (std.mem.endsWith(u8, file, ".c"))
            &.{ "-fwrapv", "-fno-strict-aliasing" }
        else
            &.{
                "-std=c++17",
                "-fwrapv",
                "-fno-strict-aliasing",
                "-msse3",
                "-Wno-microsoft-exception-spec",
            };
        module.addCSourceFile(.{
            .file = root.path(module.owner, file),
            .flags = flags,
        });
    }
}

fn addShaders(b: *std.Build, module: *std.Build.Module, files: []const []const u8) void {
    const outputs = b.addWriteFiles();
    for (files) |file| {
        const name = std.fs.path.stem(file);
        const compile = b.addSystemCommand(&.{ "glslang", "--quiet", "--target-env", "vulkan1.3", "--vn", name });
        compile.addFileArg(b.path(file));
        compile.addArg("-o");
        const header = compile.addOutputFileArg(b.fmt("{s}.h", .{name}));
        _ = outputs.addCopyFile(header, b.fmt("{s}.h", .{name}));
    }
    module.addIncludePath(outputs.getDirectory());
}
