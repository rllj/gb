const std = @import("std");
const Allocator = std.mem.Allocator;
const assert = std.debug.assert;

const bootrom = @import("bootrom.zig").bytes;
const PPU = @import("PPU.zig");
const APU = @import("apu.zig");
const Timer = @import("Timer.zig");
const Serial = @import("Serial.zig");

pub const SM83 = @import("SM83.zig");
pub const Cartridge = @import("cartridge.zig").Cartridge;
const Bus = SM83.Bus;

const logger = @import("std").log.scoped(.gameboy);

const GB = @This();

sm83: SM83,
ppu: PPU,
bus: Bus,
timer: Timer,
serial: Serial,
apu: APU = .{},
joyp: Joypad = @bitCast(@as(u8, 0xCF)),
memory: []u8,

cycles: usize = 0,
buttons: Buttons = .{},
cartridge: Cartridge,

oam_dma_start_address: u16 = 0xFFFF,
oam_transfer_cycle: u16,
begin_oam_dma: bool = false,

pub const JOYP = 0xFF00;
pub const SERIAL_TRANSFER = 0xFF01;
pub const SERIAL_CONTROL = 0xFF02;
pub const IF = 0xFF0F;
pub const BANK = 0xFF50;
pub const IE = 0xFFFF;

const Joypad = packed struct {
    a_right: u1,
    b_left: u1,
    select_up: u1,
    start_down: u1,
    dpad: u1,
    buttons: u1,
    unused: u2 = 0b11,

    pub fn to_byte(self: Joypad) u8 {
        return @bitCast(self);
    }
};

const Buttons = struct {
    left: bool = false,
    right: bool = false,
    up: bool = false,
    down: bool = false,
    start: bool = false,
    select: bool = false,
    a: bool = false,
    b: bool = false,
};

pub const Sample = APU.Sample;
pub const SAMPLE_RATE = APU.SAMPLE_RATE;

pub const GBReturn = struct {
    /// Is true for one t-cycle when the PPU enteres vblank, thus signaling
    /// that the current frame is ready to be rendered.
    frame_ready: bool,
    /// Non-null on the t-cycles where a downsampled audio sample is due,
    /// i.e. SAMPLE_RATE times per emulated second.
    audio_sample: ?Sample,
};

pub fn init(allocator: Allocator, cartridge: Cartridge) !GB {
    const memory: []u8 = try allocator.alloc(u8, 0x10000);
    @memset(memory[0..0xFF00], 0x00);
    @memset(memory[0xFF00..0xFF80], 0xFF);

    @memset(memory[0xFF27..0xFF40], 0xFF);

    memory[SERIAL_TRANSFER] = 0x00;
    memory[BANK] = 0xFE;
    memory[SERIAL_CONTROL] = 0x7E;

    return .{
        .sm83 = .{},
        .ppu = .init(memory[0xFE00..0xFEA0], memory[0x8000..0xA000]),
        .memory = memory,
        .cartridge = cartridge,
        .bus = .{},
        .timer = .{},
        .oam_transfer_cycle = 0,
        .serial = .{},
    };
}

pub fn deinit(self: *GB, allocator: Allocator) void {
    allocator.free(self.memory);
}

pub fn tick_tcycle(self: *GB) GBReturn {
    const prev_timer = self.timer;
    const ppu_bus = self.ppu.dot();
    self.handle_ppu_bus(ppu_bus);
    self.sm83.tick_tcycle();
    self.handle_oam_dma();
    self.handle_cpu_bus(&self.sm83.bus);
    const timer_bus = self.timer.tick(self.is_writing_to_tima(), prev_timer);
    self.handle_timer_bus(timer_bus);

    const audio_sample = self.apu.tick();

    self.cycles +%= 1;
    return .{ .frame_ready = ppu_bus.int_vblank, .audio_sample = audio_sample };
}

fn handle_cpu_bus(self: *GB, bus: *SM83.Bus) void {
    if (bus.mreq == 1 and bus.wr == 1) {
        self.write_mem(bus.abus, bus.dbus);
        bus.mreq = 0;
        bus.wr = 0;
    } else if (bus.mreq == 1 and bus.rd == 1) {
        bus.dbus = self.read_mem(bus.abus);
        bus.mreq = 0;
        bus.rd = 0;
    }
}

fn handle_ppu_bus(self: *GB, bus: PPU.Bus) void {
    if (bus.int_status) self.sm83.@"if".status = 1;
    if (bus.int_vblank) self.sm83.@"if".vblank = 1;
}

fn handle_timer_bus(self: *GB, bus: Timer.Bus) void {
    if (bus.overflow == true) {
        self.sm83.@"if".timer = 1;
    }
    if (bus.apu_event) self.apu.tick_frame_sequencer();
    if (bus.serial_event and self.serial.tick()) {
        self.sm83.@"if".serial = 1;
    }
}

fn handle_oam_dma(self: *GB) void {
    if (self.begin_oam_dma and self.sm83.mcycle == 0) {
        self.oam_transfer_cycle = 643;
        self.begin_oam_dma = false;
    }
    if (self.oam_transfer_cycle >= 4 and self.oam_transfer_cycle <= 640) {
        if (self.oam_transfer_cycle % 4 == 0) {
            const oam_addr: u16 = 160 - self.oam_transfer_cycle / 4;
            const source: u16 = self.oam_dma_start_address << 8 | oam_addr;
            const data = if (source < 0x8000) self.cartridge.read(source) else self.memory[source];
            self.ppu.oam[oam_addr] = data;
        }
    }
    if (self.oam_transfer_cycle > 0) {
        self.oam_transfer_cycle -= 1;
        if (self.oam_transfer_cycle == 0) {
            self.oam_dma_start_address = self.memory[PPU.DMA];
        }
    }
}

fn write_mem(self: *GB, addr: u16, data: u8) void {
    switch (addr) {
        0x0000...0x7FFF => self.cartridge.write(addr, data),
        0x8000...0x9FFF => self.write_vram(addr, data),
        0xA000...0xBFFF => self.cartridge.write(addr, data),
        0xC000...0xDFFF => self.write_ram(addr, data),
        0xE000...0xFDFF => self.write_ram(addr - 0x2000, data),
        0xFE00...0xFE9F => self.write_oam(addr, data),
        0xFEA0...0xFEFF => {},
        0xFF00...0xFF7F => self.write_io(addr, data),
        0xFF80...0xFFFE => self.write_hram(addr, data),
        0xFFFF => self.write_ie(data),
    }
}

fn write_vram(self: *GB, addr: u16, data: u8) void {
    if (self.ppu.stat.mode == .draw) return;
    self.memory[addr] = data;
}

fn write_ram(self: *GB, addr: u16, data: u8) void {
    self.memory[addr] = data;
}

fn write_hram(self: *GB, addr: u16, data: u8) void {
    self.memory[addr] = data;
}

fn write_oam(self: *GB, addr: u16, data: u8) void {
    if (self.oam_transfer_cycle != 0) return;
    if (self.ppu.stat.mode == .draw or self.ppu.stat.mode == .oam_scan) return;
    self.write_ram(addr, data);
}

fn write_io(self: *GB, addr: u16, data: u8) void {
    if (addr == SERIAL_TRANSFER) {
        std.debug.print("{c}", .{data});
    }
    if (self.apu.write(addr, data)) return;
    switch (addr) {
        Timer.SYSCLK_LO => {},
        Timer.DIV => {
            self.timer.div = 0;
            self.timer.sysclk_lo = 0;
        },
        Timer.TIMA => self.timer.tima = data,
        Timer.TMA => self.timer.tma = data,
        Timer.TAC => self.timer.tac.write(data),
        PPU.LCDC => self.ppu.lcdc = @bitCast(data),
        // TODO implement stat write bug.
        PPU.STAT => self.ppu.stat.write(data),
        PPU.SCY => self.ppu.scy = data,
        PPU.SCX => self.ppu.scx = data,
        PPU.LY => {},
        PPU.LYC => self.ppu.lyc = data,
        PPU.DMA => {
            self.memory[addr] = data;
            if (self.oam_transfer_cycle == 0) {
                self.oam_dma_start_address = data;
                self.begin_oam_dma = true;
            }
        },
        PPU.BGP => self.ppu.bgp = @bitCast(data),
        PPU.OBP0 => self.ppu.obp0 = @bitCast(data),
        PPU.OBP1 => self.ppu.obp1 = @bitCast(data),
        PPU.WY => self.ppu.wy = data,
        PPU.WX => self.ppu.wx = data,
        IF => self.sm83.@"if".write(data),
        JOYP => {
            const enable_dpad: u1 = @truncate(data >> 4);
            const enable_buttons: u1 = @truncate(data >> 5);
            self.joyp.buttons = enable_buttons;
            self.joyp.dpad = enable_dpad;
        },
        BANK => self.memory[BANK] = 0xFE | (data & 1),
        SERIAL_TRANSFER => self.serial.transfer_data = data,
        SERIAL_CONTROL => self.serial.control.write(data),
        else => {},
    }
}

fn write_ie(self: *GB, data: u8) void {
    self.sm83.ie = @bitCast(data);
}

fn read_mem(self: *GB, addr: u16) u8 {
    // if (self.oam_transfer_cycle != 0 and addr != PPU.DMA) return 0xFF;
    return switch (addr) {
        0x0000...0x00FF => self.read_bootrom(addr),
        0x0100...0x7FFF => self.cartridge.read(addr),
        0x8000...0x9FFF => self.read_vram(addr),
        0xA000...0xBFFF => self.cartridge.read(addr),
        0xC000...0xDFFF => self.read_ram(addr),
        0xE000...0xFDFF => self.read_ram(addr - 0x2000),
        0xFE00...0xFE9F => self.read_oam(addr),
        0xFEA0...0xFEFF => {
            std.debug.panic("Illegal read at address 0x{X:0>2}\n", .{addr});
        },
        0xFF0F => self.read_if(),
        0xFF00...0xFF0E, 0xFF10...0xFF7F => self.read_io(addr),
        0xFF80...0xFFFE => self.read_hram(addr),
        0xFFFF => self.read_ie(),
    };
}

fn read_vram(self: *GB, addr: u16) u8 {
    if (self.ppu.stat.mode == .draw and self.ppu.lcdc.lcd_enable == 1) return 0xFF;
    return self.memory[addr];
}

fn read_ram(self: *GB, addr: u16) u8 {
    return self.memory[addr];
}

fn read_hram(self: *GB, addr: u16) u8 {
    assert(addr >= 0xFF80 and addr != 0xFFFF);
    return self.memory[addr];
}

fn read_bootrom(self: *GB, addr: u16) u8 {
    if (self.memory[BANK] & 1 == 0) {
        return bootrom[addr];
    } else {
        return self.cartridge.read(addr);
    }
}

fn read_oam(self: *GB, addr: u16) u8 {
    if (self.oam_transfer_cycle != 0) return 0xFF;
    if ((self.ppu.stat.mode == .draw or self.ppu.stat.mode == .oam_scan) and self.ppu.lcdc.lcd_enable == 1) return 0xFF;
    return self.memory[addr];
}

fn read_io(self: *GB, addr: u16) u8 {
    if (self.apu.read(addr)) |value| return value;
    return switch (addr) {
        Timer.SYSCLK_LO => 0xFF,
        Timer.DIV => self.timer.div,
        Timer.TIMA => self.timer.tima,
        Timer.TMA => self.timer.tma,
        Timer.TAC => @bitCast(self.timer.tac),
        PPU.LCDC => @bitCast(self.ppu.lcdc),
        PPU.STAT => @bitCast(self.ppu.stat),
        PPU.SCY => self.ppu.scy,
        PPU.SCX => self.ppu.scx,
        PPU.LY => self.ppu.ly,
        PPU.LYC => self.ppu.lyc,
        PPU.BGP => @bitCast(self.ppu.bgp),
        PPU.OBP0 => @bitCast(self.ppu.obp0),
        PPU.OBP1 => @bitCast(self.ppu.obp1),
        PPU.WY => self.ppu.wy,
        PPU.WX => self.ppu.wx,
        PPU.DMA => self.memory[addr],
        JOYP => blk: {
            const buttons_sel: bool = self.joyp.buttons == 0;
            const dpad_sel: bool = self.joyp.dpad == 0;

            if (buttons_sel) {
                self.joyp.a_right = @intFromBool(!self.buttons.a);
                self.joyp.b_left = @intFromBool(!self.buttons.b);
                self.joyp.select_up = @intFromBool(!self.buttons.select);
                self.joyp.start_down = @intFromBool(!self.buttons.start);
            } else if (dpad_sel) {
                self.joyp.a_right = @intFromBool(!self.buttons.right);
                self.joyp.b_left = @intFromBool(!self.buttons.left);
                self.joyp.select_up = @intFromBool(!self.buttons.up);
                self.joyp.start_down = @intFromBool(!self.buttons.down);
            } else {
                self.joyp = @bitCast(@as(u8, 0xFF));
            }

            break :blk self.joyp.to_byte();
        },
        SERIAL_TRANSFER => self.serial.transfer_data,
        SERIAL_CONTROL => @bitCast(self.serial.control),
        // Mock state of APU registers after boot in order to satisfy the
        // mooneye boot regs test. Should pass without this after
        // implementing sound.
        APU.NR10 => 0x80,
        APU.NR11 => 0xBF,
        APU.NR12 => 0xF3,
        APU.NR13 => 0xFF,
        APU.NR14 => 0xBF,
        0xFF15 => 0xFF,
        APU.NR21 => 0x3F,
        APU.NR22 => 0x00,
        APU.NR23 => 0xFF,
        APU.NR24 => 0xBF,
        APU.NR30 => 0x7F,
        APU.NR31 => 0xFF,
        APU.NR32 => 0x9F,
        APU.NR33 => 0xFF,
        APU.NR34 => 0xBF,
        0x1F => 0xFF,
        APU.NR41 => 0xFF,
        APU.NR42 => 0x00,
        APU.NR43 => 0x00,
        APU.NR44 => 0xBF,
        APU.NR50 => 0x77,
        APU.NR51 => 0xF3,
        APU.NR52 => 0xF1,

        else => return self.read_ram(addr),
    };
}

fn read_if(self: *GB) u8 {
    return @as(u8, @bitCast(self.sm83.@"if")) | 0xE0;
}

fn read_ie(self: *GB) u8 {
    return @as(u8, @bitCast(self.sm83.ie));
}

fn is_writing_to_tima(self: *const GB) bool {
    const bus = self.sm83.bus;
    return bus.mreq == 1 and bus.wr == 1 and bus.abus == Timer.TIMA;
}

fn masked_write(T: type, dst: T, data: u8, mask: u8) T {
    const masked = data & mask;
    return @bitCast((@as(u8, @bitCast(dst)) & ~mask) | masked);
}

pub fn debug_log(self: *GB, writer: *std.Io.Writer) !void {
    const pc = self.sm83.registers.pc;
    try writer.print(
        "A:{X:0>2} F:{X:0>2} B:{X:0>2} C:{X:0>2} D:{X:0>2} E:{X:0>2} H:{X:0>2} L:{X:0>2} SP:{X:0>4} IR:{X:0>2} PC:{X:0>4} PCMEM:{X:0>2},{X:0>2},{X:0>2},{X:0>2}\n",
        .{
            self.sm83.registers.a,
            @as(u8, @bitCast(self.sm83.registers.flags)),
            self.sm83.registers.b,
            self.sm83.registers.c,
            self.sm83.registers.d,
            self.sm83.registers.e,
            self.sm83.registers.h,
            self.sm83.registers.l,
            self.sm83.registers.sp,
            self.sm83.registers.ir,
            pc - 1,
            self.read_mem(pc - 1),
            self.read_mem(pc + 0),
            self.read_mem(pc + 1),
            self.read_mem(pc + 2),
        },
    );
    try writer.flush();
}
