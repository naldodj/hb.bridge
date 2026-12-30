#Requires -Version 7.0
[CmdletBinding()]
param(
    [string] $HbCompileRoot,
    [string] $ZigPath,
    [switch] $CredentialTransport
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'toolchain.ps1')
$toolchain = Resolve-HBBridgeToolchain -ProjectRoot $projectRoot -HbCompileRoot $HbCompileRoot -ZigPath $ZigPath
& (Join-Path $PSScriptRoot 'prepare-odbc.ps1') -HbCompileRoot $toolchain.HbCompileRoot -ZigPath $toolchain.Zig
if (-not $?) { throw 'Managed ODBC dependency preparation failed.' }
$runRoot = Join-Path $projectRoot ('tmp/tests-' + [Guid]::NewGuid().ToString('N'))
$addonRoot = Join-Path $runRoot 'addons'
$buildRoot = Join-Path $runRoot 'build'
New-Item -ItemType Directory -Path $addonRoot, $buildRoot | Out-Null
New-Item -ItemType Directory -Path (Join-Path $addonRoot 'examples') | Out-Null
$previousEnvironment = Enter-HBBridgeToolchain -Toolchain $toolchain
Push-Location -LiteralPath $projectRoot
try {
    & $toolchain.Zig build
    if ($LASTEXITCODE -ne 0) { throw 'The Zig library build failed.' }

    if (!$CredentialTransport) {
        $healthTarget = Join-Path $runRoot 'hbbridgehealthtest'
        $healthBuild = Join-Path $buildRoot 'health'
        New-Item -ItemType Directory -Path $healthBuild | Out-Null
        & $toolchain.Hbmk2 "-comp=$($toolchain.Compiler)" tests/unit/hbbridge.health.adapter.test.hbp `
            "-o$healthTarget" "-workdir=$healthBuild"
        if ($LASTEXITCODE -ne 0) { throw 'The Harbour Health adapter test build failed.' }
        & ($healthTarget + $toolchain.ExecutableExtension) | Tee-Object -FilePath (Join-Path $runRoot 'health-adapter.log')
        if ($LASTEXITCODE -ne 0) { throw 'The Harbour Health adapter checks failed.' }

        Copy-Item -LiteralPath (Join-Path $projectRoot 'addons/examples/hbbridgesampleaddon.hb') `
            -Destination (Join-Path $addonRoot 'examples/hbbridgesampleaddon.hb')

        # Map source names by key, preserving the addon contract's runtime identities.
        $fixtures = @{
            'hbbridge.fault.addon' = 'hbbridge_mt_fault'
            'hbbridge.isolation.addon' = 'hbbridge_mt_isolation'
        }
        foreach ($fixture in $fixtures.GetEnumerator()) {
            $source = Join-Path $projectRoot "tests/integration/harbour/$($fixture.Key).hb"
            $target = Join-Path $addonRoot $fixture.Value
            & $toolchain.Hbmk2 -gh -n2 -w3 -es2 $source "-o$target"
            if ($LASTEXITCODE -ne 0) { throw "Could not compile addon fixture $($fixture.Key)." }
        }
        & $toolchain.Hbmk2 -gh -n2 -w3 -es2 (Join-Path $projectRoot 'addons/examples/hbbridgetemporaryinsertaddon.hb') `
            ("-o" + (Join-Path $addonRoot 'hbbridgetemporaryinsertaddon.hrb'))
        if ($LASTEXITCODE -ne 0) { throw 'Could not compile the temporary-table addon fixture.' }

        & $toolchain.Hbmk2 -gh -n2 -w3 -es2 (Join-Path $projectRoot 'addons/examples/hbbridgeaddons.hb') `
            ("-o" + (Join-Path $addonRoot 'hbbridgeaddons.hrb'))
        if ($LASTEXITCODE -ne 0) { throw 'Could not compile the examples addon bundle.' }
    }

    $testTarget = Join-Path $runRoot 'hbbridgeservertest'
    $testExecutable = $testTarget + $toolchain.ExecutableExtension
    & $toolchain.Hbmk2 "-comp=$($toolchain.Compiler)" tests/integration/harbour/hbbridge.server.test.hbp `
        "-o$testTarget" "-workdir=$buildRoot"
    if ($LASTEXITCODE -ne 0) { throw 'The Harbour test executable build failed.' }

    Set-Location -LiteralPath $runRoot
    $resultsLog = Join-Path $runRoot 'results.log'
    if ($CredentialTransport) {
        $output = & $testExecutable '--credential-transport' 2>&1
        $testExit = $LASTEXITCODE
        if (($output | Out-String) -match 'HBWirePrivate|enc:v1:') {
            throw 'The focused transport test emitted a synthetic credential marker.'
        }
        $output | Tee-Object -FilePath $resultsLog
    }
    else {
        & $testExecutable 2>&1 | Tee-Object -FilePath $resultsLog
        $testExit = $LASTEXITCODE
    }
    Write-Host "Test artifacts and log: $runRoot"
}
finally {
    Pop-Location
    Exit-HBBridgeToolchain -PreviousEnvironment $previousEnvironment
}
exit $testExit
