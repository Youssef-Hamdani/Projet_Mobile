param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('build', 'status', 'logs', 'download')]
    [string]$Command,
    [string]$Repo = 'Youssef-Hamdani/Projet_Mobile',
    [string]$RunId,
    [string]$Ref = ''
)
$ErrorActionPreference = 'Stop'
function Invoke-Gh {
    param([string[]]$Arguments)
    & gh @Arguments
    if ($LASTEXITCODE -ne 0) { throw "gh failed with exit code $LASTEXITCODE" }
}
if ($Command -eq 'build') {
    $arguments = @('workflow', 'run', 'ios-device.yml', '--repo', $Repo)
    if ($Ref) { $arguments += @('--ref', $Ref) }
    Invoke-Gh $arguments
    exit 0
}
if ($Command -eq 'status' -and -not $RunId) {
    Invoke-Gh @('run', 'list', '--repo', $Repo, '--workflow', 'ios-device.yml', '--limit', '10')
    exit 0
}
if (-not $RunId) { throw 'Supply -RunId for this command.' }
switch ($Command) {
    'status' { Invoke-Gh @('run', 'view', $RunId, '--repo', $Repo) }
    'logs' { Invoke-Gh @('run', 'view', $RunId, '--repo', $Repo, '--log') }
    'download' {
        $destination = Join-Path 'ci-artifacts' $RunId
        New-Item -ItemType Directory -Force -Path $destination | Out-Null
        Invoke-Gh @('run', 'download', $RunId, '--repo', $Repo, '--name', "journal-unsigned-iphone-$RunId", '--dir', $destination)
        $ipa = Join-Path $destination 'JournalDeChantier.ipa'
        if (-not (Test-Path -LiteralPath $ipa)) {
            $ipa = Join-Path $destination 'JournalDeChantier-unsigned.ipa'
        }
        Write-Host "IPA: $(Resolve-Path -LiteralPath $ipa)"
    }
}
