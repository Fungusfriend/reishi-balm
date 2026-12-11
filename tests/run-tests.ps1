# Copyright (C) 2026 Fungusfriend
# SPDX-License-Identifier: GPL-3.0-or-later

<#
.SYNOPSIS
  Runs the offline Lua tests (every tests\test_*.lua) with LuaJIT. They stub the game API, so they check logic
  only: in-game behaviour still needs TESTING.md.
.PARAMETER LuaJit
  Path to luajit.exe. Default: luajit on PATH, else %LOCALAPPDATA%\Programs\LuaJIT\bin\luajit.exe.
.PARAMETER GameDir
  Project Zomboid install folder. Tests that check a fix against the game's own Lua (read from the install, never
  copied into the repo) use it, and skip those checks without it. Default: found through pz-tools' Steam library
  lookup, if pz-tools sits next to this repo.
#>
[CmdletBinding()]
param(
    [string]$LuaJit,
    [string]$GameDir
)
$ErrorActionPreference = 'Stop'

if (-not $LuaJit) {
    $cmd = Get-Command luajit -ErrorAction SilentlyContinue
    if ($cmd) { $LuaJit = $cmd.Source }
    else { $LuaJit = Join-Path $env:LOCALAPPDATA 'Programs\LuaJIT\bin\luajit.exe' }
}
if (-not (Test-Path -LiteralPath $LuaJit)) { throw "LuaJIT not found. Pass -LuaJit <path>." }

$repo = Split-Path -Parent $PSScriptRoot
if (-not $GameDir) {
    $pzPaths = Join-Path (Split-Path -Parent $repo) 'pz-tools\scripts\PzPaths.ps1'
    if (Test-Path -LiteralPath $pzPaths) {
        . $pzPaths
        foreach ($lib in Get-PzSteamLibraries) {
            $dir = Join-Path $lib 'steamapps\common\ProjectZomboid'
            if (Test-Path -LiteralPath $dir) { $GameDir = $dir; break }
        }
    }
}
$gameLua = ''
if ($GameDir) {
    $gameLua = (Join-Path $GameDir 'media\lua') -replace '\\', '/'
    if (-not (Test-Path -LiteralPath $gameLua)) { throw "No media\lua in $GameDir." }
} else {
    Write-Host "Game not found: checks against the game's Lua are skipped. Pass -GameDir to run them."
}

$luaRoot = (Join-Path $repo 'Contents\mods\ReishiBalm\42\media\lua') -replace '\\', '/'
$failed = 0
foreach ($test in Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'test_*.lua' | Sort-Object Name) {
    Write-Host "== $($test.Name)"
    # Each test file runs in its own LuaJIT process, so the stubs and globals of one don't leak into the next.
    & $LuaJit $test.FullName $luaRoot $gameLua
    if ($LASTEXITCODE -ne 0) { $failed++ }
}
if ($failed) { Write-Host "$failed test file(s) failed" }
exit $failed
