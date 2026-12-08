$ErrorActionPreference = 'Stop'

function Assert-LocalPortAvailable([int]$Port) {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
    try {
        $listener.ExclusiveAddressUse = $true
        $listener.Start()
    } catch {
        throw "Local port $Port is unavailable. Stop the process using it and try again."
    } finally {
        $listener.Stop()
    }
}

$projectDir = Split-Path -Parent $PSScriptRoot
$runDir = Join-Path $projectDir '.cache\windows-acceptance'
$appDir = Join-Path $runDir '3x-ui-custom'
$exe = Join-Path $appDir '3x-ui.exe'
$binDir = Join-Path $appDir 'bin'
$dataDir = Join-Path $appDir 'data'
$database = Join-Path $dataDir 'x-ui.db'
$sqlite = (Get-Command sqlite3.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (!$sqlite) {
    throw 'sqlite3.exe was not found on PATH. Install the SQLite command-line tools and add them to PATH.'
}

New-Item -ItemType Directory -Path $runDir -Force | Out-Null
try {
    $runLock = [IO.File]::Open((Join-Path $runDir 'launcher.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
} catch [IO.IOException] {
    throw 'Could not lock the acceptance directory. If the launcher is already running, use its window.'
}

$browserLauncher = $null
try {
    if (!(Test-Path -LiteralPath $exe) -or !(Test-Path -LiteralPath (Join-Path $binDir 'xray-windows-amd64.exe'))) {
        $zip = Join-Path $projectDir '.cache\windows-acceptance-package\3x-ui-custom-v3.12.0-windows-amd64-validation.zip'
        if (!(Test-Path -LiteralPath $zip) -or !(Test-Path -LiteralPath "$zip.sha256")) {
            throw "The Windows validation package or its SHA-256 file is missing from $([IO.Path]::GetDirectoryName($zip))."
        }
        $expectedHash = (Get-Content -LiteralPath "$zip.sha256" -TotalCount 1) -split '\s+' | Select-Object -First 1
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $expectedHash) {
            throw 'The Windows validation package failed SHA-256 verification.'
        }
        Expand-Archive -LiteralPath $zip -DestinationPath $runDir -Force
    }

    Set-Location -LiteralPath $appDir
    $env:XUI_DB_TYPE = 'sqlite'
    $env:XUI_DB_FOLDER = $dataDir
    $env:XUI_BIN_FOLDER = $binDir
    $firstRun = !(Test-Path -LiteralPath $database)
    $configDb = $database

    if ($firstRun) {
        # Prepare the database separately so an interrupted setup can be retried.
        $initDir = Join-Path $runDir 'database-init'
        New-Item -ItemType Directory -Path $dataDir, $initDir -Force | Out-Null
        $env:XUI_DB_FOLDER = $initDir
        $configDb = Join-Path $initDir 'x-ui.db'
        & $exe setting -listenIP 127.0.0.1 -port 32053 -webBasePath /acceptance/
        if ($LASTEXITCODE -ne 0) { throw 'Could not initialize the acceptance database.' }

        $sql = @'
BEGIN;
DELETE FROM settings WHERE key IN ('subListen', 'subPort');
INSERT INTO settings (key, value) VALUES ('subListen', '127.0.0.1'), ('subPort', '32996');
COMMIT;
PRAGMA wal_checkpoint(TRUNCATE);
'@
        & $sqlite -bail $configDb $sql | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Could not configure the subscription listener.' }
    }

    $query = "SELECT key, value FROM settings WHERE key IN ('webListen', 'webPort', 'webBasePath', 'webCertFile', 'webKeyFile', 'subEnable', 'subListen', 'subPort') ORDER BY id;"
    $result = & $sqlite -readonly -json $configDb $query
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the acceptance listener settings.' }
    $settings = @{}
    foreach ($row in (ConvertFrom-Json -InputObject ($result -join "`n"))) {
        $settings[$row.key] = $row.value
    }

    $subEnabled = $settings.subEnable -ne 'false'
    if ($settings.webListen -ne '127.0.0.1' -or ($subEnabled -and $settings.subListen -ne '127.0.0.1')) {
        throw 'The acceptance database must use 127.0.0.1 for the panel and any active subscription listener.'
    }
    $panelPort = [int]$settings.webPort
    $subPort = [int]$settings.subPort
    if ($panelPort -lt 1 -or $panelPort -gt 65535 -or
        ($subEnabled -and ($subPort -lt 1 -or $subPort -gt 65535 -or $subPort -eq $panelPort))) {
        throw 'The acceptance database must use valid, distinct listener ports.'
    }
    Assert-LocalPortAvailable $panelPort
    if ($subEnabled) { Assert-LocalPortAvailable $subPort }

    if ($firstRun) {
        Move-Item -LiteralPath $configDb -Destination $database
        $env:XUI_DB_FOLDER = $dataDir
    }
    $env:XUI_PORT = [string]$panelPort
    $scheme = if ($settings.webCertFile -and $settings.webKeyFile) { 'https' } else { 'http' }
    $panelUrl = [UriBuilder]::new($scheme, '127.0.0.1', $panelPort, $settings.webBasePath).Uri.AbsoluteUri

    Write-Host "Panel URL: $panelUrl"
    Write-Host 'Save the generated credentials on first launch. Press Ctrl+C to stop the panel.'
    $openBrowser = {
        param($Url, $Port, $StartupLock)

        $deadline = (Get-Date).AddSeconds(45)
        while ((Get-Date) -lt $deadline) {
            $client = [Net.Sockets.TcpClient]::new()
            try {
                $client.Connect([Net.IPAddress]::Loopback, $Port)
            } catch [Net.Sockets.SocketException] {
                Start-Sleep -Milliseconds 300
            } finally {
                $ready = $client.Connected
                $client.Dispose()
            }
            if ($ready) {
                # Once the listener is up, the port check guards subsequent launches.
                $StartupLock.Dispose()
                Start-Process -FilePath $Url
                return
            }
        }
    }
    $browserLauncher = [PowerShell]::Create()
    $null = $browserLauncher.AddScript($openBrowser.ToString()).AddArgument($panelUrl).AddArgument($panelPort).AddArgument($runLock)
    $null = $browserLauncher.BeginInvoke()

    & $exe run
    if ($LASTEXITCODE -ne 0) { throw "The panel process exited with code $LASTEXITCODE." }
} finally {
    $runLock.Dispose()
    if ($browserLauncher) { $browserLauncher.Dispose() }
}
