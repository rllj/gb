const c = @import("c");
const errors = @import("errors.zig");
const gpu = @import("gpu.zig");
const io_stream = @import("io_stream.zig");
const mouse = @import("mouse.zig");
const properties = @import("properties.zig");
const render = @import("render.zig");
const version = @import("version.zig");
const surface = @import("surface.zig");
const std = @import("std");

comptime {
    if (!@hasDecl(c, "IMG_Animation"))
        @compileError("The ext_image feature is either not enabled or not working!");
}

/// Animated image support.
pub const Animation = extern struct {
    value: *c.IMG_Animation,

    // Size test.
    comptime {
        std.debug.assert(@sizeOf(Animation) == @sizeOf(*c.IMG_Animation));
    }

    /// Create an animated cursor from an animation.
    ///
    /// ## Function Parameters
    /// * `self`: An animation to use to create an animated cursor.
    /// * `hot_x`: The x position of the cursor hot spot.
    /// * `hot_y`: The y position of the cursor hot spot.
    ///
    /// ## Return Value
    /// Returns the new cursor.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn createCursor(
        self: Animation,
        hot_x: isize,
        hot_y: isize,
    ) !mouse.Cursor {
        return .{ .value = try errors.wrapCallNull(*c.SDL_Cursor, c.IMG_CreateAnimatedCursor(
            self.value,
            @intCast(hot_x),
            @intCast(hot_y),
        )) };
    }

    /// Dispose of an animation and free its resources.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to dispose of.
    ///
    /// ## Remarks
    /// The provided animation is not valid once this call returns.
    ///
    /// ## Version
    /// This function is available since SDL image 3.0.0.
    pub fn deinit(
        self: Animation,
    ) void {
        c.IMG_FreeAnimation(
            self.value,
        );
    }

    /// Get the height of the frames.
    ///
    /// ## Function Parameters
    /// * `self`: The animation.
    ///
    /// ## Return Value
    /// Returns the height of the animation.
    ///
    /// ## Version
    /// This function is provided by zig-sdl3.
    pub fn getHeight(
        self: Animation,
    ) usize {
        return @intCast(self.value.h);
    }

    /// Get the number of the frames.
    ///
    /// ## Function Parameters
    /// * `self`: The animation.
    ///
    /// ## Return Value
    /// Returns the number of frames in the animation.
    ///
    /// ## Version
    /// This function is provided by zig-sdl3.
    pub fn getCount(
        self: Animation,
    ) usize {
        return @intCast(self.value.count);
    }

    /// Get the frame delays.
    ///
    /// ## Function Parameters
    /// * `self`: The animation.
    ///
    /// ## Return Value
    /// Returns the frame delays of the animation.
    ///
    /// ## Version
    /// This function is provided by zig-sdl3.
    pub fn getDelays(
        self: Animation,
    ) []c_int {
        return self.value.delays[0..self.getCount()];
    }

    /// Get the frames.
    ///
    /// ## Function Parameters
    /// * `self`: The animation.
    ///
    /// ## Return Value
    /// Returns the frames of the animation.
    ///
    /// ## Version
    /// This function is provided by zig-sdl3.
    pub fn getFrames(
        self: Animation,
    ) []surface.Surface {
        return @as([*]surface.Surface, @ptrCast(self.value.frames))[0..self.getCount()];
    }

    /// Get the width of the frames.
    ///
    /// ## Function Parameters
    /// * `self`: The animation.
    ///
    /// ## Return Value
    /// Returns the width of the animation.
    ///
    /// ## Version
    /// This function is provided by zig-sdl3.
    pub fn getWidth(
        self: Animation,
    ) usize {
        return @intCast(self.value.w);
    }

    /// Load an animation from a file.
    ///
    /// ## Function Parameters
    /// * `file`: Path on the filesystem containing an animated image.
    ///
    /// ## Return Value
    /// Returns a new animation.
    ///
    /// ## Remarks
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.0.0.
    pub fn init(
        file: [:0]const u8,
    ) !Animation {
        return Animation{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadAnimation(file)) };
    }

    /// Load an ANI animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    ///
    /// ## Return Value
    /// Returns the loaded animation.
    ///
    /// ## Remarks
    /// If you know you definitely have an ANI image, you can call this function, which will skip SDL image's file format detection routines.
    /// Generally, it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initAni(
        src: io_stream.Stream,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadANIAnimation_IO(src.value)) };
    }

    /// Load an APNG animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    ///
    /// ## Return Value
    /// Returns the loaded animation.
    ///
    /// ## Remarks
    /// If you know you definitely have an APNG image, you can call this function, which will skip SDL image's file format detection routines.
    /// Generally, it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initApng(
        src: io_stream.Stream,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadAPNGAnimation_IO(src.value)) };
    }

    /// Load an AVIF animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    ///
    /// ## Return Value
    /// Returns the loaded animation.
    ///
    /// ## Remarks
    /// If you know you definitely have an AVIF image, you can call this function, which will skip SDL image's file format detection routines.
    /// Generally, it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initAvif(
        src: io_stream.Stream,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadAVIFAnimation_IO(src.value)) };
    }

    /// Load a GIF animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    ///
    /// ## Return Value
    /// Returns the loaded animation.
    ///
    /// ## Remarks
    /// If you know you definitely have an GIF image, you can call this function, which will skip SDL image's file format detection routines.
    /// Generally, it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.0.0.
    pub fn initGif(
        src: io_stream.Stream,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadGIFAnimation_IO(src.value)) };
    }

    /// Load an animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    /// * `close_io`: If to close the stream before returning.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `src` will be closed before returning, whether this function succeeds or not.
    /// SDL image reads everything it needs from `src` during this call in any case.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initIo(
        src: io_stream.Stream,
        close_io: bool,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadAnimation_IO(src.value, close_io)) };
    }

    /// Load an animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    /// * `close_io`: If to close the stream before returning.
    /// * `extension`: A filename extension that represent this data ("GIF", etc).
    ///
    /// ## Remarks
    /// Even though this function accepts a file type,
    /// SDL image may still try other decoders that are capable of detecting file type from the contents of the image data,
    /// but may rely on the caller-provided type string for formats that it cannot autodetect.
    /// If `extension` is `null`, SDL image will rely solely on its ability to guess the format.
    ///
    /// If `close_io` is `true`, `src` will be closed before returning, whether this function succeeds or not.
    /// SDL image reads everything it needs from `src` during this call in any case.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initTypedIo(
        src: io_stream.Stream,
        close_io: bool,
        extension: [:0]const u8,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadAnimationTyped_IO(src.value, close_io, extension)) };
    }

    /// Load a WEBP animation directly from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The stream from which data will be read.
    ///
    /// ## Return Value
    /// Returns the loaded animation.
    ///
    /// ## Remarks
    /// If you know you definitely have an WEBP image, you can call this function, which will skip SDL image's file format detection routines.
    /// Generally, it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
    ///
    /// When done with the returned animation, the app should dispose of it with a call to `deinit`.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.0.0.
    pub fn initWebp(
        src: io_stream.Stream,
    ) !Animation {
        return .{ .value = try errors.wrapCallNull(*c.IMG_Animation, c.IMG_LoadWEBPAnimation_IO(src.value)) };
    }

    /// Save an animation to a file.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `file`: Path on the filesystem containing an animated image.
    ///
    /// ## Remarks
    /// For formats that accept a quality, a default quality of `90` will be used.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn save(
        self: Animation,
        file: [:0]const u8,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveAnimation(self.value, file));
    }

    /// Save an animation in ANI format to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The stream from which data will be written to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveAniIo(
        self: Animation,
        dst: io_stream.Stream,
        close_io: bool,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveANIAnimation_IO(self.value, dst.value, close_io));
    }

    /// Save an animation to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The IO stream to save image data to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    /// * `extension`: A filename extension that represent this data ("BMP", "GIF", "PNG", etc).
    ///
    /// ## Remarks
    /// If you just want to save to a filename, you can use `saveAnimation` instead.
    ///
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// For formats that accept a quality, a default quality of `90` will be used.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveAnimationTypedIo(
        image: surface.Surface,
        dst: io_stream.Stream,
        close_io: bool,
        extension: [:0]const u8,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveTyped_IO(image.value, dst.value, close_io, extension));
    }

    /// Save an animation in APNG format to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The stream from which data will be written to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveApngIo(
        self: Animation,
        dst: io_stream.Stream,
        close_io: bool,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveAPNGAnimation_IO(self.value, dst.value, close_io));
    }

    /// Save an animation in AVIF format to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The stream from which data will be written to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    /// * `quality`: Must be between `0` and `100`.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveAvifIo(
        self: Animation,
        dst: io_stream.Stream,
        close_io: bool,
        quality: u7,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveAVIFAnimation_IO(self.value, dst.value, close_io, @intCast(quality)));
    }

    /// Save an animation in GIF format to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The stream from which data will be written to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveGifIo(
        self: Animation,
        dst: io_stream.Stream,
        close_io: bool,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveGIFAnimation_IO(self.value, dst.value, close_io));
    }

    /// Save an animation in WEBP format to an SDL IO stream.
    ///
    /// ## Function Parameters
    /// * `self`: The animation to save.
    /// * `dst`: The stream from which data will be written to.
    /// * `close_io`: True to close/free the SDL IO stream before returning.
    /// * `quality`: Between `0` and `100`. For lossy, `0` gives the smallest size and `100` the largest. For lossless, this parameter is the amount of effort put into the compression: `0` is the fastest but gives larger files compared to the slowest, but best, `100`.
    ///
    /// ## Remarks
    /// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn saveWebpIo(
        self: Animation,
        dst: io_stream.Stream,
        close_io: bool,
        quality: u7,
    ) !void {
        return errors.wrapCallBool(c.IMG_SaveWEBPAnimation_IO(self.value, dst.value, close_io, @intCast(quality)));
    }
};

/// An object representing animation decoder.
pub const AnimationDecoder = extern struct {
    value: *c.IMG_AnimationDecoder,

    /// Properties for initializing.
    pub const InitProperties = struct {
        /// The file to load, if an IO stream isn't being used.
        /// This is required if `stream` isn't set.
        filename: ?[:0]const u8 = null,
        /// An SDL IO stream containing a series of images.
        /// This should not be closed until the animation decoder is closed.
        /// This is required if `filename` isn't set.
        stream: ?io_stream.Stream = null,
        /// True if closing the animation decoder should also close the associated SDL IO stream.
        stream_auto_close: ?bool = null,
        /// Preferred extension to load.
        extension: ?[:0]const u8 = null,
        /// The numerator of the fraction used to multiply the pts to convert it to seconds.
        /// This defaults to `1`.
        timebase_numerator: ?usize = null,
        /// The denominator of the fraction used to multiply the pts to convert it to seconds.
        /// This defaults to `1000`.
        timebase_denominator: ?usize = null,
        avif_max_threads: ?usize = null,
        avif_allow_incremental: ?bool = null,
        avif_allow_progressive: ?bool = null,
        gif_transparent_color_index: ?usize = null,
        gif_num_colors: ?usize = null,

        /// Convert to SDL properties.
        pub fn toProperties(
            self: InitProperties,
        ) !properties.Group {
            const ret = try properties.Group.init();
            errdefer ret.deinit();

            if (self.filename) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_FILENAME_STRING, .{ .string = val });
            if (self.stream) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_IOSTREAM_POINTER, .{ .pointer = val.value });
            if (self.stream_auto_close) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_IOSTREAM_AUTOCLOSE_BOOLEAN, .{ .boolean = val });
            if (self.extension) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_TYPE_STRING, .{ .string = val });
            if (self.timebase_numerator) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_TIMEBASE_NUMERATOR_NUMBER, .{ .number = @intCast(val) });
            if (self.timebase_denominator) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_TIMEBASE_DENOMINATOR_NUMBER, .{ .number = @intCast(val) });
            if (self.avif_max_threads) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_MAX_THREADS_NUMBER, .{ .number = @intCast(val) });
            if (self.avif_allow_incremental) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_ALLOW_INCREMENTAL_BOOLEAN, .{ .boolean = val });
            if (self.avif_allow_progressive) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_ALLOW_PROGRESSIVE_BOOLEAN, .{ .boolean = val });
            if (self.gif_transparent_color_index) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_GIF_TRANSPARENT_COLOR_INDEX_NUMBER, .{ .number = @intCast(val) });
            if (self.gif_num_colors) |val|
                try ret.set(c.IMG_PROP_ANIMATION_DECODER_CREATE_GIF_NUM_COLORS_NUMBER, .{ .number = @intCast(val) });

            return ret;
        }
    };

    /// Properties of the decoder.
    pub const Properties = struct {
        ignore_props: ?bool = null,
        description: ?[:0]const u8 = null,
        copyright: ?[:0]const u8 = null,
        title: ?[:0]const u8 = null,
        author: ?[:0]const u8 = null,
        creation_time: ?[:0]const u8 = null,
        frame_count: ?usize = null,
        /// If present, specifies the number of times to play the animation, with `0` meaning loop continuously.
        loop_count: ?usize = null,

        /// Initialize from properties.
        pub fn fromProperties(
            props: properties.Group,
        ) Properties {
            var ret = Properties{};
            if (props.get(c.IMG_PROP_METADATA_IGNORE_PROPS_BOOLEAN)) |val|
                ret.ignore_props = val.boolean;
            if (props.get(c.IMG_PROP_METADATA_DESCRIPTION_STRING)) |val|
                ret.description = val.string;
            if (props.get(c.IMG_PROP_METADATA_COPYRIGHT_STRING)) |val|
                ret.copyright = val.string;
            if (props.get(c.IMG_PROP_METADATA_TITLE_STRING)) |val|
                ret.title = val.string;
            if (props.get(c.IMG_PROP_METADATA_AUTHOR_STRING)) |val|
                ret.author = val.string;
            if (props.get(c.IMG_PROP_METADATA_CREATION_TIME_STRING)) |val|
                ret.creation_time = val.string;
            if (props.get(c.IMG_PROP_METADATA_FRAME_COUNT_NUMBER)) |val|
                ret.frame_count = @intCast(val.number);
            if (props.get(c.IMG_PROP_METADATA_LOOP_COUNT_NUMBER)) |val|
                ret.loop_count = @intCast(val.number);
            return ret;
        }
    };

    /// An enum representing the status of an animation decoder.
    ///
    /// ## Version
    /// This enum is available since SDL_image 3.4.0.
    pub const Status = enum(c.IMG_AnimationDecoderStatus) {
        /// The decoder is ready to decode the next frame.
        ok = c.IMG_DECODER_STATUS_OK,
        /// No more frames available.
        complete = c.IMG_DECODER_STATUS_COMPLETE,

        /// Convert from an SDL value.
        pub fn fromSdl(
            value: c.IMG_AnimationDecoderStatus,
        ) !?Status {
            return switch (value) {
                c.IMG_DECODER_STATUS_INVALID => null,
                c.IMG_DECODER_STATUS_FAILED => brk: {
                    errors.callErrorCallback();
                    break :brk error.SdlError;
                },
                else => @fromBackingInt(value),
            };
        }
    };

    /// Close an animation decoder, finishing any decoding.
    ///
    /// ## Function Parameters
    /// * `self`: The decoder to close.
    ///
    /// ## Remarks
    /// Calling this function frees the animation decoder, and returns the final status of the decoding process.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn deinit(
        self: AnimationDecoder,
    ) !void {
        return errors.wrapCallBool(c.IMG_CloseAnimationDecoder(self.value));
    }

    /// Get the next frame in an animation decoder.
    ///
    /// ## Function Parameters
    /// * `self`: The animation decoder.
    ///
    /// ## Return Value
    /// Returns the created surface and duration of the frame in milliseconds (unless other unit specified by decoder property) or `null` if there are no more frames.
    ///
    /// ## Remarks
    /// This function decodes the next frame in the animation decoder, returning it as a `surface.Surface`.
    /// The returned surface should be freed with `surface.Surface.deinit` when no longer needed.
    ///
    /// If the animation decoder has an error occurred while decoding the frame, this function fails.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn getFrame(
        self: AnimationDecoder,
    ) !?struct { surface.Surface, u64 } {
        var ret: [*c]c.SDL_Surface = undefined;
        var duration: u64 = undefined;
        const result = c.IMG_GetAnimationDecoderFrame(
            self.value,
            &ret,
            &duration,
        );
        if (!result) {
            if (errors.get()) |val| {
                if (std.mem.eql(u8, val, ""))
                    return null;
            } else return null;
        }
        try errors.wrapCallBool(result);
        return .{ .{ .value = ret }, duration };
    }

    /// Get the properties of an animation decoder.
    ///
    /// ## Function Parameters
    /// * `self`: The animation decoder.
    ///
    /// ## Return Value
    /// Returns the decoder properties.
    ///
    /// ## Remarks
    /// This function returns the properties of the animation decoder, which holds information about the underlying image such as description,
    /// copyright text and loop count.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn getProperties(
        self: AnimationDecoder,
    ) !Properties {
        return Properties.fromProperties(properties.Group{ .value = try errors.wrapCall(c.SDL_PropertiesID, c.IMG_GetAnimationDecoderProperties(self.value), 0) });
    }

    /// Get the decoder status indicating the current state of the decoder.
    ///
    /// ## Function Parameters
    /// * `self`: The animation decoder.
    ///
    /// ## Return Value
    /// Returns the status of the underlying decoder.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn getStatus(
        self: AnimationDecoder,
    ) !?Status {
        return Status.fromSdl(c.IMG_GetAnimationDecoderStatus(self.value));
    }

    /// Create a decoder to read a series of images from a file.
    ///
    /// ## Function Parameters
    /// * `file`: The file containing a series of images.
    ///
    /// ## Return Value
    /// Returns a new animation decoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// The file type is determined from the file extension, e.g. "file.webp" will be decoded using WEBP.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn init(
        file: [:0]const u8,
    ) !AnimationDecoder {
        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationDecoder, c.IMG_CreateAnimationDecoder(file)) };
    }

    /// Create a decoder to read a series of images from an IO stream.
    ///
    /// ## Function Parameters
    /// * `src`: The IO stream containing a series of images.
    /// * `close_io`: If to close the IO stream when done.
    /// * `extension`: Extension name that represents the data (such as "WEBP").
    ///
    /// ## Return Value
    /// Returns a new animation decoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// If `close_io` is `true`, `src` will be closed before returning if this function fails, or when the animation decoder is closed if this function succeeds.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initIo(
        src: io_stream.Stream,
        close_io: bool,
        extension: [:0]const u8,
    ) !AnimationDecoder {
        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationDecoder, c.IMG_CreateAnimationDecoder_IO(
            src.value,
            close_io,
            extension,
        )) };
    }

    /// Create an animation decoder with the specified properties.
    ///
    /// ## Function Parameters
    /// * `props`: The properties of the animation decoder.
    ///
    /// ## Return Value
    /// Returns a new animation encoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initWithProperties(
        props: InitProperties,
    ) !AnimationDecoder {
        const val = try props.toProperties();
        defer val.deinit();

        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationDecoder, c.IMG_CreateAnimationDecoderWithProperties(val.value)) };
    }

    /// Reset an animation decoder.
    ///
    /// ## Function Parameters
    /// * `self`: The decoder to reset.
    ///
    /// ## Remarks
    /// Calling this function resets the animation decoder, allowing it to start from the beginning again.
    /// This is useful if you want to decode the frame sequence again without creating a new decoder.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn reset(
        self: AnimationDecoder,
    ) !void {
        return errors.wrapCallBool(c.IMG_ResetAnimationDecoder(self.value));
    }

    // Size test.
    comptime {
        std.debug.assert(@sizeOf(AnimationDecoder) == @sizeOf(*c.IMG_AnimationDecoder));
    }
};

/// An object representing the encoder context.
pub const AnimationEncoder = extern struct {
    value: *c.IMG_AnimationEncoder,

    // Size test.
    comptime {
        std.debug.assert(@sizeOf(AnimationEncoder) == @sizeOf(*c.IMG_AnimationEncoder));
    }

    /// Properties for initializing.
    pub const InitProperties = struct {
        /// The file to save, if an IO stream isn't being used.
        /// This is required if `stream` isn't set.
        filename: ?[:0]const u8 = null,
        /// An SDL IO stream used to save the stream.
        /// This should not be closed until the animation encoder is closed.
        /// This is required if `filename` isn't set.
        stream: ?io_stream.Stream = null,
        /// True if closing the animation encoder should also close the associated SDL IO stream.
        stream_auto_close: ?bool = null,
        /// Preferred extension to load.
        extension: ?[:0]const u8 = null,
        /// The compression quality, in the range of `0` to `100`.
        /// The higher the number, the higher the quality and file size.
        /// This defaults to a balanced value for compression and quality.
        quality: ?u7 = null,
        /// The numerator of the fraction used to multiply the pts to convert it to seconds.
        /// This defaults to `1`.
        timebase_numerator: ?usize = null,
        /// The denominator of the fraction used to multiply the pts to convert it to seconds.
        /// This defaults to `1000`.
        timebase_denominator: ?usize = null,
        avif_max_threads: ?usize = null,
        avif_keyframe_interval: ?usize = null,
        gif_use_lut: ?bool = null,

        /// Convert to SDL properties.
        pub fn toProperties(
            self: InitProperties,
        ) !properties.Group {
            const ret = try properties.Group.init();
            errdefer ret.deinit();

            if (self.filename) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_FILENAME_STRING, .{ .string = val });
            if (self.stream) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_IOSTREAM_POINTER, .{ .pointer = val.value });
            if (self.stream_auto_close) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_IOSTREAM_AUTOCLOSE_BOOLEAN, .{ .boolean = val });
            if (self.extension) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_TYPE_STRING, .{ .string = val });
            if (self.quality) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_QUALITY_NUMBER, .{ .number = @intCast(val) });
            if (self.timebase_numerator) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_TIMEBASE_NUMERATOR_NUMBER, .{ .number = @intCast(val) });
            if (self.timebase_denominator) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_TIMEBASE_DENOMINATOR_NUMBER, .{ .number = @intCast(val) });
            if (self.avif_max_threads) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_AVIF_MAX_THREADS_NUMBER, .{ .number = @intCast(val) });
            if (self.avif_keyframe_interval) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_AVIF_KEYFRAME_INTERVAL_NUMBER, .{ .number = @intCast(val) });
            if (self.gif_use_lut) |val|
                try ret.set(c.IMG_PROP_ANIMATION_ENCODER_CREATE_GIF_USE_LUT_BOOLEAN, .{ .boolean = val });

            return ret;
        }
    };

    /// Add a frame to an animation encoder.
    ///
    /// ## Function Parameters
    /// * `self`: The receiving images.
    /// * `frame`: The surface to add as the next frame in the animation.
    /// * `duration`: The duration of the frame, usually in milliseconds but can be other units if the TODO: PROPER NAME THIS! IMG_PROP_ANIMATION_ENCODER_CREATE_TIMEBASE_DENOMINATOR_NUMBER property is set when creating the encoder.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn addFrame(
        self: AnimationEncoder,
        frame: surface.Surface,
        duration: u64,
    ) !void {
        return errors.wrapCallBool(c.IMG_AddAnimationEncoderFrame(self.value, frame.value, duration));
    }

    /// Close an animation encoder, finishing any encoding.
    ///
    /// ## Function Parameters
    /// * `self`: The encoder to close.
    ///
    /// ## Remarks
    /// Calling this function frees the animation encoder, and returns the final status of the encoding process.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn deinit(
        self: AnimationEncoder,
    ) !void {
        return errors.wrapCallBool(c.IMG_CloseAnimationEncoder(self.value));
    }

    /// Create an encoder to save a series of images to a file.
    ///
    /// ## Function Parameters
    /// * `file`: The file where the animation will be saved.
    ///
    /// ## Return Value
    /// Returns a new animation encoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// The file type is determined from the file extension, e.g. "file.webp" will be decoded using WEBP.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn init(
        file: [:0]const u8,
    ) !AnimationEncoder {
        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationEncoder, c.IMG_CreateAnimationEncoder(file)) };
    }

    /// Create an encoder to save a series of images to an IOStream.
    ///
    /// ## Function Parameters
    /// * `dst`: The IO stream used to save the stream.
    /// * `close_io`: If to close the IO stream when done.
    /// * `extension`: Extension name that represents the data (such as "WEBP").
    ///
    /// ## Return Value
    /// Returns a new animation encoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// If `close_io` is `true`, `dst` will be closed before returning if this function fails, or when the animation decoder is closed if this function succeeds.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initIo(
        dst: io_stream.Stream,
        close_io: bool,
        extension: [:0]const u8,
    ) !AnimationEncoder {
        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationEncoder, c.IMG_CreateAnimationEncoder_IO(
            dst.value,
            close_io,
            extension,
        )) };
    }

    /// Create an animation encoder with the specified properties.
    ///
    /// ## Function Parameters
    /// * `props`: The properties of the animation encoder.
    ///
    /// ## Return Value
    /// Returns a new animation encoder.
    ///
    /// ## Remarks
    /// These animation types are currently supported:
    /// * ANI
    /// * APNG
    /// * AVIFS
    /// * GIF
    /// * WEBP
    ///
    /// ## Version
    /// This function is available since SDL_image 3.4.0.
    pub fn initWithProperties(
        props: InitProperties,
    ) !AnimationEncoder {
        const val = try props.toProperties();
        defer val.deinit();

        return .{ .value = try errors.wrapCallNull(*c.IMG_AnimationEncoder, c.IMG_CreateAnimationEncoderWithProperties(val.value)) };
    }
};

/// SDL image version information.
///
/// ## Version
/// This struct is provided by zig-sdl3.
pub const Version = struct {
    value: c_int,

    /// SDL image version compiled against.
    ///
    /// ## Version
    /// This constant is available since SDL_image 3.0.0.
    pub const compiled_against = Version{ .value = c.SDL_IMAGE_VERSION };

    /// Check if the SDL image version is at least greater than the given one.
    ///
    /// ## Function Parameters
    /// * `major`: The major version number.
    /// * `minor`: The minor version number.
    /// * `micro`: The micro version number.
    ///
    /// ## Return Value
    /// Returns if the image version is at least this given version.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.0.0.
    pub fn atLeast(
        major: u32,
        minor: u32,
        micro: u32,
    ) bool {
        const ret = c.SDL_IMAGE_VERSION_ATLEAST(
            major,
            minor,
            micro,
        );
        return ret;
    }

    /// Create an SDL image version number.
    ///
    /// ## Function Parameters
    /// * `major`: The major version number.
    /// * `minor`: The minor version number.
    /// * `micro`: The micro version number.
    ///
    /// ## Return Value
    /// Returns the new version number.
    pub fn make(
        major: u32,
        minor: u32,
        micro: u32,
    ) Version {
        const ret = c.SDL_VERSIONNUM(
            @as(c_int, @intCast(major)),
            @as(c_int, @intCast(minor)),
            @as(c_int, @intCast(micro)),
        );
        return Version{ .value = ret };
    }

    /// This function gets the version of the dynamically linked SDL image library.
    ///
    /// ## Return Value
    /// Returns SDL image version.
    ///
    /// ## Thread Safety
    /// It is safe to call this function from any thread.
    ///
    /// ## Version
    /// This function is available since SDL_image 3.0.0.
    pub fn get() Version {
        const ret = c.IMG_Version();
        return Version{ .value = ret };
    }

    /// Major version number.
    ///
    /// ## Function Parameters
    /// * `self`: The version.
    ///
    /// ## Return Value
    /// The major version number.
    pub fn getMajor(
        self: Version,
    ) u32 {
        const ret = c.SDL_VERSIONNUM_MAJOR(
            self.value,
        );
        return @intCast(ret);
    }

    /// Micro version number.
    ///
    /// ## Function Parameters
    /// * `self`: The version.
    ///
    /// ## Return Value
    /// The micro version number.
    pub fn getMicro(
        self: Version,
    ) u32 {
        const ret = c.SDL_VERSIONNUM_MICRO(
            self.value,
        );
        return @intCast(ret);
    }

    /// Minor version number.
    ///
    /// ## Function Parameters
    /// * `self`: The version.
    ///
    /// ## Return Value
    /// The minor version number.
    pub fn getMinor(
        self: Version,
    ) u32 {
        const ret = c.SDL_VERSIONNUM_MINOR(
            self.value,
        );
        return @intCast(ret);
    }
};

/// Get the image currently in the clipboard.
///
/// ## Return Value
/// Returns a new SDL surface or `null` if no supported image is available.
///
/// ## Remarks
/// When the returned surface is finished the app should dispose of it with `surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn getClipboardImage() ?surface.Surface {
    return .{ .value = c.IMG_GetClipboardImage() orelse return null };
}

/// Detect ANI animated cursor data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is ANI animated cursor data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isAni(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isANI(
        src.value,
    );
    return ret;
}

/// Detect AVIF image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is AVIF data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isAvif(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isAVIF(
        src.value,
    );
    return ret;
}

/// Detect BMP image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is BMP data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isBmp(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isBMP(
        src.value,
    );
    return ret;
}

/// Detect CUR image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is CUR data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isCur(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isCUR(
        src.value,
    );
    return ret;
}

/// Detect GIF image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is GIF data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isGif(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isGIF(
        src.value,
    );
    return ret;
}

/// Detect ICO image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is ICO data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isIco(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isICO(
        src.value,
    );
    return ret;
}

/// Detect JPG image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is JPG data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isJpg(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isJPG(
        src.value,
    );
    return ret;
}

/// Detect JXL image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is JXL data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isJxl(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isJXL(
        src.value,
    );
    return ret;
}

/// Detect LBM image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is LBM data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isLbm(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isLBM(
        src.value,
    );
    return ret;
}

/// Detect PCX image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is PCX data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isPcx(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isPCX(
        src.value,
    );
    return ret;
}

/// Detect PNG image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is PNG data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isPng(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isPNG(
        src.value,
    );
    return ret;
}

/// Detect PNM image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is PNM data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isPnm(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isPNM(
        src.value,
    );
    return ret;
}

/// Detect QOI image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is QOI data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isQoi(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isQOI(
        src.value,
    );
    return ret;
}

/// Detect SVG image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is SVG data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isSvg(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isSVG(
        src.value,
    );
    return ret;
}

/// Detect TIF image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is TIF data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isTif(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isTIF(
        src.value,
    );
    return ret;
}

/// Detect WEBP image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is WEBP data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isWebp(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isWEBP(
        src.value,
    );
    return ret;
}

/// Detect XCF image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is XCF data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isXcf(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isXCF(
        src.value,
    );
    return ret;
}

/// Detect XPM image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is XPM data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isXpm(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isXPM(
        src.value,
    );
    return ret;
}

/// Detect XV image data on a readable/seekable `io_stream.Stream`.
///
/// ## Function Parameters
/// * `src`: A seekable/readable IO stream to provide image data.
///
/// ## Return Value
/// Returns true if this is XV data, false otherwise.
///
/// ## Remarks
/// This function attempts to determine if a file is a given filetype, reading the least amount possible from the `io_stream.Stream` (usually a few bytes).
///
/// There is no distinction made between "not the filetype in question" and basic i/o errors.
///
/// This function will always attempt to seek `src` back to where it started when this function was called, but it will not report any errors in doing so,
/// but assuming seeking works, this means you can immediately use this with a different "is type" function, or load the image without further seeking.
///
/// You do not need to call this function to load data; SDL image can work to determine file type in many cases in its standard load functions.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn isXv(
    src: io_stream.Stream,
) bool {
    const ret = c.IMG_isXV(
        src.value,
    );
    return ret;
}

/// Load an image from a filesystem path into a software surface.
///
/// ## Function Parameters
/// * `path`: A path on the filesystem to load an image from.
///
/// ## Return Value
/// Returns a new SDL surface.
///
/// ## Remarks
/// An surface is a buffer of pixels in memory accessible by the CPU.
/// Use this if you plan to hand the data to something else or manipulate it further in code.
///
/// There are no guarantees about what format the new surface data will be; in many cases, SDL image will attempt to supply a surface that exactly matches the provided image,
/// but in others it might have to convert (either because the image is in a format that SDL doesn't directly support or because it's compressed data that could reasonably
/// uncompress to various formats and SDL image had to pick one).
/// You can inspect an SDL Surface for its specifics, and use `surface.Surface.convert` to then migrate to any supported format.
///
/// If the image format supports a transparent pixel, SDL will set the colorkey for the surface.
/// You can enable RLE acceleration on the surface afterwards by calling: `surface.Surface.setColorKey(image, image.getFormat().color_key);`
///
/// There is a separate function to read files from an SDL IO stream, if you need an i/o abstraction to provide data from anywhere instead of a simple filesystem read;
/// that function is `loadIo`.
///
/// If you are using SDL's 2D rendering API, there is an equivalent call to load images directly into a `render.Texture` for use by the GPU
/// without using a software surface: call `image.loadTexture` instead.
///
/// When done with the returned surface, the app should dispose of it with a call to `surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn load(
    path: [:0]const u8,
) !surface.Surface {
    const ret = c.IMG_Load(
        path,
    );
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, ret) };
}

/// Load a AVIF image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a AVIF image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadAvifIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadAVIF_IO(src.value)) };
}

/// Load a BMP image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a BMP image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadBmpIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadBMP_IO(src.value)) };
}

/// Load a CUR image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a CUR image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadCurIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadCUR_IO(src.value)) };
}

/// Load a GIF image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a GIF image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadGifIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadGIF_IO(src.value)) };
}

/// Load an ICO image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a ICO image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadIcoIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadICO_IO(src.value)) };
}

/// Load a JPG image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a JPG image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadJpgIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadJPG_IO(src.value)) };
}

/// Load a JXL image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a JXL image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadJxlIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadJXL_IO(src.value)) };
}

/// Load an image from a filesystem path into a GPU texture.
///
/// ## Function Parameters
/// * `device`: The device to use to create the GPU texture.
/// * `copy_pass`: The copy pass to use to upload the loaded image to the GPU texture.
/// * `file`: A path on the filesystem to load an image from.
///
/// ## Return Value
/// Returns the GPU texture along with the width and height.
///
/// ## Remarks
/// A texture represents an image in GPU memory, usable by SDL's GPU API.
/// Regardless of the source format of the image, this function will create a GPU texture with the format `gpu.TextureFormat.r8g8b8a8_unorm` with no mip levels.
/// It can be bound as a sampled texture from a graphics or compute pipeline and as a a readonly storage texture in a compute pipeline.
///
/// There is a separate function to read files from an `io_stream.Stream`,
/// if you need an i/o abstraction to provide data from anywhere instead of a simple filesystem read; that function is `loadGpuTextureIo`.
///
/// When done with the returned texture, the app should dispose of it with a call to `gpu.Device.releaseTexture`.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn loadGpuTexture(
    device: gpu.Device,
    copy_pass: gpu.CopyPass,
    file: [:0]const u8,
) !struct { gpu.Texture, usize, usize } {
    var width: c_int = undefined;
    var height: c_int = undefined;
    const ret = try errors.wrapCallNull(*c.SDL_GPUTexture, c.IMG_LoadGPUTexture(
        device.value,
        copy_pass.value,
        file,
        &width,
        &height,
    ));
    return .{
        .{ .value = ret },
        @intCast(width),
        @intCast(height),
    };
}

/// Load an image from an SDL data source into a GPU texture.
///
/// ## Function Parameters
/// * `device`: The device to use to create the GPU texture.
/// * `copy_pass`: The copy pass to use to upload the loaded image to the GPU texture.
/// * `src`: Stream that data will be read from.
/// * `close_io`: True to close the IO stream before returning.
///
/// ## Return Value
/// Returns the GPU texture along with the width and height.
///
/// ## Remarks
/// A texture represents an image in GPU memory, usable by SDL's GPU API.
/// Regardless of the source format of the image, this function will create a GPU texture with the format `gpu.TextureFormat.r8g8b8a8_unorm` with no mip levels.
/// It can be bound as a sampled texture from a graphics or compute pipeline and as a a readonly storage texture in a compute pipeline.
///
/// If `close_io` is true, `src` will be closed before returning, whether this function succeeds or not.
/// SDL image reads everything it needs from `src` during this call in any case.
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `loadGpuTexture(device, copy_pass, "filename.jpg", width, height)`
/// will call this function and manage those details for you, determining the file type from the filename's extension.
///
/// There is also IMG_LoadGPUTexture_IO(), which is equivalent to this function except that it will rely on SDL image to determine what type of data it is loading, much like passing a `null` for type.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn loadGpuTextureIo(
    device: gpu.Device,
    copy_pass: gpu.CopyPass,
    src: io_stream.Stream,
    close_io: bool,
) !struct { gpu.Texture, usize, usize } {
    var width: c_int = undefined;
    var height: c_int = undefined;
    const ret = try errors.wrapCallNull(*c.SDL_GPUTexture, c.IMG_LoadGPUTexture_IO(
        device.value,
        copy_pass.value,
        src.value,
        close_io,
        &width,
        &height,
    ));
    return .{
        .{ .value = ret },
        @intCast(width),
        @intCast(height),
    };
}

/// Load an image from an SDL data source into a GPU texture.
///
/// ## Function Parameters
/// * `device`: The device to use to create the GPU texture.
/// * `copy_pass`: The copy pass to use to upload the loaded image to the GPU texture.
/// * `src`: Stream that data will be read from.
/// * `close_io`: True to close the IO stream before returning.
/// * `extension`: A filename extension that represent this data ("BMP", "GIF", "PNG", etc).
///
/// ## Return Value
/// Returns the GPU texture along with the width and height.
///
/// ## Remarks
/// A texture represents an image in GPU memory, usable by SDL's GPU API.
/// Regardless of the source format of the image, this function will create a GPU texture with the format `gpu.TextureFormat.r8g8b8a8_unorm` with no mip levels.
/// It can be bound as a sampled texture from a graphics or compute pipeline and as a a readonly storage texture in a compute pipeline.
///
/// If `close_io` is true, `src` will be closed before returning, whether this function succeeds or not.
/// SDL image reads everything it needs from `src` during this call in any case.
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `loadGpuTexture(device, copy_pass, "filename.jpg", width, height)`
/// will call this function and manage those details for you, determining the file type from the filename's extension.
///
/// There is also `loadGpuTextureIo`, which is equivalent to this function except a file extension (like "BMP", "JPG", etc) can be specified,
/// in case SDL image cannot autodetect the file format.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn loadGpuTextureTypedIo(
    device: gpu.Device,
    copy_pass: gpu.CopyPass,
    src: io_stream.Stream,
    close_io: bool,
    extension: [:0]const u8,
) !struct { gpu.Texture, usize, usize } {
    var width: c_int = undefined;
    var height: c_int = undefined;
    const ret = try errors.wrapCallNull(*c.SDL_GPUTexture, c.IMG_LoadGPUTextureTyped_IO(
        device.value,
        copy_pass.value,
        src.value,
        close_io,
        extension,
        &width,
        &height,
    ));
    return .{
        .{ .value = ret },
        @intCast(width),
        @intCast(height),
    };
}

/// Load an image from an SDL data source into a software surface.
///
/// ## Function Parameters
/// * `src`: An SDL IO stream that data will be read from.
/// * `close_when_done`: True to close/free the SDL IO stream before returning, false to leave it open.
///
/// ## Return Value
/// Returns a new SDL surface.
///
/// ## Remarks
/// An surface is a buffer of pixels in memory accessible by the CPU.
/// Use this if you plan to hand the data to something else or manipulate it further in code.
///
/// There are no guarantees about what format the new surface data will be; in many cases, SDL image will attempt to supply a surface that exactly matches the provided image,
/// but in others it might have to convert (either because the image is in a format that SDL doesn't directly support or because it's compressed data that could reasonably
/// uncompress to various formats and SDL image had to pick one).
/// You can inspect an SDL Surface for its specifics, and use `surface.Surface.convert` to then migrate to any supported format.
///
/// If the image format supports a transparent pixel, SDL will set the colorkey for the surface.
/// You can enable RLE acceleration on the surface afterwards by calling: `surface.Surface.setColorKey(image, image.getFormat().color_key);`
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `image.load("filename.jpg")` will call this function and manage those details for you,
/// determining the file type from the filename's extension.
///
/// There is also `image.loadTypedIo()`, which is equivalent to this function except a file extension (like "BMP", "JPG", etc) can be specified,
/// in case SDL_image cannot autodetect the file format.
///
/// If you are using SDL's 2D rendering API, there is an equivalent call to load images directly into a `render.Texture` for use by the GPU
/// without using a software surface: call `image.loadTextureIo` instead.
///
/// When done with the returned surface, the app should dispose of it with a call to `surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL image 3.0.0.
pub fn loadIo(
    src: io_stream.Stream,
    close_when_done: bool,
) !surface.Surface {
    const ret = c.IMG_Load_IO(
        src.value,
        close_when_done,
    );
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, ret) };
}

/// Load an LBM image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a LBM image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadLbmIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadLBM_IO(src.value)) };
}

/// Load an PCX image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a PCX image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadPcxIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadPCX_IO(src.value)) };
}

/// Load a PNG image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a PNG image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadPngIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadPNG_IO(src.value)) };
}

/// Load a PNM image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a PNM image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadPnmIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadPNM_IO(src.value)) };
}

/// Load a QOI image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a QOI image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadQoiIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadQOI_IO(src.value)) };
}

/// Load an SVG image, scaled to a specific size.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
/// * `width`: The desired width of the surface in pixels.
/// * `height`: The desired height of the surface in pixels.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a SVG image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadSizedSvgIo(
    src: io_stream.Stream,
    width: usize,
    height: usize,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadSizedSVG_IO(src.value, @intCast(width), @intCast(height))) };
}

/// Load a SVG image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a SVG image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadSvgIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadSVG_IO(src.value)) };
}

/// Load an image from a filesystem path into a texture.
///
/// ## Function Parameters
/// * `renderer`: The renderer to use to create the texture.
/// * `path`: A path on the filesystem to load an image from.
///
/// ## Return Value
/// Returns a new texture.
///
/// ## Remarks
/// An SDL texture represents an image in GPU memory, usable by SDL's 2D Render API.
/// This can be significantly more efficient than using a CPU-bound SDL surface if you don't need to manipulate the image directly after loading it.
///
/// If the loaded image has transparency or a colorkey, a texture with an alpha channel will be created.
/// Otherwise, SDL_image will attempt to create an SDL texture in the most format that most reasonably represents the image data (but in many cases,
/// this will just end up being 32-bit RGB or 32-bit RGBA).
///
/// There is a separate function to read files from an SDL IO stream, if you need an i/o abstraction to provide data from anywhere instead of a simple filesystem read;
/// that function is `loadTextureIo`.
///
/// If you would rather decode an image to an SDL surface (a buffer of pixels in CPU memory), call `load` instead.
///
/// When done with the returned texture, the app should dispose of it with a call to `render.Texture.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTexture(
    renderer: render.Renderer,
    path: [:0]const u8,
) !render.Texture {
    return render.Texture{ .value = try errors.wrapCallNull(*c.SDL_Texture, c.IMG_LoadTexture(renderer.value, path)) };
}

/// Load an image from an SDL data source into a texture.
///
/// ## Function Parameters
/// * `renderer`: The renderer to use to create the texture.
/// * `src`: The IO stream that data will be read from.
/// * `close_io`: True if to close/free the SDL IO stream before returning.
///
/// ## Return Value
/// Returns a new texture.
///
/// ## Remarks
/// An SDL texture represents an image in GPU memory, usable by SDL's 2D Render API.
/// This can be significantly more efficient than using a CPU-bound SDL surface if you don't need to manipulate the image directly after loading it.
///
/// If the loaded image has transparency or a colorkey, a texture with an alpha channel will be created.
/// Otherwise, SDL_image will attempt to create an SDL texture in the most format that most reasonably represents the image data (but in many cases,
/// this will just end up being 32-bit RGB or 32-bit RGBA).
///
/// If `close_io` is `true`, `src` will be closed before returning, whether this function succeeds or not.
/// SDL image reads everything it needs from `src` during this call in any case.
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `loadTexture(renderer, "filename.jpg")` will call this function
/// and manage those details for you, determining the file type from the filename's extension.
///
/// There is also `loadTextureTypedIo`, which is equivalent to this function except a file extension (like "BMP", "JPG", etc) can be specified,
/// in case SDL image cannot autodetect the file format.
///
/// If you would rather decode an image to an SDL surface (a buffer of pixels in CPU memory), call `load` instead.
///
/// When done with the returned texture, the app should dispose of it with a call to `render.Texture.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTextureIo(
    renderer: render.Renderer,
    src: io_stream.Stream,
    close_io: bool,
) !render.Texture {
    return render.Texture{ .value = try errors.wrapCallNull(*c.SDL_Texture, c.IMG_LoadTexture_IO(renderer.value, src.value, close_io)) };
}

/// Load an image from an SDL data source into a texture.
///
/// ## Function Parameters
/// * `renderer`: The renderer to use to create the texture.
/// * `src`: The IO stream that data will be read from.
/// * `close_io`: True if to close/free the SDL IO stream before returning.
/// * `extension`: A filename extension that represent this data ("BMP", "GIF", "PNG", etc).
///
/// ## Return Value
/// Returns a new texture.
///
/// ## Remarks
/// An SDL texture represents an image in GPU memory, usable by SDL's 2D Render API.
/// This can be significantly more efficient than using a CPU-bound SDL surface if you don't need to manipulate the image directly after loading it.
///
/// If the loaded image has transparency or a colorkey, a texture with an alpha channel will be created.
/// Otherwise, SDL_image will attempt to create an SDL texture in the most format that most reasonably represents the image data (but in many cases,
/// this will just end up being 32-bit RGB or 32-bit RGBA).
///
/// If `close_io` is `true`, `src` will be closed before returning, whether this function succeeds or not.
/// SDL image reads everything it needs from `src` during this call in any case.
///
/// Even though this function accepts a file type, SDL_image may still try other decoders that are capable of detecting file type from the contents of the image data,
/// but may rely on the caller-provided type string for formats that it cannot autodetect.
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `loadTexture(renderer, "filename.jpg")` will call this function
/// and manage those details for you, determining the file type from the filename's extension.
///
/// There is also `loadTextureIo`, which is equivalent to this function except that it will rely on SDL image to determine what type of data it is loading,
/// much like passing a `null` for type.
///
/// If you would rather decode an image to an SDL surface (a buffer of pixels in CPU memory), call `load` instead.
///
/// When done with the returned texture, the app should dispose of it with a call to `render.Texture.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTextureTypedIo(
    renderer: render.Renderer,
    src: io_stream.Stream,
    close_io: bool,
    extension: [:0]const u8,
) !render.Texture {
    return render.Texture{ .value = try errors.wrapCallNull(*c.SDL_Texture, c.IMG_LoadTextureTyped_IO(renderer.value, src.value, close_io, extension)) };
}

/// Load a TGA image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a TGA image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTgaIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadTGA_IO(src.value)) };
}

/// Load a TIF image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a TIF image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTifIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadTIF_IO(src.value)) };
}

/// Load an image from an SDL data source into a software surface.
///
/// ## Function Parameters
/// * `src`: The IO stream that data will be read from.
/// * `close_io`: True if to close/free the SDL IO stream before returning.
/// * `extension`: A filename extension that represent this data ("BMP", "GIF", "PNG", etc).
///
/// ## Return Value
/// Returns a new surface.
///
/// ## Remarks
/// An SDL surface is a buffer of pixels in memory accessible by the CPU.
/// Use this if you plan to hand the data to something else or manipulate it further in code.
///
/// There are no guarantees about what format the new SDL surface data will be; in many cases,
/// SDL image will attempt to supply a surface that exactly matches the provided image,
/// but in others it might have to convert (either because the image is in a format that SDL doesn't directly support or
/// because it's compressed data that could reasonably uncompress to various formats and SDL image had to pick one).
/// You can inspect an SDL surface for its specifics, and use `surface.Surface.convert` to then migrate to any supported format.
///
/// If the image format supports a transparent pixel, SDL will set the colorkey for the surface.
/// You can enable RLE acceleration on the surface afterwards.
///
/// If `close_io` is `true`, `src` will be closed before returning, whether this function succeeds or not.
/// SDL image reads everything it needs from src during this call in any case.
///
/// Even though this function accepts a file type, SDL image may still try other decoders that are capable of detecting file type from the contents of the image data,
/// but may rely on the caller-provided type string for formats that it cannot autodetect.
///
/// There is a separate function to read files from disk without having to deal with SDL IO stream: `load("filename.jpg")`
/// will call this function and manage those details for you, determining the file type from the filename's extension.
///
/// There is also `loadIo`, which is equivalent to this function except that it will rely on SDL image to determine what type of data it is loading,
/// much like passing a `null` for type.
///
/// If you are using SDL's 2D rendering API, there is an equivalent call to load images directly into an SDL texture
/// for use by the GPU without using a software surface: call `loadTextureTypedIo` instead.
///
/// When done with the returned surface, the app should dispose of it with a call to surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadTypedIo(
    src: io_stream.Stream,
    close_io: bool,
    extension: [:0]const u8,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadTyped_IO(src.value, close_io, extension)) };
}

/// Load a WEBP image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a WEBP image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadWebpIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadWEBP_IO(src.value)) };
}

/// Load an XCF image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a XCF image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadXcfIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadXCF_IO(src.value)) };
}

/// Load an XPM image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a XPM image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadXpmIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadXPM_IO(src.value)) };
}

/// Load an XV image directly.
///
/// ## Function Parameters
/// * `src`: The stream to load image data from.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// If you know you definitely have a XV image, you can call this function, which will skip SDL image's file format detection routines.
/// Generally it's better to use the abstract interfaces; also, there is only an SDL IO stream interface available here.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn loadXvIo(
    src: io_stream.Stream,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_LoadXV_IO(src.value)) };
}

/// Load an XPM image from a memory array.
///
/// ## Function Parameters
/// * `xpm`: Strings that comprise XPM data.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// The returned surface will be an 8bpp indexed surface, if possible, otherwise it will be 32bpp.
/// If you always want 32-bit data, use `readXpmFromArrayToRbg888` instead.
///
/// When done with the returned surface, the app should dispose of it with a call to `surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn readXpmFromArray(
    xpm: ?[:null]const ?[*:0]const u8,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_ReadXPMFromArray(@ptrCast(@alignCast(@constCast(xpm))))) };
}

/// Load an XPM image from a memory array.
///
/// ## Function Parameters
/// * `xpm`: Strings that comprise XPM data.
///
/// ## Return Value
/// Returns the SDL surface.
///
/// ## Remarks
/// The returned surface will always be a 32-bit RGB surface.
/// If you want 8-bit indexed colors (and the XPM data allows it), use `readXPMFromArray` instead.
///
/// When done with the returned surface, the app should dispose of it with a call to `surface.Surface.deinit`.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn readXpmFromArrayToRgb888(
    xpm: ?[:null]const ?[*:0]const u8,
) !surface.Surface {
    return surface.Surface{ .value = try errors.wrapCallNull(*c.SDL_Surface, c.IMG_ReadXPMFromArrayToRGB888(@ptrCast(@alignCast(@constCast(xpm))))) };
}

/// Save an SDL surface into an image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// For formats that accept a quality, a default quality of `90` will be used.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn save(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_Save(image.value, file));
}

/// Save an SDL surface into a AVIF image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
/// * `quality`: The desired quality, ranging between `0` (lowest) and `100` (highest).
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveAvif(
    image: surface.Surface,
    file: [:0]const u8,
    quality: u7,
) !void {
    return errors.wrapCallBool(c.IMG_SaveAVIF(image.value, file, @intCast(quality)));
}

/// Save an SDL surface into a AVIF image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
/// * `quality`: The desired quality, ranging between `0` (lowest) and `100` (highest).
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveAvifIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
    quality: u7,
) !void {
    return errors.wrapCallBool(c.IMG_SaveAVIF_IO(image.value, dst.value, close_io, @intCast(quality)));
}

/// Save an SDL surface into a BMP image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveBmp(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveBMP(image.value, file));
}

/// Save an SDL surface into a BMP image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveBmpIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SaveBMP_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into a CUR image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveCur(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveCUR(image.value, file));
}

/// Save an SDL surface into a CUR image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveCurIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SaveCUR_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into a GIF image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveGif(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveGIF(image.value, file));
}

/// Save an SDL surface into a GIF image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveGifIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SaveGIF_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into a ICO image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveIco(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveICO(image.value, file));
}

/// Save an SDL surface into a ICO image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveIcoIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SaveICO_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into a JPG image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
/// * `quality`: The desired quality, [0; 33] is lowest quality, [34; 66] is middle quality, [67; 100] is highest quality.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveJpg(
    image: surface.Surface,
    file: [:0]const u8,
    quality: u7,
) !void {
    return errors.wrapCallBool(c.IMG_SaveJPG(image.value, file, @intCast(quality)));
}

/// Save an SDL surface into a JPG image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
/// * `quality`: The desired quality, [0; 33] is lowest quality, [34; 66] is middle quality, [67; 100] is highest quality.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveJpgIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
    quality: u7,
) !void {
    return errors.wrapCallBool(c.IMG_SaveJPG_IO(image.value, dst.value, close_io, @intCast(quality)));
}

/// Save an SDL surface into a PNG image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn savePng(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SavePNG(image.value, file));
}

/// Save an SDL surface into a PNG image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn savePngIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SavePNG_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into a TGA image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveTga(
    image: surface.Surface,
    file: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveTGA(image.value, file));
}

/// Save an SDL surface into a TGA image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveTgaIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
) !void {
    return errors.wrapCallBool(c.IMG_SaveTGA_IO(image.value, dst.value, close_io));
}

/// Save an SDL surface into formatted image data, via an SDL IO tream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
/// * `extension`: A filename extension that represent this data ("BMP", "GIF", "PNG", etc).
///
/// ## Remarks
/// If you just want to save to a filename, you can use `save` instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.4.0.
pub fn saveTypedIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
    extension: [:0]const u8,
) !void {
    return errors.wrapCallBool(c.IMG_SaveTyped_IO(image.value, dst.value, close_io, extension));
}

/// Save an SDL surface into a WEBP image file.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `file`: Path on the filesystem to write new file to.
/// * `quality`: Between `0` and `100`. For lossy, `0` gives the smallest size and `100` the largest. For lossless, this parameter is the amount of effort put into the compression: `0` is the fastest but gives larger files compared to the slowest, but best, `100`.
///
/// ## Remarks
/// If the file already exists, it will be overwritten.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveWebp(
    image: surface.Surface,
    file: [:0]const u8,
    quality: f32,
) !void {
    return errors.wrapCallBool(c.IMG_SaveWEBP(image.value, file, quality));
}

/// Save an SDL surface into a WEBP image data, via an IO stream.
///
/// ## Function Parameters
/// * `image`: The SDL surface to save.
/// * `dst`: The IO stream to save image data to.
/// * `close_io`: True to close/free the SDL IO stream before returning.
/// * `quality`: Between `0` and `100`. For lossy, `0` gives the smallest size and `100` the largest. For lossless, this parameter is the amount of effort put into the compression: `0` is the fastest but gives larger files compared to the slowest, but best, `100`.
///
/// ## Remarks
/// If you just want to save to a filename, you can use the non-IO save function instead.
///
/// If `close_io` is `true`, `dst` will be closed before returning, whether this function succeeds or not.
///
/// ## Version
/// This function is available since SDL_image 3.0.0.
pub fn saveWebpIo(
    image: surface.Surface,
    dst: io_stream.Stream,
    close_io: bool,
    quality: f32,
) !void {
    return errors.wrapCallBool(c.IMG_SaveWEBP_IO(image.value, dst.value, close_io, quality));
}

test "image" {
    errors.refAllDeclsRecursive(@This());
}
