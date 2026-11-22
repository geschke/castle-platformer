# Converts the music sources in assets/audio/music_src/ (WAV, MP3, FLAC) into
# assets/audio/music/<same name>.ogg: OGG Vorbis q5 (about 160 kbit/s), loudness normalized
# to about -16 LUFS. The sources stay out of git (too big), see .gitignore.
#
#   powershell -ExecutionPolicy Bypass -File tools/convert_music.ps1          # only missing files
#   powershell -ExecutionPolicy Bypass -File tools/convert_music.ps1 -Force   # all again
#
# Names: castle_01.wav ... (playlist in the game), menu_01.wav (title and main menu),
# gameover_01.wav (game over). Needs ffmpeg on the PATH. Afterwards run
#   godot --headless --path . --import

param([switch]$Force)

$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root "assets/audio/music_src"
$dst = Join-Path $root "assets/audio/music"

if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    Write-Error "ffmpeg not found on the PATH."
    exit 1
}
if (-not (Test-Path $src)) {
    Write-Error "No source folder: $src"
    exit 1
}
New-Item -ItemType Directory -Force $dst | Out-Null

$files = Get-ChildItem $src -File | Where-Object { $_.Extension -in ".wav", ".mp3", ".flac" }
foreach ($f in $files) {
    $out = Join-Path $dst ($f.BaseName + ".ogg")
    if ((Test-Path $out) -and -not $Force) {
        Write-Output "$($f.Name): skipped (exists)"
        continue
    }
    & ffmpeg -hide_banner -loglevel error -y -i $f.FullName -vn -c:a libvorbis -q:a 5 `
        -af "loudnorm=I=-16:TP=-1.5:LRA=11" -ar 44100 $out
    if ($LASTEXITCODE -eq 0) {
        Write-Output "$($f.Name) -> $($f.BaseName).ogg"
    } else {
        Write-Error "$($f.Name): ffmpeg failed"
    }
}
Write-Output "Done. Now run: godot --headless --path . --import"
