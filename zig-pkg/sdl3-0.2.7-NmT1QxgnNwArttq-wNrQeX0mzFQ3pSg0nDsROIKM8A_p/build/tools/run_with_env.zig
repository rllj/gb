const std = @import("std");

const Error = error{
    BadArgs,
};

pub fn main(
    init: std.process.Init,
) !void {
    const allocator = init.arena.allocator();

    if (init.minimal.args.vector.len < 3) {
        std.debug.print("Expected at least 3 args, got {d}\r\n", .{init.minimal.args.vector.len});
        return error.BadArgs;
    }

    var arg_iter = init.minimal.args.iterate();
    defer arg_iter.deinit();

    // Self name.
    _ = arg_iter.next() orelse return error.BadArgs;

    // Environment.
    var env = try init.environ_map.clone(allocator);
    defer env.deinit();
    const new_lib_path = try allocator.print("$LD_LIBRARY_PATH:{s}", .{arg_iter.next() orelse return error.BadArgs});
    defer allocator.free(new_lib_path);
    try env.put("LD_LIBRARY_PATH", new_lib_path);

    var argv: std.ArrayList([]const u8) = .empty;
    defer argv.deinit(allocator);
    while (arg_iter.next()) |next|
        try argv.append(allocator, next);

    var child = try std.process.spawn(init.io, .{
        .argv = argv.items,
        .environ_map = &env,
    });
    _ = try child.wait(init.io);
}
