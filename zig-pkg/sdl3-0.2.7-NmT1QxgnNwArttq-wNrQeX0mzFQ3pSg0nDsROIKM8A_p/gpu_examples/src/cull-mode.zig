const options = @import("options");
const sdl3 = @import("sdl3");
const std = @import("std");

comptime {
    _ = sdl3.main_callbacks;
}

// Disable main hack.
pub const _start = void;
pub const WinMainCRTStartup = void;

const example_name = "Cull Mode";

const init_flags = sdl3.InitFlags{ .video = true };
const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .dxil = true,
    .msl = true,
    .spirv = true,
};

// Shaders.
const vert_shader = @import("positionColor.vert.zig");
const frag_shader = @import("solidColor.frag.zig");
const vert_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(vert_shader);
const frag_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(frag_shader);
comptime {
    sdl3.extras.gpu.ensureCompatibleGraphicsShadersComptime(
        vert_shader_metadata,
        frag_shader_metadata,
    );
}

const window_width = 640;
const window_height = 480;

const Vertex = extern struct {
    pos: [3]f32,
    color: [4]u8,
};

const vertices: struct {
    cw: [3]Vertex = .{
        .{ .pos = .{ -1, -1, 0 }, .color = .{ 255, 0, 0, 255 } },
        .{ .pos = .{ 1, -1, 0 }, .color = .{ 0, 255, 0, 255 } },
        .{ .pos = .{ 0, 1, 0 }, .color = .{ 0, 0, 255, 255 } },
    },
    ccw: [3]Vertex = .{
        .{ .pos = .{ 0, 1, 0 }, .color = .{ 255, 0, 0, 255 } },
        .{ .pos = .{ 1, -1, 0 }, .color = .{ 0, 255, 0, 255 } },
        .{ .pos = .{ -1, -1, 0 }, .color = .{ 0, 0, 255, 255 } },
    },
} = .{};
const vertices_bytes = std.mem.asBytes(&vertices);
const vertices_cw_offset = @offsetOf(@TypeOf(vertices), "cw");
const vertices_ccw_offset = @offsetOf(@TypeOf(vertices), "ccw");
const vertices_cw_size = @sizeOf(@FieldType(@TypeOf(vertices), "cw"));
const vertices_ccw_size = @sizeOf(@FieldType(@TypeOf(vertices), "ccw"));

const mode_names = [_][:0]const u8{
    "CW_CullNone",
    "CW_CullFront",
    "CW_CullBack",
    "CCW_CullNone",
    "CCW_CullFront",
    "CCW_CullBack",
};

const AppState = struct {
    device: sdl3.gpu.Device,
    window: sdl3.video.Window,
    pipelines: [mode_names.len]sdl3.gpu.GraphicsPipeline,
    vertex_buffer_cw: sdl3.gpu.Buffer,
    vertex_buffer_ccw: sdl3.gpu.Buffer,
    curr_mode: usize = 0,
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

    // Prepare pipelines.
    const vertex_shader = try sdl3.extras.gpu.loadGraphicsShaderEmbeddedWithMetadata(device, vert_shader);
    defer device.releaseShader(vertex_shader);
    const fragment_shader = try sdl3.extras.gpu.loadGraphicsShaderEmbeddedWithMetadata(device, frag_shader);
    defer device.releaseShader(fragment_shader);
    var pipeline_create_info = sdl3.gpu.GraphicsPipelineCreateInfo{
        .target_info = .{
            .color_target_descriptions = &.{
                .{
                    .format = try device.getSwapchainTextureFormat(window),
                },
            },
        },
        .vertex_shader = vertex_shader,
        .fragment_shader = fragment_shader,
        .vertex_input_state = .{
            // .vertex_buffer_descriptions = vertex_buffers_info.vertex_buffer_descriptions,
            // .vertex_attributes = vertex_buffers_info.vertex_attributes,
            .vertex_buffer_descriptions = &.{
                .{
                    .slot = 0,
                    .pitch = @sizeOf(Vertex),
                    .input_rate = .vertex,
                },
            },
            .vertex_attributes = &.{
                .{
                    .location = 0,
                    .buffer_slot = 0,
                    .format = .f32x3,
                    .offset = @offsetOf(Vertex, "pos"),
                },
                .{
                    .location = 1,
                    .buffer_slot = 0,
                    .format = .u8x4_normalized,
                    .offset = @offsetOf(Vertex, "color"),
                },
            },
        },
    };

    // Prepare vertex buffers.
    const vertex_buffer_cw = try device.createBuffer(.{
        .usage = .{ .vertex = true },
        .size = vertices_cw_size,
    });
    errdefer device.releaseBuffer(vertex_buffer_cw);
    const vertex_buffer_ccw = try device.createBuffer(.{
        .usage = .{ .vertex = true },
        .size = vertices_ccw_size,
    });
    errdefer device.releaseBuffer(vertex_buffer_ccw);

    // Setup transfer buffer.
    const transfer_buffer = try device.createTransferBuffer(.{
        .usage = .upload,
        .size = vertices_bytes.len,
    });
    defer device.releaseTransferBuffer(transfer_buffer);
    {
        const transfer_buffer_mapped = try device.mapTransferBuffer(transfer_buffer, false);
        defer device.unmapTransferBuffer(transfer_buffer);
        @memcpy(transfer_buffer_mapped, vertices_bytes);
    }

    // Upload transfer data.
    const cmd_buf = try device.acquireCommandBuffer();
    {
        const copy_pass = cmd_buf.beginCopyPass();
        defer copy_pass.end();
        copy_pass.uploadToBuffer(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = vertices_cw_offset,
            },
            .{
                .buffer = vertex_buffer_cw,
                .offset = 0,
                .size = vertices_cw_size,
            },
            false,
        );
        copy_pass.uploadToBuffer(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = vertices_ccw_offset,
            },
            .{
                .buffer = vertex_buffer_ccw,
                .offset = 0,
                .size = vertices_ccw_size,
            },
            false,
        );
    }
    try cmd_buf.submit();

    try sdl3.log.log("Press Left/Right to switch between modes", .{});
    try sdl3.log.log("Current Mode: {s}", .{mode_names[0]});

    // Prevent potential errdefer leaks by making the pipelines here.
    var pipelines: [mode_names.len]sdl3.gpu.GraphicsPipeline = undefined;
    var num_pipelines_made: usize = 0;
    for (0..pipelines.len) |i| {
        pipeline_create_info.rasterizer_state.cull_mode = @fromBackingInt(@intCast(i % 3));
        pipeline_create_info.rasterizer_state.front_face = if (i > 2) .clockwise else .counter_clockwise;
        pipelines[i] = try device.createGraphicsPipeline(pipeline_create_info);
        num_pipelines_made += 1;
    }
    errdefer for (0..num_pipelines_made) |pipeline_made_ind|
        device.releaseGraphicsPipeline(pipelines[pipeline_made_ind]);

    // Finish setup.
    return .{
        .{
            .device = device,
            .window = window,
            .pipelines = pipelines,
            .vertex_buffer_cw = vertex_buffer_cw,
            .vertex_buffer_ccw = vertex_buffer_ccw,
        },
        .run,
    };
}

pub fn iterate(
    app_state: *AppState,
) !sdl3.AppResult {

    // Get command buffer and swapchain texture.
    const cmd_buf = try app_state.device.acquireCommandBuffer();
    const swapchain_texture, _, _ = try cmd_buf.waitAndAcquireSwapchainTexture(app_state.window);
    if (swapchain_texture) |texture| {

        // Start a render pass if the swapchain texture is available. Make sure to clear it.
        const render_pass = cmd_buf.beginRenderPass(&.{
            sdl3.gpu.ColorTargetInfo{
                .texture = texture,
                .clear_color = .{ .r = 0, .g = 0, .b = 0, .a = 1 },
                .load = .clear,
            },
        }, null);
        defer render_pass.end();

        // Choose the pipeline currently set.
        render_pass.bindGraphicsPipeline(app_state.pipelines[app_state.curr_mode]);

        // Bind the vertex buffers then draw the primitives.
        render_pass.setViewport(.{ .region = .{ .x = 0, .y = 0, .w = 320, .h = 480 } });
        render_pass.bindVertexBuffers(0, &.{
            .{ .buffer = app_state.vertex_buffer_cw, .offset = 0 },
        });
        render_pass.drawPrimitives(3, 1, 0, 0);
        render_pass.setViewport(.{ .region = .{ .x = 320, .y = 0, .w = 320, .h = 480 } });
        render_pass.bindVertexBuffers(0, &.{
            .{ .buffer = app_state.vertex_buffer_ccw, .offset = 0 },
        });
        render_pass.drawPrimitives(3, 1, 0, 0);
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
            if (!key.repeat)
                if (key.key) |val| switch (val) {
                    .left => {
                        if (app_state.curr_mode == 0) {
                            app_state.curr_mode = app_state.pipelines.len - 1;
                        } else app_state.curr_mode -= 1;
                        try sdl3.log.log("Current Mode: {s}", .{mode_names[app_state.curr_mode]});
                    },
                    .right => {
                        if (app_state.curr_mode >= app_state.pipelines.len - 1) {
                            app_state.curr_mode = 0;
                        } else app_state.curr_mode += 1;
                        try sdl3.log.log("Current Mode: {s}", .{mode_names[app_state.curr_mode]});
                    },
                    else => {},
                };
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
        val.device.releaseBuffer(val.vertex_buffer_ccw);
        val.device.releaseBuffer(val.vertex_buffer_cw);
        for (val.pipelines) |pipeline| {
            val.device.releaseGraphicsPipeline(pipeline);
        }
        val.device.releaseWindow(val.window);
        val.window.deinit();
        val.device.deinit();
    }

    sdl3.quit(init_flags);
    sdl3.shutdown();
}
