#Requires -Version 7.2
<#
.SYNOPSIS
Check the site against a downloaded GitHub release. Add -Update to change all pins together.
.EXAMPLE
./.github/Sync-Release.ps1 -Version 0.1.3 -Distribution ./release-files -Update
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
    [Parameter(Mandatory)][string]$Distribution,
    [switch]$Update
)

$ErrorActionPreference = 'Stop'
$site = Split-Path $PSScriptRoot
$index = Join-Path $site 'index.html'
$scriptFile = Join-Path $site 'install.ps1'
$page = [IO.File]::ReadAllText($index).ReplaceLineEndings([char]10)
$commands = [IO.File]::ReadAllText($scriptFile).ReplaceLineEndings([char]10).Trim()
$zipName = "AG1Sharp-$Version-win-x64.zip"
$setup = 'AG1Sharp-Setup.exe'
$checksums = @(Get-Content -LiteralPath (Join-Path $Distribution 'SHA256SUMS.txt'))
$expected = @($setup, $zipName)
if ($Version -eq '0.1.0') {
    # The first public release lists only the ZIP in SHA256SUMS.txt. The installer digest was
    # verified separately against GitHub's release asset metadata and a fresh download.
    $firstZip = 'e4629d4fabe50562546e8808ec86b85026bc672291e93b3984d6562c1038e667'
    $firstSetup = 'cad22e02b84f193050a17a44dbf958d5d804b771c1244d8f96ea46ab2eb42a42'
    if ($checksums -cnotcontains "$firstZip  $zipName") { throw 'Unexpected original ZIP checksum.' }
    if ($checksums.Count -eq 1) { $checksums += "$firstSetup  $setup" }
    if ($checksums -cnotcontains "$firstSetup  $setup") { throw 'Unexpected original installer checksum.' }
} else {
    $expected += 'bom.json'
}
if ($checksums.Count -ne $expected.Count) { throw 'Unexpected number of release checksums.' }
foreach ($name in $expected) {
    $file = Get-Item -LiteralPath (Join-Path $Distribution $name)
    $sha = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($checksums -cnotcontains "$sha  $name") { throw "Release checksum mismatch for $name." }
    if ($name -eq $setup) {
        if ($IsWindows -and ($file.VersionInfo.ProductName -cne 'AG1 Sharp' -or
                ($file.VersionInfo.ProductVersion -split '\+')[0] -cne $Version)) {
            throw 'Installer product or version differs from the selected release.'
        }
        $digest = $sha
        $bytes = $file.Length
    }
}

$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath (Join-Path $Distribution $zipName)).Path)
try {
    if (@($archive.Entries | Where-Object FullName -CEQ 'ag1s-setup.exe').Count -ne 1) { throw 'Expected a single setup application in the ZIP root.' }
    $deps = @($archive.Entries | Where-Object FullName -CEQ 'ag1s-setup.deps.json')
    if ($deps.Count -ne 1 -or $deps[0].Length -gt 1MB) { throw 'Expected the setup dependency list in the ZIP root.' }
    $reader = [IO.StreamReader]::new($deps[0].Open())
    try {
        $libraries = ($reader.ReadToEnd() | ConvertFrom-Json -AsHashtable).libraries
        if (!$libraries -or $libraries.Keys -cnotcontains "ag1s-setup/$Version") { throw 'ZIP version mismatch.' }
    } finally {
        $reader.Dispose()
    }
    $size = ($archive.Entries | Measure-Object Length -Sum).Sum
} finally {
    $archive.Dispose()
}

function Read-Pin([string]$Text, [string]$Pattern) {
    $found = [regex]::Matches($Text, $Pattern)
    if ($found.Count -ne 1) { throw "Expected exactly one match for $Pattern." }
    $found[0].Groups[1].Value
}

$old = Read-Pin $commands '/releases/download/v(\d+\.\d+\.\d+)/AG1Sharp-Setup\.exe'
$oldHash = Read-Pin $commands '\$expected = ''([a-f0-9]{64})'''
$displayed = Read-Pin $page '(?s)<code id="commands">(.*?)</code>'
if ([Net.WebUtility]::HtmlDecode($displayed) -cne $commands) { throw 'The displayed commands differ from install.ps1.' }
if ((Read-Pin $page 'id="digest" data-bytes="\d+">([a-f0-9]{64})<') -cne $oldHash) { throw 'The existing SHA-256 pins disagree.' }

$megabytes = [math]::Round($bytes / 1e6)
$disk = 10 * [math]::Round($size / 1e7)
$next = $page.Replace($old, $Version).Replace($oldHash, $digest)
$scriptNext = $commands.Replace($old, $Version).Replace($oldHash, $digest)
$next = $next -creplace 'data-bytes="\d+"', ('data-bytes="' + $bytes + '"')
$next = $next -creplace 'AG1Sharp-Setup\.exe &middot; \d+ MB', "AG1Sharp-Setup.exe &middot; $megabytes MB"
$next = $next -creplace 'About \d+&nbsp;MB installed', "About $disk&nbsp;MB installed"
$repo = 'https://github.com/Abzolute1/AG1-Sharp'
foreach ($text in @(
    "href=""$repo/releases/download/v$Version/$setup""",
    "href=""$repo/releases/download/v$Version/SHA256SUMS.txt""",
    "href=""$repo/releases/tag/v$Version""",
    "href=""$repo/blob/v$Version/docs/user-guide.md""",
    "href=""$repo/blob/v$Version/global.json""",
    "href=""$repo/tree/v$Version""",
    "<strong>AG1 Sharp $Version for Windows 11</strong>",
    "site.css?v=$Version", "site.js?v=$Version", "install.ps1?v=$Version",
    "Download and verify $Version", "Get the source for v$Version",
    "Version $Version &middot; MIT licence",
    "href=""$repo/blob/v$Version/README.md#install""",
    "git clone --branch v$Version --single-branch --depth 1 $repo.git",
    "data-bytes=""$bytes"">$digest</code>",
    "AG1Sharp-Setup.exe &middot; $megabytes MB", "About $disk&nbsp;MB installed"
)) {
    if (!$next.Contains($text)) { throw "Missing release link or size $text." }
}
foreach ($link in [regex]::Matches($next, 'AG1-Sharp/(?:releases/(?:tag|download)|tree|blob)/([^/"\s]+)')) {
    if ($link.Groups[1].Value -cne "v$Version") { throw 'Mixed release links.' }
}
foreach ($pin in [regex]::Matches($next, '(?<![0-9.])[0-9]+\.[0-9]+\.[0-9]+(?![0-9])')) {
    if ($pin.Value -cne $Version) { throw 'Mixed version labels.' }
}
if ((Read-Pin $scriptNext '\$url = ''([^'']+)''') -cne "$repo/releases/download/v$Version/$setup") { throw 'Unexpected PowerShell download location.' }
if ($next -cne $page -or $scriptNext -cne $commands) {
    if (!$Update) { throw "The site does not match $Version. Check the assets before running with -Update." }
    [IO.File]::WriteAllText($index, $next)
    [IO.File]::WriteAllText($scriptFile, $scriptNext + [char]10)
}
"Verified AG1 Sharp $Version, $bytes bytes, SHA-256 $digest."
