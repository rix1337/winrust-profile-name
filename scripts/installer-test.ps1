# Runs Install.cmd the way a user does, on a throwaway Windows machine with WinRust. For CI only.
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'This is meant for CI.' }
New-Item -ItemType Directory -Force shots | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public static class K { [DllImport("user32")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e); [DllImport("user32")] public static extern bool SetProcessDPIAware(); [DllImport("user32", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowW(string c, string t); [DllImport("user32")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e); }'
[void][K]::SetProcessDPIAware()
function Shot($name) {
    $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $i = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    [System.Drawing.Graphics]::FromImage($i).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $i.Save("$pwd\shots\$name.png")
}
function Check($what, $ok) { if ($ok) { Write-Host "ok   $what" } else { Shot 'failed'; throw "FAILED: $what" } }
function Key($k) { [K]::keybd_event($k, 0, 0, [UIntPtr]::Zero); [K]::keybd_event($k, 0, 2, [UIntPtr]::Zero) }
function Setup($exe, $arguments, $seconds) { $p = Start-Process $exe $arguments -PassThru; [void]$p.Handle; if (-not $p.WaitForExit($seconds * 1000)) { Shot 'failed'; throw "FAILED: $arguments hangs" }; $p.ExitCode }
# where the blue Windows logo is on the bar: other buttons come and go beside it
function Logo {
    $i = New-Object System.Drawing.Bitmap 1024, 1
    [System.Drawing.Graphics]::FromImage($i).CopyFromScreen(0, 737, 0, 0, $i.Size)
    for ($x = 300; $x -lt 700; $x++) { $c = $i.GetPixel($x, 0); if ($c.R -lt 110 -and $c.G -gt 120 -and $c.G -lt 185 -and $c.B -gt 240) { return $x + 6 } }
    Shot 'failed'; throw 'FAILED: no Windows logo on the bar'
}
function Folders($when) {
    Write-Host "folder windows ${when}:"
    (New-Object -ComObject Shell.Application).Windows() | Group-Object LocationName | ForEach-Object { Write-Host "  $($_.Count) x $($_.Name)" }
    Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | ForEach-Object { Write-Host "  $($_.ProcessId) $($_.CreationDate) $($_.CommandLine)" }
}
function Look($name) {
    Start-Process $settings; Start-Sleep 5; Shot "$name-settings"; Get-Process rust-settings -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Process $explorer "`"$env:USERPROFILE\Documents`""; Start-Sleep 5; Shot "$name-explorer"; Get-Process rust-explorer -ErrorAction SilentlyContinue | Stop-Process -Force
    # the Windows logo on the WinRust bar; the key itself would open Windows' own Start menu here
    Start-Sleep 1; $x = Logo; [void][K]::SetCursorPos($x, 743); Start-Sleep 1; [K]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [K]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep 3; Shot "$name-start"; Key 0x1B; [void][K]::SetCursorPos(500, 300); Start-Sleep 1
}
$store = "$env:LOCALAPPDATA\WinRust\store"
$home_ = "$env:ProgramFiles\WinRust"
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

Set-LocalUser $env:USERNAME -FullName 'Ada Lovelace'
(New-Object -ComObject Shell.Application).MinimizeAll()
$note = [K]::FindWindowW('#32770', 'System Properties') # the runner's own message about its paging file
if ($note -ne [IntPtr]::Zero) { [void][K]::PostMessageW($note, 0x10, [IntPtr]0, [IntPtr]0) }
$official = "$env:RUNNER_TEMP\WinRust.exe"
(New-Object Net.WebClient).DownloadFile('https://github.com/HuhDept/WinRust/releases/download/v0.9.1/WinRust.exe', $official)
Check 'the released WinRust installs' ((Setup $official 'install topbar rust-settings rust-explorer --yes' 240) -eq 0)
Start-Sleep 5
$bar = (Get-Process topbar | Select-Object -First 1).Path
$settings, $explorer = 'rust-settings.exe', 'rust-explorer.exe' | ForEach-Object { (Get-ChildItem $env:ProgramFiles -Recurse -Filter $_ -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Write-Host "$bar | $settings | $explorer"
$hash = { (Get-FileHash $args[0]).Hash }
$old = & $hash $bar
Look 'before'

# the same step with the released WinRust, to know what is ours and what is not
Folders 'before'
Write-Host "the released WinRust over itself: exit code $(Setup $official 'update all' 300)"; Start-Sleep 20; Shot 'official-update'
Folders 'after the released WinRust updated'
Remove-Item $run -Recurse -ErrorAction SilentlyContinue # a new account has no such key
cmd /c Install.cmd; $code = $LASTEXITCODE
Start-Sleep 3; Shot 'installed'
Check 'Install.cmd reports success' ($code -eq 0)
Folders 'after Install.cmd'
foreach ($a in @(@('Bar Bin', 'bar-bin'), @('NekoDrop Bar', 'nekodrop-bar'), @('Profile Name', 'profile-name'))) {
    Check "$($a[0]) is where the Store looks" ((Test-Path "$store\$($a[0])\winrust.toml") -and (Test-Path "$store\$($a[0])\$($a[1]).exe"))
}
foreach ($a in @(@('Bar Bin', 'bar-bin'), @('NekoDrop Bar', 'nekodrop-bar'))) {
    Check "$($a[0]) runs from there, once" (@(Get-Process $a[1]).Count -eq 1 -and (Get-Process $a[1]).Path -eq "$store\$($a[0])\$($a[1]).exe")
    Check "$($a[0]) starts with Windows" ((Get-ItemProperty $run).($a[0]) -eq "`"$store\$($a[0])\$($a[1]).exe`"")
}
$name = powershell -NoProfile -Command "((New-Object -ComObject Shell.Application).NameSpace('C:\Users').Items() | Where-Object Path -eq '$env:USERPROFILE').Name"
Check 'the folder shows the full name' ($name -eq 'Ada Lovelace')
$fixed = & $hash $bar
Check 'the WinRust bar was replaced' ($fixed -ne $old)
Check 'and runs' ([bool](Get-Process topbar -ErrorAction SilentlyContinue))
Look 'after'

# WinRust's own updater: leaves the fix alone while there is nothing newer, and replaces it when there is
$version = (Get-Content "$home_\version.txt" -Raw -ErrorAction SilentlyContinue)
Write-Host "version.txt: $version"
$newest = (Invoke-RestMethod https://api.github.com/repos/HuhDept/WinRust/releases/latest -Headers @{ Authorization = "Bearer $env:GH_TOKEN" }).tag_name
if ($newest -eq 'v0.9.1') {
    Write-Host "updater, nothing new: exit code $(Setup "$home_\WinRust.exe" 'autoupdate' 200)"
    Check 'the fix stays while there is no newer WinRust' ((& $hash $bar) -eq $fixed)
}
Set-Content "$home_\version.txt" 'v0.9.0' # as if the release were new
Write-Host "updater, new release: exit code $(Setup "$home_\WinRust.exe" 'autoupdate' 300)"
Get-Content "$env:ProgramData\plugin-launcher\install.log" -Tail 6
Check 'WinRust updates itself over the fix' ((& $hash "$home_\WinRust.exe") -eq (& $hash $official) -or $newest -ne 'v0.9.1')
Check 'the plugins are still there' ((Get-Process bar-bin) -and (Get-Process nekodrop-bar))
$name = powershell -NoProfile -Command "((New-Object -ComObject Shell.Application).NameSpace('C:\Users').Items() | Where-Object Path -eq '$env:USERPROFILE').Name"
Check 'the folder still shows the full name' ($name -eq 'Ada Lovelace')

# again, now for an account without a full name
Set-LocalUser $env:USERNAME -FullName ''
'Grace Hopper' | cmd /c Install.cmd; $code = $LASTEXITCODE
Check 'a second run works too' ($code -eq 0)
Check 'it asked for the missing name and saved it' ((Get-LocalUser $env:USERNAME).FullName -eq 'Grace Hopper')
$name = powershell -NoProfile -Command "((New-Object -ComObject Shell.Application).NameSpace('C:\Users').Items() | Where-Object Path -eq '$env:USERPROFILE').Name"
Check 'the folder shows that one' ($name -eq 'Grace Hopper')
Check 'still one copy of each' (@(Get-Process bar-bin).Count -eq 1 -and @(Get-Process nekodrop-bar).Count -eq 1)
if ($newest -eq 'v0.9.1') { Check 'and brings the fix back' ((& $hash $bar) -eq $fixed) }

# a part that cannot be installed is reported, and the rest still is
Get-Process bar-bin | Stop-Process -Force; Start-Sleep 3
Remove-Item "$store\Bar Bin" -Recurse; Set-Content "$store\Bar Bin" 'in the way'
cmd /c Install.cmd; $code = $LASTEXITCODE
Check 'a failure is reported' ($code -eq 1)
Check 'and the others still run' (@(Get-Process nekodrop-bar).Count -eq 1)
Write-Host 'all good'
exit 0 # not the code of the run that had to fail
