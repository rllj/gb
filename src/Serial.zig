const Serial = @This();

transfer_data: u8 = 0,
control: Control = .{},

progress: u3 = 0,
input: u8 = 0xFF,

const Control = packed struct(u8) {
    clock_select: enum(u1) { external, internal } = .internal,
    /// Unused on DMG
    clock_speed: u1 = 0,
    unused: u5 = 0,
    enable: bool = false,

    pub fn write(self: *Control, data: u8) void {
        const mask = 0b10000011;
        self.* = @bitCast(data & mask);
    }
};

const SerialIntr = bool;

pub fn tick(self: *Serial) SerialIntr {
    if (self.control.enable) {
        const input_shifted = self.input >> (7 - self.progress);
        self.transfer_data = (self.transfer_data << 1) | input_shifted;

        self.progress +%= 1;
        if (self.progress == 0) {
            self.control.enable = false;
            return true;
        }
    }
    return false;
}
