const sdl3_build = @import("sdl3");
const std = @import("std");

const examples = [_]Example{
    .{ "basic-compute", &.{ "texturedQuad.vert", "texturedQuad.frag", "fillTexture.comp" } },
    .{ "basic-stencil", &.{ "positionColor.vert", "solidColor.frag" } },
    .{ "basic-triangle", &.{ "rawTriangle.vert", "solidColor.frag" } },
    .{ "basic-vertex-buffer", &.{ "positionColor.vert", "solidColor.frag" } },
    .{ "blit-2d-array", &.{ "texturedQuad.vert", "texturedQuadArray.frag" } },
    .{ "blit-cube", &.{ "skybox.vert", "skybox.frag" } },
    .{ "blit-mirror", &.{} },
    // TODO: BLOOM!
    .{ "clear-3d-slice", &.{} },
    .{ "clear-screen", &.{} },
    .{ "clear-screen-multi-window", &.{} },
    // TODO: COMPRESSED TEXTURES!
    // TODO: COMPUTE SAMPLER!
    .{ "compute-sprite-batch", &.{ "texturedQuadColorWithMatrix.vert", "texturedQuadColor.frag", "spriteBatch.comp" } },
    .{ "compute-uniforms", &.{"gradientTexture.comp"} },
    // TODO: COPY CONSISTENCY!
    // TODO: COPY AND READBACK!
    // TODO: CUBEMAP!
    .{ "cull-mode", &.{ "positionColor.vert", "solidColor.frag" } },
    // TODO: CUSTOM SAMPLING!
    // TODO: DEPTH ARRAY!
    // TODO: DEPTH SAMPLER!
    // TODO: DRAW INDIRECT!
    // TODO: GENERATE MIPMAPS!
    .{ "instanced-indexed", &.{ "positionColorInstanced.vert", "solidColor.frag" } },
    .{ "latency", &.{} },
    // TODO: PULL SPRITE BATCH!
    .{ "texture-2d-array", &.{ "texturedQuad.vert", "texturedQuadArray.frag" } },
    .{ "textured-quad", &.{ "texturedQuad.vert", "texturedQuad.frag" } },
    .{ "textured-quad-animated", &.{ "texturedQuadWithMatrix.vert", "texturedQuadWithMultiplyColor.frag" } },
    // TODO: TEXTURE TYPE TEST!
    // TODO: TONE MAPPING!
    .{ "triangle-msaa", &.{ "rawTriangle.vert", "solidColor.frag" } },
    .{ "window-resize", &.{ "rawTriangle.vert", "solidColor.frag" } },
};

const shaders = [_][]const u8{
    "positionColor.vert",
    "positionColorInstanced.vert",
    "rawTriangle.vert",
    "skybox.vert",
    "texturedQuad.vert",
    "texturedQuadColorWithMatrix.vert",
    "texturedQuadWithMatrix.vert",

    "skybox.frag",
    "solidColor.frag",
    "texturedQuad.frag",
    "texturedQuadArray.frag",
    "texturedQuadColor.frag",
    "texturedQuadWithMultiplyColor.frag",

    "fillTexture.comp",
    "gradientTexture.comp",
    "spriteBatch.comp",
};

const shader_features = std.StaticStringMap([]const std.Target.spirv.Feature).initComptime(&.{
    .{ "gradientTexture.comp", &.{.image_query} },
    .{ "skybox.vert", &.{.v1_4} },
    .{ "spriteBatch.comp", &.{ .SPV_KHR_variable_pointers, .v1_4 } },
    .{ "texturedQuadColorWithMatrix.vert", &.{.v1_4} },
    .{ "texturedQuadWithMatrix.vert", &.{.v1_4} },
});

const Example = struct {
    []const u8, // Name.
    []const []const u8, // Shader deps.
};

const ShaderFormat = enum {
    glsl,
    hlsl,
    zig,
};

fn compileShader(
    b: *std.Build,
    shadercross: sdl3_build.shadercross.Cli,
    shader_metadata2zon: *std.Build.Step.Compile,
    write_files: *std.Build.Step.WriteFile,
    shader_format: ShaderFormat,
    name: []const u8,
    gpu_debug: bool,
    comptime features: []const std.Target.spirv.Feature,
) sdl3_build.shaders.ShaderFiles {
    const shader_formats = std.EnumSet(sdl3_build.shaders.ShadercrossFormat).initMany(&.{
        .dxil,
        .msl,
        .spirv,
        .zon,
    });

    const stage: sdl3_build.shaders.ShadercrossStage = if (std.mem.endsWith(u8, name, ".vert")) .vertex else if (std.mem.endsWith(u8, name, ".frag")) .fragment else if (std.mem.endsWith(u8, name, ".comp")) .compute else @panic(b.fmt("No stage detected for shader {s}", .{name}));
    return switch (shader_format) {
        .glsl => sdl3_build.shaders.compileGlslForFormats(
            b,
            .{
                .input = b.path(b.fmt("shaders/glsl/{s}.glsl", .{name})),
                .shadercross = shadercross,
                .stage = stage,
                .debug = gpu_debug,
                .shader_metadata2zon = shader_metadata2zon,
            },
            shader_formats,
            name,
            write_files,
        ),
        .hlsl => sdl3_build.shaders.compileHlslForFormats(
            b,
            .{
                .input = b.path(b.fmt("shaders/hlsl/{s}.hlsl", .{name})),
                .shadercross = shadercross,
                .stage = stage,
                .debug = gpu_debug,
                .shader_metadata2zon = shader_metadata2zon,
            },
            shader_formats,
            name,
            write_files,
            true,
        ),
        .zig => sdl3_build.shaders.compileZigForFormats(
            b,
            .{
                .input = b.path(b.fmt("shaders/zig/{s}.zig", .{name})),
                .shadercross = shadercross,
                .stage = stage,
                .debug = gpu_debug,
                .shader_metadata2zon = shader_metadata2zon,
            },
            shader_formats,
            name,
            write_files,
            features,
        ),
    };
}

fn setupExample(
    b: *std.Build,
    sdl3: *std.Build.Module,
    options: *std.Build.Step.Options,
    name: []const u8,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
) struct { *std.Build.Step.Compile, *std.Build.Step.InstallArtifact } {
    const exe_mod = b.createModule(.{
        .root_source_file = b.path(b.fmt("src/{s}.zig", .{name})),
        .target = target,
        .optimize = optimize,
    });
    exe_mod.addImport("sdl3", sdl3);
    exe_mod.addOptions("options", options);

    const exe = b.addExecutable(.{
        .name = name,
        .root_module = exe_mod,
    });
    return .{ exe, b.addInstallArtifact(exe, .{}) };
}

pub fn build(
    b: *std.Build,
) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const sdl3 = b.dependency("sdl3", .{
        .target = target,
        .optimize = optimize,
    });
    const sdl3_mod = sdl3.module("sdl3");
    const options = b.addOptions();

    const shader_format = b.option(ShaderFormat, "shader_format", "Shader format to use") orelse .zig;
    const gpu_debug = b.option(bool, "gpu_debug", "Enable GPU debugging functionality") orelse false;
    options.addOption(bool, "gpu_debug", gpu_debug);

    const shadercross = sdl3_build.shadercross.cli(sdl3.builder, .{ .target = b.graph.host }) orelse return;
    const shader_metadata2zon = sdl3_build.shaders.compileShaderMetadata2Zon(sdl3.builder);
    const write_files = b.addWriteFiles();

    var compiled_shaders = std.StringHashMap(sdl3_build.shaders.ShaderFiles).init(b.allocator);
    defer compiled_shaders.deinit();
    inline for (shaders) |shader| {
        try compiled_shaders.put(shader, compileShader(
            b,
            shadercross,
            shader_metadata2zon,
            write_files,
            shader_format,
            shader,
            gpu_debug,
            comptime shader_features.get(shader) orelse &.{},
        ));
    }

    const examples_step = b.step("examples", "Build all examples");
    const run_example: ?[]const u8 = b.option([]const u8, "example", "The example name for running an example") orelse null;
    const run = b.step("run", "Run an example with -Dexample=<example_name> option");
    for (examples) |example| {
        const exe, const install_artifact = setupExample(b, sdl3_mod, options, example[0], target, optimize);
        examples_step.dependOn(&install_artifact.step);
        if (run_example) |run_example_name| {
            if (std.mem.eql(u8, run_example_name, example[0])) {
                const run_art = b.addRunArtifact(exe);
                run_art.step.dependOn(&install_artifact.step);
                run.dependOn(&run_art.step);
            }
        }

        for (example[1]) |shader_dep| {
            try compiled_shaders.getPtr(shader_dep).?.addSource(b, exe.root_module, write_files);
        }
    }
}
