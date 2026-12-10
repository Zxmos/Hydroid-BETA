$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$flutterApp = Join-Path $repoRoot "harvester_app"
$serverScript = Join-Path $PSScriptRoot "local_web_test_server.js"
$apiPort = 3000
$webPort = 5000
$apiLog = Join-Path $env:TEMP "hydroreap-local-web-api.log"
$apiErrorLog = Join-Path $env:TEMP "hydroreap-local-web-api-error.log"
$serverProcess = $null

function Test-LocalPortInUse([int]$Port) {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
    $started = $false
    try {
        $listener.Start()
        $started = $true
        return $false
    } catch {
        return $true
    } finally {
        if ($started) {
            $listener.Stop()
        }
    }
}

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    throw "Node.js 22+ is required. Install Node.js, then rerun this script."
}
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter is not on PATH. Configure Flutter, then rerun this script."
}
if (Test-LocalPortInUse $apiPort) {
    throw "Port $apiPort is already in use. Stop the other local service, then retry."
}
if (Test-LocalPortInUse $webPort) {
    throw "Port $webPort is already in use. Stop the other local service, then retry."
}

Push-Location $repoRoot
try {
    $serverProcess = Start-Process `
        -FilePath (Get-Command node).Source `
        -ArgumentList @($serverScript) `
        -WorkingDirectory $repoRoot `
        -WindowStyle Hidden `
        -PassThru `
        -RedirectStandardOutput $apiLog `
        -RedirectStandardError $apiErrorLog

    $apiReady = $false
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        if ($serverProcess.HasExited) {
            $details = if (Test-Path $apiErrorLog) { Get-Content $apiErrorLog -Raw } else { "" }
            throw "Local API exited during startup. $details"
        }
        try {
            $response = Invoke-WebRequest `
                -Uri "http://127.0.0.1:$apiPort/api/health" `
                -UseBasicParsing `
                -TimeoutSec 2
            if ($response.StatusCode -eq 200) {
                $apiReady = $true
                break
            }
        } catch {
            Start-Sleep -Milliseconds 500
        }
    }
    if (-not $apiReady) {
        throw "Local API did not become ready. See $apiErrorLog"
    }

    Write-Host "Local API: http://127.0.0.1:$apiPort"
    $localDataRoot = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { $env:TEMP }
    $credentialsPath = Join-Path $localDataRoot "HydroReap\local-web-test\local-test-credentials.json"
    $testCredentials = Get-Content -LiteralPath $credentialsPath -Raw | ConvertFrom-Json
    Write-Host "Test email: $($testCredentials.email)"
    Write-Host "Test password: $($testCredentials.password)"
    Write-Host "These generated credentials are stored only in your local test data directory."
    Write-Host "Starting Flutter web preview at http://127.0.0.1:$webPort"
    Write-Host "Use Ctrl+C in this window to stop the preview and local API."
    Write-Host "Sample QR sheet: http://127.0.0.1:$apiPort/qr/QR_Code_Sheet.html"

    Push-Location $flutterApp
    try {
        & flutter run `
            -d web-server `
            --web-hostname 127.0.0.1 `
            --web-port $webPort `
            --dart-define=API_BASE_URL=http://127.0.0.1:3000
        if ($LASTEXITCODE -ne 0) {
            throw "Flutter web server exited with code $LASTEXITCODE."
        }
    } finally {
        Pop-Location
    }
} finally {
    if ($serverProcess -and -not $serverProcess.HasExited) {
        Stop-Process -Id $serverProcess.Id -Force
    }
    Pop-Location
}
