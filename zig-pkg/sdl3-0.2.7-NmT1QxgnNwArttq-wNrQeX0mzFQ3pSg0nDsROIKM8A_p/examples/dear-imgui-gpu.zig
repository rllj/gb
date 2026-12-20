const di = sdl3.DearImGui.dear_imgui;
const sdl3 = @import("sdl3");
const std = @import("std");

const gpu_debug = true;

const shader_formats = sdl3.gpu.ShaderFormatFlags{
    .spirv = true,
    .dxil = true,
    .msl = true,
    .metal_lib = true,
};

const fps = 60;
const window_width = 1024;
const window_height = 576;

const RenderState = struct {
    show_demo_window: bool = true,
    show_another_window: bool = false,
    float: f32 = 0,
    counter: c_int = 0,
    clear_color: sdl3.pixels.FColor = .{ .r = 0.45, .g = 0.55, .b = 0.60, .a = 1 },
};

// Render the UI.
fn ui(
    imgui_backend: *sdl3.DearImGui,
    render_state: *RenderState,
) ?*di.DrawData {
    imgui_backend.newFrame();
    di.newFrame();

    // Show big demo window (also useful for sample code reference).
    if (render_state.show_demo_window)
        di.showDemoWindow(&render_state.show_demo_window);

    // Show a simple window.
    if (di.begin("Hello World!", null, .{})) {
        di.text("This is some useful text.");
        _ = di.checkbox("Demo Window", &render_state.show_demo_window);
        _ = di.checkbox("Another Window", &render_state.show_another_window);

        _ = di.sliderFloat("float", &render_state.float, 0, 1);
        _ = di.colorEdit3("clear color", @ptrCast(&render_state.clear_color), .{});

        if (di.button("Button"))
            render_state.counter += 1;
        di.sameLine();
        di.text("counter = %d", render_state.counter);

        const io = di.getIO().?;
        di.text("Application average %.3f ms/frame (%.1f FPS)", 1000.0 / io.framerate, io.framerate);
    }
    di.end();

    // Show another window.
    if (render_state.show_another_window) {
        if (di.begin("Another Window", &render_state.show_another_window, .{})) {
            di.text("Hello from another window!");
            if (di.button("Close Me"))
                render_state.show_another_window = false;
        }
        di.end();
    }

    di.render();
    const draw_data = di.getDrawData();

    // Do not render if minimized.
    if (draw_data) |val| {
        if (val.display_size.x <= 0 or val.display_size.y <= 0)
            return null;
    }

    return draw_data;
}

pub fn main() !void {
    defer sdl3.shutdown();

    // Initialize SDL with subsystems you need here.
    const init_flags = sdl3.InitFlags{ .video = true, .gamepad = true };
    try sdl3.init(init_flags);
    defer sdl3.quit(init_flags);

    // Setup initial data.
    const window = try sdl3.video.Window.init(
        "SDL3 Dear ImGui GPU",
        window_width,
        window_height,
        .{
            .resizable = true,
            .high_pixel_density = true,
        },
    );
    defer window.deinit();

    // Create GPU device.
    const device = try sdl3.gpu.Device.init(shader_formats, gpu_debug, null);
    defer device.deinit();
    try device.claimWindow(window);
    defer device.releaseWindow(window);
    defer device.waitForIdle() catch {};

    // Setup Dear ImGui.
    const imgui_ctx = di.createContext(null);
    defer di.destroyContext(imgui_ctx);
    const io = di.getIO().?;
    io.config_flags.nav_enable_keyboard = true;
    io.config_flags.nav_enable_gamepad = true;

    const scale = try (try sdl3.video.Display.getPrimaryDisplay()).getContentScale();
    const style = di.getStyle().?;
    style.scaleAllSizes(scale);
    style.font_scale_dpi = scale;

    // Setup Dear ImGui backend.
    var imgui_backend = try sdl3.DearImGui.initForSdlGpu(
        window,
        .{
            .device = device,
            .color_target_format = try device.getSwapchainTextureFormat(window),
        },
    );
    defer imgui_backend.deinit();

    var quit = false;
    var render_state = RenderState{};
    while (!quit) {

        // Update and render logic.
        const cmd_buf = try device.acquireCommandBuffer();
        const swapchain_texture, _, _ = try cmd_buf.waitAndAcquireSwapchainTexture(window);
        if (swapchain_texture) |texture| {
            const draw_data = ui(&imgui_backend, &render_state);

            imgui_backend.setGpuCommandBuffer(cmd_buf);
            imgui_backend.prepareDrawData(draw_data);
            {
                const render_pass = cmd_buf.beginRenderPass(&.{
                    sdl3.gpu.ColorTargetInfo{
                        .texture = texture,
                        .clear_color = render_state.clear_color,
                        .load = .clear,
                    },
                }, null);
                defer render_pass.end();

                imgui_backend.setGpuRenderPass(render_pass);
                imgui_backend.renderDrawData(draw_data);
            }
        }
        try cmd_buf.submit();

        // Event logic.
        while (sdl3.events.poll()) |event| {
            _ = imgui_backend.processEvent(event);
            switch (event) {
                .quit, .terminating => quit = true,
                else => {},
            }
        }
    }
}
