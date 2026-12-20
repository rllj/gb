const rect = @import("../rect.zig");
const render = @import("../render.zig");
const std = @import("std");

const max_num_circle_segments = 200;
const min_num_circle_segments = 16;

/// Value to avoid overlapping lines.
const thickness_step = 0.4;

/// Render a circular arc on the current rendering target with the drawing color.
///
/// ## Function Parameters
/// * `renderer`: The renderer to draw the arc with.
/// * `center`: Center point of the circle the arc is a part of.
/// * `radius`: Radius of the circle containing the arc.
/// * `start_angle`: Angle in radians of the point on the circle where the arc should start.
/// * `end_angle`: Angle in radians of the point on the circle where the arc should end.
/// * `thickness`: Line thickness for the arc.
///
/// ## Thread Safety
/// This function should only be called on the main thread.
pub fn renderArc(
    renderer: render.Renderer,
    center: rect.FPoint,
    radius: f32,
    start_angle: f32,
    end_angle: f32,
    thickness: f32,
) !void {
    const num_circle_segments: usize = @max(min_num_circle_segments, @min(max_num_circle_segments, @as(usize, @trunc(radius * 1.5)))); // Increase lines for bigger radius, arbitrary.
    const angle_step = (end_angle - start_angle) / @as(f32, @floatFromInt(num_circle_segments));

    var curr_thickness: f32 = thickness_step;
    while (curr_thickness < thickness - thickness_step) : (curr_thickness += thickness_step) {
        var points: [max_num_circle_segments + 1]rect.FPoint = undefined;
        const clamped_radius = @max(radius - curr_thickness, 1);

        for (0..num_circle_segments + 1) |segment| {
            const angle = start_angle + @as(f32, @floatFromInt(segment)) * angle_step;
            points[segment] = .{
                .x = @round(center.x + @cos(angle) * clamped_radius),
                .y = @round(center.y + @sin(angle) * clamped_radius),
            };
        }
        try renderer.renderLines(points[0 .. num_circle_segments + 1]);
    }
}

/// Fill a rounded rectangle on the current rendering target with the drawing color.
///
/// ## Function Parameters
/// * `renderer`: The renderer which should fill a rectangle.
/// * `dst_rect`: The destination rectangles to draw or `null` for the entire target.
/// * `radius`: The radius of the rounded rectangle.
///
/// ## Thread Safety
/// This function should only be called on the main thread.
pub fn renderFillRoundedRect(
    renderer: render.Renderer,
    dst_rect: ?rect.FRect,
    radius: f32,
) !void {
    var vertices: [4 + (4 * max_num_circle_segments * 2) + 2 * 4]render.Vertex = undefined;
    var indices: [6 + (4 * max_num_circle_segments * 3) + 6 * 4]c_int = undefined;

    const dst = dst_rect orelse try renderer.getLogicalPresentationRect();

    const min_radius = @min(dst.w, dst.h) / 2;
    const clamped_radius = @min(radius, min_radius);

    const num_circle_segments: usize = @max(min_num_circle_segments, @min(max_num_circle_segments, @as(usize, @trunc(clamped_radius * 0.5))));

    var curr_vertex: usize = 0;
    var curr_index: usize = 0;

    const color = try renderer.getDrawColorFloat();

    // Center rectangle.
    vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 0 }, .position = .{ .x = dst.x + clamped_radius, .y = dst.y + clamped_radius } };
    vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 0 }, .position = .{ .x = dst.x + dst.w - clamped_radius, .y = dst.y + clamped_radius } };
    vertices[curr_vertex + 2] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 1 }, .position = .{ .x = dst.x + dst.w - clamped_radius, .y = dst.y + dst.h - clamped_radius } };
    vertices[curr_vertex + 3] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 1 }, .position = .{ .x = dst.x + clamped_radius, .y = dst.y + dst.h - clamped_radius } };
    indices[curr_index + 0] = 0;
    indices[curr_index + 1] = 1;
    indices[curr_index + 2] = 3;
    indices[curr_index + 3] = 1;
    indices[curr_index + 4] = 2;
    indices[curr_index + 5] = 3;
    curr_vertex += 4;
    curr_index += 6;

    // Rounded corners as triangle fans.
    const step = (std.math.pi / 2.0) / @as(f32, @floatFromInt(num_circle_segments));
    for (0..num_circle_segments) |circle_seg| {
        const angle1 = @as(f32, @floatFromInt(circle_seg)) * step;
        const angle2 = (@as(f32, @floatFromInt(circle_seg)) + 1.0) * step;

        // Four corners.
        for (0..4) |corner| {
            const val: struct {
                cx: f32,
                cy: f32,
                sign_x: f32,
                sign_y: f32,
            } = switch (corner) {
                0 => .{
                    .cx = dst.x + clamped_radius,
                    .cy = dst.y + clamped_radius,
                    .sign_x = -1,
                    .sign_y = -1,
                },
                1 => .{
                    .cx = dst.x + dst.w - clamped_radius,
                    .cy = dst.y + clamped_radius,
                    .sign_x = 1,
                    .sign_y = -1,
                },
                2 => .{
                    .cx = dst.x + dst.w - clamped_radius,
                    .cy = dst.y + dst.h - clamped_radius,
                    .sign_x = 1,
                    .sign_y = 1,
                },
                3 => .{
                    .cx = dst.x + clamped_radius,
                    .cy = dst.y + dst.h - clamped_radius,
                    .sign_x = -1,
                    .sign_y = 1,
                },
                else => unreachable,
            };

            vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 0 }, .position = .{
                .x = val.cx + @cos(angle1) * clamped_radius * val.sign_x,
                .y = val.cy + @sin(angle1) * clamped_radius * val.sign_y,
            } };
            vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 0 }, .position = .{
                .x = val.cx + @cos(angle2) * clamped_radius * val.sign_x,
                .y = val.cy + @sin(angle2) * clamped_radius * val.sign_y,
            } };
            curr_vertex += 2;

            indices[curr_index + 0] = @intCast(corner);
            indices[curr_index + 1] = @intCast(curr_vertex - 2);
            indices[curr_index + 2] = @intCast(curr_vertex - 1);
            curr_index += 3;
        }
    }

    // Top edge.
    vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 0 }, .position = .{ .x = dst.x + clamped_radius, .y = dst.y } };
    vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 0 }, .position = .{ .x = dst.x + dst.w - clamped_radius, .y = dst.y } };
    curr_vertex += 2;

    indices[curr_index + 0] = 0;
    indices[curr_index + 1] = @intCast(curr_vertex - 2);
    indices[curr_index + 2] = @intCast(curr_vertex - 1);
    indices[curr_index + 3] = 1;
    indices[curr_index + 4] = 0;
    indices[curr_index + 5] = @intCast(curr_vertex - 1);
    curr_index += 6;

    // Right edge.
    vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 0 }, .position = .{ .x = dst.x + dst.w, .y = dst.y + clamped_radius } };
    vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 1 }, .position = .{ .x = dst.x + dst.w, .y = dst.y + dst.h - clamped_radius } };
    curr_vertex += 2;

    indices[curr_index + 0] = 1;
    indices[curr_index + 1] = @intCast(curr_vertex - 2);
    indices[curr_index + 2] = @intCast(curr_vertex - 1);
    indices[curr_index + 3] = 2;
    indices[curr_index + 4] = 1;
    indices[curr_index + 5] = @intCast(curr_vertex - 1);
    curr_index += 6;

    // Bottom edge.
    vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 1, .y = 1 }, .position = .{ .x = dst.x + dst.w - clamped_radius, .y = dst.y + dst.h } };
    vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 1 }, .position = .{ .x = dst.x + clamped_radius, .y = dst.y + dst.h } };
    curr_vertex += 2;

    indices[curr_index + 0] = 2;
    indices[curr_index + 1] = @intCast(curr_vertex - 2);
    indices[curr_index + 2] = @intCast(curr_vertex - 1);
    indices[curr_index + 3] = 3;
    indices[curr_index + 4] = 2;
    indices[curr_index + 5] = @intCast(curr_vertex - 1);
    curr_index += 6;

    // Left edge.
    vertices[curr_vertex + 0] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 1 }, .position = .{ .x = dst.x, .y = dst.y + dst.h - clamped_radius } };
    vertices[curr_vertex + 1] = .{ .color = color, .tex_coord = .{ .x = 0, .y = 0 }, .position = .{ .x = dst.x, .y = dst.y + clamped_radius } };
    curr_vertex += 2;

    indices[curr_index + 0] = 3;
    indices[curr_index + 1] = @intCast(curr_vertex - 2);
    indices[curr_index + 2] = @intCast(curr_vertex - 1);
    indices[curr_index + 3] = 0;
    indices[curr_index + 4] = 3;
    indices[curr_index + 5] = @intCast(curr_vertex - 1);
    curr_index += 6;

    return renderer.renderGeometry(null, vertices[0..curr_vertex], indices[0..curr_index]);
}
