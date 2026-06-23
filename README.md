# Status
Currently passes the following of [Blargg's test roms](https://github.com/retrio/gb-test-roms/tree/c240dd7d700e5c0b00a7bbba52b53e4ee67b5f15):
| Test Rom | Result |
|----------|--------|
| cpu_instrs.gb | ✅ |
| halt_bug.gb | ✅ |
| instr_timing.gb | ✅ |
| mem_timing.gb | ✅ |
| oam_bug.gb | ❌ |

Additionally I'm running some of Gekkio's tests from their [mooneye-test-suite](https://github.com/Gekkio/mooneye-test-suite):

**Results:**
 - Successes: 35
 - Failures: 60
 - Skipped: 17

| Test Rom | Result |
|----------|--------|
| add_sp_e_timing.gb | ✅ |
| basic.gb | ✅ |
| bits_bank1.gb | ✅ |
| bits_bank2.gb | ✅ |
| bits_mode.gb | ✅ |
| bits_ramg.gb | ✅ |
| bits_romb.gb | Skipped |
| bits_unused.gb | Skipped |
| boot_div-A.gb | ❌ |
| boot_div-S.gb | ❌ |
| boot_div-cgb0.gb | ❌ |
| boot_div-cgbABCDE.gb | ❌ |
| boot_div-dmg0.gb | ❌ |
| boot_div-dmgABCmgb.gb | ❌ |
| boot_div2-S.gb | ❌ |
| boot_hwio-C.gb | ❌ |
| boot_hwio-S.gb | ❌ |
| boot_hwio-dmg0.gb | ❌ |
| boot_hwio-dmgABCmgb.gb | ❌ |
| boot_regs-A.gb | ❌ |
| boot_regs-cgb.gb | ❌ |
| boot_regs-dmg0.gb | ❌ |
| boot_regs-dmgABC.gb | ✅ |
| boot_regs-mgb.gb | ❌ |
| boot_regs-sgb.gb | ❌ |
| boot_regs-sgb2.gb | ❌ |
| boot_sclk_align-dmgABCmgb.gb | ❌ |
| call_cc_timing.gb | ✅ |
| call_cc_timing2.gb | ✅ |
| call_timing.gb | ✅ |
| call_timing2.gb | ✅ |
| daa.gb | ✅ |
| di_timing-GS.gb | ❌ |
| div_timing.gb | ✅ |
| div_write.gb | ✅ |
| ei_sequence.gb | ❌ |
| ei_timing.gb | ✅ |
| halt_ime0_ei.gb | ✅ |
| halt_ime0_nointr_timing.gb | ✅ |
| halt_ime1_timing.gb | ✅ |
| halt_ime1_timing2-GS.gb | ❌ |
| hblank_ly_scx_timing-GS.gb | ❌ |
| ie_push.gb | ❌ |
| if_ie_registers.gb | ✅ |
| intr_1_2_timing-GS.gb | ❌ |
| intr_2_0_timing.gb | ❌ |
| intr_2_mode0_timing.gb | ❌ |
| intr_2_mode0_timing_sprites.gb | ❌ |
| intr_2_mode3_timing.gb | ❌ |
| intr_2_oam_ok_timing.gb | ❌ |
| intr_timing.gb | ✅ |
| jp_cc_timing.gb | ✅ |
| jp_timing.gb | ✅ |
| lcdon_timing-GS.gb | ❌ |
| lcdon_write_timing-GS.gb | ❌ |
| ld_hl_sp_e_timing.gb | ✅ |
| mem_oam.gb | ✅ |
| mgb_oam_dma_halt_sprites.gb | Skipped |
| multicart_rom_8Mb.gb | ❌ |
| oam_dma_restart.gb | ❌ |
| oam_dma_start.gb | ✅ |
| oam_dma_timing.gb | ✅ |
| pop_timing.gb | ✅ |
| push_timing.gb | ✅ |
| ram.gb | Skipped |
| ram_256kb.gb | ✅ |
| ram_64kb.gb | ✅ |
| rapid_di_ei.gb | ❌ |
| rapid_toggle.gb | ❌ |
| reg_f.gb | ✅ |
| reg_read.gb | ✅ |
| ret_cc_timing.gb | ✅ |
| ret_timing.gb | ✅ |
| reti_intr_timing.gb | ✅ |
| reti_timing.gb | ✅ |
| rom_16Mb.gb | ✅ |
| rom_1Mb.gb | ✅ |
| rom_2Mb.gb | ✅ |
| rom_32Mb.gb | Skipped |
| rom_4Mb.gb | ✅ |
| rom_512kb.gb | ✅ |
| rom_64Mb.gb | Skipped |
| rom_8Mb.gb | ✅ |
| rst_timing.gb | ✅ |
| sources-GS.gb | Skipped |
| stat_irq_blocking.gb | ✅ |
| stat_lyc_onoff.gb | ❌ |
| tim00.gb | ✅ |
| tim00_div_trigger.gb | ❌ |
| tim01.gb | ✅ |
| tim01_div_trigger.gb | ❌ |
| tim10.gb | ✅ |
| tim10_div_trigger.gb | ❌ |
| tim11.gb | ✅ |
| tim11_div_trigger.gb | ❌ |
| tima_reload.gb | ✅ |
| tima_write_reloading.gb | ❌ |
| tma_write_reloading.gb | ❌ |
| unused_hwio-C.gb | ❌ |
| unused_hwio-GS.gb | ❌ |
| vblank_stat_intr-C.gb | ❌ |
| vblank_stat_intr-GS.gb | ❌ |

----

Uses Zig 0.16.

The repo is currently licenced under AGPLv3, but I'll change the licence once
the library is close enough to complete. 
