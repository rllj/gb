const options = @import("options");
const sdl3 = @import("sdl3");
const std = @import("std");

comptime {
    _ = sdl3.main_callbacks;
}

// Disable main hack.
pub const _start = void;
pub const WinMainCRTStartup = void;

const example_name = "Compute Uniforms";

const init_flags = sdl3.InitFlags{ .video = true };
const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .dxil = true,
    .msl = true,
    .spirv = true,
};

// Shaders.
const comp_shader = @import("gradientTexture.comp.zig");
const comp_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(comp_shader);

const window_width = 640;
const window_height = 480;

const AppState = struct {
    device: sdl3.gpu.Device,
    window: sdl3.video.Window,
    gradient_render_texture: sdl3.gpu.Texture,
    gradient_render_pipeline: sdl3.gpu.ComputePipeline,
};

pub fn init(
    init_data: sdl3.Init,
) !struct { AppState, sdl3.AppResult } {

    // SDL3 setup.
    _ = try sdl3.setMemoryFunctionsByAllocator(init_data.gpa);
    sdl3.log.setLogOutputFunction(void, &sdl3.extras.loggers.zigLog, null);
    try sdl3.init(init_flags);

    // Get our GPU device that supports SPIR-V.
    const device = try sdl3.gpu.Device.init(shader_formats, options.gpu_debug, null);
    errdefer device.deinit();

    // Make our demo window.
    const window = try sdl3.video.Window.init(example_name, window_width, window_height, .{});
    errdefer window.deinit();
    try device.claimWindow(window);

    // Create compute pipeline.
    const gradient_texture_pipeline = try sdl3.extras.gpu.loadComputePipelineEmbeddedWithMetadata(device, comp_shader);
    errdefer device.releaseComputePipeline(gradient_texture_pipeline);

    // Prepare texture.
    const gradient_render_texture = try device.createTexture(.{
        .format = .r8g8b8a8_unorm,
        .width = window_width,
        .height = window_width,
        .layer_count_or_depth = 1,
        .num_levels = 1,
        .usage = .{ .compute_storage_write = true, .sampler = true },
    });
    errdefer device.releaseTexture(gradient_render_texture);

    // Finish setup.
    return .{
        .{
            .device = device,
            .window = window,
            .gradient_render_texture = gradient_render_texture,
            .gradient_render_pipeline = gradient_texture_pipeline,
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
        {
            const compute_pass = cmd_buf.beginComputePass(
                &.{
                    .{ .texture = app_state.gradient_render_texture, .cycle = true },
                },
                &.{},
            );
            defer compute_pass.end();
            compute_pass.bindPipeline(app_state.gradient_render_pipeline);
            cmd_buf.pushComputeUniformData(0, std.mem.asBytes(&(@as(f32, @floatFromInt(sdl3.timer.getMillisecondsSinceInit())) / 1000)));
            compute_pass.dispatch(
                swapchain_width / comp_shader_metadata.threadcount_x,
                swapchain_height / comp_shader_metadata.threadcount_y,
                comp_shader_metadata.threadcount_z,
            );
        }
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = app_state.gradient_render_texture,
                .region = .{ .x = 0, .y = 0, .w = window_width, .h = window_height },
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
    _ = app_state;
    switch (curr_event) {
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
        val.device.releaseComputePipeline(val.gradient_render_pipeline);
        val.device.releaseTexture(val.gradient_render_texture);
        val.device.releaseWindow(val.window);
        val.window.deinit();
        val.device.deinit();
    }

    sdl3.quit(init_flags);
    sdl3.shutdown();
}
