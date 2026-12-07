param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('build', 'test', 'demo', 'status', 'logs', 'report')]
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
if ($Command -in @('build', 'test', 'demo')) {
    $argsList = @('workflow', 'run', 'iOS CI', '--repo', $Repo, '-f', "mode=$Command", '-f', "capture_screenshots=$($Command -eq 'demo')".ToLowerInvariant())
    if ($Ref) { $argsList += @('--ref', $Ref) }
    Invoke-Gh $argsList
    Write-Host "Dispatched $Command. Use status to identify the run, then logs or report with -RunId."
    exit 0
}
if ($Command -eq 'status' -and -not $RunId) {
    Invoke-Gh @('run', 'list', '--repo', $Repo, '--workflow', 'iOS CI', '--limit', '10')
    exit 0
}
if (-not $RunId) { throw 'Supply -RunId for this command.' }
switch ($Command) {
    'status' { Invoke-Gh @('run', 'view', $RunId, '--repo', $Repo) }
    'logs' { Invoke-Gh @('run', 'view', $RunId, '--repo', $Repo, '--log') }
    'report' {
        $destination = Join-Path 'ci-artifacts' $RunId
        New-Item -ItemType Directory -Force -Path $destination | Out-Null
        Invoke-Gh @('run', 'download', $RunId, '--repo', $Repo, '--name', "journal-demo-$RunId", '--dir', $destination)
        Write-Host "Report: $(Join-Path (Resolve-Path $destination) 'index.html')"
    }
}
