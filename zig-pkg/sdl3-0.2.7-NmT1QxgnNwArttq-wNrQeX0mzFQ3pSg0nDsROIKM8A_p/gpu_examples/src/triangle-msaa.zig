const options = @import("options");
const sdl3 = @import("sdl3");
const std = @import("std");

comptime {
    _ = sdl3.main_callbacks;
}

// Disable main hack.
pub const _start = void;
pub const WinMainCRTStartup = void;

const example_name = "Triangle MSAA";

const init_flags = sdl3.InitFlags{ .video = true };
const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .dxil = true,
    .msl = true,
    .spirv = true,
};

// Shaders.
const vert_shader = @import("rawTriangle.vert.zig");
const frag_shader = @import("solidColor.frag.zig");
const vert_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(vert_shader);
const frag_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(frag_shader);
comptime {
    sdl3.extras.gpu.ensureCompatibleGraphicsShadersComptime(
        vert_shader_metadata,
        frag_shader_metadata,
    );
}

const screen_width = 640;
const screen_height = 480;

const max_num_samples = 4;

const AppState = struct {
    device: sdl3.gpu.Device,
    window: sdl3.video.Window,
    pipelines: [max_num_samples]sdl3.gpu.GraphicsPipeline,
    msaaRenderTextures: [max_num_samples]sdl3.gpu.Texture,
    resolve_texture: sdl3.gpu.Texture,
    sample_counts: usize,
    curr_sample_count_ind: usize = 0,
};

pub fn init(
    init_data: sdl3.Init,
) !struct { AppState, sdl3.AppResult } {

    // SDL3 setup.
    _ = try sdl3.setMemoryFunctionsByAllocator(init_data.gpa);
    sdl3.log.setLogOutputFunction(void, &sdl3.extras.loggers.zigLog, null);
    try sdl3.init(init_flags);

    // Get our GPU device that supports available shader formats.
    const device = try sdl3.gpu.Device.init(shader_formats, options.gpu_debug, null);
    errdefer device.deinit();

    // Make our demo window.
    const window = try sdl3.video.Window.init(example_name, screen_width, screen_height, .{});
    errdefer window.deinit();
    try device.claimWindow(window);

    // Prepare pipelines.
    const vertex_shader = try sdl3.extras.gpu.loadGraphicsShaderEmbeddedWithMetadata(device, vert_shader);
    defer device.releaseShader(vertex_shader);
    const fragment_shader = try sdl3.extras.gpu.loadGraphicsShaderEmbeddedWithMetadata(device, frag_shader);
    defer device.releaseShader(fragment_shader);
    const swapchain_format = try device.getSwapchainTextureFormat(window);
    var pipeline_create_info = sdl3.gpu.GraphicsPipelineCreateInfo{
        .target_info = .{
            .color_target_descriptions = &.{
                .{
                    .format = swapchain_format,
                },
            },
        },
        .vertex_shader = vertex_shader,
        .fragment_shader = fragment_shader,
    };
    var pipelines: [max_num_samples]sdl3.gpu.GraphicsPipeline = undefined;
    var num_pipelines_init: usize = 0;
    var textures: [max_num_samples]sdl3.gpu.Texture = undefined;
    var num_textures_init: usize = 0;
    var sample_counts: usize = 0;
    errdefer for (0..num_pipelines_init) |pipeline_ind|
        device.releaseGraphicsPipeline(pipelines[pipeline_ind]);
    errdefer for (0..num_textures_init) |texture_ind|
        device.releaseTexture(textures[texture_ind]);

    for (0..max_num_samples) |num_samples| {
        const sample_count: sdl3.gpu.SampleCount = @fromBackingInt(@intCast(num_samples));
        if (!device.textureSupportsSampleCount(swapchain_format, sample_count))
            continue;
        pipeline_create_info.multisample_state = .{ .sample_count = sample_count };

        pipelines[sample_counts] = try device.createGraphicsPipeline(pipeline_create_info);
        num_pipelines_init += 1;
        textures[sample_counts] = try device.createTexture(.{
            .texture_type = .two_dimensional,
            .width = screen_width,
            .height = screen_height,
            .layer_count_or_depth = 1,
            .num_levels = 1,
            .format = swapchain_format,
            .usage = .{ .color_target = true, .sampler = sample_count == .no_multisampling },
            .sample_count = sample_count,
        });
        num_textures_init += 1;
        sample_counts += 1;
    }

    // Create resolve texture.
    const resolve_texture = try device.createTexture(.{
        .texture_type = .two_dimensional,
        .width = screen_width,
        .height = screen_height,
        .layer_count_or_depth = 1,
        .num_levels = 1,
        .format = swapchain_format,
        .usage = .{ .color_target = true, .sampler = true },
    });
    errdefer device.releaseTexture(resolve_texture);

    // Finish setup.
    try sdl3.log.log("Press left/right to cycle between sample counts", .{});
    try sdl3.log.log(
        "Sample Count: {s}",
        .{@tagName(sdl3.gpu.SampleCount.no_multisampling)},
    );
    return .{
        .{
            .device = device,
            .window = window,
            .pipelines = pipelines,
            .msaaRenderTextures = textures,
            .resolve_texture = resolve_texture,
            .sample_counts = sample_counts,
        },
        .run,
    };
}

pub fn iterate(
    app_state: *AppState,
) !sdl3.AppResult {

    // Get command buffer and swapchain texture.
    const cmd_buf = try app_state.device.acquireCommandBuffer();
    const swapchain_texture, const swapchain_width, const swapchain_height = try cmd_buf.waitAndAcquireSwapchainTexture(app_state.window);
    if (swapchain_texture) |texture| {

        // Start a render pass if the swapchain texture is available. Make sure to clear it.
        const resolve = @as(sdl3.gpu.SampleCount, @fromBackingInt(@intCast(app_state.curr_sample_count_ind))) != .no_multisampling;
        {
            const render_pass = cmd_buf.beginRenderPass(&.{
                sdl3.gpu.ColorTargetInfo{
                    .texture = app_state.msaaRenderTextures[app_state.curr_sample_count_ind],
                    .clear_color = .{ .r = 1, .g = 1, .b = 1, .a = 1 },
                    .load = .clear,
                    .store = if (resolve) .resolve else .store,
                    .resolve_texture = if (resolve) app_state.resolve_texture else .{ .value = null },
                },
            }, null);
            defer render_pass.end();
            render_pass.bindGraphicsPipeline(app_state.pipelines[app_state.curr_sample_count_ind]);
            render_pass.drawPrimitives(3, 1, 0, 0);
        }
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = if (resolve) app_state.resolve_texture else app_state.msaaRenderTextures[app_state.curr_sample_count_ind],
                .region = .{ .x = screen_width / 4, .y = 0, .w = screen_width / 2, .h = screen_height / 2 },
            },
            .destination = .{
                .texture = texture,
                .region = .{ .x = 0, .y = 0, .w = swapchain_width, .h = swapchain_height },
            },
            .load_op = .do_not_care,
            .filter = .linear,
        });
    }

    // Finally submit the command buffer.
    try cmd_buf.submit();

    return .run;
}

pub fn event(
    app_state: *AppState,
    curr_event: sdl3.events.Event,
) !sdl3.AppResult {
    switch (curr_event) {
        .key_down => |key| {
            if (!key.repeat) {
                var changed = false;
                if (key.key) |val| switch (val) {
                    .left => {
                        if (app_state.curr_sample_count_ind == 0) {
                            app_state.curr_sample_count_ind = app_state.sample_counts - 1;
                        } else app_state.curr_sample_count_ind -= 1;
                        changed = true;
                    },
                    .right => {
                        if (app_state.curr_sample_count_ind >= app_state.sample_counts - 1) {
                            app_state.curr_sample_count_ind = 0;
                        } else app_state.curr_sample_count_ind += 1;
                        changed = true;
                    },
                    else => {},
                };
                if (changed) {
                    try sdl3.log.log(
                        "Sample Count: {s}",
                        .{@tagName(@as(sdl3.gpu.SampleCount, @fromBackingInt(@intCast(app_state.curr_sample_count_ind))))},
                    );
                }
            }
        },
        .terminating => return .success,
        .quit => return .success,
        else => {},
    }
    return .run;
}

pub fn quit(
    app_state: ?*AppState,
    result: sdl3.AppResult,
) void {
    _ = result;
    if (app_state) |val| {
        for (0..val.sample_counts) |ind| {
            val.device.releaseGraphicsPipeline(val.pipelines[ind]);
            val.device.releaseTexture(val.msaaRenderTextures[ind]);
        }
        val.device.releaseTexture(val.resolve_texture);
        val.device.releaseWindow(val.window);
        val.window.deinit();
        val.device.deinit();
    }

    sdl3.quit(init_flags);
    sdl3.shutdown();
}
