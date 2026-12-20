const std = @import("std");

pub const Image = @SpirvType(.{ .image = .{
    .usage = .{ .storage = f32 },
    .format = .rgba8unorm,
    .dim = .@"2d",
    .depth = .not_depth,
    .arrayed = false,
    .multisampled = false,
    .access = .unknown,
} });

const image = @extern(
    *addrspace(.constant) const Image,
    .{
        .name = "image",
        .decoration = .{
            .descriptor = .{
                .set = 1,
                .binding = 0,
            },
        },
    },
);

const time_uniform = @extern(
    *addrspace(.uniform) extern struct { time: f32 },
    .{
        .name = "time",
        .decoration = .{
            .descriptor = .{
                .set = 2,
                .binding = 0,
            },
        },
    },
);

export fn main() callconv(.{
    .spirv_kernel = .{
        .x = 8,
        .y = 8,
        .z = 1,
    },
}) void {
    const image_sizei = std.spirv.imageQuerySize(image);
    const image_size = @Vector(2, f32){ @floatFromInt(image_sizei[0]), @floatFromInt(image_sizei[1]) };
    const uvi = @Vector(2, u32){ std.spirv.global_invocation_id[0], std.spirv.global_invocation_id[1] };
    const uv = @Vector(2, f32){
        @as(f32, @floatFromInt(uvi[0])) / image_size[0],
        @as(f32, @floatFromInt(uvi[1])) / image_size[1],
    };

    const half_vec = @as(@Vector(3, f32), @splat(0.5));
    const color = half_vec + (@cos((@as(@Vector(3, f32), @splat(time_uniform.time)) + @Vector(3, f32){ uv[0], uv[1], uv[0] }) + @Vector(3, f32){ 0, 2, 4 }) * half_vec);
    std.spirv.imageWrite(
        image,
        u32,
        uvi,
        .{ color[0], color[1], color[2], 1 },
    );
}
