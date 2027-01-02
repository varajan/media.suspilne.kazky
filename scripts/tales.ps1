$coloringsDir = Join-Path $PSScriptRoot "../colorings"
$talesDir     = Join-Path $PSScriptRoot "../tales"
$talesJson    = Join-Path $PSScriptRoot "../app/src/main/assets/tales.json"
$readersJson  = Join-Path $PSScriptRoot "../app/src/main/assets/readers.json"
$ffprobe      = "C:/Program Files/ffmpeg/bin/ffprobe.exe"

function Normalize-Nfc([string]$Value) {
    if ([string]::IsNullOrEmpty($Value)) { return $Value }
    return $Value.Normalize([System.Text.NormalizationForm]::FormC)
}

function Read-JsonNfc([string]$Path) {
    $raw = Get-Content -Path $Path -Raw -Encoding utf8
    $raw = Normalize-Nfc $raw
    return ($raw | ConvertFrom-Json)
}

function Save-JsonNfc([string]$Path, $Data) {
    $json = $Data | ConvertTo-Json -Depth 2
    $json = $json -replace '\\u0027', "'"
    $json = Normalize-Nfc $json
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $json + [Environment]::NewLine, $utf8NoBom)
}

$existingTales = @()
$existingIds   = @()
$coloringIds   = @()

# get colorings data
$coloringIds = Get-ChildItem -Path $coloringsDir -File |
    Where-Object { $_.Extension -match '^\.jpe?g$' } |
    ForEach-Object {
        $id = 0
        if ([int]::TryParse($_.BaseName, [ref]$id)) {
            $id
        }
    }

# read current talesJson
$existingTales = @(Read-JsonNfc $talesJson)
foreach ($tale in $existingTales) {
    $tale.title  = Normalize-Nfc $tale.title
    $tale.reader = Normalize-Nfc $tale.reader
}
$existingIds = @($existingTales | ForEach-Object { [int]$_.id })

# generate new items
$newTales = @()
Get-ChildItem -Path $talesDir -File -Filter "*.mp3" | ForEach-Object {
    $filePath = $_.FullName
    $fileName = $_.Name
    $id = [int]($_.BaseName)

    if ($existingIds -contains $id) {
        return
    }

    $durationSeconds = & $ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$filePath" 2>$null
    $seconds = [math]::Truncate([double]$durationSeconds)
    $ts = [timespan]::FromSeconds($seconds)
    $formattedDuration = "{0:D2}:{1:D2}" -f [int]$ts.Minutes, $ts.Seconds

    $hasColoring = $coloringIds -contains $id

    $newTales += [PSCustomObject]@{
        id          = $id
        title       = "???"
        reader      = "???"
        duration    = $formattedDuration
        intro       = 0
        hasColoring = $hasColoring
    }
}

# check reader's name is correct
$existingReaders = @(Read-JsonNfc $readersJson)
$existingNames   = @($existingReaders | ForEach-Object { Normalize-Nfc $_.name })

foreach ($tale in $existingTales) {
    if (-not [string]::IsNullOrWhiteSpace($tale.reader)) {
        $readerNorm = Normalize-Nfc $tale.reader
        if ($readerNorm.StartsWith("???")) {
            continue
        }

        if ($existingNames -notcontains $readerNorm) {
            $tale.reader = "??? " + $readerNorm
        } else {
            $tale.reader = $readerNorm
        }
    }
}
# add new items to the existed ones
$allTales = @($existingTales) + @($newTales)

# update coloring status for all tales
foreach ($tale in $allTales) {
    $tale.hasColoring = $coloringIds -contains [int]$tale.id
}

$sortedTales = $allTales | Sort-Object -Property { [int]$_.id }

# save file
Save-JsonNfc -Path $talesJson -Data $sortedTales