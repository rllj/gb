const c = @import("c");
const errors = @import("errors.zig");
const events = @import("events.zig");
const gamepad = @import("gamepad.zig");
const gpu = @import("gpu.zig");
const rect = @import("rect.zig");
const render = @import("render.zig");
const sdl3 = @import("sdl3.zig");
const std = @import("std");
const surface = @import("surface.zig");
const video = @import("video.zig");

pub const Backend = struct {
    backend: union(enum) {
        gpu: struct {
            curr_cmd_buf: ?gpu.CommandBuffer = null,
            curr_render_pass: ?gpu.RenderPass = null,
            curr_graphics_pipeline: ?gpu.GraphicsPipeline = null,
        },
        renderer: render.Renderer,
        other: struct {
            graphics_callbacks: GraphicsCallbacks,
            ctx: ?*anyopaque,
        },
    },

    /// Initialization data for the GPU backend.
    pub const GpuInitInfo = struct {
        /// GPU device to render to.
        device: gpu.Device,
        /// Destination color texture format.
        color_target_format: gpu.TextureFormat,
        sample_count: gpu.SampleCount = .no_multisampling,
        /// Only used in multi-viewports mode.
        swapchain_composition: gpu.SwapchainComposition = .sdr,
        /// Only used in multi-viewports mode.
        present_mode: gpu.PresentMode = .vsync,
    };

    /// Graphics callbacks.
    pub const GraphicsCallbacks = struct {
        /// Initialize the graphics backend with user data and return the context.
        init: ?*const fn (
            user_data: ?*anyopaque,
        ) anyerror!?*anyopaque = null,
        /// Shutdown the graphics backend,
        shutdown: ?*const fn (
            ctx: ?*anyopaque,
        ) void = null,
        /// Make a new frame.
        new_frame: ?*const fn (
            ctx: ?*anyopaque,
        ) void = null,
        /// Prepare ImGui draw data.
        prepare_draw_data: ?*const fn (
            ctx: ?*anyopaque,
            draw_data: *dear_imgui.DrawData,
        ) void = null,
        /// Render ImGui draw data.
        render_draw_data: ?*const fn (
            ctx: ?*anyopaque,
            draw_data: *dear_imgui.DrawData,
        ) void = null,
        /// Create device objects.
        create_device_objects: ?*const fn (
            ctx: ?*anyopaque,
        ) void = null,
        /// Destroy device objects.
        destroy_device_objects: ?*const fn (
            ctx: ?*anyopaque,
        ) void = null,
        /// Update a texture manually.
        update_texture: ?*const fn (
            ctx: ?*anyopaque,
            texture_data: *dear_imgui.TextureData,
        ) void = null,
    };

    /// Re-export of Dear ImGui functionality.
    pub const dear_imgui = @import("dear_imgui");

    /// Re-export of SDL3 Dear ImGui functionality.
    pub const dear_imgui_sdl3 = @import("dear_imgui_sdl3").get(.{
        .SDLEvent = c.SDL_Event,
    });

    /// Re-export of SDL3 GPU Dear ImGui functionality.
    pub const dear_imgui_sdlgpu3 = @import("dear_imgui_sdlgpu3").get(.{
        .SDLGPUCommandBuffer = c.SDL_GPUCommandBuffer,
        .SDLGPURenderPass = c.SDL_GPURenderPass,
        .SDLGPUGraphicsPipeline = c.SDL_GPUGraphicsPipeline,
        .SDLGPUDevice = *anyopaque,
        .SDLGPUSampler = c.SDL_GPUSampler,
        .SDL_GPU_TEXTUREFORMAT_INVALID = c.SDL_GPU_TEXTUREFORMAT_INVALID,
        .SDL_GPU_SAMPLECOUNT_1 = c.SDL_GPU_SAMPLECOUNT_1,
        .SDL_GPU_SWAPCHAINCOMPOSITION_SDR = c.SDL_GPU_SWAPCHAINCOMPOSITION_SDR,
        .SDL_GPU_PRESENTMODE_VSYNC = c.SDL_GPU_PRESENTMODE_VSYNC,
    });

    /// Re-export of SDL3 renderer Dear ImGui functionality.
    pub const dear_imgui_sdlrenderer3 = @import("dear_imgui_sdlrenderer3");

    const di = dear_imgui;
    const dis = dear_imgui_sdl3;
    const disg = dear_imgui_sdlgpu3;
    const disr = dear_imgui_sdlrenderer3;

    /// What gamepad should be used to control Dear ImGui.
    pub const GamepadMode = union(dear_imgui_sdl3.GamepadMode) {
        /// The first gamepad can control.
        auto_first: void,
        /// Any gamepad can control.
        auto_all: void,
        /// Only these manually specified gamepads can be controlled.
        manual: []gamepad.Gamepad,
    };

    /// Initialize the Dear ImGui SDL3 backend for OpenGL.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `gl`: OpenGL context.
    /// * `graphics_callbacks`: Functions to use for the graphics callbacks.
    /// * `init_user_data`: User data used to initialize the graphics backend.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForOpenGl(
        window: video.Window,
        gl: video.gl.Context,
        graphics_callbacks: GraphicsCallbacks,
        init_user_data: ?*anyopaque,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForOpenGL(
            @ptrCast(@alignCast(window.value)),
            gl.value,
        ));
        return .{
            .backend = .{
                .other = .{
                    .graphics_callbacks = graphics_callbacks,
                    .ctx = if (graphics_callbacks.init) |val| (try val(init_user_data)) else null,
                },
            },
        };
    }

    /// Initialize the Dear ImGui SDL3 backend for Vulkan.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `graphics_callbacks`: Functions to use for the graphics callbacks.
    /// * `init_user_data`: User data used to initialize the graphics backend.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForVulkan(
        window: video.Window,
        graphics_callbacks: GraphicsCallbacks,
        init_user_data: ?*anyopaque,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForVulkan(
            @ptrCast(@alignCast(window.value)),
        ));
        return .{
            .backend = .{
                .other = .{
                    .graphics_callbacks = graphics_callbacks,
                    .ctx = if (graphics_callbacks.init) |val| (try val(init_user_data)) else null,
                },
            },
        };
    }

    /// Initialize the Dear ImGui SDL3 backend for Direct3d.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `graphics_callbacks`: Functions to use for the graphics callbacks.
    /// * `init_user_data`: User data used to initialize the graphics backend.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForD3d(
        window: video.Window,
        graphics_callbacks: GraphicsCallbacks,
        init_user_data: ?*anyopaque,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForD3D(
            @ptrCast(@alignCast(window.value)),
        ));
        return .{
            .backend = .{
                .other = .{
                    .graphics_callbacks = graphics_callbacks,
                    .ctx = if (graphics_callbacks.init) |val| (try val(init_user_data)) else null,
                },
            },
        };
    }

    /// Initialize the Dear ImGui SDL3 backend for Metal.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `graphics_callbacks`: Functions to use for the graphics callbacks.
    /// * `init_user_data`: User data used to initialize the graphics backend.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForMetal(
        window: video.Window,
        graphics_callbacks: GraphicsCallbacks,
        init_user_data: ?*anyopaque,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForMetal(
            @ptrCast(@alignCast(window.value)),
        ));
        return .{
            .backend = .{
                .other = .{
                    .graphics_callbacks = graphics_callbacks,
                    .ctx = if (graphics_callbacks.init) |val| (try val(init_user_data)) else null,
                },
            },
        };
    }

    /// Initialize the Dear ImGui SDL3 backend for the 2d rendering API.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `renderer`: Renderer to use for rendering.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForSdlRenderer(
        window: video.Window,
        renderer: render.Renderer,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForSDLRenderer(
            @ptrCast(@alignCast(window.value)),
            @ptrCast(@alignCast(renderer.value)),
        ));
        errdefer dis.shutdown();
        try errors.wrapCallBool(disr.init(
            @ptrCast(@alignCast(renderer.value)),
        ));
        return .{ .backend = .{
            .renderer = renderer,
        } };
    }

    /// Initialize the Dear ImGui SDL3 backend for the 3d GPU rendering API.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `gpu_init_info`: GPU init info.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForSdlGpu(
        window: video.Window,
        gpu_init_info: GpuInitInfo,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForSDLGPU(
            @ptrCast(@alignCast(window.value)),
        ));
        errdefer dis.shutdown();
        var init_info = disg.ImplSDLGPU3InitInfo{
            .device = @ptrCast(@alignCast(gpu_init_info.device.value)),
            .color_target_format = gpu_init_info.color_target_format.toSdl(),
            .msaa_samples = @backingInt(gpu_init_info.sample_count),
            .swapchain_composition = @backingInt(gpu_init_info.swapchain_composition),
            .present_mode = @backingInt(gpu_init_info.present_mode),
        };
        try errors.wrapCallBool(disg.init(&init_info));
        return .{
            .backend = .{
                .gpu = .{},
            },
        };
    }

    /// Initialize the Dear ImGui SDL3 backend for an unknown graphics API.
    ///
    /// ## Function Parameters
    /// * `window`: The window to use.
    /// * `graphics_callbacks`: Functions to use for the graphics callbacks.
    /// * `init_user_data`: User data used to initialize the graphics backend.
    ///
    /// ## Return Value
    /// Returns the created Dear ImGui backend.
    pub fn initForOther(
        window: video.Window,
        graphics_callbacks: GraphicsCallbacks,
        init_user_data: ?*anyopaque,
    ) !Backend {
        errors.clear();
        try errors.wrapCallBool(dis.initForOther(
            @ptrCast(@alignCast(window.value)),
        ));
        return .{
            .backend = .{
                .other = .{
                    .graphics_callbacks = graphics_callbacks,
                    .ctx = if (graphics_callbacks.init) |val| (try val(init_user_data)) else null,
                },
            },
        };
    }

    /// Shutdown the Dear ImGui backend.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    pub fn deinit(
        self: @This(),
    ) void {
        switch (self.backend) {
            .gpu => disg.shutdown(),
            .renderer => disr.shutdown(),
            .other => |other| if (other.graphics_callbacks.shutdown) |val| val(other.ctx),
        }
        dis.shutdown();
    }

    /// Start a new frame using the backend, should be called before making a new frame with Dear ImGui.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    pub fn newFrame(
        self: *@This(),
    ) void {
        switch (self.backend) {
            .gpu => |*val| {
                disg.newFrame();
                val.* = .{};
            },
            .renderer => disr.newFrame(),
            .other => |other| if (other.graphics_callbacks.new_frame) |val| val(other.ctx),
        }
        dis.newFrame();
    }

    /// Process an event for Dear ImGui to react to.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `event`: The event to process.
    ///
    /// ## Return Value
    /// Returns if the event was actually used by Dear ImGui.
    pub fn processEvent(
        self: @This(),
        event: events.Event,
    ) bool {
        _ = self;
        return dis.processEvent(&event.toSdl());
    }

    /// Set how gamepads may control Dear ImGui, by default it is automatically the first gamepad.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `mode`: How gamepads may control Dear ImGui.
    pub fn setGamepadMode(
        self: @This(),
        mode: GamepadMode,
    ) void {
        _ = self;
        switch (mode) {
            .auto_all, .auto_first => dis.setGamepadMode(std.meta.activeTag(mode)),
            .manual => |manual| dis.setGamepadModeEx(std.meta.activeTag(mode), @ptrCast(@alignCast(manual.ptr)), @intCast(manual.len)),
        }
    }

    /// Prepare draw data using the backend (might be needed to upload data before rendering).
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `draw_data`: Draw data gotten from `dear_imgui.getDrawData` after calling `dear_imgui.render`.
    pub fn prepareDrawData(
        self: @This(),
        draw_data: ?*dear_imgui.DrawData,
    ) void {
        const dd = draw_data orelse return;
        switch (self.backend) {
            .gpu => |val| {
                const cmd_buf = val.curr_cmd_buf orelse {
                    errors.set("GPU command buffer was never set") catch {};
                    errors.callErrorCallback();
                    return;
                };
                disg.prepareDrawData(dd, cmd_buf.value);
            },
            .renderer => {},
            .other => |other| if (other.graphics_callbacks.prepare_draw_data) |val| val(other.ctx, dd),
        }
    }

    /// Render draw data using the backend.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `draw_data`: Draw data gotten from `dear_imgui.getDrawData` after calling `dear_imgui.render`.
    pub fn renderDrawData(
        self: @This(),
        draw_data: ?*dear_imgui.DrawData,
    ) void {
        const dd = draw_data orelse return;
        switch (self.backend) {
            .gpu => |val| {
                const cmd_buf = val.curr_cmd_buf orelse {
                    errors.set("GPU command buffer was never set") catch {};
                    errors.callErrorCallback();
                    return;
                };
                const render_pass = val.curr_render_pass orelse {
                    errors.set("GPU command buffer was never set") catch {};
                    errors.callErrorCallback();
                    return;
                };
                if (val.curr_graphics_pipeline) |pipeline| {
                    disg.renderDrawDataEx(
                        dd,
                        cmd_buf.value,
                        render_pass.value,
                        pipeline.value,
                    );
                } else {
                    disg.renderDrawData(
                        dd,
                        cmd_buf.value,
                        render_pass.value,
                    );
                }
            },
            .renderer => |renderer| disr.renderDrawData(dd, @ptrCast(@alignCast(renderer.value))),
            .other => |other| if (other.graphics_callbacks.render_draw_data) |val| val(other.ctx, dd),
        }
    }

    /// Implicitly create device objects.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    ///
    /// ## Remarks
    /// This can be used to reset the rendering device without interfering with Dear ImGui state.
    pub fn createDeviceObjects(
        self: @This(),
    ) void {
        switch (self.backend) {
            .gpu => disg.createDeviceObjects(),
            .renderer => disr.createDeviceObjects(),
            .other => |other| if (other.graphics_callbacks.create_device_objects) |val| val(other.ctx),
        }
    }

    /// Implicitly destroy device objects.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    ///
    /// ## Remarks
    /// This can be used to reset the rendering device without interfering with Dear ImGui state.
    pub fn destroyDeviceObjects(
        self: @This(),
    ) void {
        switch (self.backend) {
            .gpu => disg.destroyDeviceObjects(),
            .renderer => disr.destroyDeviceObjects(),
            .other => |other| if (other.graphics_callbacks.destroy_device_objects) |val| val(other.ctx),
        }
    }

    /// Advanced function to precisely control the timing of texture updates.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `texture_data`: Texture to update.
    pub fn updateTexture(
        self: @This(),
        texture_data: *dear_imgui.TextureData,
    ) void {
        switch (self.backend) {
            .gpu => disg.updateTexture(texture_data),
            .renderer => disr.updateTexture(texture_data),
            .other => |other| if (other.graphics_callbacks.update_texture) |val| val(other.ctx, texture_data),
        }
    }

    /// Set the command buffer for this frame, only works for the SDL GPU backend.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `cmd_buf`: The command buffer to set.
    ///
    /// ## Remarks
    /// The value set will be cleared on the next frame, so this needs to be called every frame.
    pub fn setGpuCommandBuffer(
        self: *@This(),
        cmd_buf: gpu.CommandBuffer,
    ) void {
        switch (self.backend) {
            .gpu => |*val| val.curr_cmd_buf = cmd_buf,
            else => {},
        }
    }

    /// Set the render pass for this frame, only works for the SDL GPU backend.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `render_pass`: The render pass to set.
    ///
    /// ## Remarks
    /// The value set will be cleared on the next frame, so this needs to be called every frame.
    pub fn setGpuRenderPass(
        self: *@This(),
        render_pass: gpu.RenderPass,
    ) void {
        switch (self.backend) {
            .gpu => |*val| val.curr_render_pass = render_pass,
            else => {},
        }
    }

    /// Set the graphics pipeline for this frame, only works for the SDL GPU backend.
    ///
    /// ## Function Parameters
    /// * `self`: The backend.
    /// * `graphics_pipeline`: The graphics pipeline to set.
    ///
    /// ## Remarks
    /// The value set will be cleared on the next frame, so this needs to be called every frame.
    /// It is not necessary to set the graphics pipeline, but it is possible to do if you wish to control it.
    pub fn setGpuGraphicsPipeline(
        self: *@This(),
        graphics_pipeline: gpu.GraphicsPipeline,
    ) void {
        switch (self.backend) {
            .gpu => |*val| val.curr_graphics_pipeline = graphics_pipeline,
            else => {},
        }
    }

    test {
        std.testing.refAllDecls(@This());
    }
};

test "Dear ImGui" {
    std.testing.refAllDecls(@This());
}
