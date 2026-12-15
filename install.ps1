# AG1 Sharp: downloads the installer from the latest GitHub release and starts it.
# Usage, in PowerShell:  irm https://znapfile.com/install.ps1 | iex
$ErrorActionPreference = 'Stop'
$url  = 'https://github.com/Abzolute1/AG1-Sharp/releases/latest/download/AG1Sharp-Setup.exe'
$file = Join-Path $env:TEMP 'AG1Sharp-Setup.exe'
Write-Host 'Downloading AG1 Sharp setup (about 110 MB)...'
curl.exe --location --fail --progress-bar --output $file $url
if ($LASTEXITCODE -ne 0) { throw 'The download failed. Nothing was installed.' }
Write-Host 'Starting setup. It installs nothing until you choose to.'
Start-Process -FilePath $file
