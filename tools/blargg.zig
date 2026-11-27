//! Headless runner for Blargg test ROMs. Runs a ROM for up to N emulated
//! seconds, then prints the result text that Blargg's tests store in
//! cartridge RAM at 0xA000. Serial output is printed by GB.zig itself.
//!
//! Usage: blargg <rom.gb> <max_seconds>
const std = @import("std");
const GB = @import("GB").GB;

pub fn main(init: std.process.Init) !void {
    var it = init.minimal.args.iterate();
    _ = it.skip();
    const path = it.next().?;
    const secs = try std.fmt.parseInt(u64, it.next().?, 10);
    const rom = try std.Io.Dir.readFileAlloc(.cwd(), init.io, path, init.gpa, .limited(64 * 1024 * 1024));
    const cart: GB.Cartridge = try .init(rom, init.gpa);
    var gb: GB = try .init(init.gpa, cart);

    var i: u64 = 0;
    while (i < secs * 4194304) : (i += 1) {
        _ = gb.tick_tcycle();
        // Once per emulated second, check whether the test has finished.
        if (i % 4194304 == 0 and i > 0) {
            const c = &gb.cartridge;
            if (c.read(0xA001) == 0xDE and c.read(0xA002) == 0xB0 and c.read(0xA003) == 0x61 and c.read(0xA000) != 0x80) break;
        }
    }
    const c = &gb.cartridge;
    std.debug.print("\n[status={x} sig={x} {x} {x}]\n", .{ c.read(0xA000), c.read(0xA001), c.read(0xA002), c.read(0xA003) });
    var a: u16 = 0xA004;
    while (a < 0xB000) : (a += 1) {
        const b = c.read(a);
        if (b == 0 or b == 0xFF) break;
        std.debug.print("{c}", .{b});
    }
    std.debug.print("\n", .{});
}
