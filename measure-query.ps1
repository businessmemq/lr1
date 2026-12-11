param(
    [string]$SqlFile = ".\sql\q16_benchmark.sql",
    [int]$Runs = 5
)

$ErrorActionPreference = "Stop"
$sql = (Get-Content -Raw -LiteralPath $SqlFile).Trim().TrimEnd(";")
$headers = @{
    "X-Trino-User" = "trino"
    "X-Trino-Catalog" = "bronze"
    "X-Trino-Schema" = "lakehouse"
}

# First run is treated as warm-up and excluded from the reported median.
$durations = @()
for ($i = 0; $i -lt ($Runs + 1); $i++) {
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    $response = Invoke-RestMethod -Method Post `
        -Uri "http://localhost:8080/v1/statement" `
        -Headers $headers -ContentType "text/plain" -Body $sql

    while ($response.nextUri) {
        $response = Invoke-RestMethod -Method Get `
            -Uri $response.nextUri -Headers $headers
    }

    $timer.Stop()
    if ($response.error) {
        throw "Trino query failed: $($response.error.message)"
    }
    if ($i -gt 0) {
        $durations += $timer.Elapsed.TotalSeconds
    }
    $serverSeconds = [double]$response.stats.wallTimeMillis / 1000
    Write-Host ("Run {0}: client {1:N3} s; Trino {2:N3} s" -f `
        ($i + 1), $timer.Elapsed.TotalSeconds, $serverSeconds)
}

$sorted = @($durations | Sort-Object)
$middle = [int][Math]::Floor($sorted.Count / 2)
if ($sorted.Count % 2 -eq 1) {
    $median = $sorted[$middle]
} else {
    $median = ($sorted[$middle - 1] + $sorted[$middle]) / 2
}
Write-Host ("Median excluding warm-up: {0:N3} s" -f $median)
