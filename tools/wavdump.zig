//! Runs a ROM headlessly and writes the audio output to a 16-bit stereo WAV.
//!
//! Usage: wavdump <rom.gb> <out.wav> <seconds>
const std = @import("std");
const GB = @import("GB").GB;

pub fn main(init: std.process.Init) !void {
    var it = init.minimal.args.iterate();
    _ = it.skip();
    const path = it.next().?;
    const out_path = it.next().?;
    const secs = try std.fmt.parseInt(u64, it.next().?, 10);
    const rom = try std.Io.Dir.readFileAlloc(.cwd(), init.io, path, init.gpa, .limited(64 * 1024 * 1024));
    const cart: GB.Cartridge = try .init(rom, init.gpa);
    var gb: GB = try .init(init.gpa, cart);

    var samples: std.ArrayList(i16) = .empty;
    var i: u64 = 0;
    while (i < secs * GB.SAMPLE_RATE) {
        if (gb.tick_tcycle().audio_sample) |s| {
            try samples.append(init.gpa, s.left);
            try samples.append(init.gpa, s.right);
            i += 1;
        }
    }

    const f = try std.Io.Dir.createFile(.cwd(), init.io, out_path, .{});
    defer f.close(init.io);
    var buf: [4096]u8 = undefined;
    var fw = f.writer(init.io, &buf);
    const w = &fw.interface;
    const data_len: u32 = @intCast(samples.items.len * 2);
    try w.writeAll("RIFF");
    try w.writeInt(u32, 36 + data_len, .little);
    try w.writeAll("WAVEfmt ");
    try w.writeInt(u32, 16, .little);
    try w.writeInt(u16, 1, .little); // PCM
    try w.writeInt(u16, 2, .little); // stereo
    try w.writeInt(u32, GB.SAMPLE_RATE, .little);
    try w.writeInt(u32, GB.SAMPLE_RATE * 4, .little);
    try w.writeInt(u16, 4, .little);
    try w.writeInt(u16, 16, .little);
    try w.writeAll("data");
    try w.writeInt(u32, data_len, .little);
    for (samples.items) |s| try w.writeInt(i16, s, .little);
    try w.flush();
}
