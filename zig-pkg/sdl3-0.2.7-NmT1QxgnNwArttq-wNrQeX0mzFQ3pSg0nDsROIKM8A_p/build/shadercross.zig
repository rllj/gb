const std = @import("std");

const ExtensionConfig = @import("ExtensionConfig.zig");

/// Options for SDL shadercross.
pub const Options = struct {};

/// Information for running shadercross.
pub const Cli = struct {
    executable: union(enum) {
        system: []const u8,
        path: struct {
            run_with_env: ?*std.Build.Step.Compile,
            path: std.Build.LazyPath,
            dlls: std.Build.LazyPath,
        },
        compile: *std.Build.Step.Compile,
    },
    dxc: ?Dxc,

    /// Run the CLI.
    pub fn run(
        self: Cli,
        b: *std.Build,
    ) *std.Build.Step.Run {
        return switch (self.executable) {
            .system => |system| b.addSystemCommand(&.{system}),
            .path => |path| brk: {
                const run_file = if (path.run_with_env) |run_with_env| brk2: {
                    const r = b.addRunArtifact(run_with_env);
                    r.addDirectoryArg(path.dlls);
                    r.addFileArg(path.path);
                    break :brk2 r;
                } else b.addRunFile(path.path);
                break :brk run_file;
            },
            .compile => |compile| brk: {
                std.debug.print("Compiling sdl-shadercross from scratch... Consider precompiling and adding sdl-shadercross to path", .{});
                break :brk b.addRunArtifact(compile);
            },
        };
    }
};

pub const CliConfig = struct {
    target: std.Build.ResolvedTarget,
    system_include_path: ?std.Build.LazyPath = null,
    use_sdl_dep_lib: bool = true,
    dxc_support: bool = true,
    force_build: bool = false,
};

pub const Dxc = struct {
    dxcompiler: ?*std.Build.Step.Compile,
    dxil: ?*std.Build.Step.Compile,
};

// Most of this is copied from https://github.com/Beyley/SDL_shadercross_zig/blob/master/build.zig.
fn addDeps(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    system_include_path: ?std.Build.LazyPath,
    sdl_dep_lib: ?*std.Build.Step.Compile,
    link_cli: bool,
    dxc_support: bool,
    module: *std.Build.Step.Compile,
) ?Dxc {
    const upstream = b.lazyDependency("sdl_shadercross", .{}) orelse return null;
    const dxc_dep: ?*std.Build.Dependency = if (dxc_support)
        b.lazyDependency("dxc", .{
            .target = target,
            .optimize = optimize,
        }) orelse return null
    else
        null;

    if (system_include_path) |val| {
        module.root_module.addSystemIncludePath(val);
    }

    if (sdl_dep_lib) |sdl_lib| {
        module.root_module.linkLibrary(sdl_lib);
    } else module.root_module.linkSystemLibrary("sdl3", .{});

    module.root_module.addIncludePath(upstream.path("include"));
    module.root_module.addCSourceFiles(
        .{
            .root = upstream.path("src"),
            .files = if (link_cli) &.{
                "cli.c",
                "SDL_shadercross.c",
            } else &.{
                "SDL_shadercross.c",
            },
            .flags = if (dxc_support) &.{"-DSDL_SHADERCROSS_DXC"} else &.{},
        },
    );

    const spirv_headers = b.lazyDependency("spirv_headers", .{}) orelse return null;
    const spirv_cross = b.lazyDependency("spirv_cross", .{
        .target = target,
        .optimize = .ReleaseFast, // There is a C bug in spirv-cross upstream! Ignore undefined behavior for now.
        .spv_cross_reflect = true,
        .spv_cross_cpp = false,
    }) orelse return null;
    module.root_module.addIncludePath(spirv_headers.path("include/spirv/1.2/"));
    module.root_module.linkLibrary(spirv_cross.artifact("spirv-cross-c"));

    if (dxc_support) {
        const dxcompiler = dxc_dep.?.artifact("dxcompiler");
        module.root_module.linkLibrary(dxcompiler);
        const dxil = dxc_dep.?.artifact("dxil");
        module.root_module.linkLibrary(dxil);
        return .{ .dxcompiler = dxcompiler, .dxil = dxil };
    }
    return .{ .dxcompiler = null, .dxil = null };
}

fn getShadercrossPath(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
) union(enum) { lazied: void, data: ?struct { path: std.Build.LazyPath, dlls: std.Build.LazyPath } } {
    const dep = switch (target.result.os.tag) {
        .linux => switch (target.result.cpu.arch) {
            .x86_64 => b.lazyDependency("shadercross_binaries", .{}) orelse return .{ .lazied = {} },
            else => return .{ .data = null },
        },
        .windows => switch (target.result.cpu.arch) {
            .x86_64 => b.lazyDependency("shadercross_binaries", .{}) orelse return .{ .lazied = {} },
            else => return .{ .data = null },
        },
        else => return .{ .data = null },
    };
    return .{
        .data = switch (target.result.os.tag) {
            .linux => switch (target.result.cpu.arch) {
                .x86_64 => .{ .path = dep.path("linux-x86_64/shadercross-cli"), .dlls = dep.path("linux-x86_64") },
                else => null,
            },
            .windows => switch (target.result.cpu.arch) {
                .x86_64 => .{ .path = dep.path("windows-x86_64/shadercross-cli.exe"), .dlls = dep.path("windows-x86_64") },
                else => null,
            },
            else => null,
        },
    };
}

/// Build the CLI executable.
pub fn cli(
    b: *std.Build,
    config: CliConfig,
) ?Cli {
    if (!config.force_build) {
        if (b.findProgram(.{ .names = &.{
            "shadercross-cli",
        } })) |path|
            return .{
                .executable = .{
                    .system = path,
                },
                .dxc = null,
            };

        const shadercross_path = switch (getShadercrossPath(b, config.target)) {
            .lazied => return null,
            .data => |data| data,
        };
        if (shadercross_path) |path| {
            return .{
                .executable = .{
                    .path = .{
                        .path = path.path,
                        .dlls = path.dlls,
                        .run_with_env = if (config.target.result.os.tag == .linux) b.addExecutable(.{
                            .name = "run_with_env",
                            .root_module = b.createModule(.{
                                .root_source_file = b.path("build/tools/run_with_env.zig"),
                                .target = config.target,
                                .optimize = .fast,
                            }),
                        }) else null,
                    },
                },
                .dxc = null,
            };
        }
    }

    const exe = b.addExecutable(.{
        .name = "shadercross-cli",
        .root_module = b.createModule(.{
            .link_libc = true,
            .target = config.target,
            .optimize = .ReleaseFast,
        }),
    });

    const sdl_dep_lib: ?*std.Build.Step.Compile = if (config.use_sdl_dep_lib) brk: {
        const lib = (b.lazyDependency("sdl", .{
            .target = config.target,
            .optimize = .ReleaseFast,
        }) orelse return null).artifact("SDL3");
        if (config.system_include_path) |val|
            lib.root_module.addSystemIncludePath(val);
        break :brk lib;
    } else null;
    const dxc = addDeps(b, config.target, .ReleaseFast, config.system_include_path, sdl_dep_lib, true, config.dxc_support, exe) orelse return null;
    return .{
        .executable = .{
            .compile = exe,
        },
        .dxc = dxc,
    };
}

pub fn setup(
    b: *std.Build,
    extension_config: ExtensionConfig,
    options: Options,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    dxc_support: bool,
) void {
    _ = options;

    const upstream = b.lazyDependency("sdl_shadercross", .{}) orelse return;

    const lib = b.addLibrary(.{
        .name = "SDL3_shadercross",
        .version = .{ .major = 3, .minor = 0, .patch = 0 },
        .linkage = extension_config.linkage,
        .root_module = b.createModule(.{
            .target = target,
            .optimize = optimize,
            .link_libc = true,
        }),
    });
    if (addDeps(b, target, optimize, extension_config.system_include_path, extension_config.sdl_dep_lib, false, dxc_support, lib) == null)
        return;

    extension_config.translate_c.addIncludePath(upstream.path("include"));
    lib.root_module.addIncludePath(upstream.path("include"));
    lib.root_module.addIncludePath(upstream.path("src"));

    extension_config.sdl3.linkLibrary(lib);
}
