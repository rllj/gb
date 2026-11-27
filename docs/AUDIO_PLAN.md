# Audio implementation plan

## Project priorities (apply to all work)
1. **Portable, agnostic library**: runs anywhere (desktop, browser/WASM, embedded);
   no platform deps in the core; outputs returned as plain data (the tick return struct).
2. **Performance**: should be fast. Running on microcontrollers is a nice-to-have, not a hard
   requirement (unlikely with the current T-cycle design). No floating point anywhere: keep it
   close to the hardware, integer math only.
3. **Accuracy**: build hardware quirks in from the start, not as an afterthought.

## Library output API
- `tick_tcycle` returns `GBReturn { frame_ready: bool, audio_sample: ?Sample }`.
- `audio_sample` is non-null only on the ticks where a downsampled stereo `i16`
  sample is due (`SAMPLE_RATE` times per emulated second); null otherwise.
- Downsampling happens inside the library; the APU itself runs at the master clock (~4.19 MHz).

## Status
- All four channels implemented in `src/apu.zig` (integer-only), with shared
  `Length` and `Envelope` components (only where they reduce code size).
- Passes all 12 Blargg `dmg_sound` single ROMs. `cpu_instrs`, `instr_timing` and
  `mem_timing` still pass.
- Verified with hand-assembled test ROMs (`tools/make_test_roms.py`) rendered to WAV
  (`docs/audio_samples/`): CH2 440 Hz square, envelope + length, CH1 sweep including
  overflow cutoff, CH3 triangle wave at each output level, CH4 15-bit and 7-bit noise,
  and the boot ROM chime.

## Tools
- `tools/blargg.zig`: headless Blargg runner, prints the result text from cartridge RAM.
- `tools/wavdump.zig`: renders a ROM's audio to a 16-bit stereo WAV.
- Build: `zig build-exe -OReleaseFast --dep GB -Mroot=tools/wavdump.zig -MGB=src/root.zig`

## Remaining work
1. **High-pass filter**: remove DC offset (the coupling capacitor on real hardware).
2. **Better downsampling**: replace simple averaging with band-limited synthesis
   (e.g. blargg's blip_buf approach) to reduce aliasing.
3. **Sample rate as a GB creation setting** (comptime), instead of the
   `SAMPLE_RATE` constant in `apu.zig`.
4. **Performance**: avoid mixing every T-cycle (e.g. only when an output changes or
   a sample is due).
5. **Housekeeping**: remove the mocked post-boot APU register reads in `GB.zig`
   (now unreachable).
6. **Front end**: in `emu/main.zig`, collect non-null `audio_sample` values and push
   them to an SDL3 audio stream once per frame (~15 lines), to prove the API is usable.
7. **Build integration**: add the tools as steps in `build.zig`.

## Research to do
- The gbdev wiki "Gameboy sound hardware" page and Pan Docs "Audio Details" for remaining quirks.
- blargg's blip_buf for downsampling.
