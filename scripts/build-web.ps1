param(
    [string]$OpenCvArchive,
    [string]$OutputDirectory,
    [string]$CacheVolume = 'aimbar-html-work'
)

$repoRoot = Split-Path $PSScriptRoot -Parent
$parentDirectory = Split-Path $repoRoot -Parent
if (-not $OpenCvArchive) {
    $OpenCvArchive = Join-Path $parentDirectory 'build-tools\opencv-4.12.0-full.tar.gz'
}
if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $parentDirectory 'artifacts'
}
if (-not (Test-Path -LiteralPath $OpenCvArchive -PathType Leaf)) {
    throw "Missing OpenCV 4.12.0 source archive: $OpenCvArchive. See BUILDING.zh-CN.md."
}
$OpenCvArchive = (Resolve-Path -LiteralPath $OpenCvArchive).Path
New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop | Out-Null
$OutputDirectory = (Resolve-Path -LiteralPath $OutputDirectory).Path
docker run --rm --name libcimbar-web-build --mount "type=bind,source=$repoRoot,target=/source,readonly" --mount "type=bind,source=$OpenCvArchive,target=/opencv.tar.gz,readonly" --mount "type=bind,source=$OutputDirectory,target=/output" --mount "type=bind,source=$PSScriptRoot\build-web-container.sh,target=/build.sh,readonly" --mount "type=volume,source=$CacheVolume,target=/work" emscripten/emsdk:5.0.0 bash /build.sh
if ($LASTEXITCODE -ne 0) { throw "Web build failed: $LASTEXITCODE" }
