# Status
Currently passes the following of [Blargg's test roms](https://github.com/retrio/gb-test-roms/tree/c240dd7d700e5c0b00a7bbba52b53e4ee67b5f15):
| Test Rom | Result |
|----------|--------|
| cpu_instrs.gb | ✅ |
| halt_bug.gb | ❌ |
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
| oam_dma_timing.gb | ❌ |
| oam_dma_start.gb | ❌ |
| rapid_toggle.gb | ❌ |
| boot_regs-sgb.gb | ❌ |
| push_timing.gb | ❌ |
| ram_256kb.gb | ✅ |
| reg_f.gb | ✅ |
| ram_64kb.gb | ✅ |
| call_timing.gb | ❌ |
| reti_timing.gb | ❌ |
| halt_ime0_nointr_timing.gb | ✅ |
| boot_div-dmg0.gb | ❌ |
| rapid_di_ei.gb | ❌ |
| rom_16Mb.gb | ✅ |
| tim11_div_trigger.gb | ❌ |
| tim10_div_trigger.gb | ❌ |
| vblank_stat_intr-GS.gb | ❌ |
| stat_irq_blocking.gb | ✅ |
| if_ie_registers.gb | ❌ |
| tma_write_reloading.gb | ❌ |
| ei_sequence.gb | ❌ |
| ld_hl_sp_e_timing.gb | ❌ |
| boot_div2-S.gb | ❌ |
| boot_div-dmgABCmgb.gb | ❌ |
| vblank_stat_intr-C.gb | ❌ |
| boot_div-A.gb | ❌ |
| mem_oam.gb | ✅ |
| sources-GS.gb | Skipped |
| intr_2_mode0_timing_sprites.gb | ❌ |
| intr_1_2_timing-GS.gb | ✅ |
| tim01_div_trigger.gb | ❌ |
| hblank_ly_scx_timing-GS.gb | ❌ |
| daa.gb | ✅ |
| di_timing-GS.gb | ❌ |
| boot_regs-sgb2.gb | ❌ |
| boot_hwio-C.gb | ❌ |
| jp_timing.gb | ❌ |
| halt_ime1_timing.gb | ✅ |
| tim00.gb | ✅ |
| rst_timing.gb | ❌ |
| rom_64Mb.gb | Skipped |
| rom_4Mb.gb | ✅ |
| boot_hwio-dmgABCmgb.gb | ✅ |
| intr_timing.gb | ✅ |
| boot_sclk_align-dmgABCmgb.gb | ❌ |
| ram.gb | Skipped |
| boot_regs-cgb.gb | ❌ |
| tim10.gb | ✅ |
| ei_timing.gb | ✅ |
| rom_2Mb.gb | ✅ |
| boot_div-cgbABCDE.gb | ❌ |
| intr_2_mode3_timing.gb | ❌ |
| rom_512kb.gb | ✅ |
| bits_unused.gb | Skipped |
| bits_bank2.gb | ✅ |
| bits_mode.gb | ✅ |
| boot_regs-dmg0.gb | ❌ |
| mgb_oam_dma_halt_sprites.gb | Skipped |
| boot_regs-dmgABC.gb | ✅ |
| intr_2_0_timing.gb | ❌ |
| tim11.gb | ✅ |
| ie_push.gb | ❌ |
| ret_timing.gb | ❌ |
| stat_lyc_onoff.gb | ❌ |
| intr_2_mode0_timing.gb | ❌ |
| boot_div-S.gb | ❌ |
| tim01.gb | ✅ |
| div_write.gb | ✅ |
| add_sp_e_timing.gb | ❌ |
| halt_ime0_ei.gb | ✅ |
| rom_32Mb.gb | Skipped |
| ret_cc_timing.gb | ❌ |
| lcdon_write_timing-GS.gb | ❌ |
| unused_hwio-C.gb | ❌ |
| call_cc_timing2.gb | ❌ |
| boot_regs-A.gb | ❌ |
| tima_write_reloading.gb | ❌ |
| basic.gb | ✅ |
| rom_8Mb.gb | ✅ |
| bits_bank1.gb | ✅ |
| bits_ramg.gb | ✅ |
| oam_dma_restart.gb | ❌ |
| boot_regs-mgb.gb | ❌ |
| boot_div-cgb0.gb | ❌ |
| multicart_rom_8Mb.gb | ❌ |
| halt_ime1_timing2-GS.gb | ✅ |
| jp_cc_timing.gb | ❌ |
| unused_hwio-GS.gb | ❌ |
| tima_reload.gb | ✅ |
| reg_read.gb | ❌ |
| bits_romb.gb | Skipped |
| lcdon_timing-GS.gb | ❌ |
| call_timing2.gb | ❌ |
| intr_2_oam_ok_timing.gb | ❌ |
| boot_hwio-S.gb | ❌ |
| boot_hwio-dmg0.gb | ❌ |
| pop_timing.gb | ✅ |
| div_timing.gb | ✅ |
| call_cc_timing.gb | ❌ |
| tim00_div_trigger.gb | ❌ |
| reti_intr_timing.gb | ✅ |
| rom_1Mb.gb | ✅ |

----

Uses Zig 0.16.

The repo is currently licenced under AGPLv3, but I'll change the licence once
the library is close enough to complete. 
