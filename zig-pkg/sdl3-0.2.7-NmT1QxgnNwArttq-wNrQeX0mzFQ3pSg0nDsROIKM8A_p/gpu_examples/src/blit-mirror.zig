const options = @import("options");
const sdl3 = @import("sdl3");
const std = @import("std");

comptime {
    _ = sdl3.main_callbacks;
}

// Disable main hack.
pub const _start = void;
pub const WinMainCRTStartup = void;

const example_name = "Blit Mirror";
const screen_width = 640;
const screen_height = 480;
const init_flags = sdl3.InitFlags{ .video = true };
const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .dxil = true,
    .msl = true,
    .spirv = true,
};

const ravioli_bmp = @embedFile("images/ravioli.bmp");

const AppState = struct {
    device: sdl3.gpu.Device,
    window: sdl3.video.Window,
    texture: sdl3.gpu.Texture,
    texture_width: u32,
    texture_height: u32,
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

    // Get our GPU device that supports available shader formats.
    const device = try sdl3.gpu.Device.init(shader_formats, options.gpu_debug, null);
    errdefer device.deinit();

    // Make our demo window.
    const window = try sdl3.video.Window.init(example_name, screen_width, screen_height, .{});
    errdefer window.deinit();
    try device.claimWindow(window);

    // Load the image.
    const image_data = try loadImage(ravioli_bmp);
    defer image_data.deinit();
    const image_bytes = image_data.getPixels().?[0 .. image_data.getWidth() * image_data.getHeight() * @sizeOf(u8) * 4];

    // Create texture.
    const texture = try device.createTexture(.{
        .texture_type = .two_dimensional,
        .format = .r8g8b8a8_unorm,
        .width = @intCast(image_data.getWidth()),
        .height = @intCast(image_data.getHeight()),
        .layer_count_or_depth = 1,
        .num_levels = 1,
        .usage = .{ .sampler = true },
        .props = .{ .name = "Ravioli Texture" },
    });
    errdefer device.releaseTexture(texture);

    // Setup transfer buffer.
    const transfer_buffer = try device.createTransferBuffer(.{
        .usage = .upload,
        .size = @intCast(image_bytes.len),
    });
    defer device.releaseTransferBuffer(transfer_buffer);
    {
        const transfer_buffer_mapped = try device.mapTransferBuffer(transfer_buffer, false);
        defer device.unmapTransferBuffer(transfer_buffer);
        @memcpy(transfer_buffer_mapped[0..image_bytes.len], image_bytes);
    }

    // Upload transfer data.
    const cmd_buf = try device.acquireCommandBuffer();
    {
        const copy_pass = cmd_buf.beginCopyPass();
        defer copy_pass.end();
        copy_pass.uploadToTexture(
            .{
                .transfer_buffer = transfer_buffer,
                .offset = 0,
            },
            .{
                .texture = texture,
                .width = @intCast(image_data.getWidth()),
                .height = @intCast(image_data.getHeight()),
                .depth = 1,
            },
            false,
        );
    }
    try cmd_buf.submit();

    // Finish setup.
    return .{
        .{
            .device = device,
            .window = window,
            .texture = texture,
            .texture_width = @intCast(image_data.getWidth()),
            .texture_height = @intCast(image_data.getHeight()),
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
        {
            const render_pass = cmd_buf.beginRenderPass(&.{
                sdl3.gpu.ColorTargetInfo{
                    .texture = texture,
                    .clear_color = .{ .r = 0, .g = 0, .b = 0, .a = 1 },
                    .load = .clear,
                },
            }, null);
            defer render_pass.end();
        }

        // Normal.
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = app_state.texture,
                .region = .{ .x = 0, .y = 0, .w = app_state.texture_width, .h = app_state.texture_height },
            },
            .destination = .{
                .texture = texture,
                .region = .{ .x = 0, .y = 0, .w = swapchain_width / 2, .h = swapchain_height / 2 },
            },
            .load_op = .do_not_care,
            .filter = .nearest,
        });

        // Flip horizontal.
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = app_state.texture,
                .region = .{ .x = 0, .y = 0, .w = app_state.texture_width, .h = app_state.texture_height },
            },
            .destination = .{
                .texture = texture,
                .region = .{ .x = swapchain_width / 2, .y = 0, .w = swapchain_width / 2, .h = swapchain_height / 2 },
            },
            .load_op = .do_not_care,
            .filter = .nearest,
            .flip_mode = .{ .horizontal = true },
        });

        // Flip vertical.
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = app_state.texture,
                .region = .{ .x = 0, .y = 0, .w = app_state.texture_width, .h = app_state.texture_height },
            },
            .destination = .{
                .texture = texture,
                .region = .{ .x = 0, .y = swapchain_height / 2, .w = swapchain_width / 2, .h = swapchain_height / 2 },
            },
            .load_op = .do_not_care,
            .filter = .nearest,
            .flip_mode = .{ .vertical = true },
        });

        // Flip horizontal and vertical.
        cmd_buf.blitTexture(.{
            .source = .{
                .texture = app_state.texture,
                .region = .{ .x = 0, .y = 0, .w = app_state.texture_width, .h = app_state.texture_height },
            },
            .destination = .{
                .texture = texture,
                .region = .{ .x = swapchain_width / 2, .y = swapchain_height / 2, .w = swapchain_width / 2, .h = swapchain_height / 2 },
            },
            .load_op = .do_not_care,
            .filter = .nearest,
            .flip_mode = .{ .horizontal = true, .vertical = true },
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
        val.device.releaseTexture(val.texture);
        val.device.releaseWindow(val.window);
        val.window.deinit();
        val.device.deinit();
    }

    sdl3.quit(init_flags);
    sdl3.shutdown();
}
