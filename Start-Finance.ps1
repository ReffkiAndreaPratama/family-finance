param(
    [int]$Port = 8767,
    [switch]$NoBrowser,
    [switch]$FirewallRule
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Root 'server\HttpServer.ps1')
. (Join-Path $Root 'server\Routes.ps1')

Initialize-Finance -DataDir (Join-Path $Root 'data')

if ($FirewallRule) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) {
        netsh advfirewall firewall delete rule name="Family Finance" | Out-Null
        netsh advfirewall firewall add rule name="Family Finance" dir=in action=allow protocol=TCP localport=$Port | Out-Null
        Write-Host "Aturan firewall ditambahkan untuk port $Port." -ForegroundColor Green
    } else {
        Write-Warning 'Butuh Administrator untuk menambah aturan firewall.'
    }
}

$ip = Get-LanIpAddress
Write-Host ''
Write-Host '  Keuangan Keluarga' -ForegroundColor Cyan
Write-Host '  -----------------' -ForegroundColor Cyan
Write-Host "  HP : http://${ip}:$Port/" -ForegroundColor Yellow
Write-Host "  PC : http://localhost:$Port/" -ForegroundColor Yellow
Write-Host ''
if (-not $NoBrowser) { Start-Process "http://localhost:$Port/" }

try {
    Start-FinanceServer -Port $Port -Handler {
        param($req, $stream)
        Invoke-FinanceRoute -Request $req -Stream $stream -Root $Root -Port $Port
    }
} catch [System.Net.Sockets.SocketException] {
    Write-Host "Tidak bisa memakai port $Port. Coba -Port 8768." -ForegroundColor Red
} finally {
    Write-Host 'Server berhenti.' -ForegroundColor DarkGray
}
