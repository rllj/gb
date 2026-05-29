//! The emulated SM83 chip.
//! Apparently, we don't actually know if SM83 was the actual codename.
//! https://github.com/Gekkio/gb-research/tree/main/sm83-cpu-core

const std = @import("std");
const assert = std.debug.assert;

const SM83 = @This();

cycle: u8 = 0,
registers: Registers = .{},
z: u8 = 0,
w: u8 = 0,
ime: bool = false,
// Since the gameboy delays the EI instruction by a cycle for some reason.
ei_counter: u2 = 0,
ie: IRMask = .{},

const MCycle = struct {
    addr: Addr,
    data: Data,
    idu: IduOp,
    alu: AluOp,
    misc: MiscOp,

    const Addr = enum {};
    const Data = enum {};
    const IduOp = enum {};
    const AluOp = enum {};
    const MiscOp = enum {};
};

pub fn tick_tcycle(self: *SM83) void {}

pub const IRMask = packed struct(u8) {
    vblank: u1 = 0,
    status: u1 = 0,
    timer: u1 = 0,
    serial: u1 = 0,
    joypad: u1 = 0,
    unused: u3 = 0,

    pub fn to_byte(self: IRMask) u8 {
        return @bitCast(self);
    }
};

pub const Registers = struct {
    const Flags = packed struct {
        unused: u4 = 0,
        c: bool,
        h: bool,
        n: bool,
        z: bool,
    };

    ir: u8 = 0x00,

    a: u8 = 0x00,
    flags: Flags = @bitCast(@as(u8, 0x00)),

    b: u8 = 0x00,
    c: u8 = 0x00,
    d: u8 = 0x00,
    e: u8 = 0x00,
    h: u8 = 0x00,
    l: u8 = 0x00,

    sp: u16 = 0x0000,
    pc: u16 = 0x0000,

    pub fn hl(self: Registers) u16 {
        return pair(self.h, self.l);
    }
    pub fn bc(self: Registers) u16 {
        return pair(self.b, self.c);
    }
    pub fn de(self: Registers) u16 {
        return pair(self.d, self.e);
    }
    pub fn af(self: Registers) u16 {
        return pair(self.a, @bitCast(self.flags));
    }
    pub fn sethl(self: *Registers, data: u16) void {
        self.h = msb(data);
        self.l = lsb(data);
    }
    pub fn setbc(self: *Registers, data: u16) void {
        self.b = msb(data);
        self.c = lsb(data);
    }
    pub fn setde(self: *Registers, data: u16) void {
        self.d = msb(data);
        self.e = lsb(data);
    }
    pub fn setaf(self: *Registers, data: u16) void {
        self.a = msb(data);
        self.flags = @bitCast(lsb(data) & 0xF0);
    }
};

fn pair(ms: u8, ls: u8) u16 {
    const extended: u16 = ms;
    return extended << 8 | ls;
}

fn wz(cpu: *const SM83) u16 {
    return pair(cpu.w, cpu.z);
}
fn setwz(cpu: *SM83, data: u16) void {
    cpu.w = msb(data);
    cpu.z = lsb(data);
}

fn msb(data: u16) u8 {
    return @truncate(data >> 8);
}
fn lsb(data: u16) u8 {
    return @truncate(data);
}
