# Single-database backup for jewelryb2b.
#
# Run:   powershell -ExecutionPolicy Bypass -File backend\scripts\backup_db.ps1
# Keeps the newest 14 dumps in %TEMP%\jewelryb2b_backups (or -KeepTo override).
#
# Restore (destructive — only ever on a database you are willing to replace):
#   & "C:\Program Files\PostgreSQL\19\bin\pg_restore.exe" -h localhost -U jewelry -d jewelryb2b --clean --if-exists <file>

param(
    [string]$Host_ = 'localhost',
    [string]$Port = '5432',
    [string]$Database = 'jewelryb2b',
    [string]$User = 'jewelry',
    [string]$Password = 'jewelry',
    [string]$OutDir = (Join-Path $env:TEMP 'jewelryb2b_backups'),
    [int]$Keep = 14
)

$ErrorActionPreference = 'Stop'

$pgDump = 'C:\Program Files\PostgreSQL\19\bin\pg_dump.exe'
if (-not (Test-Path $pgDump)) {
    $cmd = Get-Command pg_dump.exe -ErrorAction SilentlyContinue
    if ($cmd) { $pgDump = $cmd.Source } else { throw 'pg_dump.exe not found.' }
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'
$outFile = Join-Path $OutDir "$Database`_$stamp.dump"

$env:PGPASSWORD = $Password
& $pgDump -h $Host_ -p $Port -U $User -d $Database -Fc -f $outFile
if ($LASTEXITCODE -ne 0) { throw "pg_dump failed with exit code $LASTEXITCODE" }

$size = (Get-Item $outFile).Length
Write-Output "Wrote $outFile ($size bytes)"

# Prune old dumps so the folder cannot grow without bound.
$old = Get-ChildItem -Path $OutDir -Filter "$Database`_*.dump" |
    Sort-Object LastWriteTime -Descending |
    Select-Object -Skip $Keep
foreach ($f in $old) {
    Remove-Item $f.FullName -Force
    Write-Output "Pruned $($f.Name)"
}
