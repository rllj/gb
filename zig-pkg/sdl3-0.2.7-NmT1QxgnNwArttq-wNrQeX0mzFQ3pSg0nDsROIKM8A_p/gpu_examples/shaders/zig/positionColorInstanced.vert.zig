const std = @import("std");

const position_in = @extern(
    *addrspace(.input) const @Vector(3, f32),
    .{
        .name = "pos",
        .decoration = .{
            .location = 0,
        },
    },
);
const color_in = @extern(
    *addrspace(.input) const @Vector(4, f32),
    .{
        .name = "color",
        .decoration = .{
            .location = 1,
        },
    },
);

const color_out = @extern(
    *addrspace(.output) @Vector(4, f32),
    .{
        .name = "color",
        .decoration = .{
            .location = 0,
        },
    },
);

export fn main() callconv(.spirv_vertex) void {
    color_out.* = color_in.*;

    const instance_index = std.spirv.instance_index;
    var pos = position_in.* * @as(@Vector(3, f32), @splat(0.25)) - @Vector(3, f32){ 0.75, 0.75, 0.0 };
    pos[0] += @as(f32, @floatFromInt(instance_index % 4)) * 0.5;
    pos[1] += @floor(@as(f32, @floatFromInt(instance_index / 4))) * 0.5;
    std.spirv.position_out.* = .{ pos[0], pos[1], pos[2], 1 };
}
