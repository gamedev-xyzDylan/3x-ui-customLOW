$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$wsl = Join-Path $env:SystemRoot 'System32\wsl.exe'
if (!(Test-Path -LiteralPath $wsl -PathType Leaf)) {
    throw 'wsl.exe was not found. See docs/development/testing.md.'
}

$env:WSL_UTF8 = '1'
$PSNativeCommandUseErrorActionPreference = $false
$ErrorActionPreference = 'Continue'
$readyPrefix = 'XUI_WSL_ACCEPTANCE_READY '

& $wsl -d Ubuntu-24.04 -u xui-verify --cd $repo --exec /bin/bash scripts/start-wsl-acceptance.sh 2>&1 |
    ForEach-Object {
        $line = [string]$_
        if (!$line.StartsWith($readyPrefix, [StringComparison]::Ordinal)) {
            Write-Host $line
        } else {
            $url = $null
            if ([uri]::TryCreate($line.Substring($readyPrefix.Length), [UriKind]::Absolute, [ref]$url) -and
                $url.Scheme -in @('http', 'https') -and $url.Host -eq '127.0.0.1' -and !$url.UserInfo) {
                Write-Host "Panel URL: $($url.AbsoluteUri)"
                try {
                    Start-Process -FilePath $url.AbsoluteUri -ErrorAction Stop
                } catch {
                    Write-Warning 'Could not open the browser. Open the panel URL above.'
                }
            } else {
                Write-Warning 'The WSL launcher returned an invalid panel URL.'
            }
        }
    }
exit $LASTEXITCODE
