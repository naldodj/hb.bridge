#Requires -Version 7.0
[CmdletBinding()]
param(
    [string] $HbCompileRoot,
    [string] $ZigPath
)

$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'toolchain.ps1')
$toolchain = Resolve-HBBridgeToolchain -ProjectRoot $projectRoot -HbCompileRoot $HbCompileRoot -ZigPath $ZigPath

function Get-LoopbackPorts {
    $first = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $second = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    try {
        $first.Start()
        $second.Start()
        return @($first.LocalEndpoint.Port, $second.LocalEndpoint.Port)
    } finally {
        $second.Stop()
        $first.Stop()
    }
}

function Start-ProbeChild {
    param([string] $Program, [string[]] $Parameters, [string] $WorkingDirectory)

    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $Program
    $info.WorkingDirectory = $WorkingDirectory
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    foreach ($parameter in $Parameters) {
        $info.ArgumentList.Add($parameter)
    }

    $process = [Diagnostics.Process]::Start($info)
    return @{
        Process = $process
        Output = $process.StandardOutput.ReadToEndAsync()
        ErrorOutput = $process.StandardError.ReadToEndAsync()
    }
}

function Stop-ProbeChild {
    param([hashtable] $Child, [string] $Log, [string[]] $Tokens)

    if ($null -eq $Child) { return }
    try {
        if (!$Child.Process.HasExited) {
            $Child.Process.Kill($true)
            $Child.Process.WaitForExit()
        }
        $output = $Child.Output.GetAwaiter().GetResult() + $Child.ErrorOutput.GetAwaiter().GetResult()
        foreach ($token in $Tokens) {
            $output = $output.Replace($token, '[fixture token]')
        }
        [IO.File]::WriteAllText($Log, $output)
    } finally {
        $Child.Process.Dispose()
    }
}

$runRoot = Join-Path $projectRoot ('tmp/netio-rpc-modules-' + [guid]::NewGuid().ToString('N'))
$buildRoot = Join-Path $runRoot 'build'
[IO.Directory]::CreateDirectory($buildRoot) | Out-Null
Write-Host "NETIO RPC probe artifacts: $runRoot"

$probeSource = Join-Path $PSScriptRoot '../tests/probes/hbbridge.netio.rpc.module.hb'
$clientSource = Join-Path $PSScriptRoot '../tests/probes/hbbridge.netio.rpc.client.hb'
$upstreamProject = Join-Path $toolchain.HarbourRoot 'contrib/hbnetio/utils/hbnetio/hbnetio.hbp'
$serverTarget = Join-Path $runRoot 'hbnetio-probe'
$clientTarget = Join-Path $runRoot 'netio-probe-client'
$serverExecutable = $serverTarget + $toolchain.ExecutableExtension
$clientExecutable = $clientTarget + $toolchain.ExecutableExtension
$common = @("-comp=$($toolchain.Compiler)", '-gtstd', "-workdir=$buildRoot")
$previous = Enter-HBBridgeToolchain -Toolchain $toolchain
Push-Location -LiteralPath $projectRoot
try {
    # The upstream utility discovers RPC selectors in the host before calling the module filter.
    & $toolchain.Hbmk2 @common $upstreamProject $probeSource '-prgflag=-DHB_BRIDGE_NETIO_PROBE_HOST' "-o$serverTarget"
    if ($LASTEXITCODE -ne 0) { throw 'Could not build the upstream NETIO utility with its test selector.' }
    & $toolchain.Hbmk2 @common -hbexe -mt -w3 -es2 $clientSource hbnetio.hbc "-o$clientTarget"
    if ($LASTEXITCODE -ne 0) { throw 'Could not build the NETIO probe client.' }

    $hrb = Join-Path $runRoot 'module.hrb'
    & $toolchain.Hbmk2 -gh -n2 -w3 -es2 $probeSource "-o$hrb"
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile the prebuilt HRB fixture.' }
    Copy-Item -LiteralPath $probeSource -Destination (Join-Path $runRoot 'module.hb')
    Copy-Item -LiteralPath $probeSource -Destination (Join-Path $runRoot 'module.prg')

    foreach ($mode in @('hb', 'prg', 'hrb')) {
        $ports = Get-LoopbackPorts
        $password = [guid]::NewGuid().ToString('N')
        $adminPassword = [guid]::NewGuid().ToString('N')
        $tokens = @($password, $adminPassword)
        $module = Join-Path $runRoot "module.$mode"
        $root = Join-Path $runRoot "data-$mode"
        $serverLog = Join-Path $runRoot "$mode.server.log"
        $clientLog = Join-Path $runRoot "$mode.client.log"
        $serverArgs = @(
            '-noui', '-iface=127.0.0.1', "-port=$($ports[0])", "-rootdir=$root",
            "-pass=$password", "-rpc=$module", '-adminiface=127.0.0.1',
            "-adminport=$($ports[1])", "-adminpass=$adminPassword"
        )
        $clientArgs = @([string]$ports[0], $password, $mode, [string]$ports[1], $adminPassword)
        $server = $null
        $client = $null
        try {
            $server = Start-ProbeChild -Program $serverExecutable -Parameters $serverArgs -WorkingDirectory $runRoot
            $client = Start-ProbeChild -Program $clientExecutable -Parameters $clientArgs -WorkingDirectory $runRoot
            if (!$client.Process.WaitForExit(25000) -or $client.Process.ExitCode -ne 0) {
                throw "NETIO $mode client failed. See $clientLog and $serverLog."
            }
            if (!$server.Process.WaitForExit(15000) -or $server.Process.ExitCode -ne 0) {
                throw "NETIO $mode server did not stop cleanly. See $serverLog."
            }
        } finally {
            try {
                Stop-ProbeChild -Child $client -Log $clientLog -Tokens $tokens
            } finally {
                Stop-ProbeChild -Child $server -Log $serverLog -Tokens $tokens
            }
        }
        $clientOutput = @(Get-Content -LiteralPath $clientLog)
        $marker = [int]($mode -cne 'hrb')
        $expected = "PASS netio-rpc mode=$mode calls=2 init=1 main=0 marker=$marker shutdown=1"
        if ($clientOutput -cnotcontains $expected) {
            throw "NETIO $mode client evidence missing. See $clientLog."
        }
        $clientOutput
        if (!(Select-String -LiteralPath $serverLog -SimpleMatch 'Server stopped.' -Quiet)) {
            throw "NETIO $mode shutdown marker missing. See $serverLog."
        }
    }
    Write-Host 'NETIO RPC module modes: 3; failures: 0'
} finally {
    Pop-Location
    Exit-HBBridgeToolchain -PreviousEnvironment $previous
}
