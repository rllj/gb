const sdl3 = @import("sdl3");
const std = @import("std");

const fps = 60;
const screen_width = 640;
const screen_height = 480;

pub fn main() !void {
    defer sdl3.shutdown();

    const log_app = sdl3.log.Category.application;

    // Initialize SDL with subsystems you need here.
    const init_flags = sdl3.InitFlags{ .video = true };
    try sdl3.init(init_flags);
    defer sdl3.quit(init_flags);

    // Initial window setup.
    const window = try sdl3.video.Window.init("SDL3 Clipboard", screen_width, screen_height, .{});
    defer window.deinit();

    // Useful for limiting the FPS and getting the delta time.
    var fps_capper = sdl3.extras.FramerateCapper(f32){ .mode = .{ .limited = fps } };

    var is_first_frame = true;

    var quit = false;
    while (!quit) {

        // Delay to limit the FPS, returned delta time not needed.
        const dt = fps_capper.delay();
        _ = dt;

        // Update logic.
        const surface = try window.getSurface();
        try surface.fillRect(null, surface.mapRgb(128, 30, 255));
        try window.updateSurface();

        // Event logic.
        while (sdl3.events.poll()) |event|
            switch (event) {
                .quit => quit = true,
                .terminating => quit = true,
                else => {},
            };

        if (is_first_frame) {
            is_first_frame = false;

            if (sdl3.clipboard.setText("hello there!")) {
                try log_app.logInfo("successfully pasted text: hello there!", .{});
            } else |_| {
                try log_app.logError("failed to paste text to clipboard", .{});
            }

            if (sdl3.clipboard.hasText()) {
                const text = try sdl3.clipboard.getText();
                defer sdl3.free(text); // The returned text must be freed with `sdl3.free()`.

                try log_app.logInfo("successfully got text from clipboard: {s}", .{text});
            } else {
                try log_app.logInfo("no text in clipboard", .{});
            }
        }
    }
}
