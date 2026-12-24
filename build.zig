const std = @import("std");
pub fn build(b: *std.Build) void {
    const jobs = b.option(u32, "jobs", "Component build parallelism") orelse 4;
    const output = b.option([]const u8, "build-dir", "Out-of-tree build directory") orelse "zig-component-build";

    const setup = b.addSystemCommand(&.{ "meson", "setup" });
    setup.addArg(b.pathResolve(&.{output}));
    setup.addDirectoryArg(b.path(""));
    const cross = b.option([]const u8, "cross-file", "Meson cross file, for example build-win64.txt");
    if (cross) |path| {
        setup.addArg("--cross-file");
        setup.addFileArg(b.path(path));
    }
    if (b.option([]const []const u8, "configure-arg", "Repeat for each argument to the component configure command")) |args| setup.addArgs(args);
    b.step("configure", "Configure DXVK with Meson; additional options follow --").dependOn(&setup.step);
    const compile = b.addSystemCommand(&.{ "meson", "compile", "-C", b.pathResolve(&.{output}), "-j", b.fmt("{d}", .{jobs}) });
    b.default_step = b.step("build", "Compile an explicitly configured DXVK tree");
    b.default_step.dependOn(&compile.step);
    const test_cmd = b.addSystemCommand(&.{ "meson", "test", "-C", b.pathResolve(&.{output}), "--print-errorlogs" });
    b.step("test", "Run the component's configured Meson tests").dependOn(&test_cmd.step);
    const install = b.addSystemCommand(&.{ "meson", "install", "-C", b.pathResolve(&.{output}), "--destdir" });
    install.addDirectoryArg(.{ .relative = .{ .base = .install_prefix, .sub_path = "" } });
    b.getInstallStep().dependOn(&install.step);
}
