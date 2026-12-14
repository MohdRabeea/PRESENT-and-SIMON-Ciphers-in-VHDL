# Compile and run every testbench with GHDL (Windows PowerShell).
# Usage: .\scripts\run_tests.ps1   (from the repository root)
$ErrorActionPreference = "Stop"
$work = "build"
New-Item -ItemType Directory -Force -Path $work | Out-Null
$sources = @(Get-ChildItem rtl\present\*.vhd, rtl\simon\*.vhd, tb\*.vhd | ForEach-Object { $_.FullName })
ghdl -a --std=08 --workdir=$work @sources
if ($LASTEXITCODE -ne 0) { exit 1 }
foreach ($tb in "tb_present_encryption", "tb_present_decryption", "tb_simon_encryption") {
    Write-Host "=== $tb ==="
    ghdl -e --std=08 --workdir=$work $tb
    ghdl -r --std=08 --workdir=$work $tb --ieee-asserts=disable-at-0
    if ($LASTEXITCODE -ne 0) { exit 1 }
}
