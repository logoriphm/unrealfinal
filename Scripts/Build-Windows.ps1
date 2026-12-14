[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $EngineRoot,

    [ValidateSet('Development', 'Shipping')]
    [string] $Configuration = 'Development',

    [string] $OutputDirectory = (Join-Path $PSScriptRoot '../Builds/Win64')
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Run this script on Windows with Unreal Engine 5.7.4 installed.'
}

$EngineRoot = (Resolve-Path -LiteralPath $EngineRoot).Path
$versionFile = Join-Path $EngineRoot 'Engine/Build/Build.version'
$version = Get-Content -LiteralPath $versionFile -Raw | ConvertFrom-Json
if ("$($version.MajorVersion).$($version.MinorVersion).$($version.PatchVersion)" -ne '5.7.4') {
    throw "This project was verified in Unreal Engine 5.7.4. Point EngineRoot to that installation."
}

$automationTool = Join-Path $EngineRoot 'Engine/Build/BatchFiles/RunUAT.bat'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../Eclipse.uproject')).Path
$archive = [IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Path $archive -Force | Out-Null

& $automationTool Turnkey -command=VerifySdk -platform=Win64 -unattended
if ($LASTEXITCODE -ne 0) {
    throw "Windows SDK verification failed (exit $LASTEXITCODE)."
}

$uatArguments = @(
    'BuildCookRun'
    "-project=$project"
    '-platform=Win64'
    "-clientconfig=$Configuration"
    '-build'
    '-cook'
    '-stage'
    '-pak'
    '-iostore'
    '-package'
    '-archive'
    "-archivedirectory=$archive"
    '-prereqs'
    '-unattended'
    '-utf8output'
)
& $automationTool @uatArguments
if ($LASTEXITCODE -ne 0) {
    throw "Unreal Automation Tool failed (exit $LASTEXITCODE)."
}

$game = Get-ChildItem -LiteralPath $archive -Recurse -File -Filter 'Eclipse.exe' |
    Select-Object -First 1
if (-not $game) {
    throw "Packaging ended without Eclipse.exe in $archive."
}
Write-Output $game.FullName
