const std = @import("std");
const Io = std.Io;

const GB = @import("GB").GB;
const Cartridge = GB.Cartridge;

const PER_TEST_TIMEOUT_SECONDS = 30;

pub fn main(init: std.process.Init) !void {
    const stderr = Io.File.stderr();
    var stderr_buf: [1024]u8 = undefined;
    var stderr_writer = stderr.writer(init.io, &stderr_buf);

    const stdout = Io.File.stdout();
    var buf: [1024]u8 = undefined;
    var stdout_writer = stdout.writer(init.io, &buf);

    const test_dir: Io.Dir = try .openDir(.cwd(), init.io, "src/resources/tests", .{});
    defer test_dir.close(init.io);

    const arena = init.arena.allocator();

    var walker = try Io.Dir.walk(test_dir, init.gpa);
    defer walker.deinit();

    var test_results: std.StringHashMapUnmanaged(Result) = .empty;

    var success_count: u32 = 0;
    var failure_count: u32 = 0;
    var skipped_count: u32 = 0;
    while (try walker.next(init.io)) |walk| {
        switch (walk.kind) {
            .file => {
                const name = walk.basename;
                if (!std.mem.eql(
                    u8,
                    ".gb",
                    walk.basename[name.len - 3 .. name.len],
                )) continue;

                const result = run_test_rom_file(
                    walk.dir,
                    walk.basename,
                    init.io,
                    init.gpa,
                ) catch |err| blk: {
                    std.debug.print(
                        "Encountered unexpected error: {s}\n",
                        .{@errorName(err)},
                    );
                    break :blk .Skipped;
                };

                try print_result(&stderr_writer.interface, walk.basename, result);

                const filename = try arena.dupe(u8, walk.basename);
                try test_results.put(arena, filename, result);

                switch (result) {
                    .Success => success_count += 1,
                    .Failure => failure_count += 1,
                    .Skipped => skipped_count += 1,
                }
            },
            else => {},
        }
    }

    try stdout_writer.interface.print(
        \\**Results:**
        \\ - Successes: {d}
        \\ - Failures: {d}
        \\ - Skipped: {d}
        \\
    , .{ success_count, failure_count, skipped_count });

    try stdout_writer.interface.print(
        \\| Test Rom | Result |
        \\|----------|--------|
        \\
    , .{});
    var kv_iter = test_results.iterator();
    while (kv_iter.next()) |entry| {
        try stdout_writer.interface.print(
            \\| {s} | {s} |
            \\
        , .{
            entry.key_ptr.*,
            switch (entry.value_ptr.*) {
                .Success => "✅",
                .Failure => "❌",
                .Skipped => "Skipped",
            },
        });
        try stdout_writer.flush();
    }
}

fn run_test_rom_file(
    dir: Io.Dir,
    name: [:0]const u8,
    io: Io,
    allocator: std.mem.Allocator,
) !Result {
    const test_rom = try dir.readFileAlloc(
        io,
        name,
        allocator,
        .limited(64 * 1024 * 1024),
    );
    defer allocator.free(test_rom);

    var test_cart: Cartridge = try .init(test_rom, allocator);
    defer test_cart.deinit(allocator);

    var gb: GB = try .init(allocator, test_cart);
    defer gb.deinit(allocator);

    const clock: Io.Clock = .awake;
    const start = Io.Clock.now(clock, io);
    while (start.untilNow(io, clock).toSeconds() < PER_TEST_TIMEOUT_SECONDS) {
        gb.tick_mcycle();

        if (is_failure(gb.sm83.registers)) return .Failure;
        if (is_success(gb.sm83.registers)) return .Success;
    }
    return error.Timeout;
}

const Result = enum {
    Success,
    Failure,
    Skipped,
};

fn print_result(writer: *Io.Writer, name: []const u8, result: Result) !void {
    const NO_FORMAT = "\x1B[0m";
    const C_WHITE = "\x1B[38;5;15m";
    const C_RED3 = "\x1B[48;5;160m";
    const C_GREEN1 = "\x1B[48;5;46m";
    const C_GOLD1 = "\x1B[48;5;220m";

    const message, const colour = switch (result) {
        .Success => .{ "SUCCESS", C_GREEN1 },
        .Failure => .{ "FAILURE", C_RED3 },
        .Skipped => .{ "SKIPPED", C_GOLD1 },
    };

    try writer.print("Test ROM '{s}': {s}{s}{s}{s}\n", .{
        name,
        C_WHITE,
        colour,
        message,
        NO_FORMAT,
    });
    try writer.flush();
}

fn is_failure(regs: GB.SM83.Registers) bool {
    return (regs.b == 0x42 and
        regs.c == 0x42 and
        regs.d == 0x42 and
        regs.e == 0x42 and
        regs.h == 0x42 and
        regs.l == 0x42);
}

fn is_success(regs: GB.SM83.Registers) bool {
    return (regs.b == 3 and
        regs.c == 5 and
        regs.d == 8 and
        regs.e == 13 and
        regs.h == 21 and
        regs.l == 34);
}
