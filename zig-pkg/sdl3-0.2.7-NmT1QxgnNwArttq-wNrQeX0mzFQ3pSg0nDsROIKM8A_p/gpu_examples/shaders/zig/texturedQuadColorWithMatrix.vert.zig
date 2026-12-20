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
const tex_coord_in = @extern(
    *addrspace(.input) const @Vector(2, f32),
    .{
        .name = "tex_coord",
        .decoration = .{
            .location = 1,
        },
    },
);

const color_in = @extern(
    *addrspace(.input) const @Vector(4, f32),
    .{
        .name = "color",
        .decoration = .{
            .location = 2,
        },
    },
);

const tex_coord_out = @extern(
    *addrspace(.output) @Vector(2, f32),
    .{
        .name = "tex_coord",
        .decoration = .{
            .location = 0,
        },
    },
);

const color_out = @extern(
    *addrspace(.output) @Vector(4, f32),
    .{
        .name = "color",
        .decoration = .{
            .location = 1,
        },
    },
);

const transform_uniform = @extern(
    *addrspace(.uniform) Mat4,
    .{
        .name = "transform",
        .decoration = .{
            .descriptor = .{
                .set = 1,
                .binding = 0,
            },
        },
    },
);

const Mat4 = extern struct {
    c0: @Vector(4, f32),
    c1: @Vector(4, f32),
    c2: @Vector(4, f32),
    c3: @Vector(4, f32),

    pub fn mulVec(a: Mat4, b: @Vector(4, f32)) @Vector(4, f32) {
        const ar0 = a.row(0);
        const ar1 = a.row(1);
        const ar2 = a.row(2);
        const ar3 = a.row(3);
        return .{ @reduce(.Add, ar0 * b), @reduce(.Add, ar1 * b), @reduce(.Add, ar2 * b), @reduce(.Add, ar3 * b) };
    }

    pub fn row(mat: Mat4, ind: comptime_int) @Vector(4, f32) {
        return switch (ind) {
            0 => .{ mat.c0[0], mat.c1[0], mat.c2[0], mat.c3[0] },
            1 => .{ mat.c0[1], mat.c1[1], mat.c2[1], mat.c3[1] },
            2 => .{ mat.c0[2], mat.c1[2], mat.c2[2], mat.c3[2] },
            3 => .{ mat.c0[3], mat.c1[3], mat.c2[3], mat.c3[3] },
            else => @compileError("Invalid row number"),
        };
    }
};

export fn main() callconv(.spirv_vertex) void {
    std.spirv.position_out.* = transform_uniform.mulVec(.{ position_in[0], position_in[1], position_in[2], 1 });
    tex_coord_out.* = tex_coord_in.*;
    color_out.* = color_in.*;
}
