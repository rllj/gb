const options = @import("options");
const sdl3 = @import("sdl3");
const std = @import("std");

comptime {
    _ = sdl3.main_callbacks;
}

// Disable main hack.
pub const _start = void;
pub const WinMainCRTStartup = void;

const example_name = "Blit 2d Array";

const init_flags = sdl3.InitFlags{ .video = true };
const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .dxil = true,
    .msl = true,
    .spirv = true,
};

// Shaders.
const vert_shader = @import("texturedQuad.vert.zig");
const frag_shader = @import("texturedQuadArray.frag.zig");
const vert_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(vert_shader);
const frag_shader_metadata = sdl3.extras.gpu.getShaderMetadataField(frag_shader);
comptime {
    sdl3.extras.gpu.ensureCompatibleGraphicsShadersComptime(
        vert_shader_metadata,
        frag_shader_metadata,
    );
}

const ravioli_bmp = @embedFile("images/ravioli.bmp");
const ravioli_inverted_bmp = @embedFile("images/ravioliInverted.bmp");

const window_width = 640;
const window_height = 480;

const other_buffers = &.{};
const Vertex = sdl3.extras.gpu.vertexBufferTypes(
    vert_shader_metadata,
    other_buffers,
)[0];

const vertices = [_]Vertex{
    .{ .pos = .{ -1, 1, 0 }, .tex_coord = .{ 0, 0 } },
    .{ .pos = .{ 0, 1, 0 }, .tex_coord = .{ 1, 0 } },
    .{ .pos = .{ 0, -1, 0 }, .tex_coord = .{ 1, 1 } },
    .{ .pos = .{ -1, -1, 0 }, .tex_coord = .{ 0, 1 } },

    .{ .pos = .{ 0, 1, 0 }, .tex_coord = .{ 0, 0 } },
    .{ .pos = .{ 1, 1, 0 }, .tex_coord = .{ 1, 0 } },
    .{ .pos = .{ 1, -1, 0 }, .tex_coord = .{ 1, 1 } },
    .{ .pos = .{ 0, -1, 0 }, .tex_coord = .{ 0, 1 } },
};
const vertices_bytes = std.mem.asBytes(&vertices);

const indices = [_]u16{
    0,
    1,
    2,
    0,
    2,
    3,
};
const indices_bytes = std.mem.asBytes(&indices);

const AppState = struct {
    device: sdl3.gpu.Device,
    window: sdl3.video.Window,
    pipeline: sdl3.gpu.GraphicsPipeline,
    vertex_buffer: sdl3.gpu.Buffer,
    index_buffer: sdl3.gpu.Buffer,
    source_texture: sdl3.gpu.Texture,
    destination_texture: sdl3.gpu.Texture,
    sampler: sdl3.gpu.Sampler,
};

pub fn loadImage(
    bmp: []const u8,
) !sdl3.surface.Surface {
    const image_data_raw = try sdl3.surface.Surface.initFromBmpIo(try sdl3.io_stream.Stream.initFromConstMem(bmp), true);
    defer image_data_raw.deinit();
    return image_data_raw.convertFormat(sdl3.pixels.Format.packed_abgr_8_8_8_8);
}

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
    const pipeline_create_info = sdl3.gpu.GraphicsPipelineCreateInfo{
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
                    .format = .f32x2,
                    .offset = @offsetOf(Vertex, "tex_coord"),
                },
            },
        },
    };
    const pipeline = try device.createGraphicsPipeline(pipeline_create_info);
    errdefer device.releaseGraphicsPipeline(pipeline);

    // Create sampler.
    const sampler = try device.createSampler(.{
        .min_filter = .nearest,
        .mag_filter = .nearest,
        .mipmap_mode = .nearest,
        .address_mode_u = .clamp_to_edge,
        .address_mode_v = .clamp_to_edge,
        .address_mode_w = .clamp_to_edge,
    });

    // Prepare vertex buffer.
    const vertex_buffer = try device.createBuffer(.{
        .usage = .{ .vertex = true },
        .size = vertices_bytes.len,
    });
    errdefer device.releaseBuffer(vertex_buffer);

    // Create the index buffer.
    const index_buffer = try device.createBuffer(.{
        .usage = .{ .index = true },
        .size = indices_bytes.len,
    });
    errdefer device.releaseBuffer(index_buffer);

    // Load the images.
    const image_data = try loadImage(ravioli_bmp);
    defer image_data.deinit();
    const image_bytes = image_data.getPixels().?[0 .. image_data.getWidth() * image_data.getHeight() * @sizeOf(u8) * 4];
    const image_data_inverted = try loadImage(ravioli_inverted_bmp);
    defer image_data_inverted.deinit();
    const image_inverted_bytes = image_data_inverted.getPixels().?[0 .. image_data_inverted.getWidth() * image_data_inverted.getHeight() * @sizeOf(u8) * 4];
    std.debug.assert(image_data.getWidth() == image_data_inverted.getWidth());
    std.debug.assert(image_data.getHeight() == image_data_inverted.getHeight());

    // Create textures.
    const source_texture = try device.createTexture(.{
        .texture_type = .two_dimensional_array,
        .format = .r8g8b8a8_unorm,
        .width = @intCast(image_data.getWidth()),
        .height = @intCast(image_data.getHeight()),
        .layer_count_or_depth = 2,
        .num_levels = 1,
        .usage = .{ .sampler = true },
        .props = .{ .name = "Ravioli Textures Source" },
    });
    errdefer device.releaseTexture(source_texture);
    const destination_textures = try device.createTexture(.{
        .texture_type = .two_dimensional_array,
        .format = .r8g8b8a8_unorm,
        .width = @intCast(image_data.getWidth() / 2),
        .height = @intCast(image_data.getHeight() / 2),
        .layer_count_or_depth = 2,
        .num_levels = 1,
        .usage = .{ .sampler = true, .color_target = true },
        .props = .{ .name = "Ravioli Textures Destination" },
    });
    errdefer device.releaseTexture(destination_textures);

    // Setup transfer buffer.
    const transfer_buffer_vertex_data_off = 0;
    const transfer_buffer_index_data_off = transfer_buffer_vertex_data_off + vertices_bytes.len;
    const transfer_buffer_image_data_off = transfer_buffer_index_data_off + indices_bytes.len;
    const transfer_buffer_image_inverted_data_off = transfer_buffer_image_data_off + image_bytes.len;
    const transfer_buffer = try device.createTransferBuffer(.{
        .usage = .upload,
        .size = @intCast(vertices_bytes.len + indices_bytes.len + image_bytes.len + image_inverted_bytes.len),
    });
    defer device.releaseTransferBuffer(transfer_buffer);
    {
        const transfer_buffer_mapped = try device.mapTransferBuffer(transfer_buffer, false);
        defer device.unmapTransferBuffer(transfer_buffer);
        @memcpy(transfer_buffer_mapped[transfer_buffer_vertex_data_off .. transfer_buffer_vertex_data_off + vertices_bytes.len], vertices_bytes);
        @memcpy(transfer_buffer_mapped[transfer_buffer_index_data_off .. transfer_buffer_index_data_off + indices_bytes.len], indices_bytes);
        @memcpy(transfer_buffer_mapped[transfer_buffer_image_data_off .. transfer_buffer_image_data_off + image_bytes.len], image_bytes);
        @memcpy(transfer_buffer_mapped[transfer_buffer_image_inverted_data_off .. transfer_buffer_image_inverted_data_off + image_inverted_bytes.len], image_inverted_bytes);
    }

    // Upload transfer data.
    const cmd_buf = try device.acquireCommandBuffer();
    {
        const copy_pass = cmd_buf.beginCopyPass();
        defer copy_pass.end();
        copy_pass.uploadToBuffer(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = transfer_buffer_vertex_data_off,
            },
            .{
                .buffer = vertex_buffer,
                .offset = 0,
                .size = vertices_bytes.len,
            },
            false,
        );
        copy_pass.uploadToBuffer(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = transfer_buffer_index_data_off,
            },
            .{
                .buffer = index_buffer,
                .offset = 0,
                .size = indices_bytes.len,
            },
            false,
        );
        copy_pass.uploadToTexture(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = transfer_buffer_image_data_off,
            },
            .{
                .texture = source_texture,
                .width = @intCast(image_data.getWidth()),
                .height = @intCast(image_data.getHeight()),
                .depth = 1,
            },
            false,
        );
        copy_pass.uploadToTexture(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = @intCast(transfer_buffer_image_inverted_data_off),
            },
            .{
                .texture = source_texture,
                .width = @intCast(image_data_inverted.getWidth()),
                .height = @intCast(image_data_inverted.getHeight()),
                .depth = 1,
                .layer = 1,
            },
            false,
        );
    }
    cmd_buf.blitTexture(.{
        .source = .{
            .texture = source_texture,
            .region = .{ .x = 0, .y = 0, .w = @intCast(image_data.getWidth()), .h = @intCast(image_data.getHeight()) },
        },
        .destination = .{
            .texture = destination_textures,
            .region = .{ .x = 0, .y = 0, .w = @intCast(image_data.getWidth() / 2), .h = @intCast(image_data.getHeight() / 2) },
        },
        .load_op = .do_not_care,
        .filter = .linear,
    });
    cmd_buf.blitTexture(.{
        .source = .{
            .texture = source_texture,
            .region = .{ .x = 0, .y = 0, .w = @intCast(image_data.getWidth()), .h = @intCast(image_data.getHeight()) },
            .layer_or_depth_plane = 1,
        },
        .destination = .{
            .texture = destination_textures,
            .region = .{ .x = 0, .y = 0, .w = @intCast(image_data.getWidth() / 2), .h = @intCast(image_data.getHeight() / 2) },
            .layer_or_depth_plane = 1,
        },
        .load_op = .load,
        .filter = .linear,
    });
    try cmd_buf.submit();

    // Finish setup.
    return .{
        .{
            .device = device,
            .window = window,
            .pipeline = pipeline,
            .vertex_buffer = vertex_buffer,
            .index_buffer = index_buffer,
            .source_texture = source_texture,
            .destination_texture = destination_textures,
            .sampler = sampler,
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
        render_pass.bindGraphicsPipeline(app_state.pipeline);
        render_pass.bindVertexBuffers(
            0,
            &.{
                .{ .buffer = app_state.vertex_buffer, .offset = 0 },
            },
        );
        render_pass.bindIndexBuffer(
            .{ .buffer = app_state.index_buffer, .offset = 0 },
            .indices_16bit,
        );
        render_pass.bindFragmentSamplers(
            0,
            &.{
                .{ .texture = app_state.source_texture, .sampler = app_state.sampler },
            },
        );
        render_pass.drawIndexedPrimitives(6, 1, 0, 0, 0);
        render_pass.bindFragmentSamplers(
            0,
            &.{
                .{ .texture = app_state.destination_texture, .sampler = app_state.sampler },
            },
        );
        render_pass.drawIndexedPrimitives(6, 1, 0, 4, 0);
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
        val.device.releaseSampler(val.sampler);
        val.device.releaseTexture(val.destination_texture);
        val.device.releaseTexture(val.source_texture);
        val.device.releaseBuffer(val.index_buffer);
        val.device.releaseBuffer(val.vertex_buffer);
        val.device.releaseGraphicsPipeline(val.pipeline);
        val.device.releaseWindow(val.window);
        val.window.deinit();
        val.device.deinit();
    }

    sdl3.quit(init_flags);
    sdl3.shutdown();
}
