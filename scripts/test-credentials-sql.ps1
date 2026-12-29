#Requires -Version 7.0
[CmdletBinding()]
param(
    [string] $HbCompileRoot,
    [string] $ZigPath,
    [switch] $TerminalUpdate,
    [switch] $RequireNtfsPreparedFixture,
    [switch] $ProductUpdate,
    [switch] $RequireNtfsIniPublicationFixture,
    [switch] $RequireWindowsProductUpdate,
    [switch] $ProductCreate,
    [switch] $RequireWindowsProductCreate
)

$ErrorActionPreference = 'Stop'
if (($RequireNtfsPreparedFixture -or $RequireNtfsIniPublicationFixture) -and -not $IsWindows) {
    throw 'The authenticated NTFS publication fixtures require Windows.'
}
if (($RequireWindowsProductUpdate -or $RequireWindowsProductCreate) -and -not $IsWindows) {
    throw 'The Windows credential CLI acceptance requires Windows.'
}
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'toolchain.ps1')
$toolchain = Resolve-HBBridgeToolchain -ProjectRoot $projectRoot -HbCompileRoot $HbCompileRoot -ZigPath $ZigPath
& (Join-Path $PSScriptRoot 'prepare-odbc.ps1') -HbCompileRoot $toolchain.HbCompileRoot -ZigPath $toolchain.Zig
if (-not $?) { throw 'Managed ODBC dependency preparation failed.' }
$runRoot = Join-Path $projectRoot ('tmp/credentials-sql-' + [guid]::NewGuid().ToString('N'))
$buildRoot = Join-Path $runRoot 'build'
[IO.Directory]::CreateDirectory($buildRoot) | Out-Null
$fixtureRoot = $runRoot
$previous = Enter-HBBridgeToolchain -Toolchain $toolchain
Push-Location -LiteralPath $projectRoot
try {
    & $toolchain.Zig build
    if ($LASTEXITCODE -ne 0) { throw 'The Zig library build failed.' }
    $target = Join-Path $runRoot 'hbbridgecredentialsqltest'
    & $toolchain.Hbmk2 "-comp=$($toolchain.Compiler)" tests/probes/hbbridge.credential.sql.test.hbp `
        "-o$target" "-workdir=$buildRoot"
    if ($LASTEXITCODE -ne 0) { throw 'Protected SQL credential test build failed.' }
    if ($IsLinux) {
        # The publication fixture requires a private directory on a Linux filesystem.
        $linuxFixtureRoot = & mktemp -d /tmp/hbbridge-credentials-sql-XXXXXXXX
        if ($LASTEXITCODE -ne 0) { throw 'Could not create a private Linux fixture directory.' }
        $fixtureRoot = $linuxFixtureRoot
    }
    Set-Location -LiteralPath $fixtureRoot
    $executable = $target + $toolchain.ExecutableExtension
    & $executable
    if ($LASTEXITCODE -ne 0) { throw 'Protected SQL credential checks failed.' }
    if ($IsWindows) {
        $ntfsFixtures = @(
            @{
                Directory = 'ntfs-prepared'
                Mode = '--ntfs-prepared-fixture'
                Status = 'NTFS_PREPARED_STATUS'
                RequirePublication = $RequireNtfsPreparedFixture
            }
            @{
                Directory = 'ntfs-ini-publication'
                Mode = '--ntfs-ini-publication-fixture'
                Status = 'NTFS_INI_PUBLICATION_STATUS'
                RequirePublication = $RequireNtfsIniPublicationFixture
            }
        )
        foreach ($ntfsFixture in $ntfsFixtures) {
            $ntfsFixtureRoot = Join-Path $runRoot $ntfsFixture.Directory
            [IO.Directory]::CreateDirectory($ntfsFixtureRoot) | Out-Null
            Set-Location -LiteralPath $ntfsFixtureRoot
            $ntfsOutput = & $executable $ntfsFixture.Mode 2>&1
            $ntfsExit = $LASTEXITCODE
            $ntfsOutput | Write-Host
            $statusPattern = '^' + $ntfsFixture.Status + '=[09]$'
            $ntfsStatus = @($ntfsOutput | Where-Object { $_ -cmatch $statusPattern })
            if ($ntfsExit -ne 0 -or $ntfsStatus.Count -ne 1 -or
                @(Get-ChildItem -LiteralPath $ntfsFixtureRoot -Force).Count -ne 0) {
                throw "The NTFS fixture $($ntfsFixture.Mode) failed."
            }
            if ($ntfsFixture.RequirePublication -and $ntfsStatus[0] -ceq ($ntfsFixture.Status + '=9')) {
                throw "Run $($ntfsFixture.Mode) with an identity already assigned SeSecurityPrivilege."
            }
        }
    }
    if ($TerminalUpdate) {
        if ($IsLinux) {
            & python3 (Join-Path $projectRoot 'tests/probes/hbbridge.credential.edit.pty.py') $executable
            if ($LASTEXITCODE -ne 0) { throw 'Credential terminal update PTY checks failed.' }
        }
        else {
            $refusalRoot = Join-Path $runRoot 'terminal-update'
            [IO.Directory]::CreateDirectory($refusalRoot) | Out-Null
            Set-Location -LiteralPath $refusalRoot
            $output = & $executable '--terminal-update-fixture=publish' 2>&1
            $probeExit = $LASTEXITCODE
            if ($probeExit -ne 1 -or ($output | Out-String).Trim() -cne 'CREDENTIAL_EDIT_UNSUPPORTED' -or
                @(Get-ChildItem -LiteralPath $refusalRoot -Force).Count -ne 0) {
                throw 'Unsupported credential terminal update did not refuse before prompting or writing.'
            }
            Write-Host 'PASS: terminal update is refused on Windows without prompting or writing.'
        }
    }
    if ($ProductUpdate -or $RequireWindowsProductUpdate -or $ProductCreate -or $RequireWindowsProductCreate) {
        Set-Location -LiteralPath $projectRoot
        $productTarget = Join-Path $runRoot 'hbbridge-product'
        $productBuild = Join-Path $runRoot 'product-build'
        [IO.Directory]::CreateDirectory($productBuild) | Out-Null
        & $toolchain.Hbmk2 "-comp=$($toolchain.Compiler)" hbbridge.hbp "-o$productTarget" "-workdir=$productBuild"
        if ($LASTEXITCODE -ne 0) { throw 'Credential CLI product build failed.' }
        $pythonName = if ($IsLinux) { 'python3' } else { 'python' }
        $productTestArguments = @(($productTarget + $toolchain.ExecutableExtension), $executable)
        if ($ProductUpdate -or $RequireWindowsProductUpdate) {
            $productTest = Join-Path $projectRoot 'tests/probes/hbbridge.credential.update.cli.py'
            $updateOptions = @(if ($RequireWindowsProductUpdate) { '--require-windows-audit' })
            & $pythonName $productTest @productTestArguments @updateOptions
            if ($LASTEXITCODE -ne 0) { throw 'Credential update product checks failed.' }
        }
        if ($ProductCreate -or $RequireWindowsProductCreate) {
            $productTest = Join-Path $projectRoot 'tests/probes/hbbridge.credential.create.cli.py'
            $createOptions = @(if ($RequireWindowsProductCreate) { '--require-windows-audit' })
            & $pythonName $productTest @productTestArguments @createOptions
            if ($LASTEXITCODE -ne 0) { throw 'Credential creation product checks failed.' }
        }
    }
} finally {
    Pop-Location
    Exit-HBBridgeToolchain -PreviousEnvironment $previous
    if ($fixtureRoot -ne $runRoot) { Remove-Item -LiteralPath $fixtureRoot -Recurse -Force }
}
exit 0
