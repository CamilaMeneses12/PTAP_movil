# Crea la base "ptap" en el PostgreSQL local para verla en pgAdmin.
# Uso:  .\crear_bd_local.ps1            (la crea si no existe)
#       .\crear_bd_local.ps1 -Recrear   (la borra y la vuelve a crear desde cero)
# psql pide la clave del usuario postgres (la que se puso al instalar PostgreSQL).
param([switch]$Recrear, [string]$Usuario = 'postgres', [int]$Puerto = 5432)

$psql = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\psql.exe' -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1
if (-not $psql) { Write-Error 'No se encontró psql.exe en C:\Program Files\PostgreSQL'; exit 1 }

$env:PGCLIENTENCODING = 'UTF8'
$sql = Join-Path $PSScriptRoot 'crear_bd_local.sql'
$previo = @()
if ($Recrear) { $previo = @('-c', 'drop database if exists ptap with (force)') }

& $psql.FullName -h localhost -p $Puerto -U $Usuario -d postgres -X -q @previo -f $sql
if ($LASTEXITCODE -ne 0) { Write-Error 'La carga se detuvo por un error (ver arriba).'; exit $LASTEXITCODE }
Write-Host "`nAbra pgAdmin > Servers > PostgreSQL 18 > Databases > ptap > Schemas > public > Tables."
