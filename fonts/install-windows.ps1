[CmdletBinding()]
param(
    [ValidateSet('Install', 'Uninstall')][string]$Action = 'Install',
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Owner = 'manual'
)
$ErrorActionPreference = 'Stop'
$fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$stateDir = Join-Path $env:LOCALAPPDATA 'zsh-pro\fonts'
$owners = Join-Path $stateDir 'owners'
$sourceDir = Join-Path $PSScriptRoot 'JetBrainsMono'
$keyPath = 'Software\Microsoft\Windows NT\CurrentVersion\Fonts'

function Save-Record($Record, $Path) {
    $tmp = "$Path.new"
    $Record | Export-Clixml -LiteralPath $tmp
    if ([IO.File]::Exists($Path)) {
        [IO.File]::Replace($tmp, $Path, "$Path.previous")
    } else {
        [IO.File]::Move($tmp, $Path)
    }
}

# WSL distributions for the same Windows account share the font registrations.
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$mutex = [Threading.Mutex]::new($false, "Local\zsh-pro-fonts-$sid")
$locked = $false
$key = $null
try {
    try { $locked = $mutex.WaitOne(30000) }
    catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Another font operation is still running.' }
    $ownerFile = Join-Path $owners $Owner
    if ($Action -eq 'Install') {
        [IO.Directory]::CreateDirectory($owners) | Out-Null
        [IO.Directory]::CreateDirectory($fontDir) | Out-Null
        [IO.File]::WriteAllText($ownerFile, '')
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($keyPath)
    } else {
        if (![IO.File]::Exists($ownerFile)) { return }
        if (@(Get-ChildItem -LiteralPath $owners -File | Where-Object Name -ne $Owner).Count) {
            [IO.File]::Delete($ownerFile)
            return
        }
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($keyPath, $true)
    }

    foreach ($style in 'Regular', 'Bold', 'Italic', 'BoldItalic') {
        $file = "JetBrainsMonoNerdFontMono-$style.ttf"
        $source = Join-Path $sourceDir $file
        $dest = Join-Path $fontDir $file
        $name = "JetBrainsMono Nerd Font Mono $($style.Replace('BoldItalic', 'Bold Italic')) (TrueType)"
        $record = Join-Path $stateDir "$style.xml"
        $backup = Join-Path $stateDir "$style.original"
        $hash = $null
        if ([IO.File]::Exists($dest)) { $hash = (Get-FileHash -LiteralPath $dest).Hash }
        $value = $null
        if ($key) { $value = $key.GetValue($name, $null, 'DoNotExpandEnvironmentNames') }
        $saved = if ([IO.File]::Exists($record)) { Import-Clixml -LiteralPath $record }

        if ($Action -eq 'Install') {
            $newHash = (Get-FileHash -LiteralPath $source).Hash
            if (!$saved) {
                if ($hash) { [IO.File]::Copy($dest, $backup, $true) }
                $kind = $null
                if ($null -ne $value) { $kind = $key.GetValueKind($name).ToString() }
                $saved = @{ OriginalHash=$hash; OriginalValue=$value; Kind=$kind; InstalledHash=$hash; PendingHash=$null }
            }
            $owned = $hash -eq $saved.InstalledHash -or ($saved.PendingHash -and $hash -eq $saved.PendingHash)
            if ($owned) {
                $saved.PendingHash = $newHash
                Save-Record $saved $record
                if ($hash -ne $newHash) {
                    $tmp = "$dest.zsh-pro-new"
                    [IO.File]::Copy($source, $tmp, $true)
                    if ($hash) { [IO.File]::Replace($tmp, $dest, "$backup.previous") }
                    else { [IO.File]::Move($tmp, $dest) }
                }
                $saved.InstalledHash = $newHash
                $saved.PendingHash = $null
                Save-Record $saved $record
            }
            if ($value -eq $saved.OriginalValue -or $value -eq $dest) {
                $key.SetValue($name, $dest, 'String')
            }
        } elseif ($saved) {
            if ($hash -and ($hash -eq $saved.InstalledHash -or $hash -eq $saved.PendingHash)) {
                if ($saved.OriginalHash) {
                    if ((Get-FileHash -LiteralPath $backup).Hash -ne $saved.OriginalHash) {
                        throw "Invalid font backup: $backup"
                    }
                    [IO.File]::Copy($backup, $dest, $true)
                } else { [IO.File]::Delete($dest) }
            }
            if ($key -and $value -eq $dest) {
                if ($saved.Kind) {
                    $kind = [Microsoft.Win32.RegistryValueKind]([string]$saved.Kind)
                    $key.SetValue($name, $saved.OriginalValue, $kind)
                }
                else { $key.DeleteValue($name, $false) }
            }
            [IO.File]::Delete($record)
            foreach ($old in $backup, "$backup.previous", "$record.previous") { [IO.File]::Delete($old) }
        }
    }
    if ($Action -eq 'Uninstall') { [IO.File]::Delete($ownerFile) }
} finally {
    if ($key) { $key.Dispose() }
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
