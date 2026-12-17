# Builds dist/MoveAnythingPlus-v<version>.zip containing a MoveAnything/ folder.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = $PSScriptRoot
$toc = Get-Content (Join-Path $root 'MoveAnything.toc')
$version = ($toc | Where-Object { $_ -match '^## Version:\s*(.+)$' } | ForEach-Object { $Matches[1].Trim() }) | Select-Object -First 1
if (-not $version) { throw 'No ## Version in MoveAnything.toc' }

$files = @(
  'MoveAnything.toc', 'MoveAnything.xml', 'MoveAnything.lua', 'MAPredefinedFrames.lua',
  'MA_Grid.lua', 'MA_Picker.lua', 'MA_Options.lua', 'MA_Skin.lua', 'Bindings.xml',
  'README.md', 'CHANGELOG.md', 'Textures/PointArrows.tga'
)

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zipPath = Join-Path $dist "MoveAnythingPlus-v$version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
  foreach ($f in $files) {
    $src = Join-Path $root $f
    if (-not (Test-Path $src)) { throw "Missing $f" }
    # forward slashes so every unzip tool recreates the folder
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $src, "MoveAnything/$f", 'Optimal') | Out-Null
  }
} finally {
  $zip.Dispose()
}
Write-Output $zipPath
