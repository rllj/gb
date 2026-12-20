const std = @import("std");
const Io = std.Io;
const t = std.testing;

const sdl3 = @import("sdl3");

const GB = @import("GB").GB;
const Cartridge = GB.Cartridge;

const SCREEN_WIDTH = 640;
const SCREEN_HEIGHT = 576;

/// How many stereo samples we collect before handing them to SDL: 1/60 s worth.
const AUDIO_CHUNK = GB.SAMPLE_RATE / 60;
/// How much audio we let SDL hold before we stop emulating and wait (~50 ms).
/// Bigger is safer against crackles, smaller means less delay.
const AUDIO_MAX_QUEUED = 3 * AUDIO_CHUNK;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const io = init.io;

    defer sdl3.shutdown();

    const init_flags = sdl3.InitFlags{ .video = true, .audio = true };
    try sdl3.init(init_flags);
    defer sdl3.quit(init_flags);

    var main_view: View = try .init("Gameboy!", SCREEN_WIDTH, SCREEN_HEIGHT, 160, 144);
    defer main_view.deinit();

    const tile_data_0 = try arena.alloc(u32, 256 * 256);
    var tile_view_0: View = try .init("Tilemap 0", 512, 512, 256, 256);

    const tile_data_1 = try arena.alloc(u32, 256 * 256);
    var tile_view_1: View = try .init("Tilemap 1", 512, 512, 256, 256);

    try main_view.window.raise();

    var args_iter = init.minimal.args.iterate();
    _ = args_iter.skip();

    const rom = if (args_iter.next()) |rom_path|
        try Io.Dir.cwd().readFileAlloc(
            io,
            rom_path,
            arena,
            .limited(64 * 1024 * 1024),
        )
    else
        @embedFile("roms/pokemon-red.gb");

    var cartridge: Cartridge = try .init(rom, arena);
    defer cartridge.deinit(arena);

    var gb: GB = try .init(arena, cartridge);

    // The library already gives us finished 48 kHz stereo i16 samples, so we
    // ask SDL for a stream in exactly that format and it does the rest
    // (converting to whatever the sound card wants, if needed).
    const audio_stream = try sdl3.audio.Device.default_playback.openStream(.{
        .format = .signed_16_bit,
        .num_channels = 2,
        .sample_rate = GB.SAMPLE_RATE,
    }, void, null, null);
    defer audio_stream.deinit();
    try audio_stream.resumeDevice();

    // Interleaved left, right, left, right, ... which is the layout SDL expects.
    var audio_buf: [AUDIO_CHUNK * 2]i16 = undefined;
    var audio_len: usize = 0; // In stereo samples, not i16s.

    var quit = false;
    while (!quit) {
        const out = gb.tick_tcycle();

        if (out.audio_sample) |sample| {
            audio_buf[audio_len * 2] = sample.left;
            audio_buf[audio_len * 2 + 1] = sample.right;
            audio_len += 1;

            if (audio_len == AUDIO_CHUNK) {
                try audio_stream.putData(std.mem.sliceAsBytes(&audio_buf));
                audio_len = 0;

                // Audio sets the speed: the sound card plays exactly
                // SAMPLE_RATE samples per second, so if we wait whenever SDL
                // has enough queued, the emulator runs at real Game Boy speed.
                const max_bytes = AUDIO_MAX_QUEUED * 4; // 2 channels * 2 bytes
                while (try audio_stream.getQueued() > max_bytes)
                    sdl3.timer.delayMilliseconds(1);
            }
        }

        if (out.frame_ready) {
            gb.ppu.debug_generate_tilemap(0, tile_data_0);
            try tile_view_0.render(tile_data_0);

            gb.ppu.debug_generate_tilemap(1, tile_data_1);
            try tile_view_1.render(tile_data_1);

            try main_view.render(&gb.ppu.display);

            while (sdl3.events.poll()) |event|
                switch (event) {
                    .quit => quit = true,
                    .terminating => quit = true,
                    .key_down => |keyboard| {
                        switch (keyboard.key.?) {
                            .x => gb.buttons.a = true,
                            .z => gb.buttons.b = true,
                            .return_key => gb.buttons.start = true,
                            .right_shift => gb.buttons.select = true,

                            .up => gb.buttons.up = true,
                            .left => gb.buttons.left = true,
                            .down => gb.buttons.down = true,
                            .right => gb.buttons.right = true,
                            else => {},
                        }
                    },
                    .key_up => |keyboard| {
                        switch (keyboard.key.?) {
                            .x => gb.buttons.a = false,
                            .z => gb.buttons.b = false,
                            .return_key => gb.buttons.start = false,
                            .right_shift => gb.buttons.select = false,

                            .up => gb.buttons.up = false,
                            .left => gb.buttons.left = false,
                            .down => gb.buttons.down = false,
                            .right => gb.buttons.right = false,
                            else => {},
                        }
                    },
                    else => {},
                };
        }
    }
}

const View = struct {
    renderer: sdl3.render.Renderer,
    window: sdl3.video.Window,
    texture: sdl3.render.Texture,

    pub fn init(
        name: [:0]const u8,
        screen_width: usize,
        screen_height: usize,
        texture_width: usize,
        texture_height: usize,
    ) !View {
        const window, const renderer = try sdl3.render.Renderer.initWithWindow(
            name,
            screen_width,
            screen_height,
            .{},
        );
        const texture: sdl3.render.Texture = try renderer.createTexture(
            .packed_rgba_8_8_8_8,
            .streaming,
            texture_width,
            texture_height,
        );
        try texture.setScaleMode(.nearest);

        return .{
            .window = window,
            .renderer = renderer,
            .texture = texture,
        };
    }

    pub fn deinit(self: *View) void {
        self.texture.deinit();
        self.renderer.deinit();
        self.window.deinit();
    }

    pub fn render(self: *View, texture: []const u32) !void {
        const data, _ = try self.texture.lock(null);
        @memcpy(data, std.mem.sliceAsBytes(texture));
        self.texture.unlock();

        try self.renderer.clear();
        try self.renderer.renderTexture(self.texture, null, null);
        try self.renderer.present();
    }
};
