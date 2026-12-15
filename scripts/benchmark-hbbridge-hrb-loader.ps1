#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateRange(1, 100)][int] $Rounds = 5,
    [ValidateRange(0, 100000)][int] $Warmup = 200,
    [ValidateRange(1, 100000)][int] $Measured = 1000,
    [string] $HbCompileRoot,
    [string] $ZigPath
)

$ErrorActionPreference = 'Stop'

function Invoke-LoaderProbe {
    param([string] $Executable, [string] $Mode, [int] $Round)

    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $Executable
    $info.WorkingDirectory = $runRoot
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    foreach ($argument in @($addonRoot, $Mode, $Warmup, $Measured)) {
        $info.ArgumentList.Add([string] $argument)
    }

    $process = [Diagnostics.Process]::Start($info)
    try {
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(300000)) {
            throw "Round $Round, mode $Mode exceeded the five-minute probe timeout."
        }
        $stdout = $stdoutTask.GetAwaiter().GetResult().Trim()
        $stderr = $stderrTask.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0 -or $stderr -or $stdout -match '[\r\n]') {
            throw "Round $Round, mode $Mode failed (exit $($process.ExitCode)). stdout=[$stdout] stderr=[$stderr]"
        }
    } finally {
        if (-not $process.HasExited) {
            $process.Kill($true)
            $process.WaitForExit()
        }
        $process.Dispose()
    }
    try {
        $trial = ConvertFrom-Json -InputObject $stdout -AsHashtable
        if ($trial -isnot [Collections.IDictionary] -or $trial.mode -isnot [string] -or $trial.mode -cne $Mode -or
            $trial.warmupIterations -isnot [long] -or $trial.warmupIterations -ne $Warmup -or
            $trial.measuredIterations -isnot [long] -or $trial.measuredIterations -ne $Measured -or
            $trial.artifactBytes -isnot [long] -or $trial.artifactBytes -ne $artifactBytes -or
            $trial.metrics -isnot [Collections.IDictionary]) {
            throw 'Invalid trial metadata.'
        }

        Assert-Duration -Value $trial.firstUs -Name 'firstUs'
        $metricNames = if ($Mode -eq 'phases') { @('total', 'read', 'load', 'execute', 'unload') } else { @('total') }
        foreach ($name in $metricNames) {
            $metric = $trial.metrics[$name]
            if ($metric -isnot [Collections.IDictionary]) {
                throw "Missing metric $name."
            }
            Assert-Duration -Value $metric.firstUs -Name "$name.firstUs"
            Assert-Duration -Value $metric.p50Us -Name "$name.p50Us"
            Assert-Duration -Value $metric.p95Us -Name "$name.p95Us"
            if ($name -eq 'total' -and $metric.firstUs -ne $trial.firstUs) {
                throw 'Inconsistent first-call duration.'
            }
            if ($metric.p50Us -gt $metric.p95Us) {
                throw "Invalid percentile order for $name."
            }
        }
    } catch {
        throw "Invalid probe output for round $Round, mode ${Mode}. $($_.Exception.Message) stdout=[$stdout]"
    }
    return $trial
}

function Assert-Duration {
    param($Value, [string] $Name)

    if (($Value -isnot [long] -and $Value -isnot [double]) -or
        -not [double]::IsFinite($Value) -or $Value -lt 0) {
        throw "Invalid duration $Name."
    }
}

function Get-Median {
    param([double[]] $Values)

    [Array]::Sort($Values)
    $middle = [int] [math]::Floor($Values.Count / 2)
    if ($Values.Count % 2) {
        return $Values[$middle]
    }
    return ($Values[$middle - 1] + $Values[$middle]) / 2
}

$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'toolchain.ps1')
$toolchain = Resolve-HBBridgeToolchain -ProjectRoot $projectRoot -HbCompileRoot $HbCompileRoot -ZigPath $ZigPath
& (Join-Path $PSScriptRoot 'prepare-odbc.ps1') -HbCompileRoot $toolchain.HbCompileRoot -ZigPath $toolchain.Zig
if (-not $?) { throw 'Managed ODBC dependency preparation failed.' }

$runRoot = Join-Path $projectRoot ('tmp/hrb-loader-benchmark-' + [guid]::NewGuid().ToString('N'))
$addonRoot = Join-Path $runRoot 'addons'
$buildRoot = Join-Path $runRoot 'build'
$addonPath = Join-Path $addonRoot 'hbbridgeaddons.hrb'
$executable = (Join-Path $runRoot 'hbbridge.hrb.loader.benchmark') + $toolchain.ExecutableExtension
New-Item -ItemType Directory -Path $addonRoot, $buildRoot | Out-Null
Write-Host "HRB loader benchmark artifacts: $runRoot"

$previousEnvironment = Enter-HBBridgeToolchain -Toolchain $toolchain
Push-Location -LiteralPath $projectRoot
try {
    & $toolchain.Zig build
    if ($LASTEXITCODE -ne 0) { throw 'The Zig library build failed.' }

    & $toolchain.Hbmk2 -gh -n2 -w3 -es2 (Join-Path $projectRoot 'addons/examples/hbbridgeaddons.hb') "-o$addonPath"
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile the examples addon bundle.' }
    $artifactBytes = (Get-Item -LiteralPath $addonPath).Length
    $artifactHash = (Get-FileHash -LiteralPath $addonPath -Algorithm SHA256).Hash

    & $toolchain.Hbmk2 "-comp=$($toolchain.Compiler)" tests/probes/hbbridge.hrb.loader.benchmark.hbp `
        "-o$executable" "-workdir=$buildRoot"
    if ($LASTEXITCODE -ne 0) { throw 'The HRB loader probe build failed.' }

    $results = @(foreach ($round in 1..$Rounds) {
        $order = if ($round % 2) { @('catalog', 'file', 'memory', 'phases') } else { @('catalog', 'memory', 'file', 'phases') }
        $trials = [ordered]@{}
        foreach ($mode in $order) {
            $trials[$mode] = Invoke-LoaderProbe -Executable $executable -Mode $mode -Round $round
        }
        [ordered]@{ round = $round; order = $order; trials = $trials }
    })
} finally {
    Pop-Location
    Exit-HBBridgeToolchain -PreviousEnvironment $previousEnvironment
}

$medians = [ordered]@{}
foreach ($mode in @('catalog', 'file', 'memory', 'phases')) {
    $medians[$mode] = [ordered]@{
        firstUs = Get-Median -Values @($results | ForEach-Object { $_.trials[$mode].firstUs })
        metrics = [ordered]@{}
    }
    foreach ($name in $results[0].trials[$mode].metrics.Keys) {
        $modeMetrics = foreach ($roundResult in $results) { $roundResult.trials[$mode].metrics[$name] }
        $medians[$mode].metrics[$name] = [ordered]@{
            firstUs = Get-Median -Values @($modeMetrics.firstUs)
            p50Us = Get-Median -Values @($modeMetrics.p50Us)
            p95Us = Get-Median -Values @($modeMetrics.p95Us)
        }
    }
}

$comparisons = [ordered]@{}
foreach ($pair in @(@('fileMinusMemory', 'file', 'memory'), @('catalogMinusFile', 'catalog', 'file'))) {
    $key, $left, $right = $pair
    $differences = foreach ($roundResult in $results) {
        $leftTotal = $roundResult.trials[$left].metrics.total
        $rightTotal = $roundResult.trials[$right].metrics.total
        [ordered]@{
            round = $roundResult.round
            p50Us = $leftTotal.p50Us - $rightTotal.p50Us
            p95Us = $leftTotal.p95Us - $rightTotal.p95Us
        }
    }
    $comparisons[$key] = [ordered]@{
        pairedP50Us = Get-Median -Values @($differences.p50Us)
        pairedP95Us = Get-Median -Values @($differences.p95Us)
        byRound = @($differences)
    }
}

$report = [ordered]@{
    schemaVersion = 1
    platform = [Runtime.InteropServices.RuntimeInformation]::OSDescription
    architecture = [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString()
    rounds = $Rounds
    warmupIterations = $Warmup
    measuredIterations = $Measured
    artifact = [ordered]@{ path = 'addons/hbbridgeaddons.hrb'; bytes = $artifactBytes; sha256 = $artifactHash }
    statisticsScope = 'Medians of per-process results and of paired within-round differences. First calls are measured before warmup.'
    medians = $medians
    comparisons = $comparisons
    results = $results
}
$reportPath = Join-Path $runRoot 'result.json'
[IO.File]::WriteAllText($reportPath, ($report | ConvertTo-Json -Depth 12))

Write-Host "HRB loader benchmark ($Rounds rounds, $Warmup warmup and $Measured measured calls per process)"
foreach ($mode in $medians.Keys) {
    $summary = $medians[$mode]
    Write-Host ('  {0,-8} first {1:F3} us, p50 {2:F3} us, p95 {3:F3} us' -f
        $mode, $summary.firstUs, $summary.metrics.total.p50Us, $summary.metrics.total.p95Us)
}
foreach ($key in $comparisons.Keys) {
    $difference = $comparisons[$key]
    Write-Host ('  {0} paired p50 {1:+0.000;-0.000;0.000} us, paired p95 {2:+0.000;-0.000;0.000} us' -f
        $key, $difference.pairedP50Us, $difference.pairedP95Us)
}
Write-Host "HRB loader benchmark report: $reportPath"
