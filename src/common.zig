const std = @import("std");
const assert = std.debug.assert;

pub fn BoundedArray(T: type, max_size: comptime_int) type {
    return struct {
        len: std.math.IntFittingRange(0, max_size) = 0,
        buffer: [max_size]T = undefined,

        pub fn push(self: *@This(), item: T) void {
            self.buffer[self.len] = item;
            self.len += 1;
        }

        pub fn last(self: *@This()) ?T {
            return if (self.len > 0) self.buffer[self.len - 1] else null;
        }

        pub fn pop(self: *@This()) T {
            assert(self.len > 0);
            self.len -= 1;
            return self.buffer[self.len];
        }

        pub fn slice(self: *@This()) []T {
            return self.buffer[0..self.len];
        }
    };
}

pub fn build_bitstring(comptime T: type, substrings: anytype) T {
    comptime switch (@typeInfo(T)) {
        .int => |info| if (info.signedness != .unsigned)
            @compileError("Bitstring must be an unsigned integer"),
        else => @compileError("Bitstring must be an unsigned integer"),
    };

    const ArgsType = @TypeOf(substrings);
    const args_info = switch (@typeInfo(ArgsType)) {
        .@"struct" => |s| s,
        else => @compileError("expected tuple or struct argument, found " ++ @typeName(ArgsType)),
    };
    const field_names = args_info.field_names;
    const field_types = args_info.field_types;

    comptime {
        var bits = 0;
        for (field_types) |field_type| {
            bits += switch (@typeInfo(field_type)) {
                .int => |info| if (info.signedness == .unsigned) info.bits else @compileError("all arguments must be unsigned integers"),
                else => @compileError("all arguments must be unsigned integers"),
            };
        }
        if (bits != @typeInfo(T).int.bits) {
            @compileError(std.fmt.comptimePrint(
                "substrings bit length must add up to the bitstrings bit length.\nTotal substring length: {d}\nBitstring length: {d}\n",
                .{ bits, @typeInfo(T).int.bits },
            ));
        }
    }

    const Packed = comptime blk: {
        var names: [field_names.len][]const u8 = undefined;
        var types: [field_names.len]type = undefined;
        for (field_names, field_types, 0..) |name, field_type, i| {
            names[field_names.len - 1 - i] = name;
            types[field_names.len - 1 - i] = field_type;
        }
        break :blk @Struct(.@"packed", T, &names, &types, &@splat(.{}));
    };

    var result: Packed = undefined;
    inline for (@typeInfo(Packed).@"struct".field_names) |name| {
        @field(result, name) = @field(substrings, name);
    }

    return @bitCast(result);
}
