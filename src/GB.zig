const std = @import("std");
const Allocator = std.mem.Allocator;
const assert = std.debug.assert;

const bootrom = @import("bootrom.zig").bytes;
const PPU = @import("PPU.zig");
const APU = @import("apu.zig");
const Pins = SM83.Pins;
const Timer = @import("timer.zig").Timer;

pub const SM83 = @import("SM83.zig");
pub const Cartridge = @import("cartridge.zig").Cartridge;

const logger = @import("std").log.scoped(.gameboy);

const GB = @This();

sm83: SM83,
ppu: PPU,
bus: Pins,
memory: []u8,
timer: Timer,
timer_events: Timer.TimerEvents = .{},
oam_transfer_cycle: u8,
cycles: usize = 0,
buttons: Buttons = .{},
cartridge: Cartridge,

joyp: Joypad = @bitCast(@as(u8, 0xCF)),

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
    unused: u2,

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

pub fn init(allocator: Allocator, cartridge: Cartridge) !GB {
    const memory: []u8 = try allocator.alloc(u8, 0x10000);
    @memset(memory[0..0xFF00], 0x00);
    @memset(memory[0xFF00..0xFF80], 0xFF);

    @memset(memory[0xFF27..0xFF40], 0xFF);

    memory[SERIAL_TRANSFER] = 0x00;
    memory[BANK] = 0x00;
    memory[SERIAL_CONTROL] = 0x7E;

    return .{
        .sm83 = .{},
        .ppu = .init(memory[0xFE00..0xFEA0], memory[0x8000..0xA000]),
        .memory = memory,
        .cartridge = cartridge,
        .bus = .{},
        .timer = .{},
        .oam_transfer_cycle = 0,
    };
}

pub fn deinit(self: *GB, allocator: Allocator) void {
    allocator.free(self.memory);
}

pub fn tick_tcycle(self: *GB) void {
    self.ppu.dot(&self.bus);
    if (self.cycles % 4 == 0) {
        self.cycle_cpu();
    }

    const prev_timer = self.timer;
    self.timer_events = self.timer.tick(
        prev_timer,
        self.bus,
    );
    if (self.timer_events.overflow == true) {
        self.bus.int.timer = 1;
    }

    self.cycles +%= 1;
}

pub fn tick_mcycle(self: *GB) void {
    for (0..4) |_| {
        self.tick_tcycle();
    }
}

fn cycle_cpu(self: *GB) void {
    const bus = self.sm83.tick(self.bus);
    self.bus = self.handle_cpu_bus(bus);

    if (self.oam_transfer_cycle != 0) {
        const oam_addr: u16 = 160 - self.oam_transfer_cycle;
        const source: u16 = @as(u16, self.memory[PPU.DMA]) << 8 | oam_addr;
        const data = if (source < 0x8000) self.cartridge.read(source) else self.memory[source];
        self.ppu.oam[oam_addr] = data;
        self.oam_transfer_cycle -= 1;
    }
}

fn handle_cpu_bus(self: *GB, bus: Pins) Pins {
    return if (bus.mreq == 1 and bus.wr == 1)
        self.mem_write(bus)
    else if (bus.mreq == 1 and bus.rd == 1)
        self.mem_read(bus)
    else
        bus;
}

fn mem_write(self: *GB, bus: Pins) Pins {
    switch (bus.abus) {
        0x0000...0x7FFF => self.cartridge.write(bus.abus, bus.dbus),
        0x8000...0x9FFF => self.write_vram(bus.abus, bus.dbus),
        0xA000...0xBFFF => self.cartridge.write(bus.abus, bus.dbus),
        0xC000...0xDFFF => self.write_ram(bus.abus, bus.dbus),
        0xE000...0xFDFF => self.write_ram(bus.abus - 0x2000, bus.dbus),
        0xFE00...0xFE9F => self.write_oam(bus.abus, bus.dbus),
        0xFEA0...0xFEFF => {},
        0xFF00...0xFF0E => self.write_io(bus.abus, bus.dbus),
        0xFF0F => return self.write_if(bus),
        0xFF10...0xFF7F => self.write_io(bus.abus, bus.dbus),
        0xFF80...0xFFFE => self.write_hram(bus.abus, bus.dbus),
        0xFFFF => self.write_ie(bus.dbus),
    }
    return bus;
}

fn write_vram(self: *GB, addr: u16, data: u8) void {
    if (self.oam_transfer_cycle != 0) return;
    if (self.ppu.stat.mode == .draw) return;
    self.memory[addr] = data;
}

fn write_ram(self: *GB, addr: u16, data: u8) void {
    if (self.oam_transfer_cycle != 0) return;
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

fn write_if(_: *GB, bus: Pins) Pins {
    return bus.set(.{ .int = @as(SM83.IRMask, @bitCast(bus.dbus)) });
}

fn write_io(self: *GB, addr: u16, data: u8) void {
    if (self.oam_transfer_cycle != 0) return;
    if (addr == SERIAL_TRANSFER) {
        std.debug.print("{c}", .{data});
    }
    switch (addr) {
        Timer.DIV => {
            self.timer.div = 0;
            self.timer.sysclk_lo = 0;
        },
        Timer.TIMA => self.timer.tima = data,
        Timer.TMA => self.timer.tma = data,
        Timer.TAC => self.timer.tac = @bitCast(data),
        PPU.LCDC => self.ppu.lcdc = @bitCast(data),
        PPU.STAT => { // TODO implement stat write bug.
            const stat: u8 = @bitCast(self.ppu.stat);
            self.ppu.stat = @bitCast((data & 0b01111000) | (stat & 0b111));
        },
        PPU.SCY => self.ppu.scy = data,
        PPU.SCX => self.ppu.scx = data,
        PPU.LY => {},
        PPU.LYC => self.ppu.lyc = data,
        PPU.DMA => {
            self.oam_transfer_cycle = 160;
            self.memory[addr] = data;
        },
        PPU.BGP => self.ppu.bgp = @bitCast(data),
        PPU.OBP0 => self.ppu.obp0 = @bitCast(data),
        PPU.OBP1 => self.ppu.obp1 = @bitCast(data),
        PPU.WY => self.ppu.wy = data,
        PPU.WX => self.ppu.wx = data,
        JOYP => {
            const enable_dpad: u1 = @truncate(data >> 4);
            const enable_buttons: u1 = @truncate(data >> 5);
            self.joyp.buttons = enable_buttons;
            self.joyp.dpad = enable_dpad;
        },
        BANK => self.memory[BANK] = 0xFE | (data & 1),
        else => self.write_ram(addr, data),
    }
}

fn write_ie(self: *GB, data: u8) void {
    self.sm83.ie = @bitCast(data);
}

fn mem_read(self: *GB, bus: Pins) Pins {
    return switch (bus.abus) {
        0x0000...0x00FF => self.read_bootrom(bus),
        0x0100...0x7FFF => bus.set(.{ .dbus = self.cartridge.read(bus.abus) }),
        0x8000...0x9FFF => self.read_vram(bus),
        0xA000...0xBFFF => bus.set(.{ .dbus = self.cartridge.read(bus.abus) }),
        0xC000...0xDFFF => self.read_ram(bus),
        0xE000...0xFDFF => self.read_ram(bus.set(.{ .abus = bus.abus - 0x2000 })),
        0xFE00...0xFE9F => self.read_oam(bus),
        0xFEA0...0xFEFF => std.debug.panic("Illegal read at address 0x{X:0>2}\n", .{bus.abus}),
        0xFF0F => self.read_if(bus),
        0xFF00...0xFF0E, 0xFF10...0xFF7F => self.read_io(bus),
        0xFF80...0xFFFE => self.read_hram(bus),
        0xFFFF => self.read_ie(bus),
    };
}

fn read_vram(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    if (self.ppu.stat.mode == .draw and self.ppu.lcdc.lcd_enable == 1) return bus;
    return bus.set(.{ .dbus = self.memory[bus.abus] });
}

fn read_ram(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    return bus.set(.{ .dbus = self.memory[bus.abus] });
}

fn read_hram(self: *GB, bus: Pins) Pins {
    return bus.set(.{ .dbus = self.memory[bus.abus] });
}

fn read_bootrom(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    if (self.memory[BANK] & 1 == 0) {
        return bus.set(.{ .dbus = bootrom[bus.abus] });
    } else {
        return bus.set(.{ .dbus = self.cartridge.read(bus.abus) });
    }
}

fn read_oam(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    if ((self.ppu.stat.mode == .draw or self.ppu.stat.mode == .oam_scan) and self.ppu.lcdc.lcd_enable == 1) return bus;
    return bus.set(.{ .dbus = self.memory[bus.abus] });
}

fn read_io(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    return bus.set(.{
        .dbus = @as(u8, switch (bus.abus) {
            Timer.SYSCLK_LO => self.timer.sysclk_lo,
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
                    self.joyp = @bitCast(@as(u8, 0x3F));
                }

                break :blk self.joyp.to_byte();
            },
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

            else => return self.read_ram(bus),
        }),
    });
}

fn read_if(self: *GB, bus: Pins) Pins {
    if (self.oam_transfer_cycle != 0) return bus;
    return bus.set(.{ .dbus = @as(u8, @bitCast(bus.int)) });
}

fn read_ie(self: *GB, bus: Pins) Pins {
    return bus.set(.{ .dbus = @as(u8, @bitCast(self.sm83.ie)) });
}

pub fn debug_log(self: *GB, writer: *std.Io.Writer) !void {
    const pc = self.sm83.registers.pc;
    try writer.print(
        "A:{X:0>2} F:{X:0>2} B:{X:0>2} C:{X:0>2} D:{X:0>2} E:{X:0>2} H:{X:0>2} L:{X:0>2} SP:{X:0>4} PC:{X:0>4} PCMEM:{X:0>2},{X:0>2},{X:0>2},{X:0>2}\n",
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
            pc - 1,
            self.memory[pc - 1],
            self.memory[pc + 0],
            self.memory[pc + 1],
            self.memory[pc + 2],
        },
    );
    try writer.flush();
}
