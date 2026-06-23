//! The emulated SM83 chip.
//! Apparently, we don't actually know if SM83 was the actual codename.
//! https://github.com/Gekkio/gb-research/tree/main/sm83-cpu-core

const std = @import("std");
const mem = std.mem;
const assert = std.debug.assert;

const SM83 = @This();

registers: Registers = .{},
z: u8 = 0,
w: u8 = 0,
ime: bool = false,
// Since the gameboy delays the EI instruction by a cycle for some reason.
ei_counter: u2 = 0,
ie: IRMask = .{},
@"if": IRMask = .{},

curr_inst: Inst = inst_table.no_prefix[0x00],
mcycle: u3 = 0,
tcycle: u2 = 0,
skip: u3 = 0,

bus: Bus = .{},

const Inst = struct {
    buf: [6]MCycle,
    len: u8,
};
const InstTable = struct {
    no_prefix: [256]Inst,
    cb_prefix: [256]Inst,
};
const inst_table: InstTable = gen_inst_tables();

const MCycle = struct {
    addr: Addr,
    data: Data,
    idu: IduOp,
    alu: AluOp,
    misc: MiscOp,

    const Addr = enum {
        bc,
        de,
        ff00_c,
        ff00_z,
        hl,
        pc,
        pch,
        sp,
        wz,
        zero,
    };
    const Data = enum {
        alu,
        none,
        rd_ir,
        rd_w,
        rd_z,
        wr_a,
        wr_alu,
        wr_b,
        wr_c,
        wr_d,
        wr_e,
        wr_h,
        wr_l,
        wr_lsb_af,
        wr_lsb_bc,
        wr_lsb_de,
        wr_lsb_hl,
        wr_lsb_pc,
        wr_msb_af,
        wr_msb_bc,
        wr_msb_de,
        wr_msb_hl,
        wr_msb_pc,
        wr_pch,
        wr_pcl,
        wr_sph,
        wr_spl,
        wr_z,

        fn is_read(self: Data) bool {
            return switch (self) {
                .rd_ir, .rd_z, .rd_w => true,
                else => false,
            };
        }

        fn is_write(self: Data) bool {
            return switch (self) {
                .wr_a,
                .wr_b,
                .wr_c,
                .wr_d,
                .wr_e,
                .wr_h,
                .wr_l,
                .wr_z,
                .wr_alu,
                .wr_lsb_af,
                .wr_lsb_bc,
                .wr_lsb_de,
                .wr_lsb_hl,
                .wr_lsb_pc,
                .wr_msb_af,
                .wr_msb_bc,
                .wr_msb_de,
                .wr_msb_hl,
                .wr_msb_pc,
                .wr_pch,
                .wr_pcl,
                .wr_sph,
                .wr_spl,
                => true,
                else => false,
            };
        }
    };
    const IduOp = enum {
        dec_bc,
        dec_de,
        dec_hl,
        dec_sp,
        dec_pc,
        inc_bc,
        inc_de,
        inc_hl,
        inc_sp,
        inc_pc,
        inc_hl_pc,
        inc_wz,
        ld_sp_hl,
        sp_from_sp,
        none,
    };
    const AluOp = enum {
        @"ld_h_sph+adj+c",
        @"ld_l_spl+z",
        adc_a_r,
        adc_a_z,
        adc_h_b,
        adc_h_d,
        adc_h_h,
        adc_h_msb_sp,
        add_a_r,
        add_a_z,
        add_l_c,
        add_l_e,
        add_l_l,
        add_l_lsb_sp,
        add_z_spl,
        and_a_r,
        and_a_z,
        bit_b_r,
        bit_b_z,
        ccf,
        cp_a_r,
        cp_a_z,
        cpl,
        daa,
        dec_r,
        inc_r,
        jr,
        ld_a_z,
        ld_r_r,
        ld_r_z,
        ld_w_adc_sph_adj,
        none,
        or_a_r,
        or_a_z,
        res_b_r,
        rl_r,
        rla,
        rlc_r,
        rlca,
        rr_r,
        rra,
        rrc_r,
        rrca,
        sbc_a_r,
        sbc_a_z,
        scf,
        set_b_r,
        sla_r,
        sra_r,
        srl_r,
        sub_a_r,
        sub_a_z,
        swap_r,
        wr_dec_z,
        wr_inc_z,
        wr_res_b_z,
        wr_rl_z,
        wr_rlc_z,
        wr_rr_z,
        wr_rrc_z,
        wr_set_b_z,
        wr_sla_z,
        wr_sra_z,
        wr_srl_z,
        wr_swap_z,
        xor_a_r,
        xor_a_z,
    };
    const MiscOp = enum(u8) {
        af_from_wz,
        bc_from_wz,
        check_c_1,
        check_c_3,
        check_nc_1,
        check_nc_3,
        check_nz_1,
        check_nz_3,
        check_z_1,
        check_z_3,
        de_from_wz,
        di,
        ei,
        hl_from_wz,
        pc_from_rst,
        pc_from_wz_ime,
        pc_from_wz,
        sp_from_wz,
        prefix_cb,
        halt,
        stop,
        illegal,
        none,
        pc_from_vblank_irq = 0x40,
        pc_from_status_irq = 0x48,
        pc_from_timer_irq = 0x50,
        pc_from_serial_irq = 0x58,
        pc_from_joypad_irq = 0x60,
    };
};

pub const Bus = packed struct(u64) {
    unused_m1: u1 = 0,
    unused_exec_phase: u2 = 0,
    unused_data_phase: u2 = 0,
    unused_write_phase: u2 = 0,
    unused_pch_phase: u1 = 0,
    unused_clk: u2 = 0,
    halt: u1 = 0,
    unused_sys_reset: u1 = 0,
    unused_pwron_reset: u1 = 0,
    unused_stop: u1 = 0,
    unused_clk_ready: u1 = 0,
    unused_nmi: u1 = 0,
    rd: u1 = 0,
    wr: u1 = 0,
    unused_oe: u1 = 0,
    unused_internal_access: u1 = 0,
    unused_shadow_access: u1 = 0,
    unused_shadow_override: u1 = 0,
    mreq: u1 = 0,
    unused_int: IRMask = .{},
    unused_inta: IRMask = .{},
    prefix_cb: u1 = 0,
    dbus: u8 = 0,
    abus: u16 = 0,

    pub fn set(self: Bus, pins: anytype) Bus {
        var result: Bus = self;
        inline for (@typeInfo(@TypeOf(pins)).@"struct".fields) |field| {
            @field(result, field.name) = @field(pins, field.name);
        }
        return result;
    }
};

pub const IRMask = packed struct(u8) {
    vblank: u1 = 0,
    status: u1 = 0,
    timer: u1 = 0,
    serial: u1 = 0,
    joypad: u1 = 0,
    unused: u3 = 0b111,

    pub fn to_byte(self: IRMask) u8 {
        return @bitCast(self);
    }

    pub fn write(self: *IRMask, data: u8) void {
        const mask: u8 = 0b00011111;
        self.* = @bitCast((data & mask) | (self.to_byte() & ~mask));
    }
};

pub fn tick_tcycle(self: *SM83) void {
    if (self.mcycle == self.curr_inst.len) {
        if (self.ei_counter > 0) {
            self.ei_counter -= 1;
            if (self.ei_counter == 0) {
                self.ime = true;
            }
        }
        if (self.bus.halt == 1 and !self.has_pending_interrupt()) return;
        self.decode();
    }

    const mcycle = self.curr_inst.buf[self.mcycle];
    switch (self.tcycle) {
        0 => self.apply_addr_op(mcycle.addr),
        1 => {
            self.apply_idu_op(mcycle.idu);
            self.apply_alu_op(mcycle.alu);
        },
        2 => {
            if (mcycle.data.is_read()) {
                self.bus.mreq = 1;
                self.bus.rd = 1;
            } else {
                self.apply_data_op(mcycle.data);
            }
        },
        3 => {
            if (mcycle.data.is_read()) self.apply_data_op(mcycle.data);
            self.apply_misc_op(mcycle.misc);
            self.mcycle += self.skip + 1;
            self.skip = 0;
        },
    }
    assert(self.bus.rd & self.bus.wr == 0);

    self.tcycle +%= 1;
}

fn decode(self: *SM83) void {
    self.mcycle = 0;

    if (self.bus.prefix_cb == 1) {
        self.curr_inst = inst_table.cb_prefix[self.registers.ir];
        self.bus.prefix_cb = 0;
    } else {
        if (self.has_pending_interrupt()) {
            self.bus.halt = 0;
            if (self.ime) return self.service_interrupt();
        }
        self.curr_inst = inst_table.no_prefix[self.registers.ir];
    }
}

const Interrupt = enum(u8) {
    vblank = 0x40,
    status = 0x48,
    timer = 0x50,
    serial = 0x58,
    joypad = 0x60,
};

fn get_interrupt_index(self: *const SM83) u3 {
    return @truncate(@ctz(self.@"if".to_byte() & self.ie.to_byte()));
}

fn has_pending_interrupt(self: *const SM83) bool {
    return (self.@"if".to_byte() & self.ie.to_byte()) & 0x1F != 0;
}

fn service_interrupt(self: *SM83) void {
    const interrupt_index = self.get_interrupt_index();
    assert(interrupt_index < 5);
    self.curr_inst = get_interrupt(interrupt_index);
    self.@"if" = @bitCast(self.@"if".to_byte() & ~(@as(u8, 1) << interrupt_index));
    self.ime = false;
}

fn get_interrupt(interrupt_index: u8) Inst {
    return .{
        .len = 5,
        .buf = .{
            .{
                .addr = .pc,
                .data = .none,
                .idu = .dec_pc,
                .alu = .none,
                .misc = .none,
            },
            .{
                .addr = .sp,
                .data = .none,
                .idu = .dec_sp,
                .alu = .none,
                .misc = .none,
            },
            .{
                .addr = .sp,
                .data = .wr_msb_pc,
                .idu = .dec_sp,
                .alu = .none,
                .misc = .none,
            },
            .{
                .addr = .sp,
                .data = .wr_lsb_pc,
                .idu = .sp_from_sp,
                .alu = .none,
                .misc = @enumFromInt(0x40 | interrupt_index << 3),
            },
            .{
                .addr = .pc,
                .data = .rd_ir,
                .idu = .inc_pc,
                .alu = .none,
                .misc = .none,
            },
            undefined,
        },
    };
}

fn apply_addr_op(
    self: *SM83,
    op: MCycle.Addr,
) void {
    self.bus.abus = switch (op) {
        .bc => self.registers.bc(),
        .de => self.registers.de(),
        .hl => self.registers.hl(),
        .pc => self.registers.pc,
        .sp => self.registers.sp,
        .pch => msb(self.registers.pc),
        .ff00_c => pair(0xFF, self.registers.c),
        .ff00_z => pair(0xFF, self.z),
        .wz => self.wz(),
        .zero => 0x0000,
    };
}
fn apply_alu_op(self: *SM83, op: MCycle.AluOp) void {
    const opcode = self.registers.ir;
    const reg8_xxxxxrrr = self.reg8_from_idx(@truncate(opcode));
    const triad2: u3 = @truncate(opcode >> 3);

    const reg8_xxrrrxxx = self.reg8_from_idx(triad2);

    switch (op) {
        inline .adc_a_r,
        .adc_a_z,
        .add_a_r,
        .add_a_z,
        .sub_a_r,
        .sub_a_z,
        .sbc_a_r,
        .sbc_a_z,
        .and_a_r,
        .and_a_z,
        .xor_a_r,
        .xor_a_z,
        .or_a_r,
        .or_a_z,
        .cp_a_r,
        .cp_a_z,
        => |tag| {
            const operator, const operand = comptime blk: {
                const tag_name = @tagName(tag);
                var iter = mem.splitScalar(u8, tag_name, '_');

                const operator = @field(SM83, iter.next().?);
                _ = iter.next().?;
                const operand = iter.next().?;
                break :blk .{ operator, operand };
            };
            if (comptime mem.eql(u8, operand, "r")) {
                self.registers.a = operator(self, self.registers.a, reg8_xxxxxrrr.*);
            } else {
                self.registers.a = operator(self, self.registers.a, self.z);
            }
        },
        inline .adc_h_b, .adc_h_d, .adc_h_h => |tag| {
            const z_flag = self.registers.flags.z;
            self.registers.h = self.adc(
                self.registers.h,
                @field(self.registers, @tagName(tag)[6..7]),
            );
            self.registers.flags.z = z_flag;
        },
        .adc_h_msb_sp => {
            const z_flag = self.registers.flags.z;
            self.registers.h = self.adc(self.registers.h, msb(self.registers.sp));
            self.registers.flags.z = z_flag;
        },
        inline .add_l_c, .add_l_e, .add_l_l => |tag| {
            const z_flag = self.registers.flags.z;
            self.registers.l = self.add(
                self.registers.l,
                @field(self.registers, @tagName(tag)[6..7]),
            );
            self.registers.flags.z = z_flag;
        },
        .add_l_lsb_sp => {
            const z_flag = self.registers.flags.z;
            self.registers.l = self.add(self.registers.l, lsb(self.registers.sp));
            self.registers.flags.z = z_flag;
        },
        inline .bit_b_r,
        .bit_b_z,
        .res_b_r,
        .set_b_r,
        => |tag| {
            const tag_name = @tagName(tag);
            comptime var iter = mem.splitScalar(u8, tag_name, '_');

            const operator = @field(SM83, iter.next().?);
            comptime _ = iter.next().?;
            const operand = comptime iter.next().?;
            if (comptime mem.eql(u8, operand, "r")) {
                reg8_xxxxxrrr.* = operator(self, reg8_xxxxxrrr.*, triad2);
            } else {
                self.z = operator(self, self.z, triad2);
            }
        },
        .ccf => {
            self.registers.flags.n = false;
            self.registers.flags.h = false;
            self.registers.flags.c = !self.registers.flags.c;
        },
        .cpl => {
            self.registers.a = ~self.registers.a;
            self.registers.flags.n = true;
            self.registers.flags.h = true;
        },
        .daa => self.daa(),
        .dec_r => self.dec(reg8_xxrrrxxx),
        .inc_r => self.inc(reg8_xxrrrxxx),
        .jr => self.registers.pc = @bitCast(@as(i16, @bitCast(self.registers.pc)) +% @as(i16, @as(i8, @bitCast(self.z)))),
        .ld_a_z => self.registers.a = self.z,
        .@"ld_h_sph+adj+c" => self.registers.h = self.adc_sph_adj(),
        .@"ld_l_spl+z" => {
            self.registers.l = self.add(lsb(self.registers.sp), self.z);
            self.registers.flags.z = false;
        },
        // HACK: The following two operations are have a workaround to use the
        // `W`-register to store the signed operand. This is because, according
        // to Gekkio's complete technical reference (on which my CPU is directly
        // built), the lower byte of SPL is added to Z, modifying it. This means
        // that the sign extension in the next M-cycle is wrong.
        .add_z_spl => {
            self.w = self.z;
            self.z = self.add(lsb(self.registers.sp), self.z);
            self.registers.flags.z = false;
        },
        .ld_w_adc_sph_adj => {
            const adj: u8 = if (self.w & 0x80 == 0) 0x00 else 0xFF;
            self.w = addWithOverflow3(
                msb(self.registers.sp),
                adj,
                @intFromBool(self.registers.flags.c),
            ).@"0";
        },
        .ld_r_r => reg8_xxrrrxxx.* = reg8_xxxxxrrr.*,
        .ld_r_z => reg8_xxrrrxxx.* = self.z,
        .none => {},
        .rla => {
            self.registers.a = self.rl(self.registers.a);
            self.registers.flags.z = false;
        },
        .rlca => {
            self.registers.a = self.rlc(self.registers.a);
            self.registers.flags.z = false;
        },
        .rra => {
            self.registers.a = self.rr(self.registers.a);
            self.registers.flags.z = false;
        },
        .rrca => {
            self.registers.a = self.rrc(self.registers.a);
            self.registers.flags.z = false;
        },

        inline .rl_r,
        .rlc_r,
        .rr_r,
        .rrc_r,
        .sla_r,
        .sra_r,
        .srl_r,
        .swap_r,
        => |tag| {
            comptime var iter = mem.splitScalar(u8, @tagName(tag), '_');
            const operator = @field(SM83, iter.next().?);
            reg8_xxxxxrrr.* = operator(self, reg8_xxxxxrrr.*);
        },
        .scf => {
            self.registers.flags.n = false;
            self.registers.flags.h = false;
            self.registers.flags.c = true;
        },
        inline .wr_rl_z,
        .wr_rlc_z,
        .wr_rr_z,
        .wr_rrc_z,
        .wr_sla_z,
        .wr_sra_z,
        .wr_srl_z,
        .wr_swap_z,
        => |tag| {
            comptime var iter = mem.splitScalar(u8, @tagName(tag), '_');
            comptime _ = iter.next().?;
            const operator = @field(SM83, iter.next().?);
            self.bus.dbus = operator(self, self.z);
        },
        .wr_dec_z => {
            self.dec(&self.z);
            self.bus.dbus = self.z;
        },
        .wr_inc_z => {
            self.inc(&self.z);
            self.bus.dbus = self.z;
        },
        .wr_res_b_z => self.bus.dbus = self.res(self.z, triad2),
        .wr_set_b_z => self.bus.dbus = self.set(self.z, triad2),
    }
}
fn apply_idu_op(self: *SM83, op: MCycle.IduOp) void {
    switch (op) {
        .dec_hl => self.registers.set_hl(self.registers.hl() -% 1),
        .dec_bc => self.registers.set_bc(self.registers.bc() -% 1),
        .dec_de => self.registers.set_de(self.registers.de() -% 1),
        .dec_pc => self.registers.pc -%= 1,
        .dec_sp => self.registers.sp -%= 1,

        .inc_hl => self.registers.set_hl(self.registers.hl() +% 1),
        .inc_bc => self.registers.set_bc(self.registers.bc() +% 1),
        .inc_de => self.registers.set_de(self.registers.de() +% 1),
        .inc_pc => self.registers.pc +%= 1,
        .inc_sp => self.registers.sp +%= 1,

        .inc_wz => {
            self.setwz(self.wz() +% 1);
        },
        .inc_hl_pc => self.registers.pc = self.registers.hl() +% 1,
        .ld_sp_hl => self.registers.sp = self.registers.hl(),
        .sp_from_sp, .none => {},
    }
}
fn apply_misc_op(self: *SM83, op: MCycle.MiscOp) void {
    switch (op) {
        .check_c_1 => self.skip = if (self.registers.flags.c) 0 else 1,
        .check_c_3 => self.skip = if (self.registers.flags.c) 0 else 3,
        .check_nc_1 => self.skip = if (!self.registers.flags.c) 0 else 1,
        .check_nc_3 => self.skip = if (!self.registers.flags.c) 0 else 3,
        .check_nz_1 => self.skip = if (!self.registers.flags.z) 0 else 1,
        .check_nz_3 => self.skip = if (!self.registers.flags.z) 0 else 3,
        .check_z_1 => self.skip = if (self.registers.flags.z) 0 else 1,
        .check_z_3 => self.skip = if (self.registers.flags.z) 0 else 3,
        .ei => self.ei_counter = 2,
        .di => self.ime = false,
        .pc_from_rst => self.registers.pc = self.registers.ir & 0b00111000,
        .pc_from_wz => self.registers.pc = self.wz(),
        .pc_from_wz_ime => {
            self.registers.pc = self.wz();
            self.ime = true;
        },
        .af_from_wz => self.registers.set_af(self.wz()),
        .bc_from_wz => self.registers.set_bc(self.wz()),
        .de_from_wz => self.registers.set_de(self.wz()),
        .hl_from_wz => self.registers.set_hl(self.wz()),
        .sp_from_wz => self.registers.sp = self.wz(),
        .pc_from_vblank_irq,
        .pc_from_status_irq,
        .pc_from_timer_irq,
        .pc_from_serial_irq,
        .pc_from_joypad_irq,
        => |irq| self.registers.pc = @intFromEnum(irq),
        .prefix_cb => self.bus.prefix_cb = 1,
        .halt => {
            if (self.has_pending_interrupt() and !self.ime) {
                self.registers.pc -%= 1;
            } else self.bus.halt = 1;
        },
        .stop => unreachable,
        .illegal => unreachable,
        .none => {},
    }
}
fn apply_data_op(self: *SM83, op: MCycle.Data) void {
    if (op.is_write()) {
        self.bus.mreq = 1;
        self.bus.wr = 1;
    }

    switch (op) {
        .none, .wr_alu, .alu => {},
        .rd_ir => self.registers.ir = self.bus.dbus,
        .rd_z => self.z = self.bus.dbus,
        .rd_w => self.w = self.bus.dbus,
        .wr_a => self.bus.dbus = self.registers.a,
        .wr_b => self.bus.dbus = self.registers.b,
        .wr_c => self.bus.dbus = self.registers.c,
        .wr_d => self.bus.dbus = self.registers.d,
        .wr_e => self.bus.dbus = self.registers.e,
        .wr_h => self.bus.dbus = self.registers.h,
        .wr_l => self.bus.dbus = self.registers.l,
        .wr_z => self.bus.dbus = self.z,
        .wr_lsb_af => self.bus.dbus = lsb(self.registers.af()),
        .wr_lsb_bc => self.bus.dbus = lsb(self.registers.bc()), // TODO this is the same as wr_b, same for the others
        .wr_lsb_de => self.bus.dbus = lsb(self.registers.de()),
        .wr_lsb_hl => self.bus.dbus = lsb(self.registers.hl()),
        .wr_lsb_pc => self.bus.dbus = lsb(self.registers.pc),
        .wr_msb_af => self.bus.dbus = msb(self.registers.af()),
        .wr_msb_bc => self.bus.dbus = msb(self.registers.bc()),
        .wr_msb_de => self.bus.dbus = msb(self.registers.de()),
        .wr_msb_hl => self.bus.dbus = msb(self.registers.hl()),
        .wr_msb_pc => self.bus.dbus = msb(self.registers.pc),
        .wr_pch => self.bus.dbus = msb(self.registers.pc),
        .wr_pcl => self.bus.dbus = lsb(self.registers.pc),
        .wr_sph => self.bus.dbus = msb(self.registers.sp),
        .wr_spl => self.bus.dbus = lsb(self.registers.sp),
    }
}

fn gen_inst_tables() InstTable {
    return .{
        .no_prefix = gen_inst_table(.no_prefix),
        .cb_prefix = gen_inst_table(.cb_prefix),
    };
}

fn gen_inst_table(comptime prefix: enum { no_prefix, cb_prefix }) [256]Inst {
    @setEvalBranchQuota(2000);

    const zon = @import("resources/instructions.zon");
    var table: [256]Inst = @splat(Inst{ .buf = undefined, .len = 0 });
    const insts = if (prefix == .no_prefix) zon.no_prefix else zon.cb_prefix;
    for (insts, 0..) |inst, i| {
        table[i].len = inst.mcycles.len;
        for (inst.mcycles, 0..) |mcycle, j| {
            table[i].buf[j] = .{
                .addr = mcycle.addr,
                .alu = mcycle.alu_op,
                .data = mcycle.data,
                .idu = mcycle.idu_op,
                .misc = mcycle.misc_op,
            };
        }
    }

    return table;
}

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
    pub fn set_hl(self: *Registers, data: u16) void {
        self.h = msb(data);
        self.l = lsb(data);
    }
    pub fn set_bc(self: *Registers, data: u16) void {
        self.b = msb(data);
        self.c = lsb(data);
    }
    pub fn set_de(self: *Registers, data: u16) void {
        self.d = msb(data);
        self.e = lsb(data);
    }
    pub fn set_af(self: *Registers, data: u16) void {
        self.a = msb(data);
        self.flags = @bitCast(lsb(data) & 0xF0);
    }
};

fn reg8_from_idx(self: *SM83, idx: u3) *u8 {
    return switch (idx) {
        0b000 => &self.registers.b,
        0b001 => &self.registers.c,
        0b010 => &self.registers.d,
        0b011 => &self.registers.e,
        0b100 => &self.registers.h,
        0b101 => &self.registers.l,
        0b110 => undefined,
        0b111 => &self.registers.a,
    };
}

fn get_reg16_from_idx(self: *SM83, idx: u2) u16 {
    return switch (idx) {
        0b00 => self.registers.bc(),
        0b01 => self.registers.de(),
        0b10 => self.registers.hl(),
        0b11 => self.registers.sp,
    };
}

fn set_reg16_from_idx(self: *SM83, idx: u2, data: u16) void {
    switch (idx) {
        0b00 => self.registers.set_bc(data),
        0b01 => self.registers.set_de(data),
        0b10 => self.registers.set_hl(data),
        0b11 => self.registers.set_af(data),
    }
}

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

fn add(cpu: *SM83, reg: u8, operand: u8) u8 {
    const result, const carry = @addWithOverflow(reg, operand);
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = (reg & 0x0F) + (operand & 0x0F) > 0x0F,
        .c = carry == 1,
    };
    return result;
}

fn adc(cpu: *SM83, reg: u8, operand: u8) u8 {
    const carry = @intFromBool(cpu.registers.flags.c);
    const result, const c = addWithOverflow3(reg, operand, carry);
    cpu.registers.flags = .{
        .z = result & 0xFF == 0,
        .n = false,
        .h = (reg & 0x0F) + (operand & 0x0F) + carry > 0x0F,
        .c = c == 1,
    };
    return @truncate(result);
}

fn sub(cpu: *SM83, reg: u8, operand: u8) u8 {
    const result = reg -% operand;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = true,
        .h = (reg & 0x0F) < (operand & 0x0F),
        .c = reg < operand,
    };
    return result;
}

fn sbc(cpu: *SM83, reg: u8, operand: u8) u8 {
    const carry = @intFromBool(cpu.registers.flags.c);
    const result, const c = subWithOverflow3(reg, operand, carry);
    cpu.registers.flags = .{
        .z = result == 0,
        .n = true,
        .h = (reg & 0x0F) < (operand & 0x0F) + carry,
        .c = c == 1,
    };
    return result;
}

fn cp(cpu: *SM83, reg: u8, comparand: u8) u8 {
    const result = reg -% comparand;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = true,
        .h = (reg & 0x0F) < (comparand & 0x0F),
        .c = reg < comparand,
    };
    return reg;
}

fn @"and"(cpu: *SM83, reg: u8, operand: u8) u8 {
    const result = reg & operand;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = true,
        .c = false,
    };
    return result;
}

fn @"or"(cpu: *SM83, reg: u8, operand: u8) u8 {
    const result = reg | operand;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = false,
    };
    return result;
}

fn xor(cpu: *SM83, reg: u8, operand: u8) u8 {
    const result = reg ^ operand;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = false,
    };
    return result;
}

fn bit(cpu: *SM83, r: u8, idx: u3) u8 {
    cpu.registers.flags.z = (r >> idx) & 1 == 0;
    cpu.registers.flags.n = false;
    cpu.registers.flags.h = true;
    return r;
}

fn res(_: *SM83, r: u8, idx: u3) u8 {
    return r & ~(@as(u8, 1) << idx);
}

fn set(_: *SM83, r: u8, idx: u3) u8 {
    return r | (@as(u8, 1)) << idx;
}

fn daa(self: *SM83) void {
    var offset: u8 = 0;

    const subtract = self.registers.flags.n;

    if ((!subtract and self.registers.a & 0xF > 0x09) or self.registers.flags.h) {
        offset += 0x06;
    }
    if ((!subtract and self.registers.a > 0x99) or self.registers.flags.c) {
        offset += 0x60;
        self.registers.flags.c = true;
    }

    if (subtract) {
        self.registers.a -%= offset;
    } else {
        self.registers.a +%= offset;
    }

    self.registers.flags.z = self.registers.a == 0;
    self.registers.flags.h = false;
}

fn rlc(self: *SM83, reg: u8) u8 {
    var result, const carry = @shlWithOverflow(reg, 1);
    result |= carry;
    self.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn rrc(self: *SM83, reg: u8) u8 {
    const carry: u8 = reg & 1;
    const result = (reg >> 1) | (carry << 7);
    self.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn rl(self: *SM83, reg: u8) u8 {
    var result, const carry = @shlWithOverflow(reg, 1);
    result |= @intFromBool(self.registers.flags.c);
    self.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn rr(self: *SM83, reg: u8) u8 {
    const carry: u8 = reg & 1;
    const old_carry: u8 = @intFromBool(self.registers.flags.c);
    const result = (reg >> 1) | (old_carry << 7);
    self.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn sla(cpu: *SM83, r: u8) u8 {
    const result, const carry = @shlWithOverflow(r, 1);
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn sra(cpu: *SM83, r: u8) u8 {
    const signed_r: i8 = @bitCast(r);
    const carry = r & 1;
    const result: u8 = @bitCast(signed_r >> 1);
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn swap(cpu: *SM83, r: u8) u8 {
    const ls_nibble: u8 = r & 0x0F;
    const ms_nibble: u8 = r & 0xF0;
    const result = (ms_nibble >> 4) | (ls_nibble << 4);
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = false,
    };
    return result;
}

fn srl(cpu: *SM83, r: u8) u8 {
    const carry = r & 1;
    const result = r >> 1;
    cpu.registers.flags = .{
        .z = result == 0,
        .n = false,
        .h = false,
        .c = carry == 1,
    };
    return result;
}

fn inc(cpu: *SM83, reg: *u8) void {
    const hc = half_carry_add(reg.*, 1);
    reg.* +%= 1;
    cpu.registers.flags.z = reg.* == 0;
    cpu.registers.flags.n = false;
    cpu.registers.flags.h = hc == 1;
}

fn dec(cpu: *SM83, reg: *u8) void {
    const hc = half_carry_sub(reg.*, 1);
    reg.* -%= 1;
    cpu.registers.flags.z = reg.* == 0;
    cpu.registers.flags.n = true;
    cpu.registers.flags.h = hc == 1;
}

fn half_carry_add(reg: u8, num: u8) u1 {
    return @intFromBool((num & 0xF) + (reg & 0xF) > 0xF);
}

fn half_carry_sub(reg: u8, num: u8) u1 {
    return @intFromBool(reg & 0xF < num & 0xF);
}

fn adc_sph_adj(self: *const SM83) u8 {
    const adj: u8 = if (self.z & 0x80 == 0) 0x00 else 0xFF;
    return addWithOverflow3(
        msb(self.registers.sp),
        adj,
        @intFromBool(self.registers.flags.c),
    ).@"0";
}

fn addWithOverflow3(a: u8, b: u8, c: u1) struct { u8, u1 } {
    const add_a_b, const of1 = @addWithOverflow(a, b);
    const result, const of2 = @addWithOverflow(add_a_b, c);
    return .{ result, of1 + of2 };
}

fn subWithOverflow3(a: u8, b: u8, c: u1) struct { u8, u1 } {
    const sub_a_b, const of1 = @subWithOverflow(a, b);
    const result, const of2 = @subWithOverflow(sub_a_b, c);
    return .{ result, of1 + of2 };
}
