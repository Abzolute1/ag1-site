# Download AG1 Sharp 0.1.3. Review and open the verified file yourself.
& {
    $ErrorActionPreference = 'Stop'
    $url = 'https://github.com/Abzolute1/AG1-Sharp/releases/download/v0.1.3/AG1Sharp-Setup.exe'
    $expected = '797cf689184bc0b7eb8005da7605ce17d4c00b1076aefb46cf698da3f60969f5'
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('AG1Sharp-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $folder
    $download = Join-Path $folder 'installer.partial'
    $verified = Join-Path $folder 'AG1Sharp-Setup.exe'
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $download
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $expected) {
            throw 'The installer failed its SHA-256 check. Download stopped.'
        }
        [IO.File]::Move($download, $verified)
        Write-Output "SHA-256 matched. Open this unsigned installer to continue."
        Write-Output $verified
    } finally {
        if ([IO.File]::Exists($download)) { [IO.File]::Delete($download) }
    }
}
