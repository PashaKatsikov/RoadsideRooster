# Converts assets/images and assets/loading PNGs to WebP, then deletes the PNGs.
# Icon assets stay PNG (Android/iOS launcher tooling wants them).
#
# Usage: powershell -File tool/convert_to_webp.ps1

$ErrorActionPreference = "Stop"
$cwebp = Join-Path $PSScriptRoot "libwebp\libwebp-1.5.0-windows-x64\bin\cwebp.exe"
if (-not (Test-Path $cwebp)) {
  throw "cwebp not found at $cwebp"
}

$root = Split-Path $PSScriptRoot -Parent
$dirs = @(
  (Join-Path $root "assets\images"),
  (Join-Path $root "assets\loading")
)

# Opaque photographic/backdrop art compresses well with lossy WebP.
$lossy = @{
  "bg_start.png" = 84
  "bg_end.png" = 84
  "bg_full.png" = 82
  "loading_horizontal.png" = 84
  "loading_vertical.png" = 84
}

$totalBefore = 0L
$totalAfter = 0L

foreach ($dir in $dirs) {
  Get-ChildItem $dir -Filter *.png -File | ForEach-Object {
    $src = $_.FullName
    $dst = [IO.Path]::ChangeExtension($src, ".webp")
    $totalBefore += $_.Length

    if ($lossy.ContainsKey($_.Name)) {
      $q = $lossy[$_.Name]
      & $cwebp -quiet -q $q -m 6 -mt $src -o $dst
      if ($LASTEXITCODE -ne 0) { throw "cwebp failed on $($_.Name)" }
      Write-Output ("lossy q{0}  {1} -> {2}  {3}KB -> {4}KB" -f $q, $_.Name, (Split-Path $dst -Leaf), [math]::Round($_.Length/1KB), [math]::Round((Get-Item $dst).Length/1KB))
    } else {
      # Sprites with alpha: lossless keeps edges clean and still beats PNG.
      & $cwebp -quiet -lossless -z 9 -mt $src -o $dst
      if ($LASTEXITCODE -ne 0) { throw "cwebp failed on $($_.Name)" }
      Write-Output ("lossless   {0} -> {1}  {2}KB -> {3}KB" -f $_.Name, (Split-Path $dst -Leaf), [math]::Round($_.Length/1KB), [math]::Round((Get-Item $dst).Length/1KB))
    }

    $totalAfter += (Get-Item $dst).Length
    Remove-Item $src -Force
  }
}

$pct = if ($totalBefore -gt 0) { [math]::Round(100 - 100 * $totalAfter / $totalBefore, 1) } else { 0 }
Write-Output ("--- total  {0}KB -> {1}KB  ({2}% smaller)" -f [math]::Round($totalBefore/1KB), [math]::Round($totalAfter/1KB), $pct)
