"""Builds tiny hand-assembled audio test ROMs.

Usage: python3 make_test_roms.py <any_valid_rom_for_logo.gb> <out_dir>

The boot ROM checks the Nintendo logo in the header, so it is copied from an
existing ROM. Each test writes the APU registers directly, then spins.
"""
import sys

LOGO_SRC, OUT = sys.argv[1], sys.argv[2]
logo = open(LOGO_SRC, "rb").read()[0x104:0x134]


def ldh(reg, val):
    """ld a,val ; ldh (reg),a"""
    return [0x3E, val, 0xE0, reg]


def delay_routine(outer):
    """Busy-wait of about 0.44 s per outer iteration. Ends with ret."""
    code = [0x16, outer]  # ld d,outer
    outer_top = len(code)
    code += [0x01, 0xFF, 0xFF]  # ld bc,$FFFF
    inner_top = len(code)
    code += [0x0B, 0x78, 0xB1, 0x20, 0]  # dec bc / ld a,b / or c / jr nz
    code[-1] = (inner_top - len(code)) & 0xFF
    code += [0x15, 0x20, 0]  # dec d / jr nz
    code[-1] = (outer_top - len(code)) & 0xFF
    return code + [0xC9]


class Prog:
    def __init__(self):
        self.code = []
        self.calls = []

    def write(self, *pairs):
        for reg, val in pairs:
            self.code += ldh(reg, val)

    def delay(self):
        self.code += [0xCD, 0, 0]  # call delay (patched later)
        self.calls.append(len(self.code) - 2)

    def build(self, name, delay_outer=1):
        code = self.code + [0x18, 0xFE]  # jr -2 (spin forever)
        addr = 0x150 + len(code)
        for c in self.calls:
            code[c], code[c + 1] = addr & 0xFF, addr >> 8
        code += delay_routine(delay_outer)
        rom = bytearray(32768)
        rom[0x100:0x104] = bytes([0x00, 0xC3, 0x50, 0x01])  # nop; jp $0150
        rom[0x104:0x134] = logo
        rom[0x134:0x134 + len(name)] = name.encode()
        rom[0x150:0x150 + len(code)] = bytes(code)
        x = 0
        for b in rom[0x134:0x14D]:
            x = (x - b - 1) & 0xFF
        rom[0x14D] = x  # header checksum
        open(f"{OUT}/{name.lower()}.gb", "wb").write(rom)


# CH2: 50% duty square at 440 Hz (period 0x6D6), constant volume.
p = Prog()
p.write((0x26, 0x80), (0x24, 0x77), (0x25, 0x22), (0x16, 0x80), (0x17, 0xF0), (0x18, 0xD6), (0x19, 0x86))
p.build("CH2_440")

# CH2: fading envelope (pace 3), then a note cut off by the length timer.
p = Prog()
p.write((0x26, 0x80), (0x24, 0x77), (0x25, 0x22), (0x16, 0x80))
loop = 0x150 + len(p.code)
p.write((0x17, 0xF3), (0x18, 0xD6), (0x19, 0x86))
p.delay()
p.write((0x16, 0x80), (0x17, 0xF0), (0x19, 0xC6))
p.delay()
here = 0x150 + len(p.code)
p.code += [0x18, (loop - (here + 2)) & 0xFF]
p.build("CH2_ENV_LEN", delay_outer=3)

# CH1: upward sweep (pace 2, step 3) from period 0x400 until overflow.
p = Prog()
p.write((0x26, 0x80), (0x24, 0x77), (0x25, 0x11), (0x11, 0x80), (0x12, 0xF0), (0x10, 0x23), (0x13, 0x00), (0x14, 0x84))
p.build("CH1_SWEEP")

# CH3: triangle wave at 440 Hz (period 0x76B), at 100%, 50%, 25%, mute.
p = Prog()
p.write((0x26, 0x80), (0x24, 0x77), (0x25, 0x44), (0x1A, 0x00))
tri = [0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF, 0xFE, 0xDC, 0xBA, 0x98, 0x76, 0x54, 0x32, 0x10]
p.write(*[(0x30 + i, b) for i, b in enumerate(tri)])
p.write((0x1A, 0x80), (0x1C, 0x20), (0x1D, 0x6B), (0x1E, 0x87))
for level in (0x40, 0x60, 0x00):
    p.delay()
    p.write((0x1C, level))
p.delay()
p.build("CH3_WAVE")

# CH4: 15-bit noise, then 7-bit ("short") noise, each about 1.3 s.
p = Prog()
p.write((0x26, 0x80), (0x24, 0x77), (0x25, 0x88), (0x21, 0xF0), (0x22, 0x52), (0x23, 0x80))
p.delay()
p.write((0x22, 0x5A), (0x23, 0x80))
p.delay()
p.write((0x21, 0x00))
p.build("CH4_NOISE", delay_outer=3)
