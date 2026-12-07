# Routing + penyimpanan keuangan keluarga

$script:FinancePath = $null

function Initialize-Finance {
    param([string]$DataDir)
    if (-not (Test-Path -LiteralPath $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
    $script:FinancePath = Join-Path $DataDir 'finance.json'
    if (-not (Test-Path -LiteralPath $script:FinancePath)) {
        [System.IO.File]::WriteAllText($script:FinancePath, '{"entries":[]}', (New-Object System.Text.UTF8Encoding($false)))
    }
}

function Get-FinanceEntries {
    try {
        $obj = Get-Content -LiteralPath $script:FinancePath -Raw -Encoding UTF8 | ConvertFrom-Json
        return @($obj.entries | Where-Object { $_ })
    } catch { return @() }
}

function Save-FinanceEntries {
    param($Entries)
    $obj = @{ entries = @($Entries | Where-Object { $_ }) }
    $json = $obj | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($script:FinancePath, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-LanIpAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $addr = Get-NetIPAddress -InterfaceIndex $route.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($addr -and $addr.IPAddress) { return $addr.IPAddress }
        }
    } catch { }
    return '127.0.0.1'
}

function Get-JsonBody {
    param($Request)
    $text = Read-BodyText -Request $Request
    if (-not $text.Trim()) { return $null }
    return ($text | ConvertFrom-Json)
}

function Get-MonthSummary {
    param([string]$Month)
    $entries = @(Get-FinanceEntries)
    if ($Month) { $entries = @($entries | Where-Object { ([string]$_.date).StartsWith($Month) }) }
    $income = 0.0
    $expense = 0.0
    $byCategory = @{}
    foreach ($e in $entries) {
        $amount = [double]$e.amount
        if ([string]$e.type -eq 'in') { $income += $amount } else { $expense += $amount }
        $cat = [string]$e.category
        if (-not $cat) { $cat = 'Lainnya' }
        if ([string]$e.type -ne 'in') {
            if (-not $byCategory.ContainsKey($cat)) { $byCategory[$cat] = 0.0 }
            $byCategory[$cat] += $amount
        }
    }
    $categories = @($byCategory.Keys | Sort-Object { $byCategory[$_] } -Descending | ForEach-Object {
        @{ category = $_; total = [math]::Round($byCategory[$_], 0) }
    })
    return @{
        month = $Month
        income = [math]::Round($income, 0)
        expense = [math]::Round($expense, 0)
        balance = [math]::Round($income - $expense, 0)
        count = $entries.Count
        categories = $categories
    }
}

function Invoke-FinanceRoute {
    param($Request, $Stream, [string]$Root, [int]$Port)

    $method = $Request.Method
    $path = $Request.Path

    try {
        if ($path -eq '/api/info') {
            Send-JsonResponse -Stream $Stream -Data @{ ip = Get-LanIpAddress; port = $Port; hostname = $env:COMPUTERNAME }
            return
        }

        if ($path -eq '/api/entries') {
            if ($method -eq 'GET') {
                $month = ''
                if ($Request.Query.ContainsKey('month')) { $month = [string]$Request.Query['month'] }
                $entries = @(Get-FinanceEntries)
                if ($month) { $entries = @($entries | Where-Object { ([string]$_.date).StartsWith($month) }) }
                $entries = @($entries | Sort-Object { [string]$_.date } -Descending)
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; entries = $entries }
                return
            }
            if ($method -eq 'POST') {
                $payload = Get-JsonBody -Request $Request
                $type = 'out'
                if ($payload -and $payload.type -eq 'in') { $type = 'in' }
                $amount = 0.0
                if ($payload -and $null -ne $payload.amount) { $amount = [double]$payload.amount }
                if ($amount -le 0) {
                    Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Nominal harus lebih dari 0' }
                    return
                }
                $date = (Get-Date).ToString('yyyy-MM-dd')
                if ($payload -and $payload.date) { $date = [string]$payload.date }
                $entry = @{
                    id       = [guid]::NewGuid().ToString('N').Substring(0, 10)
                    date     = $date
                    type     = $type
                    amount   = $amount
                    category = [string]$(if ($payload) { $payload.category })
                    note     = [string]$(if ($payload) { $payload.note })
                }
                $entries = @(Get-FinanceEntries) + [pscustomobject]$entry
                Save-FinanceEntries -Entries $entries
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; entry = $entry }
                return
            }
            if ($method -eq 'DELETE') {
                $id = ''
                if ($Request.Query.ContainsKey('id')) { $id = [string]$Request.Query['id'] }
                $entries = @(Get-FinanceEntries) | Where-Object { [string]$_.id -ne $id }
                Save-FinanceEntries -Entries $entries
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true }
                return
            }
            Send-JsonResponse -Stream $Stream -StatusCode 405 -Data @{ ok = $false; message = 'Method tidak didukung' }
            return
        }

        if ($path -eq '/api/summary') {
            $month = ''
            if ($Request.Query.ContainsKey('month')) { $month = [string]$Request.Query['month'] }
            Send-JsonResponse -Stream $Stream -Data (Get-MonthSummary -Month $month)
            return
        }

        # ---------- static ----------
        if ($path -eq '/') { $path = '/index.html' }
        if ($path -match '\.\.') {
            Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Path tidak valid' }
            return
        }
        $relative = $path.TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
        $full = Join-Path (Join-Path $Root 'public') $relative
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
            $mime = 'application/octet-stream'
            if ($script:MimeTypes.ContainsKey($ext)) { $mime = $script:MimeTypes[$ext] }
            Send-HttpResponse -Stream $Stream -StatusCode 200 -ContentType $mime -Body ([System.IO.File]::ReadAllBytes($full))
            return
        }
        Send-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
    } catch {
        try { Send-JsonResponse -Stream $Stream -StatusCode 500 -Data @{ ok = $false; message = $_.Exception.Message } } catch { }
    }
}
