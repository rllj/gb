# Handoff notes

Context for picking this project up in a new chat.

## Where things stand
- Branch `audio` (based on `main`) adds a full DMG APU in `src/apu.zig`.
  See `docs/AUDIO_PLAN.md` for design, status and the remaining work list.
- Passes all 12 Blargg dmg_sound ROMs; cpu_instrs, instr_timing, mem_timing still pass.
- `tick_tcycle` returns `GBReturn { frame_ready, audio_sample: ?Sample }` (i16 stereo, 48 kHz).
- Rendered audio samples are in `docs/audio_samples/`.

## Owner's priorities and preferences
- Portable, platform-agnostic library; outputs as plain data.
- Fast; no floating point anywhere (integer / fixed-point only).
- Accuracy: implement hardware quirks from the start.
- Prefer small code size: only extract shared components when it reduces total size.
- Test the way it has been done: tiny hand-assembled ROMs rendered to WAV and checked
  numerically, plus Blargg ROMs. Run builds and tests in parallel.
- Keep the owner in the loop on architecture (API shape), but decide low-level structure yourself.

## How to build and test (no `zig build` needed)
- Zig 0.17.1 (available from PyPI as the `ziglang` wheel if ziglang.org is unreachable).
- Test ROMs: https://github.com/retrio/gb-test-roms
- `zig build-exe -OReleaseFast --dep GB -Mroot=tools/blargg.zig -MGB=src/root.zig`
  then `./blargg <rom.gb> <max_seconds>`
- `zig build-exe -OReleaseFast --dep GB -Mroot=tools/wavdump.zig -MGB=src/root.zig`
  then `./wavdump <rom.gb> <out.wav> <seconds>`
- `python3 tools/make_test_roms.py <any_rom_for_logo.gb> tools/roms` regenerates the audio test ROMs.

## Known environment issues
- `zig build` fails in sandboxes without access to codeberg.org, because the SDL3
  dependency is fetched eagerly. Possible fix later: make SDL3 a lazy dependency.
- Codeberg, ziglang.org and gekkio.fi are unreachable from the sandbox; GitHub works.

## Next steps (agreed)
1. High-pass filter (DMG coupling capacitor, charge factor ~0.999958 per T-cycle),
   fixed-point, applied once per output sample.
2. Add the tools as `zig build` steps (blocked locally by the SDL3 fetch issue above).
3. Then the rest of the list in `docs/AUDIO_PLAN.md`.
