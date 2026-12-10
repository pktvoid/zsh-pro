# Register bundled terminal fonts for the Windows user running WSL.
$ErrorActionPreference = 'Stop'
$fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$sourceDir = Join-Path $PSScriptRoot 'JetBrainsMono'
$fontKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
[IO.Directory]::CreateDirectory($fontDir) | Out-Null
if (!(Test-Path -LiteralPath $fontKey)) { New-Item -Path $fontKey -Force | Out-Null }

foreach ($style in 'Regular', 'Bold', 'Italic', 'BoldItalic') {
    $fileName = "JetBrainsMonoNerdFontMono-$style.ttf"
    $source = Join-Path $sourceDir $fileName
    $destination = Join-Path $fontDir $fileName
    if (!(Test-Path -LiteralPath $destination) -or
        (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {
        Copy-Item -LiteralPath $source -Destination $destination -Force
    }
    $displayStyle = $style.Replace('BoldItalic', 'Bold Italic')
    New-ItemProperty -LiteralPath $fontKey -Name "JetBrainsMono Nerd Font Mono $displayStyle (TrueType)" -Value $destination -PropertyType String -Force | Out-Null
}
