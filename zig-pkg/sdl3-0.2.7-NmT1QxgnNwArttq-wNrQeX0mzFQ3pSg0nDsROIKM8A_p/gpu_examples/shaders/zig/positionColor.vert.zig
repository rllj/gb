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
    std.spirv.position_out.* = .{ position_in[0], position_in[1], position_in[2], 1 };
    color_out.* = color_in.*;
}
