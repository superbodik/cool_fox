@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem ==========================================================================
rem Play-RTX4050.cmd - superbodik's launcher: NVIDIA RTX 4050 Laptop (6 GB),
rem 16 GB of RAM, 6 cores. Series S at 1280x720, with the settings this
rem repository's notes measured on small NVIDIA cards (4 to 8 GB).
rem
rem   Play-RTX4050.cmd          play
rem   Play-RTX4050.cmd turbo    play faster and blurrier: half render scale,
rem                             the ray tracing preparation passes and the
rem                             decal heap's defrag left out
rem   Play-RTX4050.cmd warm     no game: make ahead of play the pipelines
rem                             earlier runs drew with (less stutter). Once
rem                             after a run, and again after each update.
rem   Play-RTX4050.cmd diag     play with the diagnostics build
rem                             (target\diag): every few seconds the log
rem                             tells where the memory is (by kind, and a
rem                             map), page faults, and what the title's
rem                             threads spend their time on. For reports.
rem
rem Any VICTORY_* variable already set wins over the values below.
rem FPS: in the game window's title. Log: logs\session-*.log beside this file.
rem ==========================================================================
set "_here=%~dp0"
set "_mode=%~1"
if not "%~2"=="" goto :usage
if "%_mode%"=="" set "_mode=normal"
if /i "%_mode%"=="normal" goto :mode_ok
if /i "%_mode%"=="turbo" goto :mode_ok
if /i "%_mode%"=="warm" goto :mode_ok
if /i "%_mode%"=="diag" goto :mode_ok
goto :usage
:mode_ok

rem --- The title: VICTORY_GAME_DIR, else game_dir in victory.toml, else D:\Grand Theft Auto VI\Game
set "_cfg_game_dir="
if not defined VICTORY_GAME_DIR if exist "%_here%victory.toml" (
  for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%_here%victory.toml") do (
    for /f "tokens=1" %%K in ("%%A") do if /i "%%K"=="game_dir" (
      for /f "tokens=* delims= " %%V in ("%%B") do set "_cfg_game_dir=%%~V"
    )
  )
)
if defined _cfg_game_dir set "VICTORY_GAME_DIR=%_cfg_game_dir:'=%"
if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=D:\Grand Theft Auto VI\Game"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" goto :no_game
set "runner=%_here%target\release\victory.exe"
if /i "%_mode%"=="diag" set "runner=%_here%target\diag\victory.exe"
if not exist "%runner%" goto :no_runner

rem --- The crash at +0x23cf683 (this fork's victory.exe sets these itself too)
rem The title ends itself with a write to 0 at +0x23cf683 when its main loop
rem has not ticked for 30 s, as while its first frames wait for their
rem pipelines; while bit 0 of title+0x71b6330 is set, its watchdog starts over.
if not defined VICTORY_POKE set "VICTORY_POKE=b99f876b74d4a77f@71b6330:1"
rem The title's own upscaler, not AMD FSR4 (its pick on Series S): FSR4 has no
rem pipelines here (E_NOTIMPL), its NewBE fallback ends at +0x23cf683, and on
rem NVIDIA its network took 120 of 200 ms a frame (RTX 5060: 207 to 115 ms).
if not defined VICTORY_UPSCALER set "VICTORY_UPSCALER=6"
rem A last try for compute shaders a 32-lane card (NVIDIA) refuses otherwise:
rem three were refused in the crash log of 2026-12-01, their dispatches dropped.
if not defined VICTORY_WAVE_WIDE set "VICTORY_WAVE_WIDE=last"

rem --- Console and picture size
rem Series S: as a Series X the title plans for 10 GB of card memory.
if not defined VICTORY_CONSOLE set "VICTORY_CONSOLE=series-s"
if /i not "%VICTORY_CONSOLE%"=="series-s" if /i not "%VICTORY_CONSOLE%"=="series-x" goto :bad_console
rem 1280x720 out; the title renders 2/3 of it (853x480) and upscales.
if not defined VICTORY_OUTPUT set "VICTORY_OUTPUT=1280x720"

rem --- Card memory of a 6 GB NVIDIA card (figures: scripts\play-proton.sh)
rem Big textures leave out their two largest levels, a sixteenth of their
rem bytes each. With one level the card stood full (4.9 of 5.0 GB) the whole
rem of the diag run of 2026-12-02; with two, 3.8 GB, and the prologue's
rem textures still look right at 853x480.
if not defined VICTORY_TEXTURE_DROP_MIPS set "VICTORY_TEXTURE_DROP_MIPS=2"
rem Textures in blocks of 16 MiB, not 64: less memory stranded in half-empty
rem blocks (RTX 5060 8 GB: 93-101 ms a frame instead of 111-280).
if not defined VICTORY_TEXTURE_BLOCK_MB set "VICTORY_TEXTURE_BLOCK_MB=16"
rem Room kept for render targets: 3072 MB by default, half of this card. 720p
rem needs far less (768 MB: faces and the opening cutscene right on 8 GB).
if not defined VICTORY_CARD_ROOM_FOR_TARGETS_MB set "VICTORY_CARD_ROOM_FOR_TARGETS_MB=768"
rem What shaders write to big write-combined copies stays on the card
rem (RTX 5060: copying back 27 to 11 ms a frame, preparing 79 to 67 ms).
if not defined VICTORY_WC_NO_BACK set "VICTORY_WC_NO_BACK=1"
if not defined VICTORY_WC_NO_BACK_MIN_KB set "VICTORY_WC_NO_BACK_MIN_KB=1024"
rem No background shader recompiles by the driver: six cores have none to
rem spare (a shot took 1,000-1,200 ms a frame while they ran, 830-950 after).
if not defined VICTORY_D3D12_BACKGROUND set "VICTORY_D3D12_BACKGROUND=0"
rem The pipelines the title creates are written down, for "warm".
if not defined VICTORY_PIPELINE_BOOK set "VICTORY_PIPELINE_BOOK=1"

rem --- The PC's memory: 16 GB of RAM (diag runs of 2026-12-02)
rem The frame rate follows the page faults: under 6,000 a frame the
rem prologue ran about 6 fps (up to 10), over 30,000 1-2 fps, and the PC had
rem 100-700 MB free. Windows of title memory (host copies the card reads)
rem are cut on a 256 KiB grid, not 4 MiB, and a window asked for without a
rem length is only its cell's tail: windows 2.3-3.6 GB to 1.4-1.9 GB. With
rem the textures above, and fewer programs open: private 16.9 to 14.7 GB,
rem shared with the card 5.1 to 4.3 GB, page faults 13,500 to 5,100 a frame,
rem 2.3 to 3.1 fps (medians). Close what you can before playing.
if not defined VICTORY_WINDOW_KB set "VICTORY_WINDOW_KB=256"
if not defined VICTORY_WINDOW_TAILS set "VICTORY_WINDOW_TAILS=1"

rem --- As Play-VIctory.cmd (its NVIDIA-safe values, AmericasLauncher's preset)
if not defined VICTORY_AMBIENT_AIR set "VICTORY_AMBIENT_AIR=1.5"
if not defined VICTORY_TEXTURE_NO_WAIT set "VICTORY_TEXTURE_NO_WAIT=1"
if not defined VICTORY_WIDE_BACK set "VICTORY_WIDE_BACK=1"
if not defined VICTORY_CARD_REHASH_RUNS set "VICTORY_CARD_REHASH_RUNS=1"
if not defined VICTORY_JOIN_COPIES set "VICTORY_JOIN_COPIES=1"
if not defined VICTORY_INDIRECT_WINDOW set "VICTORY_INDIRECT_WINDOW=1"
if not defined VICTORY_RELAY_COPY set "VICTORY_RELAY_COPY=1"
if not defined VICTORY_CARD_STEPS set "VICTORY_CARD_STEPS=2"
if not defined VICTORY_INDIRECT_BATCH set "VICTORY_INDIRECT_BATCH=2"
if not defined VICTORY_MAP_THREADS set "VICTORY_MAP_THREADS=1"
if not defined VICTORY_CARD_AWAKE set "VICTORY_CARD_AWAKE=1"
if not defined VICTORY_SHOW_AFTER set "VICTORY_SHOW_AFTER=1"
if not defined VICTORY_AMBIENT set "VICTORY_AMBIENT=constant:0.8"
if not defined VICTORY_TEXTURE_GUARD set "VICTORY_TEXTURE_GUARD=0"
rem On NVIDIA: with THIN=1 faces lose their skin, JOIN_PARTS repeats video frames.
if not defined VICTORY_THIN set "VICTORY_THIN=0"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=0"
if not defined VICTORY_PORT_GUARD set "VICTORY_PORT_GUARD=1"
if not defined VICTORY_PORT_JOURNAL set "VICTORY_PORT_JOURNAL=1"
rem Ports 1 and 5 off: on 8 GB NVIDIA cards port 5 dropped road surfaces and
rem the two together raised a C++ exception (#15).
if not defined VICTORY_PORT_CONSTANTS set "VICTORY_PORT_CONSTANTS=0"
if not defined VICTORY_PORT_CBV set "VICTORY_PORT_CBV=0"
if not defined VICTORY_LIBRARY_STORE_LATER set "VICTORY_LIBRARY_STORE_LATER=1"
if not defined VICTORY_PIPELINE_WAIT_MS set "VICTORY_PIPELINE_WAIT_MS=0"
if not defined VICTORY_UPLOAD_AHEAD set "VICTORY_UPLOAD_AHEAD=1"
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=1"
if not defined VICTORY_CARD_BUFFERS_MIN_KB set "VICTORY_CARD_BUFFERS_MIN_KB=64"

rem --- turbo
if /i not "%_mode%"=="turbo" goto :turbo_done
rem Half the picture's size rendered (640x360), then upscaled: blurry.
if not defined VICTORY_RENDER_SCALE set "VICTORY_RENDER_SCALE=0.5"
rem Left out: the passes that only prepare ray tracing, which is off here
rem (RTX 3050 4 GB: the card 128 to 67 ms a frame, #113), and the decal heap's
rem defrag (RTX 5060: 102 to 91 ms a frame; decals it moves come out black, #94).
if defined VICTORY_SKIP_PIPELINES goto :turbo_done
set "VICTORY_SKIP_PIPELINES=02384a60fda6f2d0"
for /f "usebackq delims=" %%L in ("%_here%scripts\rt_work_off_hashes.txt") do set "VICTORY_SKIP_PIPELINES=%%L,02384a60fda6f2d0"
:turbo_done

rem --- Log: warnings, the frame line (fps, preparing, card) every few seconds,
rem and when the PC's memory runs short and comes back. diag: the diagnostics
rem lines too (memory by kind and its map, page faults, threads' time).
if /i "%_mode%"=="diag" if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn,victory_gpu::host=info,victory_gpu::residency=info,victory_gpu::copystat=info"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn,victory_gpu::host=info,victory_gpu::residency=info"
if not defined VICTORY_LOG_FILE if not defined VICTORY_LOG_DIR set "VICTORY_LOG_DIR=%_here%logs"

if /i "%_mode%"=="warm" goto :warm
echo VIctory (superbodik): %VICTORY_CONSOLE%, %VICTORY_OUTPUT%, upscaler %VICTORY_UPSCALER%, mode %_mode%
"%runner%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --console %VICTORY_CONSOLE% --execute
exit /b %errorlevel%

:warm
echo Making the pipelines earlier runs drew with. This can take a while; it goes on where it stopped.
"%runner%" warm --used
exit /b %errorlevel%

:no_game
echo game_scarlett_master.exe not found in "%VICTORY_GAME_DIR%". 1>&2
echo Set VICTORY_GAME_DIR, or game_dir in victory.toml beside this file. 1>&2
exit /b 2

:no_runner
echo %runner% not found: run Build.cmd first (Build.cmd diag for the diagnostics build). 1>&2
exit /b 2

:bad_console
echo VICTORY_CONSOLE must be series-s or series-x. 1>&2
exit /b 2

:usage
echo Usage: Play-RTX4050.cmd [normal ^| turbo ^| warm ^| diag] 1>&2
exit /b 2
