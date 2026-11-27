//! Audio Processing Unit (DMG). Four channels, NR50/NR51 mixing, NR52 power,
//! and downsampling to `SAMPLE_RATE`. Integer math only.
const APU = @This();

pub const NR10 = 0xFF10;
pub const NR11 = 0xFF11;
pub const NR12 = 0xFF12;
pub const NR13 = 0xFF13;
pub const NR14 = 0xFF14;
pub const NR21 = 0xFF16;
pub const NR22 = 0xFF17;
pub const NR23 = 0xFF18;
pub const NR24 = 0xFF19;
pub const NR30 = 0xFF1A;
pub const NR31 = 0xFF1B;
pub const NR32 = 0xFF1C;
pub const NR33 = 0xFF1D;
pub const NR34 = 0xFF1E;
pub const NR41 = 0xFF20;
pub const NR42 = 0xFF21;
pub const NR43 = 0xFF22;
pub const NR44 = 0xFF23;
pub const NR50 = 0xFF24;
pub const NR51 = 0xFF25;
pub const NR52 = 0xFF26;
pub const WAVE_RAM_START = 0xFF30;
pub const WAVE_RAM_END = 0xFF3F;

/// Master clock rate in T-cycles per second.
pub const CLOCK_RATE: u32 = 4194304;
/// Output sample rate. Comptime constant for now; see docs/AUDIO_PLAN.md.
pub const SAMPLE_RATE: u32 = 48000;

pub const Sample = struct {
    left: i16,
    right: i16,
};

/// Length counter shared by all channels. `max` is 64, or 256 for CH3.
fn Length(comptime max: u9) type {
    return struct {
        const Self = @This();
        counter: u9 = 0,
        enable: bool = false,

        fn load(self: *Self, value: u8) void {
            self.counter = max - @as(u9, value);
        }

        /// Clocked by the frame sequencer. Returns true if the channel
        /// should be disabled.
        fn clock(self: *Self) bool {
            if (!self.enable or self.counter == 0) return false;
            self.counter -= 1;
            return self.counter == 0;
        }

        /// Handles the length-enable bit and trigger of an NRx4 write.
        /// `quirk` is true in the first half of a length period, i.e. when
        /// the next frame sequencer step doesn't clock length. Returns true
        /// if the channel should be disabled.
        fn write_nrx4(self: *Self, data: u8, quirk: bool) bool {
            const was_enabled = self.enable;
            self.enable = data & 0x40 != 0;
            const trigger = data & 0x80 != 0;
            var disable = false;
            // Enabling length in the first half of a length period clocks it.
            if (quirk and !was_enabled and self.enable and self.counter != 0) {
                self.counter -= 1;
                disable = self.counter == 0 and !trigger;
            }
            if (trigger and self.counter == 0) {
                self.counter = max;
                if (self.enable and quirk) self.counter -= 1;
            }
            return disable;
        }

        fn read_nrx4(self: *const Self) u8 {
            return 0xBF | @as(u8, @intFromBool(self.enable)) << 6;
        }
    };
}

/// Volume envelope shared by CH1, CH2 and CH4 (NRx2).
const Envelope = struct {
    initial_volume: u4 = 0,
    increase: bool = false,
    pace: u3 = 0,
    volume: u4 = 0,
    timer: u3 = 0,

    fn dac_enabled(self: *const Envelope) bool {
        return self.initial_volume != 0 or self.increase;
    }

    fn write(self: *Envelope, data: u8) void {
        self.initial_volume = @truncate(data >> 4);
        self.increase = data & 0x08 != 0;
        self.pace = @truncate(data);
    }

    fn read(self: *const Envelope) u8 {
        return @as(u8, self.initial_volume) << 4 | @as(u8, @intFromBool(self.increase)) << 3 | self.pace;
    }

    fn trigger(self: *Envelope) void {
        self.volume = self.initial_volume;
        self.timer = self.pace;
    }

    /// Clocked at 64 Hz.
    fn clock(self: *Envelope) void {
        if (self.pace == 0) return;
        if (self.timer > 0) self.timer -= 1;
        if (self.timer != 0) return;
        self.timer = self.pace;
        if (self.increase and self.volume < 15) {
            self.volume += 1;
        } else if (!self.increase and self.volume > 0) {
            self.volume -= 1;
        }
    }
};

/// Converts a digital 0-15 channel output to the DAC range -15..15.
fn dac(dac_on: bool, value: u4) i32 {
    if (!dac_on) return 0;
    return @as(i32, value) * 2 - 15;
}

/// Pulse channel. CH1 has a frequency sweep unit; CH2 does not. The sweep
/// fields and logic are compiled out entirely when `has_sweep` is false.
fn Pulse(comptime has_sweep: bool) type {
    return struct {
        const Self = @This();

        duty: u2 = 0,
        period: u11 = 0,
        enabled: bool = false,
        period_timer: u16 = 0,
        duty_step: u3 = 0,
        length: Length(64) = .{},
        envelope: Envelope = .{},
        sweep: if (has_sweep) Sweep else void = if (has_sweep) .{} else {},

        const Sweep = struct {
            pace: u3 = 0,
            negate: bool = false,
            step: u3 = 0,
            enabled: bool = false,
            timer: u4 = 0,
            shadow: u11 = 0,
            /// Set when a calculation has been done in negate mode since
            /// the last trigger. Clearing negate afterwards disables the channel.
            negate_used: bool = false,
        };

        const DUTY_TABLE = [4]u8{ 0b0000_0001, 0b1000_0001, 0b1000_0111, 0b0111_1110 };

        /// Called every T-cycle.
        fn tick(self: *Self) void {
            if (self.period_timer > 0) self.period_timer -= 1;
            if (self.period_timer == 0) {
                // The period divider is clocked at 1 MiHz, i.e. every 4 T-cycles.
                self.period_timer = (2048 - @as(u16, self.period)) * 4;
                self.duty_step +%= 1;
            }
        }

        /// Computes the next swept period. Returns null (and disables the
        /// channel) on overflow past 0x7FF.
        fn sweep_calculate(self: *Self) ?u11 {
            const s = &self.sweep;
            const delta = s.shadow >> s.step;
            var new: u12 = s.shadow;
            if (s.negate) {
                new -= delta;
                s.negate_used = true;
            } else {
                new += delta;
            }
            if (new > 0x7FF) {
                self.enabled = false;
                return null;
            }
            return @intCast(new);
        }

        /// Clocked at 128 Hz.
        fn tick_sweep(self: *Self) void {
            if (!has_sweep) return;
            const s = &self.sweep;
            if (s.timer > 0) s.timer -= 1;
            if (s.timer != 0) return;
            // A pace of 0 is treated as 8 by the timer.
            s.timer = if (s.pace == 0) 8 else s.pace;
            if (!s.enabled or s.pace == 0) return;
            const new = self.sweep_calculate() orelse return;
            if (s.step != 0) {
                s.shadow = new;
                self.period = new;
                // Overflow check again with the new value; result discarded.
                _ = self.sweep_calculate();
            }
        }

        fn trigger(self: *Self) void {
            self.enabled = self.envelope.dac_enabled();
            self.period_timer = (2048 - @as(u16, self.period)) * 4;
            self.envelope.trigger();
            if (has_sweep) {
                const s = &self.sweep;
                s.shadow = self.period;
                s.timer = if (s.pace == 0) 8 else s.pace;
                s.enabled = s.pace != 0 or s.step != 0;
                s.negate_used = false;
                if (s.step != 0) _ = self.sweep_calculate();
            }
        }

        fn output(self: *const Self) i32 {
            const high = self.enabled and (DUTY_TABLE[self.duty] >> (7 - self.duty_step)) & 1 == 1;
            return dac(self.envelope.dac_enabled(), if (high) self.envelope.volume else 0);
        }

        fn read(self: *const Self, reg: u3) u8 {
            return switch (reg) {
                0 => if (has_sweep) 0x80 | @as(u8, self.sweep.pace) << 4 |
                    @as(u8, @intFromBool(self.sweep.negate)) << 3 | self.sweep.step else 0xFF,
                1 => @as(u8, self.duty) << 6 | 0x3F,
                2 => self.envelope.read(),
                4 => self.length.read_nrx4(),
                else => 0xFF,
            };
        }

        fn write(self: *Self, reg: u3, data: u8, length_quirk: bool) void {
            switch (reg) {
                0 => if (has_sweep) {
                    const s = &self.sweep;
                    const negate = data & 0x08 != 0;
                    if (s.negate and !negate and s.negate_used) self.enabled = false;
                    s.pace = @truncate(data >> 4);
                    s.negate = negate;
                    s.step = @truncate(data);
                },
                1 => {
                    self.duty = @truncate(data >> 6);
                    self.length.load(data & 0x3F);
                },
                2 => {
                    self.envelope.write(data);
                    if (!self.envelope.dac_enabled()) self.enabled = false;
                },
                3 => self.period = (self.period & 0x700) | data,
                4 => {
                    self.period = (self.period & 0xFF) | (@as(u11, data & 7) << 8);
                    if (self.length.write_nrx4(data, length_quirk)) self.enabled = false;
                    if (data & 0x80 != 0) self.trigger();
                },
                else => {},
            }
        }
    };
}

/// Wave channel (CH3).
const Wave = struct {
    dac_on: bool = false,
    output_level: u2 = 0,
    period: u11 = 0,
    enabled: bool = false,
    period_timer: u16 = 0,
    position: u5 = 0,
    sample_buffer: u4 = 0,
    length: Length(256) = .{},
    /// Non-zero for the T-cycles right after the channel fetched a wave RAM
    /// byte. On DMG the CPU can only access wave RAM during this window
    /// while the channel is playing.
    just_read: u2 = 0,
    /// Typical DMG power-on wave RAM contents (varies per unit).
    ram: [16]u8 = .{ 0x84, 0x40, 0x43, 0xAA, 0x2D, 0x78, 0x92, 0x3C, 0x60, 0x59, 0x59, 0xB0, 0x34, 0xB8, 0x2E, 0xDA },

    fn tick(self: *Wave) void {
        if (self.just_read > 0) self.just_read -= 1;
        if (!self.enabled) return;
        if (self.period_timer > 0) self.period_timer -= 1;
        if (self.period_timer == 0) {
            // The period divider is clocked at 2 MiHz, i.e. every 2 T-cycles.
            self.period_timer = (2048 - @as(u16, self.period)) * 2;
            self.position +%= 1;
            const byte = self.ram[self.position >> 1];
            self.sample_buffer = @truncate(if (self.position & 1 == 0) byte >> 4 else byte);
            self.just_read = 2;
        }
    }

    fn trigger(self: *Wave) void {
        // DMG quirk: retriggering while the channel is about to fetch a byte
        // copies the byte (or its 4-byte block) to the start of wave RAM.
        if (self.enabled and self.period_timer == 2) {
            const index: usize = ((@as(usize, self.position) + 1) & 31) >> 1;
            if (index < 4) {
                self.ram[0] = self.ram[index];
            } else {
                const base = index & ~@as(usize, 3);
                @memcpy(self.ram[0..4], self.ram[base .. base + 4]);
            }
        }
        self.enabled = self.dac_on;
        // Trigger delay: the first fetch happens 6 T-cycles later than a
        // normal period. The sample buffer is NOT refilled on trigger.
        self.period_timer = (2048 - @as(u16, self.period)) * 2 + 6;
        self.position = 0;
    }

    fn output(self: *const Wave) i32 {
        const level: u4 = if (!self.enabled or self.output_level == 0) 0 else self.sample_buffer >> (self.output_level - 1);
        return dac(self.dac_on, level);
    }

    fn read(self: *const Wave, reg: u3) u8 {
        return switch (reg) {
            0 => 0x7F | @as(u8, @intFromBool(self.dac_on)) << 7,
            2 => 0x9F | @as(u8, self.output_level) << 5,
            4 => self.length.read_nrx4(),
            else => 0xFF,
        };
    }

    fn write(self: *Wave, reg: u3, data: u8, length_quirk: bool) void {
        switch (reg) {
            0 => {
                self.dac_on = data & 0x80 != 0;
                if (!self.dac_on) self.enabled = false;
            },
            1 => self.length.load(data),
            2 => self.output_level = @truncate(data >> 5),
            3 => self.period = (self.period & 0x700) | data,
            4 => {
                self.period = (self.period & 0xFF) | (@as(u11, data & 7) << 8);
                if (self.length.write_nrx4(data, length_quirk)) self.enabled = false;
                if (data & 0x80 != 0) self.trigger();
            },
            else => {},
        }
    }

    fn read_ram(self: *const Wave, offset: u4) u8 {
        if (!self.enabled) return self.ram[offset];
        return if (self.just_read > 0) self.ram[self.position >> 1] else 0xFF;
    }

    fn write_ram(self: *Wave, offset: u4, data: u8) void {
        if (!self.enabled) {
            self.ram[offset] = data;
        } else if (self.just_read > 0) {
            self.ram[self.position >> 1] = data;
        }
    }
};

/// Noise channel (CH4): a 15-bit LFSR, optionally shortened to 7 bits.
const Noise = struct {
    shift: u4 = 0,
    short_mode: bool = false,
    divisor_code: u3 = 0,
    enabled: bool = false,
    timer: u32 = 0,
    lfsr: u15 = 0,
    length: Length(64) = .{},
    envelope: Envelope = .{},

    fn period(self: *const Noise) u32 {
        const divisor: u32 = if (self.divisor_code == 0) 8 else @as(u32, self.divisor_code) * 16;
        return divisor << self.shift;
    }

    fn tick(self: *Noise) void {
        if (!self.enabled) return;
        if (self.timer > 0) self.timer -= 1;
        if (self.timer != 0) return;
        self.timer = self.period();
        // Shifts of 14 and 15 don't clock the LFSR.
        if (self.shift >= 14) return;
        const bit: u15 = (self.lfsr ^ (self.lfsr >> 1)) & 1;
        self.lfsr = (self.lfsr >> 1) | (bit << 14);
        if (self.short_mode) self.lfsr = (self.lfsr & ~@as(u15, 1 << 6)) | (bit << 6);
    }

    fn trigger(self: *Noise) void {
        self.enabled = self.envelope.dac_enabled();
        self.timer = self.period();
        self.lfsr = 0x7FFF;
        self.envelope.trigger();
    }

    fn output(self: *const Noise) i32 {
        const high = self.enabled and self.lfsr & 1 == 0;
        return dac(self.envelope.dac_enabled(), if (high) self.envelope.volume else 0);
    }

    fn read(self: *const Noise, reg: u3) u8 {
        return switch (reg) {
            2 => self.envelope.read(),
            3 => @as(u8, self.shift) << 4 | @as(u8, @intFromBool(self.short_mode)) << 3 | self.divisor_code,
            4 => self.length.read_nrx4(),
            else => 0xFF,
        };
    }

    fn write(self: *Noise, reg: u3, data: u8, length_quirk: bool) void {
        switch (reg) {
            1 => self.length.load(data & 0x3F),
            2 => {
                self.envelope.write(data);
                if (!self.envelope.dac_enabled()) self.enabled = false;
            },
            3 => {
                self.shift = @truncate(data >> 4);
                self.short_mode = data & 0x08 != 0;
                self.divisor_code = @truncate(data);
            },
            4 => {
                if (self.length.write_nrx4(data, length_quirk)) self.enabled = false;
                if (data & 0x80 != 0) self.trigger();
            },
            else => {},
        }
    }
};

/// The APU starts powered off; the boot ROM turns it on.
power: bool = false,
ch1: Pulse(true) = .{},
ch2: Pulse(false) = .{},
ch3: Wave = .{},
ch4: Noise = .{},
nr50: u8 = 0,
nr51: u8 = 0,
/// Frame sequencer step, advanced at 512 Hz by DIV-APU. Holds the *next*
/// step to be executed.
frame_step: u3 = 0,

// Downsampling state: average all T-cycle outputs within each output sample.
acc_left: i32 = 0,
acc_right: i32 = 0,
acc_count: u32 = 0,
/// Fractional sample clock: increases by SAMPLE_RATE per T-cycle; a sample
/// is emitted each time it reaches CLOCK_RATE.
sample_clock: u32 = 0,

/// Called every T-cycle. Returns a sample when one is due.
pub fn tick(self: *APU) ?Sample {
    self.ch3.tick(); // Also runs while off, to age the wave RAM access window.
    if (self.power) {
        self.ch1.tick();
        self.ch2.tick();
        self.ch4.tick();
        const s = self.mix();
        self.acc_left += s[0];
        self.acc_right += s[1];
    }
    self.acc_count += 1;

    self.sample_clock += SAMPLE_RATE;
    if (self.sample_clock < CLOCK_RATE) return null;
    self.sample_clock -= CLOCK_RATE;
    const n: i32 = @intCast(self.acc_count);
    const out: Sample = .{
        .left = @intCast(@divTrunc(self.acc_left, n)),
        .right = @intCast(@divTrunc(self.acc_right, n)),
    };
    self.acc_left = 0;
    self.acc_right = 0;
    self.acc_count = 0;
    return out;
}

/// Called on each DIV-APU event (512 Hz).
pub fn tick_frame_sequencer(self: *APU) void {
    if (!self.power) return;
    if (self.frame_step & 1 == 0) {
        if (self.ch1.length.clock()) self.ch1.enabled = false;
        if (self.ch2.length.clock()) self.ch2.enabled = false;
        if (self.ch3.length.clock()) self.ch3.enabled = false;
        if (self.ch4.length.clock()) self.ch4.enabled = false;
    }
    if (self.frame_step == 2 or self.frame_step == 6) self.ch1.tick_sweep();
    if (self.frame_step == 7) {
        self.ch1.envelope.clock();
        self.ch2.envelope.clock();
        self.ch4.envelope.clock();
    }
    self.frame_step +%= 1;
}

/// Mixes channels into a stereo pair. Each channel contributes -15..15,
/// summed over 4 channels (-60..60) and scaled by master volume (1..8),
/// giving at most +-480. Scaled by 64 to fill most of the i16 range.
fn mix(self: *const APU) [2]i32 {
    const outputs = [4]i32{ self.ch1.output(), self.ch2.output(), self.ch3.output(), self.ch4.output() };
    var left: i32 = 0;
    var right: i32 = 0;
    for (outputs, 0..) |out, i| {
        if (self.nr51 & (@as(u8, 0x10) << @intCast(i)) != 0) left += out;
        if (self.nr51 & (@as(u8, 0x01) << @intCast(i)) != 0) right += out;
    }
    const left_vol: i32 = ((self.nr50 >> 4) & 7) + 1;
    const right_vol: i32 = (self.nr50 & 7) + 1;
    return .{ left * left_vol * 64, right * right_vol * 64 };
}

/// Returns null for addresses outside the APU's range.
pub fn read(self: *const APU, addr: u16) ?u8 {
    return switch (addr) {
        NR10...NR14 => self.ch1.read(@intCast(addr - NR10)),
        NR21 - 1...NR24 => self.ch2.read(@intCast(addr - (NR21 - 1))),
        NR30...NR34 => self.ch3.read(@intCast(addr - NR30)),
        NR41 - 1...NR44 => self.ch4.read(@intCast(addr - (NR41 - 1))),
        NR50 => self.nr50,
        NR51 => self.nr51,
        NR52 => 0x70 | @as(u8, @intFromBool(self.power)) << 7 |
            @as(u8, @intFromBool(self.ch4.enabled)) << 3 |
            @as(u8, @intFromBool(self.ch3.enabled)) << 2 |
            @as(u8, @intFromBool(self.ch2.enabled)) << 1 |
            @as(u8, @intFromBool(self.ch1.enabled)),
        0xFF27...0xFF2F => 0xFF,
        WAVE_RAM_START...WAVE_RAM_END => self.ch3.read_ram(@intCast(addr - WAVE_RAM_START)),
        else => null,
    };
}

/// Returns false for addresses outside the APU's range.
pub fn write(self: *APU, addr: u16, data: u8) bool {
    switch (addr) {
        WAVE_RAM_START...WAVE_RAM_END => {
            // Wave RAM is accessible regardless of APU power.
            self.ch3.write_ram(@intCast(addr - WAVE_RAM_START), data);
            return true;
        },
        NR52 => {
            const on = data & 0x80 != 0;
            if (self.power and !on) self.power_off();
            if (!self.power and on) self.frame_step = 0;
            self.power = on;
            return true;
        },
        NR10...NR51, 0xFF27...0xFF2F => {},
        else => return false,
    }
    // While powered off, only length writes take effect (DMG).
    const is_length = addr == NR11 or addr == NR21 or addr == NR31 or addr == NR41;
    if (!self.power and !is_length) return true;
    const quirk = self.frame_step & 1 == 1;
    switch (addr) {
        NR10...NR14 => self.ch1.write(@intCast(addr - NR10), data, quirk),
        NR21 - 1...NR24 => self.ch2.write(@intCast(addr - (NR21 - 1)), data, quirk),
        NR30...NR34 => self.ch3.write(@intCast(addr - NR30), data, quirk),
        NR41 - 1...NR44 => self.ch4.write(@intCast(addr - (NR41 - 1)), data, quirk),
        NR50 => self.nr50 = data,
        NR51 => self.nr51 = data,
        else => {},
    }
    // A length write while off must not change duty (DMG); undo it.
    if (!self.power and addr == NR11) self.ch1.duty = 0;
    if (!self.power and addr == NR21) self.ch2.duty = 0;
    return true;
}

fn power_off(self: *APU) void {
    // On DMG, length counters are preserved; wave RAM is unaffected.
    const lengths = .{ self.ch1.length.counter, self.ch2.length.counter, self.ch3.length.counter, self.ch4.length.counter };
    const ram = self.ch3.ram;
    self.ch1 = .{};
    self.ch2 = .{};
    self.ch3 = .{};
    self.ch4 = .{};
    self.ch1.length.counter = lengths[0];
    self.ch2.length.counter = lengths[1];
    self.ch3.length.counter = lengths[2];
    self.ch4.length.counter = lengths[3];
    self.ch3.ram = ram;
    self.nr50 = 0;
    self.nr51 = 0;
}
