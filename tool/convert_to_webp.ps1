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

# Opaque backdrops tolerate more compression than the sprites drawn on top of
# them, and they are the largest files, so they get the lower quality.
$backdrops = @(
  "bg_start.png",
  "bg_end.png",
  "bg_full.png",
  "loading_horizontal.png",
  "loading_vertical.png"
)

# Sprites keep their alpha channel lossless (a lossy alpha frays the thick dark
# outlines) while the colour goes lossy. That is ~5x smaller than lossless WebP
# with no visible difference at the sizes the game draws.
$spriteQuality = 92
$backdropQuality = 84

$totalBefore = 0L
$totalAfter = 0L

foreach ($dir in $dirs) {
  Get-ChildItem $dir -Filter *.png -File | ForEach-Object {
    $src = $_.FullName
    $dst = [IO.Path]::ChangeExtension($src, ".webp")
    $totalBefore += $_.Length

    if ($backdrops -contains $_.Name) {
      & $cwebp -quiet -q $backdropQuality -m 6 -mt $src -o $dst
      $kind = "backdrop q$backdropQuality"
    } else {
      & $cwebp -quiet -q $spriteQuality -alpha_q 100 -m 6 -sharp_yuv -mt $src -o $dst
      $kind = "sprite   q$spriteQuality"
    }
    if ($LASTEXITCODE -ne 0) { throw "cwebp failed on $($_.Name)" }

    $after = (Get-Item $dst).Length
    Write-Output ("{0}  {1} -> {2}  {3}KB -> {4}KB" -f $kind, $_.Name, (Split-Path $dst -Leaf), [math]::Round($_.Length/1KB), [math]::Round($after/1KB))

    $totalAfter += $after
    Remove-Item $src -Force
  }
}

$pct = if ($totalBefore -gt 0) { [math]::Round(100 - 100 * $totalAfter / $totalBefore, 1) } else { 0 }
Write-Output ("--- total  {0}KB -> {1}KB  ({2}% smaller)" -f [math]::Round($totalBefore/1KB), [math]::Round($totalAfter/1KB), $pct)
