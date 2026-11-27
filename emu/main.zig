const std = @import("std");
const Io = std.Io;
const t = std.testing;

const sdl3 = @import("sdl3");

const GB = @import("GB").GB;
const Cartridge = GB.Cartridge;

const SCREEN_WIDTH = 640;
const SCREEN_HEIGHT = 576;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const io = init.io;

    defer sdl3.shutdown();

    const init_flags = sdl3.InitFlags{ .video = true };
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
        @embedFile("roms/zelda.gb");

    var cartridge: Cartridge = try .init(rom, arena);
    defer cartridge.deinit(arena);

    var gb: GB = try .init(arena, cartridge);

    var fps_capper = sdl3.extras.FramerateCapper(f32){ .mode = .{ .limited = 60 } };

    var quit = false;
    while (!quit) {
        const is_vblank = gb.tick_tcycle().frame_ready;

        if (is_vblank) {
            _ = fps_capper.delay();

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
