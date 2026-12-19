$readerImgDir = Join-Path $PSScriptRoot "../app/src/main/res/mipmap"
$readersJson  = Join-Path $PSScriptRoot "../app/src/main/assets/readers.json"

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

$existingItems = @()
$existingIds   = @()
$newReaders    = @()

# read current data
$existingItems = @(Read-JsonNfc $readersJson)
foreach ($item in $existingItems) {
    $item.id          = Normalize-Nfc $item.id
    $item.name        = Normalize-Nfc $item.name
    $item.description = Normalize-Nfc $item.description
}
$existingIds = @($existingItems | ForEach-Object { Normalize-Nfc $_.id })

# generate new items
Get-ChildItem -Path $readerImgDir -File -Filter "*.jpg" | ForEach-Object {
    $id = Normalize-Nfc $_.BaseName

    if ($existingIds -contains $id) {
        return
    }

    $newReaders += [PSCustomObject]@{
        id          = $id
        name        = "???"
        description = "???"
    }
}

# add new items to the existed ones
$allReaders = @($existingItems) + @($newReaders)
$sortedData = $allReaders | Sort-Object -Property { $_.id }

# save file
Save-JsonNfc -Path $readersJson -Data $sortedData