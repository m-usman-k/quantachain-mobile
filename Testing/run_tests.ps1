param(
    [Parameter(Position = 0)]
    [ValidateSet('unit', 'functional', 'rules', 'integration', 'automated', '30', 'all')]
    [string]$Suite = '30'
)

$ErrorActionPreference = 'Stop'

$suiteConfig = switch ($Suite) {
    'unit' {
        @{
            Title   = 'QuantaChain Mobile - Unit Testing (30% Modules)'
            Targets = @('Testing/unit test/30_percent')
        }
    }
    'functional' {
        @{
            Title   = 'QuantaChain Mobile - Functional Testing (30% Modules)'
            Targets = @('Testing/functional test/30_percent')
        }
    }
    'rules' {
        @{
            Title   = 'QuantaChain Mobile - Business Rules Testing (30% Modules)'
            Targets = @(
                'Testing/unit test/30_percent/trading_execution_unit_test.dart',
                'Testing/functional test/30_percent/trading_execution_functional_test.dart',
                'Testing/functional test/30_percent/admin_monitoring_functional_test.dart'
            )
        }
    }
    'integration' {
        @{
            Title   = 'QuantaChain Mobile - Integration Testing (30% Modules)'
            Targets = @('Testing/integration test/30_percent')
        }
    }
    'automated' {
        @{
            Title   = 'QuantaChain Mobile - Automated Testing (30% Modules)'
            Targets = @('Testing/automated testing/30_percent')
        }
    }
    '30' {
        @{
            Title   = 'QuantaChain Mobile - All 30% Implementation Suites'
            Targets = @(
                'Testing/unit test/30_percent',
                'Testing/functional test/30_percent',
                'Testing/integration test/30_percent',
                'Testing/automated testing/30_percent'
            )
        }
    }
    'all' {
        @{
            Title   = 'QuantaChain Mobile - Complete Chapter 5 Testing Suite'
            Targets = @('Testing')
        }
    }
}

$title = $suiteConfig.Title
$targets = $suiteConfig.Targets
$line = ('=' * 74)

Write-Host ''
Write-Host $line -ForegroundColor Cyan
Write-Host "  $title" -ForegroundColor Cyan
Write-Host "  Suite: $Suite | Command: flutter test $($targets -join ' ')" -ForegroundColor DarkGray
Write-Host $line -ForegroundColor Cyan
Write-Host ''

$tests = @{}
$starts = @{}
$passed = 0
$failed = 0
$skipped = 0
$sw = [System.Diagnostics.Stopwatch]::StartNew()

& flutter test --machine @targets 2>&1 | ForEach-Object {
    $raw = $_.ToString()
    if (-not $raw.StartsWith('{')) { return }
    try {
        $ev = $raw | ConvertFrom-Json
    } catch {
        return
    }

    if ($ev.type -eq 'testStart' -and $null -ne $ev.test) {
        $id = [int]$ev.test.id
        $name = [string]$ev.test.name
        if ($name -notlike 'loading *') {
            $tests[$id] = $name
            $starts[$id] = [int]$ev.time
        }
    }
    elseif ($ev.type -eq 'testDone' -and $null -ne $ev.testID) {
        $id = [int]$ev.testID
        if (-not $tests.ContainsKey($id)) { return }
        if ($ev.hidden -eq $true) { return }

        $name = $tests[$id]
        $durMs = [int]$ev.time - [int]$starts[$id]
        if ($durMs -lt 0) { $durMs = 0 }

        if ($ev.skipped -eq $true) {
            $skipped++
            Write-Host '  [SKIP] ' -NoNewline -ForegroundColor Yellow
            Write-Host "$name " -NoNewline -ForegroundColor Gray
            Write-Host "(${durMs}ms)" -ForegroundColor DarkGray
        }
        elseif ($ev.result -eq 'success') {
            $passed++
            Write-Host '  [PASS] ' -NoNewline -ForegroundColor Green
            Write-Host "$name " -NoNewline -ForegroundColor White
            Write-Host "(${durMs}ms)" -ForegroundColor DarkGray
        }
        else {
            $failed++
            Write-Host '  [FAIL] ' -NoNewline -ForegroundColor Red
            Write-Host "$name " -NoNewline -ForegroundColor Red
            Write-Host "(${durMs}ms)" -ForegroundColor DarkGray
        }
    }
    elseif ($ev.type -eq 'error' -and $null -ne $ev.error) {
        Write-Host "         Error: $($ev.error)" -ForegroundColor Red
    }
}

$sw.Stop()
$total = $passed + $failed + $skipped
$elapsed = [math]::Round($sw.Elapsed.TotalSeconds, 2)

Write-Host ''
Write-Host $line -ForegroundColor Cyan
Write-Host ("  TEST SUMMARY  |  Total: {0}  |  Passed: {1}  |  Failed: {2}  |  Skipped: {3}  |  Time: {4}s" -f $total, $passed, $failed, $skipped, $elapsed) -ForegroundColor White
if ($failed -eq 0 -and $total -gt 0) {
    Write-Host '  RESULT        |  ALL TESTS PASSED' -ForegroundColor Green
    Write-Host $line -ForegroundColor Cyan
    Write-Host ''
    exit 0
}
else {
    Write-Host '  RESULT        |  TESTS FAILED' -ForegroundColor Red
    Write-Host $line -ForegroundColor Cyan
    Write-Host ''
    exit 1
}
