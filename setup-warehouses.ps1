$ErrorActionPreference = "Stop"

# One-time initialization of local Lakekeeper and its three Iceberg warehouses.
$bootstrap = @{
    "accept-terms-of-use" = $true
} | ConvertTo-Json

try {
    Invoke-RestMethod -Method Post `
        -Uri "http://localhost:8181/management/v1/bootstrap" `
        -ContentType "application/json" -Body $bootstrap | Out-Null
} catch {
    # Lakekeeper returns an error if it was bootstrapped earlier; continue to
    # warehouse creation, where duplicate names can be checked in the UI.
    Write-Host "Bootstrap may already have been completed."
}

foreach ($name in @("bronze", "silver", "gold")) {
    $warehouse = @{
        "warehouse-name" = $name
        "project-id" = "00000000-0000-0000-0000-000000000000"
        "storage-profile" = @{
            type = "s3"
            bucket = $name
            "key-prefix" = ""
            endpoint = "http://host.docker.internal:9000"
            region = "us-east-1"
            "path-style-access" = $true
            flavor = "s3-compat"
            "sts-enabled" = $false
        }
        "storage-credential" = @{
            type = "s3"
            "credential-type" = "access-key"
            "access-key-id" = "minioadmin"
            "secret-access-key" = "minioadmin"
        }
    } | ConvertTo-Json -Depth 8

    try {
        $result = Invoke-RestMethod -Method Post `
            -Uri "http://localhost:8181/management/v1/warehouse" `
            -ContentType "application/json" -Body $warehouse
        Write-Host "$name warehouse: $($result.status)"
    } catch {
        Write-Host "$name warehouse was not created: $($_.Exception.Message)"
        Write-Host "If it already exists, this is expected; check Lakekeeper UI."
    }
}
