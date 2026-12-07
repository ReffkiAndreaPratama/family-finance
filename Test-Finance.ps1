$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSCommandPath

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('family_finance_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
Copy-Item (Join-Path $Root 'Start-Finance.ps1') $tmp
Copy-Item (Join-Path $Root 'server') $tmp -Recurse
Copy-Item (Join-Path $Root 'public') $tmp -Recurse

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
$listener.Stop()

$base = "http://127.0.0.1:$port"
$proc = Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $tmp 'Start-Finance.ps1'), '-Port', $port, '-NoBrowser' -PassThru -WindowStyle Hidden

$script:Pass = 0
$script:Fail = 0
function Test-Item {
    param([string]$Name, [scriptblock]$Block)
    try {
        & $Block
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor Red
        $script:Fail++
    }
}

try {
    Write-Host ''
    Write-Host '  Family Finance - Self Test' -ForegroundColor Cyan
    Write-Host '  --------------------------' -ForegroundColor Cyan
    Write-Host ''

    $ready = $false
    for ($i = 0; $i -lt 40; $i++) {
        try { Invoke-WebRequest "$base/api/info" -UseBasicParsing -TimeoutSec 2 | Out-Null; $ready = $true; break } catch { Start-Sleep -Milliseconds 250 }
    }
    if (-not $ready) { throw "Server tidak merespons di port $port." }

    Test-Item 'GET /api/info mengembalikan port' {
        $info = Invoke-RestMethod "$base/api/info"
        if ([int]$info.port -ne $port) { throw "port: $($info.port)" }
    }

    Test-Item 'daftar entri awalnya kosong' {
        $res = Invoke-RestMethod "$base/api/entries"
        if (-not $res.ok) { throw 'ok bukan true' }
        if (@($res.entries).Count -ne 0) { throw "harusnya 0 entri, dapat $(@($res.entries).Count)" }
    }

    $outId = $null
    Test-Item 'POST entri pengeluaran tersimpan' {
        $body = '{"type":"out","amount":15000,"category":"Makan","note":"bakso"}'
        $res = Invoke-RestMethod "$base/api/entries" -Method Post -Body $body -ContentType 'application/json'
        if (-not $res.ok) { throw 'ok bukan true' }
        if ([double]$res.entry.amount -ne 15000) { throw "nominal: $($res.entry.amount)" }
        $script:outId = [string]$res.entry.id
        if (-not $script:outId) { throw 'id kosong' }
    }

    Test-Item 'POST entri pemasukan tersimpan' {
        $body = '{"type":"in","amount":50000,"category":"Gaji"}'
        Invoke-RestMethod "$base/api/entries" -Method Post -Body $body -ContentType 'application/json' | Out-Null
    }

    Test-Item 'ringkasan menghitung pemasukan, pengeluaran, saldo' {
        $s = Invoke-RestMethod "$base/api/summary"
        if ([double]$s.income -ne 50000) { throw "income: $($s.income)" }
        if ([double]$s.expense -ne 15000) { throw "expense: $($s.expense)" }
        if ([double]$s.balance -ne 35000) { throw "balance: $($s.balance)" }
        if ([int]$s.count -ne 2) { throw "count: $($s.count)" }
        if (@($s.categories)[0].category -ne 'Makan') { throw "kategori: $(@($s.categories)[0].category)" }
    }

    Test-Item 'nominal 0 ditolak (400)' {
        try {
            Invoke-WebRequest "$base/api/entries" -Method Post -Body '{"type":"out","amount":0}' -ContentType 'application/json' -UseBasicParsing | Out-Null
            throw 'nominal 0 diterima'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 400)) { throw }
        }
    }

    Test-Item 'DELETE menghapus entri' {
        Invoke-RestMethod "$base/api/entries?id=$script:outId" -Method Delete | Out-Null
        $res = Invoke-RestMethod "$base/api/entries"
        if (@($res.entries).Count -ne 1) { throw "sisa: $(@($res.entries).Count)" }
    }

    Test-Item 'halaman utama tersedia' {
        $html = (Invoke-WebRequest "$base/" -UseBasicParsing).Content
        if ($html -notmatch 'Keuangan') { throw 'index.html tidak berisi Keuangan' }
    }
} finally {
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "  Hasil: $($script:Pass) lulus, $($script:Fail) gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
}

if ($script:Fail -gt 0) { exit 1 }
