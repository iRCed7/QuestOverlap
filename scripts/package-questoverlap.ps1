$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent $PSScriptRoot
$taskAddon = Join-Path $taskRoot 'QuestOverlap'
$taskToc = Join-Path $taskAddon 'QuestOverlap.toc'
$taskVersion = ((Select-String -LiteralPath $taskToc -Pattern '^## Version: (.+)$').Matches.Groups[1].Value).Trim()
if ($taskVersion -notmatch '^[0-9A-Za-z.-]+$') { throw 'Invalid package version' }
$taskDist = Join-Path $taskRoot 'dist'
New-Item -ItemType Directory -Path $taskDist -Force | Out-Null
$taskZipPath = Join-Path $taskDist ('QuestOverlap-' + $taskVersion + '.zip')
Compress-Archive -LiteralPath $taskAddon -DestinationPath $taskZipPath -Force
Add-Type -AssemblyName System.IO.Compression.FileSystem
$taskZip = [System.IO.Compression.ZipFile]::OpenRead($taskZipPath)
try {
    foreach ($taskFile in @('QuestOverlap.toc','Core.lua','Tooltip.lua','Rewards.lua','Planner.lua','Guides.lua','UI.lua','README.md')) {
        if (-not $taskZip.GetEntry('QuestOverlap/' + $taskFile)) { throw ('Missing packaged file: ' + $taskFile) }
    }
    if ($taskZip.Entries.Count -ne 8) { throw 'Unexpected package contents' }
    Write-Output ('Verified package: ' + $taskZipPath + ' (' + (Get-Item -LiteralPath $taskZipPath).Length + ' bytes)')
} finally { $taskZip.Dispose() }
