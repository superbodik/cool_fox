@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem ==========================================================================
rem Build.cmd - superbodik's fork: takes the newest commits of this clone's
rem branch (git pull) and builds target\release\victory.exe the way
rem AmericasLauncher does (stable MSVC Rust, release profile).
rem
rem Needs Git, Rust (rustup) and the Visual Studio C++ Build Tools, which
rem AmericasLauncher has installed already. Then: Play-RTX4050.cmd
rem
rem   Build.cmd diag    also builds the diagnostics build, target\diag\victory.exe
rem                     (Play-RTX4050.cmd diag)
rem ==========================================================================
set "_diag="
if /i "%~1"=="diag" set "_diag=1"
cd /d "%~dp0"
where git >nul 2>&1
if errorlevel 1 goto :build
if not exist ".git" goto :build
echo === git pull ===
git pull --ff-only
if errorlevel 1 echo [!] git pull failed: building the source that is here.

:build
where rustup >nul 2>&1
if errorlevel 1 goto :no_rust
echo === Rust toolchain ===
rustup toolchain install stable-x86_64-pc-windows-msvc --profile minimal
if errorlevel 1 exit /b 1
echo === Building victory.exe (several minutes) ===
cargo +stable-x86_64-pc-windows-msvc build --release --locked -p victory
if errorlevel 1 exit /b 1
if not defined _diag goto :built
echo === Building the diagnostics build (several minutes more) ===
cargo +stable-x86_64-pc-windows-msvc build --locked --profile diag -p victory --features diagnostics
if errorlevel 1 exit /b 1
echo Built: %~dp0target\diag\victory.exe

:built
echo.
echo Built: %~dp0target\release\victory.exe
echo Next: Play-RTX4050.cmd   (or: Play-RTX4050.cmd turbo)
exit /b 0

:no_rust
echo Rust is not installed: get it from https://rustup.rs and run Build.cmd again. 1>&2
exit /b 2
