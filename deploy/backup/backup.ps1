param([string]$DbUser = "awg_mfi", [string]$DbName = "awg_mfi")
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$file = Join-Path $PSScriptRoot "awg_mfi_$stamp.sql"
docker exec awg-mfi-postgres pg_dump -U $DbUser $DbName > $file
Write-Host "Backup written to $file"
