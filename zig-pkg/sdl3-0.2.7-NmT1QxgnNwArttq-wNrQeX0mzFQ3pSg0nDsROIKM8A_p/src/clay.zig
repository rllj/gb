const c = @import("c");
const errors = @import("errors.zig");
const extras = @import("extras.zig");
const log = @import("log.zig");
const rect = @import("rect.zig");
const render = @import("render.zig");
const std = @import("std");
const ttf = @import("ttf.zig");

/// Zig-clay bindings.
pub const zclay = @import("zclay");

/// Item not found in map.
pub const AdjustmentError = error{
    ItemNotFound,
};

/// Maps to use when adjusting an imported configuration.
pub const ConfigAdjustmentMap = struct {
    images: std.StringHashMapUnmanaged(render.Texture) = .empty,
    customs: std.StringHashMapUnmanaged(zclay.CustomElementConfig) = .empty,
    user_datas: std.StringHashMapUnmanaged(?*anyopaque) = .empty,

    /// Deinitialize the adjustment map.
    pub fn deinit(
        self: *@This(),
        allocator: std.mem.Allocator,
    ) void {
        self.images.deinit(allocator);
        self.customs.deinit(allocator);
        self.user_datas.deinit(allocator);
    }
};

/// Element declaration that can be imported from a ZON.
pub const ElementDeclaration = struct {
    /// Controls various settings that affect the size and position of an element, as well as the sizes and positions of any child elements.
    layout: zclay.LayoutConfig = .{},
    /// Controls the background color of the resulting element.
    /// By convention specified as 0-255, but interpretation is up to the renderer.
    /// If no other config is specified, `.background_color` will generate a `RECTANGLE` render command, otherwise it will be passed as a property to `IMAGE` or `CUSTOM` render commands.
    background_color: zclay.Color = .{ 0, 0, 0, 0 },
    /// Controls the "radius", or corner rounding of elements, including rectangles, borders and images.
    corner_radius: zclay.CornerRadius = .{},
    /// Controls settings related to aspect ratio scaling.
    aspect_ratio: zclay.AspectRatioElementConfig = .{},
    /// Controls settings related to image elements.
    image: ?[]const u8 = null,
    /// Controls whether and how an element "floats", which means it layers over the top of other elements in z order, and doesn't affect the position and size of siblings or parent elements.
    /// Note: in order to activate floating, `.floating.attachTo` must be set to something other than the default value.
    floating: zclay.FloatingElementConfig = .{},
    /// Used to create CUSTOM render commands, usually to render element types not supported by Clay.
    custom: ?[]const u8 = null,
    /// Controls whether an element should clip its contents and allow scrolling rather than expanding to contain them.
    clip: zclay.ClipElementConfig = .{},
    /// Controls settings related to element borders, and will generate BORDER render command
    border: zclay.BorderElementConfig = .{},
    /// Data that will be transparently passed through to resulting render command
    user_data: ?[]const u8 = null,
};

/// Data used when rendering with zig-clay.
pub const RenderData = struct {
    renderer: render.Renderer,
    renderer_text_engine: ttf.TextEngine,
    fonts: [*]const ttf.Font,
    /// Function used to render any custom elements, will only be called when the command type is `custom`.
    render_custom_element: ?*const fn (
        render_data: RenderData,
        command: zclay.RenderCommand,
    ) anyerror!void = null,
};

fn clayError(
    error_data: zclay.ErrorData,
) callconv(.c) void {
    log.Category.errors.logError("{any}: {s}", .{ error_data.error_type, error_data.error_text.chars[0..@intCast(error_data.error_text.length)] }) catch {};
}

fn clayMeasureText(
    text: []const u8,
    config: *zclay.TextElementConfig,
    user_data: [*]const ttf.Font,
) zclay.Dimensions {
    const font = user_data[config.font_id];
    font.setSize(@floatFromInt(config.font_size)) catch unreachable;
    const width, const height = font.getStringSize(text) catch unreachable;
    return .{ .w = @floatFromInt(width), .h = @floatFromInt(height) };
}

/// Initialize the zig-clay bindings, assumes the fonts and buffer live for the duration of the usage of clay.
///
/// ## Function Parameters
/// * `fonts`: Fonts that are allowed to be used, must outlive usage of clay.
/// * `buffer`: Memory buffer to use for clay, must outlive usage of clay.
/// * `width`: Initial width of the layout size.
/// * `height`: Initial height of the layout size.
///
/// ## Return Value
/// Returns the created clay context.
pub fn init(
    fonts: [*]const ttf.Font,
    buffer: []u8,
    width: f32,
    height: f32,
) ?*zclay.Context {
    const ret = zclay.initialize(
        .init(buffer),
        .{ .w = width, .h = height },
        .{ .error_handler_function = &clayError },
    );
    zclay.setMeasureTextFunction([*]const ttf.Font, fonts, clayMeasureText); // Have user data be slice!
    return ret;
}

fn renderCommand(
    render_data: RenderData,
    command: zclay.RenderCommand,
) !void {
    const bounding_box = command.bounding_box;
    const bounding_box_irect = rect.IRect{
        .x = @trunc(bounding_box.x),
        .y = @trunc(bounding_box.y),
        .w = @trunc(bounding_box.width),
        .h = @trunc(bounding_box.height),
    };
    const bounding_box_frect = rect.FRect{
        .x = bounding_box.x,
        .y = bounding_box.y,
        .w = bounding_box.width,
        .h = bounding_box.height,
    };
    switch (command.command_type) {
        .none => {},
        .text => {
            const text = command.render_data.text;
            const font = render_data.fonts[text.font_id];
            try font.setSize(@floatFromInt(text.font_size));

            const text_obj = try ttf.Text.init(
                .{ .value = render_data.renderer_text_engine.value, .engine_type = .other },
                font,
                text.string_contents.chars[0..@intCast(text.string_contents.length)],
            );
            defer text_obj.deinit();

            try text_obj.setColor(.{
                .r = @trunc(text.text_color[0]),
                .g = @trunc(text.text_color[1]),
                .b = @trunc(text.text_color[2]),
                .a = @trunc(text.text_color[3]),
            });
            try text_obj.drawRenderer(bounding_box.x, bounding_box.y);
        },
        .image => {
            const texture = render.Texture{ .value = @ptrCast(@alignCast(command.render_data.image.image_data)) };
            try render_data.renderer.renderTexture(texture, null, bounding_box_frect);
        },
        .scissor_start => try render_data.renderer.setClipRect(bounding_box_irect),
        .scissor_end => try render_data.renderer.setClipRect(null),
        .rectangle => {
            const color = command.render_data.rectangle.background_color;
            try render_data.renderer.setDrawBlendMode(.blend);
            try render_data.renderer.setDrawColor(.{
                .r = @trunc(color[0]),
                .g = @trunc(color[1]),
                .b = @trunc(color[2]),
                .a = @trunc(color[3]),
            });
            if (command.render_data.rectangle.corner_radius.top_left > 0) {
                try extras.render.renderFillRoundedRect(render_data.renderer, bounding_box_frect, command.render_data.rectangle.corner_radius.top_left);
            } else {
                try render_data.renderer.renderFillRect(bounding_box_frect);
            }
        },
        .border => {
            const min_radius = @min(bounding_box.width, bounding_box.height) / 2;
            const clamped_radii = zclay.CornerRadius{
                .top_left = @min(command.render_data.border.corner_radius.top_left, min_radius),
                .top_right = @min(command.render_data.border.corner_radius.top_right, min_radius),
                .bottom_left = @min(command.render_data.border.corner_radius.bottom_left, min_radius),
                .bottom_right = @min(command.render_data.border.corner_radius.bottom_right, min_radius),
            };
            const color = command.render_data.border.color;
            try render_data.renderer.setDrawColor(.{
                .r = @trunc(color[0]),
                .g = @trunc(color[1]),
                .b = @trunc(color[2]),
                .a = @trunc(color[3]),
            });

            if (command.render_data.border.width.left > 0) {
                try render_data.renderer.renderFillRect(.{
                    .x = bounding_box.x - 1,
                    .y = bounding_box.y + clamped_radii.top_left,
                    .w = command.render_data.border.width.left,
                    .h = bounding_box.height - clamped_radii.top_left - clamped_radii.bottom_left,
                });
            }
            if (command.render_data.border.width.right > 0) {
                try render_data.renderer.renderFillRect(.{
                    .x = bounding_box.x + bounding_box.width - command.render_data.border.width.right + 1,
                    .y = bounding_box.y + clamped_radii.top_right,
                    .w = command.render_data.border.width.right,
                    .h = bounding_box.height - clamped_radii.top_right - clamped_radii.bottom_right,
                });
            }
            if (command.render_data.border.width.top > 0) {
                try render_data.renderer.renderFillRect(.{
                    .x = bounding_box.x + clamped_radii.top_left,
                    .y = bounding_box.y - 1,
                    .w = bounding_box.width - clamped_radii.top_left - clamped_radii.top_right,
                    .h = command.render_data.border.width.top,
                });
            }
            if (command.render_data.border.width.bottom > 0) {
                try render_data.renderer.renderFillRect(.{
                    .x = bounding_box.x + clamped_radii.bottom_left,
                    .y = bounding_box.y + bounding_box.height - command.render_data.border.width.bottom + 1,
                    .w = bounding_box.width - clamped_radii.bottom_left - clamped_radii.bottom_right,
                    .h = command.render_data.border.width.bottom,
                });
            }

            if (command.render_data.border.corner_radius.top_left > 0) {
                try extras.render.renderArc(
                    render_data.renderer,
                    .{
                        .x = bounding_box.x + clamped_radii.top_left - 1,
                        .y = bounding_box.y + clamped_radii.top_left - 1,
                    },
                    clamped_radii.top_left,
                    std.math.pi,
                    std.math.pi * 3.0 / 2.0,
                    command.render_data.border.width.top,
                );
            }
            if (command.render_data.border.corner_radius.top_right > 0) {
                try extras.render.renderArc(
                    render_data.renderer,
                    .{
                        .x = bounding_box.x + bounding_box.width - clamped_radii.top_right,
                        .y = bounding_box.y + clamped_radii.top_right - 1,
                    },
                    clamped_radii.top_right,
                    std.math.pi * 3.0 / 2.0,
                    std.math.pi * 2,
                    command.render_data.border.width.top,
                );
            }
            if (command.render_data.border.corner_radius.bottom_left > 0) {
                try extras.render.renderArc(
                    render_data.renderer,
                    .{
                        .x = bounding_box.x + clamped_radii.bottom_left - 1,
                        .y = bounding_box.y + bounding_box.height - clamped_radii.bottom_left,
                    },
                    clamped_radii.bottom_left,
                    std.math.pi / 2.0,
                    std.math.pi,
                    command.render_data.border.width.bottom,
                );
            }
            if (command.render_data.border.corner_radius.bottom_right > 0) {
                try extras.render.renderArc(
                    render_data.renderer,
                    .{
                        .x = bounding_box.x + bounding_box.width - clamped_radii.bottom_right,
                        .y = bounding_box.y + bounding_box.height - clamped_radii.bottom_right,
                    },
                    clamped_radii.bottom_right,
                    0,
                    std.math.pi / 2.0,
                    command.render_data.border.width.bottom,
                );
            }
        },
        .custom => {
            if (render_data.render_custom_element) |val|
                try val(render_data, command);
        },
    }
}

/// Render clay layout commands using SDL3's 2d renderer.
///
/// ## Function Parameters
/// * `render_data`: SDL3 related rendering items.
/// * `commands`: Commands to render, usually returned by clay when ending a layout.
pub fn renderLayout(
    render_data: RenderData,
    commands: []const zclay.RenderCommand,
) !void {
    for (commands) |command|
        try renderCommand(render_data, command);
}

/// Adjust a ZON-friendly config with strings and convert it to a config clay can understand.
///
/// ## Function Parameters
/// * `config`: The config to adjust.
/// * `id`: ID of the element to config.
/// * `adjustment_map`: Maps strings to elements.
///
/// ## Return Value
/// Returns the adjusted element.
pub fn adjustConfig(
    config: ElementDeclaration,
    id: zclay.ElementId,
    adjustment_map: *const ConfigAdjustmentMap,
) !zclay.ElementDeclaration {
    return .{
        .id = id,
        .layout = config.layout,
        .background_color = config.background_color,
        .corner_radius = config.corner_radius,
        .aspect_ratio = config.aspect_ratio,
        .image = .{ .image_data = if (config.image) |val| (adjustment_map.images.get(val) orelse return error.ItemNotFound).value else null },
        .floating = config.floating,
        .custom = if (config.custom) |val| (adjustment_map.customs.get(val) orelse return error.ItemNotFound) else .{},
        .clip = config.clip,
        .border = config.border,
        .user_data = if (config.user_data) |val| (adjustment_map.user_datas.get(val) orelse return error.ItemNotFound) else null,
    };
}

test "Clay" {
    errors.refAllDeclsRecursive(@This());
}
