# Source correctness audit, 11 December 2026

I audited all 77 files in `src` at baseline `3566cba` and changed 28. I combined Clang analysis, targeted reading, comparison with the US Xbox executable, existing diagnostics and scripted runs. The table records the checks by group. Coverage varies by code path and platform.

## Reference and method

- The existing native preparation workflow reported 4,778 files in 43 directories on the 2,953,707,520-byte XISO. The disc SHA-256 matched `knowledge/source_media.json` at `19C0C8356308E8D96480A1AB8F3DED6C379CC057CFCEFD409DC6F7E6467E5C26`.
- The 7,143,424-byte `Default.xbe` matched `knowledge/supported_target.json` at SHA-256 `9B49918BC4CD0D2541369534F9A458679F43C63462869F0F37C0ED69B3349DC2`. Addresses below are guest virtual addresses in that executable. I used the native decoder on small ranges and the existing instruction index.
- I used the Release build definitions and include paths for Clang's shallow analyzer on 34 Windows and 35 Linux translation units, covering all 37 distinct C++ sources. Headers were checked through the sources that include them. I compared both assembly variants with their C++ declarations. This approach does not analyze every possible runtime input.
- Both static passes flagged a possible divide by zero in `Audio::mix_voice`. Both creation and format changes call `validate`, which accepts only one or two channels. The mixer skips unused voices. I found no route to zero channels through those callers.

## Coverage

| Files in src | What I checked |
| --- | --- |
| `file.h`, `file.cpp`, `crypto.h`, `crypto.cpp` | Offset and size bounds, hash inputs, chunked reads, output publication and write failures |
| `disc.h`, `disc.cpp`, `disc_cache.h`, `pipeline.h`, `pipeline.cpp` | XISO tables, case folding, directory limits, read cache, supported media and extraction reuse |
| `xbe.h`, `xbe.cpp`, `boot.cpp` | Header and section ranges, imports, RAM loading and boot diagnostics |
| `decoder.h`, `decoder.cpp`, `batch.h`, `batch.cpp`, `recompiler.h`, `recompiler.cpp` | Instruction lengths, control flow, indirect call recovery, generated operations and batch completeness |
| `cpu.h`, `cpu.cpp`, `cpu_diagnostics.cpp`, `call_trace.h`, `native_guest_roots.h` | Address aliases, flags and arithmetic, register conventions, entry points, probe loading and traces |
| `cpu_floating.asm`, `cpu_floating.S`, `floating.h`, `floating.cpp`, `thread_abi.h` | Helper argument registers, atomic operand widths, x87 save and restore, MXCSR offset 108 and thread transitions |
| `xbox.h`, `xbox.cpp`, `host.h`, `host_posix.cpp` | Kernel calls, handle rights, save data, directory queries, pending I/O, timestamps, memory and event completion |
| `audio.h`, `audio.cpp`, `rolling.h`, `rolling.cpp`, `subtitles.h`, `subtitles.cpp` | Voice lifetimes, loop interpolation, cursors, mixing, actual sound assets and dialogue patch bounds |
| `automation.h`, `input.h`, `input.cpp`, `frame_clock.h`, `frame_step.h`, `main.cpp` | Controller packets, input timelines, cache invalidation, timing, shutdown and requested outputs |
| `gpu.h`, `gpu.cpp`, `frame_replay.cpp`, `interface_marks.h` | Command order, texture and target lifetimes, capture limits, replay draw selection, HUD marks and vertex joins |
| `render.h`, `render.cpp`, `com_ptr.h`, `antialiasing.h`, `antialiasing.cpp` | D3D11 resource ownership, target changes, texture reuse, multisampling, image copies and readback |
| `vertex_program.h`, `vertex_program.cpp`, `shaders.h`, `shaders.cpp`, `shader_compiler.cpp` | Vertex layouts, shader inputs and state, compiled shader selection, rendering checks |
| `interface_upscaler.h`, `interface_upscaler.cpp`, `upscaler_model.h`, `upscaler_model.cpp` | Texture dimensions, sampling boundaries, cache behavior and reference image cases |
| `settings.h`, `settings.cpp`, `ui_theme.h`, `discord.h`, `discord.cpp` | Preferences, file selection, UI state, display changes and presence inputs. No live Discord publication |
| `installation.h`, `installation.cpp`, `installer.cpp`, `installer_linux.cpp` | Manifest paths, repair, staging ownership, locks, disc selection, settings preservation and cancellation |
| `diagnostics.h`, `diagnostics.cpp`, `diagnostics_posix.cpp`, `performance.h`, `performance.cpp`, `tool.cpp` | Watch lifetimes, performance records, command options, report output and failure status |

## Defects and corrections

### Game files, saves and memory

- The original search helper at `0x00308983` recognizes `*.*` at `0x003089F2–0x00308A07`. At `0x00308A09` the bytes `66 89 7D F0` write the zero in DI into the search string length. The call at `0x00308A4F` passes a non-null empty string to ordinal 207. The port could therefore report an empty directory. It now treats this form as all files and retains the original expression on restart. The service check reproduces the call on the XISO root. See [Microsoft's directory query rules](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntquerydirectoryfile).
- Save-file opens now check access, sharing and incompatible options before operations that could truncate files or create directories. Disc root sharing uses its own key. Metadata-only handles cannot read or write file contents. Synchronous and queued transfers apply the same rights and alignment checks. End-of-file reads preserve the position. The executable combines delete-on-close with delete access at `0x00304748–0x0030474D` and calls the create service at `0x0030477F`. Its file length helper uses information classes 14, 20 and 19 at `0x003042D5–0x00304341`. I cross-checked [open options](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntcreatefile), [read access](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntreadfile), [write access](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntwritefile) and [file information changes](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntsetinformationfile). These host references supplement the Xbox call sites.
- Linux now checks for an actual asynchronous request before [querying completion](https://man7.org/linux/man-pages/man3/aio_error.3.html). It uses the normal file attribute only when no other attribute applies. It rejects calendar years above 30827. A Windows conversion probe accepted 1601 and 30827 and rejected 1600 and 30828. See [file attributes](https://learn.microsoft.com/en-us/windows/win32/fileio/file-attribute-constants) and [SYSTEMTIME](https://learn.microsoft.com/en-us/windows/win32/api/minwinbase/ns-minwinbase-systemtime).
- Disc consumers share the same file type, exact size and hash check. Subtitle inspection checks known sizes before allocating. Boot, game and diagnostic loaders check the entire image range against RAM before forming a view into it.

### Audio, input and graphics

- An empty loop at the end of the play region could index past the last sample. A cursor reaching the end exactly at a mixer callback could stay out of range until the next callback. The mixer rejects the empty loop, interpolates within the region and wraps immediately. I kept the unusual write-cursor calculation after checking `0x0033A4C1` and `0x0033E494`. I also compared [FFmpeg](https://github.com/FFmpeg/FFmpeg/blob/master/libavcodec/adxdec.c) and [vgmstream](https://github.com/vgmstream/vgmstream/blob/master/src/coding/adx_decoder.c) and found no reason to change the verified rolling sound decoder.
- Input changes, remapping, connection changes and UI keyboard capture now invalidate the cached controller state. This avoids reusing a packet for up to eight milliseconds after a change. See [SDL's virtual axis update timing](https://wiki.libsdl.org/SDL3/SDL_SetJoystickVirtualAxis).
- A HUD mark could be recorded before its texture existed in replay. The first upload now carries the mark, and replay accepts that ordering in old recordings. Replay releases retired resources, checks header and draw order, rejects missing endpoints and stops at the selected draw. Joining array draws now checks the primitive and sampling bounds. The command line rejects the reserved value for an omitted replay option.
- The shared boot path reports a requested screenshot that was never produced. Automated runs reject unfinished captures. The game and performance recorder check output streams through close so delayed write failures can surface.

The offline presence inspector validates the disc and reads the ten activity fields directly from the snapshot. Those fields total 32 bytes. It previously loaded the entire RAM prefix up to `0x006C9368`.

### Installation and repair

- Fixed a Windows filename view that outlived its temporary path, and numeric options that accepted trailing text. Setup checks manifest paths and read errors, sizes preferences before replacing files, preserves existing settings and favors the selected disc over an older managed copy.
- Both installers acquire the setup lock before reading the existing manifest. Windows temporary uninstallers also use marked directories instead of overwriting or removing executables by filename alone. Both installers require a numeric staging directory name and a matching ownership marker for cleanup. Old unmarked interrupted directories are intentionally preserved. An unmarked folder can require choosing a different destination for a fresh install. Linux uses a [directory lock](https://man7.org/linux/man-pages/man2/flock.2.html) so it cannot delete an unrelated file called `.setup-lock`.

## Verification

The structured results are local under `build/checks/source-review-20261211/`. The full Windows workflow used `tools/Build.ps1 -Stage All -Workers 3`. I used the same configured CMake trees for incremental builds and separate installer targets. The installer checks exercised the revised setup programs with the existing packaged payloads and registration disabled. These measurements predate the 1.1.0 dependency updates and release builds.

| Check | Observed result |
| --- | --- |
| Analysis and recompilation | 642,862 indexed instructions checked, zero comparison failures. All 10,632 discovered functions compiled, zero open call recovery sites |
| Windows CPU, input and audio | 25 CPU cases, 58 SDL input cases and 39 offline audio cases passed |
| Windows game data and services | Disc and image checks passed. 17 sections loaded, 328 service checks, 38 clock checks, 855 subtitle checks and rolling sound verification passed |
| Windows rendering and diagnostics | All 487 presentation checks passed. Texture cache, bump mapping, hardware and software image copies, scaled blits, movie and HUD scaling, memory watches and performance report checks passed |
| Story Mode | A muted hidden run with fresh storage and `knowledge/first_level_input.txt` completed 27 steps and four waits, reaching 1-1 SIMPLE. It ran 3,080 frames and 932,928 draws and wrote the requested images |
| D3D11 replay | Frame 2,756 had 453 draws. Full replay at zero tolerance and the optional array-joining path each changed zero RGB pixels. This frame needed no actual array merges. A replay through draw 0 selected one draw, as did isolating draw 1. Requesting draw 453 failed as expected |
| Final Windows binaries | The service suite still passed. The new 453-draw recording and an older 362-draw recording both replayed with zero changed pixels. The reserved draw index was rejected. A one-checkpoint boot succeeded without a screenshot and returned 3 with a requested screenshot, correctly reporting that no frame existed |
| Windows setup | A reference-only install, repair, cancellation and invalid number and oversized settings cases passed. Repair kept a user preference and an unmarked directory. A marked interrupted directory was reclaimed |
| Windows uninstaller | The temporary helper ran silently in an isolated test folder, preserved unrelated files and rejected a destination with no manifest. I did not remove a registered installation |
| Linux x86-64 | The game, tool and setup built on Ubuntu 24.04 under WSL2. The tool passed disc, image, 25 CPU, 332 service, 38 clock, 58 input, 39 audio, rolling sound, 855 subtitle and performance checks. File checks used Linux storage. Both hosts decoded the captured stage as 1-1 SIMPLE, ID 201 |
| Linux setup | Reference install, repair, cancellation, numeric validation and a competing directory lock behaved as expected. An unrelated `.setup-lock` and unmarked directory survived repair |

The service counts vary because the diagnostic checks the host's full-access result and conditionally inspects the handle. The Linux run granted that access. The Windows run denied it. Both results matched the independent native open on the same machine.

### Rendering comparison

Linux used DXVK Native with Mesa llvmpipe, a software renderer. It passed 27 texture and 16 bump-mapping checks. Comparing the 453-draw frame directly against the Windows NVIDIA capture returned **exit 3**. Of 307,200 pixels, 214,959 differed at zero tolerance and 399 still exceeded eight levels per channel. Mean absolute channel error was 0.500, with a maximum of 203. I repeated the same replay with the earlier packaged Linux tool. Its Linux image matched the rebuilt Linux image exactly. This establishes an existing cross-renderer difference. The evidence does not establish which output is closer to the console, so I kept the strict comparison and its failure result.

The comparison used local files under `build/checks/source-review-20261211/`, including `story-frame/frame.png`, `lx-story/frame.png`, `lx-windows-difference.png`, and `linux-compare.json`.

### Measurement and limits

The Windows system used a Ryzen 5 5600X and a GeForce RTX 5060 Ti. Story Mode ran at 60 Hz, native 640 × 480 with widescreen display at 1280 × 720, VSync off, AA off and original filtering. Startup reached the first game frame in 868 ms. The 120-frame recording had 16.705 ms median and 18.383 ms 99th percentile frame intervals. CPU-side work took 7.121 and 8.861 ms. Measured GPU command spans took 1.010 and 1.638 ms. Peak working set during the recording was 293.5 MiB.

I measured the final Windows build in Night-Sky Rocket Lane, with the same graphics settings and 360 Hz selected. The benchmark window (`bowling-perf/benchmark.json`) stayed in mode 172 on stage 159 for 1,200 ticks, with no ball-state changes or dropped frame records. It averaged **162 FPS** over 20.006 seconds. All 3,240 intervals exceeded 2.778 ms. The game kept its 60 Hz rule clock. The performance report (`bowling-perf/performance.txt`) attributes the largest share of main-thread time to translated guest code. Peak working set was 309.6 MiB. This single run falls short of the project's 360 FPS goal. The earlier baseline in `knowledge/correctness_audit.txt` also missed the target in this scene.

| Night-Sky Rocket Lane | Median | 99th percentile |
| --- | ---: | ---: |
| Frame interval | 6.093 ms | 8.597 ms |
| CPU-side work, elapsed | 6.048 ms | 8.491 ms |
| Measured GPU spans | 1.725 ms | 3.218 ms |

The [NTSC Xbox longplay](https://www.youtube.com/watch?v=94sbAAqqTxM&t=189s) identifies the Jungle Island chapter at 03:09. Its listing was accessible, but I could not obtain a matched original-console frame with the same camera and settings. Replay checks establish consistency with the port's own frame. Console pixel parity, all other game routes, physical controllers, audio hardware, live Discord integration and the macOS targets remain unverified. The current build has Windows and Linux paths. The required DXMT and Apple Silicon implementation is a separate platform gap.
