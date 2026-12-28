const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addLibrary(.{
        .linkage = .static,
        .name = "hbbridge_zig",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/zig/runtime/hbbridge.runtime.zig"),
            .target = target,
            .optimize = optimize,
            .pic = if (target.result.os.tag == .linux) true else null,
        }),
    });

    // hbmk2 accepts explicit .a paths. Keep Windows and Linux archives distinct.
    const install = b.addInstallArtifact(lib, .{
        .dest_sub_path = if (target.result.os.tag == .windows) "hbbridge_zig.a" else null,
    });
    b.getInstallStep().dependOn(&install.step);
}
