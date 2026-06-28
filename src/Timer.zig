const Timer = @This();

sysclk_lo: u8 = 0x8B,
div: u8 = 0xB5,
tima: u8 = 0,
tma: u8 = 0,
tac: TimerControl = .{},

tima_overflow_delay: u8 = 0,

pub const SYSCLK_LO = 0xFF03;
pub const DIV = 0xFF04;
pub const TIMA = 0xFF05;
pub const TMA = 0xFF06;
pub const TAC = 0xFF07;

const TimerControl = packed struct(u8) {
    clock_select: u2 = 0,
    enable: bool = false,
    unused: u5 = 0x1F,

    pub fn write(self: *TimerControl, data: u8) void {
        const mask: u8 = 0b0000111;
        self.* = @bitCast((data & mask) | (@as(u8, @bitCast(self.*)) & ~mask));
    }
};

pub const Bus = struct {
    apu_event: bool = false,
    serial_event: bool = false,
    overflow: bool = false,
};

/// To be called every T-cycle
pub fn tick(
    self: *Timer,
    tima_write: bool,
    prev_timer: Timer,
) Bus {
    var events: Bus = .{};

    self.sysclk_lo, const carry = @addWithOverflow(self.sysclk_lo, 1);
    self.div +%= carry;

    if (self.div & (1 << 4) < prev_timer.div & (1 << 4)) {
        events.apu_event = true;
    }
    if (self.div & (1 << 2) < prev_timer.div & (1 << 2)) {
        events.serial_event = true;
    }

    const freq_bit = switch (self.tac.clock_select) {
        0b00 => (self.div >> 1) & 1,
        0b01 => (self.sysclk_lo >> 3) & 1,
        0b10 => (self.sysclk_lo >> 5) & 1,
        0b11 => (self.sysclk_lo >> 7) & 1,
    } & @intFromBool(self.tac.enable);
    const prev_freq_bit = switch (prev_timer.tac.clock_select) {
        0b00 => (prev_timer.div >> 1) & 1,
        0b01 => (prev_timer.sysclk_lo >> 3) & 1,
        0b10 => (prev_timer.sysclk_lo >> 5) & 1,
        0b11 => (prev_timer.sysclk_lo >> 7) & 1,
    } & @intFromBool(prev_timer.tac.enable);

    if (self.tima_overflow_delay > 0) {
        self.tima_overflow_delay -= 1;
        if (self.tima_overflow_delay == 0) {
            self.tima = self.tma;
            events.overflow = true;
        }
    }

    if (freq_bit < prev_freq_bit and self.tima_overflow_delay == 0) {
        self.tima, const overflow = @addWithOverflow(self.tima, 1);
        if (overflow == 1) {
            self.tima_overflow_delay = 4;
        }
    }
    if (tima_write) self.tima_overflow_delay = 0;

    return events;
}
