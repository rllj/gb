const sdl3 = @import("sdl3");
const std = @import("std");
const zclay = sdl3.clay.zclay;

const swansea_ttf = @embedFile("fonts/swansea.ttf");
const sample_png = @embedFile("tex/sample.png");

const font_scale = 24;

const fps = 60;
const window_width = 1024;
const window_height = 576;

// Silly example that just draws an outline where the bounding box is for a custom element.
fn customRender(
    render_data: sdl3.clay.RenderData,
    command: zclay.RenderCommand,
) !void {
    try render_data.renderer.setDrawColor(.{
        .r = @trunc(command.render_data.custom.background_color[0]),
        .g = @trunc(command.render_data.custom.background_color[1]),
        .b = @trunc(command.render_data.custom.background_color[2]),
        .a = @trunc(command.render_data.custom.background_color[3]),
    });
    try render_data.renderer.renderRect(.{
        .x = command.bounding_box.x,
        .y = command.bounding_box.y,
        .w = command.bounding_box.width,
        .h = command.bounding_box.height,
    });
}

// Example clay UI layout.
fn ui(
    render_data: sdl3.clay.RenderData,
    adjustment_map: *const sdl3.clay.ConfigAdjustmentMap,
) !void {
    zclay.beginLayout();

    zclay.UI()(try sdl3.clay.adjustConfig(
        @import("clay/outer_container.zon"),
        .ID("OuterContainer"),
        adjustment_map,
    ))({
        zclay.UI()(try sdl3.clay.adjustConfig(
            @import("clay/sample_image.zon"),
            .ID("SampleImage"),
            adjustment_map,
        ))({});
        zclay.UI()(.{
            .custom = .{ .custom_data = @constCast(&0) },
            .background_color = .{ 0, 255, 0, 255 },
            .layout = .{
                .sizing = .grow,
            },
        })({});
    });

    try sdl3.clay.renderLayout(
        render_data,
        zclay.endLayout(),
    );
}

pub fn main(
    init: std.process.Init,
) !void {
    const allocator = init.gpa;

    defer sdl3.shutdown();

    // Initialize SDL with subsystems you need here.
    const init_flags = sdl3.InitFlags{ .video = true };
    try sdl3.init(init_flags);
    defer sdl3.quit(init_flags);

    // TTF engine must be setup.
    try sdl3.ttf.init();
    defer sdl3.ttf.quit();

    // Setup initial data.
    const window, const renderer = try sdl3.render.Renderer.initWithWindow(
        "SDL3 Clay",
        window_width,
        window_height,
        .{
            .resizable = true,
        },
    );
    defer renderer.deinit();
    defer window.deinit();
    var frame_capper = sdl3.extras.FramerateCapper(f32){ .mode = .{ .unlimited = {} } };
    renderer.setVSync(.{ .on_each_num_refresh = 1 }) catch {

        // We don't want to run at unlimited FPS, cap frame rate to the default FPS if vsync is not available so we don't burn CPU time.
        frame_capper.mode = .{ .limited = fps };
    };

    // Engine for rendering text.
    const renderer_text_engine = try sdl3.ttf.TextEngine.initRenderer(renderer);
    defer renderer_text_engine.deinit();

    // For this example we will use a single public domain font and create a font list.
    const font = try sdl3.ttf.Font.initIo(try .initFromConstMem(swansea_ttf), true, font_scale);
    defer font.deinit();
    const fonts: [*]const sdl3.ttf.Font = &.{font};

    // Sample image to render.
    const sample_image = try sdl3.image.loadTextureIo(renderer, try .initFromConstMem(sample_png), true);
    defer sample_image.deinit();

    // Setup clay.
    const clay_buffer = try allocator.alloc(u8, zclay.minMemorySize());
    defer allocator.free(clay_buffer);
    _ = sdl3.clay.init(
        fonts,
        clay_buffer,
        window_width,
        window_height,
    );
    zclay.setDebugModeEnabled(true); // Show debug menu for fun.

    var adjustment_map = sdl3.clay.ConfigAdjustmentMap{};
    defer adjustment_map.deinit(allocator);
    try adjustment_map.images.put(allocator, "sample", sample_image);

    var mouse_state: struct {
        x: f32 = 0,
        y: f32 = 0,
        down: bool = false,
    } = .{};
    var quit = false;
    while (!quit) {

        // Delay to limit the FPS and get the delta time.
        const dt = frame_capper.delay();

        // Update and render logic.
        zclay.setPointerState(
            .{ .x = mouse_state.x, .y = mouse_state.y },
            mouse_state.down,
        );
        try renderer.setDrawColor(.{ .r = 0, .g = 0, .b = 0, .a = 255 });
        try renderer.clear();
        try ui(
            .{
                .renderer = renderer,
                .renderer_text_engine = renderer_text_engine,
                .fonts = fonts,
                .render_custom_element = customRender,
            },
            &adjustment_map,
        );
        try renderer.present();

        // Event logic.
        while (sdl3.events.poll()) |event|
            switch (event) {
                .quit, .terminating => quit = true,
                .window_resized => |window_resized| {
                    zclay.setLayoutDimensions(.{
                        .w = @floatFromInt(window_resized.width),
                        .h = @floatFromInt(window_resized.height),
                    });
                },
                .mouse_motion => |mouse_motion| {
                    mouse_state.x = mouse_motion.x;
                    mouse_state.y = mouse_motion.y;
                },
                .mouse_button_down => |mouse_button| {
                    if (mouse_button.button == .left)
                        mouse_state.down = true;
                },
                .mouse_button_up => |mouse_button| {
                    if (mouse_button.button == .left)
                        mouse_state.down = false;
                },
                .mouse_wheel => |mouse_wheel| {
                    zclay.updateScrollContainers(
                        true,
                        .{
                            .x = mouse_wheel.x,
                            .y = mouse_wheel.y,
                        },
                        dt,
                    );
                },
                else => {},
            };
    }
}
