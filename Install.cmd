@echo off
rem Installs or updates Bar Bin, NekoDrop Bar and Profile Name, and puts the full name into WinRust.
rem Double-click it. Run it again any time to get newer versions. Windows asks once for permission, for WinRust.
setlocal
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create(([IO.File]::ReadAllText($env:SELF) -split '(?m)^#PS\s*$', 2)[1]))"
set "CODE=%ERRORLEVEL%"
if not defined CI pause
exit /b %CODE%
#PS
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$raw = 'https://raw.githubusercontent.com'
$store = "$env:LOCALAPPDATA\WinRust\store" # where WinRust's Store keeps apps, so it lists these as installed
$temp = Join-Path $env:TEMP ('winrust-extras-' + [guid]::NewGuid().ToString('N'))
$failed = New-Object Collections.ArrayList # a list: a function can add to it, but not change a number out here

function Text($url) { [Text.Encoding]::UTF8.GetString((New-Object Net.WebClient).DownloadData($url)) }
function Field($toml, $key) { if ($toml -match "(?m)^$key\s*=\s*`"([^`"]*)`"") { $Matches[1] } else { throw "no $key in the manifest" } }
# a download has to come from the project's own releases and match the checksum in its manifest
function Fetch($toml, $repo, $to) {
    $url = Field $toml 'download'
    if (-not $url.StartsWith("https://github.com/$repo/releases/download/")) { throw "unexpected address: $url" }
    (New-Object Net.WebClient).DownloadFile($url, $to)
    if ((Get-FileHash $to -Algorithm SHA256).Hash -ne (Field $toml 'sha256')) { throw 'the download is damaged (wrong checksum)' }
}
function Start-And-Wait($exe, $arguments, $seconds) {
    $p = Start-Process $exe $arguments -PassThru; [void]$p.Handle
    if (-not $p.WaitForExit($seconds * 1000)) { throw "$(Split-Path $exe -Leaf) does not finish" }
    $p.ExitCode
}
function Install-App($name, $repo, $program) {
    $toml = Text "$raw/$repo/main/winrust.toml"
    $zip = "$temp\$program.zip"; $new = "$temp\$program"
    Fetch $toml $repo $zip
    Expand-Archive $zip $new
    [void](Start-And-Wait "$new\$program.exe" '--quit --quiet' 20) # a running copy, wherever it was started from
    for ($i = 0; $i -lt 50 -and (Get-Process $program -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
    $stuck = Get-Process $program -ErrorAction SilentlyContinue
    if ($stuck) { $stuck | Stop-Process -Force; Start-Sleep 2 } # Windows lets go of the file a moment later
    $dir = "$store\$name"
    New-Item -ItemType Directory -Force $dir | Out-Null
    Copy-Item "$new\*" $dir -Recurse -Force # over the old files: settings next to the program stay
    [IO.File]::WriteAllText("$dir\winrust.toml", $toml, (New-Object Text.UTF8Encoding $false))
    Write-Host "  $name $(Field $toml 'version')" -ForegroundColor Green
    "$dir\$program.exe"
}
function Step($what, [scriptblock]$do) {
    Write-Host $what
    try { & $do } catch { [void]$failed.Add($what); Write-Host "  Did not work: $($_.Exception.Message)" -ForegroundColor Red }
}

New-Item -ItemType Directory $temp | Out-Null
$todo = @()
try {
    # a Microsoft account brings its full name; a local one may have none, and then there is nothing to show
    $me = try { Get-LocalUser $env:USERNAME } catch { }
    if ($me -and -not "$($me.FullName)".Trim()) {
        $new = "$(Read-Host 'Windows does not know your full name yet. Type it, or press Enter to skip')".Trim() -replace '["%]'
        if ($new) {
            Step 'Your full name in your Windows account...' {
                Write-Host '  Windows asks for permission now.'
                $p = Start-Process net.exe "user `"$env:USERNAME`" /fullname:`"$new`"" -Verb RunAs -WindowStyle Hidden -PassThru; [void]$p.Handle
                if (-not $p.WaitForExit(60000) -or $p.ExitCode) { throw 'the name could not be saved' }
                Write-Host "  $new" -ForegroundColor Green
            }
        }
    }
    foreach ($app in @(@('Bar Bin', 'rix1337/winrust-bar-bin', 'bar-bin'), @('NekoDrop Bar', 'rix1337/winrust-nekodrop', 'nekodrop-bar'))) {
        Step "$($app[0])..." {
            $exe = Install-App @app
            # starts with Windows; unlike Set-ItemProperty this also makes the key, which a new account does not have yet
            [Microsoft.Win32.Registry]::SetValue('HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run', $app[0], "`"$exe`"")
            Start-Process $exe '--quiet'
        }
    }
    Step 'Your full name on your user folder...' {
        $exe = Install-App 'Profile Name' 'rix1337/winrust-profile-name' 'profile-name'
        if (Start-And-Wait $exe '--apply --quiet' 20) { throw 'the folder could not be changed' }
    }
    Step 'Your full name in WinRust (Start menu, Settings, Explorer)...' {
        $arp = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\WinRust' -ErrorAction SilentlyContinue
        $marker = "$env:ProgramFiles\WinRust\version.txt"
        $have = if (Test-Path $marker) { (Get-Content $marker -Raw).Trim().TrimStart('v') } elseif ($arp) { "$($arp.DisplayVersion)".TrimStart('v') }
        $toml = Text "$raw/rix1337/winrust-profile-name/main/winrust/build.toml"
        $fix = Field $toml 'version'
        if (-not $arp -and -not $have) { Write-Host '  WinRust is not installed, nothing to do.'; return }
        if ($arp.UpdateChannel -eq 1) { Write-Host '  Skipped: your WinRust is on the developer channel, and this is made for the released one.' -ForegroundColor Yellow; return }
        if ($have -and [version]$have -gt [version]$fix) { Write-Host "  Skipped: your WinRust $have is newer than this fix ($fix)." -ForegroundColor Yellow; return }
        $setup = "$temp\WinRust.exe"
        Fetch $toml 'rix1337/winrust-profile-name' $setup
        Write-Host '  Windows asks for permission now. This takes a minute or two, and the bar restarts once.'
        $p = Start-Process $setup 'update all' -Verb RunAs -PassThru; [void]$p.Handle
        if (-not $p.WaitForExit(600000)) { throw 'WinRust does not finish' }
        if ($p.ExitCode) { throw "WinRust reports a problem, see $env:ProgramData\plugin-launcher\install.log" }
        Write-Host "  WinRust $fix with your full name. Its own updates work as before." -ForegroundColor Green
    }
    $neko = "$store\NekoDrop Bar\nekodrop-bar.exe"
    if (Test-Path $neko) {
        [void](Start-And-Wait $neko "--check `"$temp\neko.txt`"" 30)
        switch -Wildcard ((Get-Content "$temp\neko.txt" -Raw).Trim()) {
            'Missing*' { $todo += 'Install NekoDrop, the AirDrop panel needs it: https://github.com/zheznanohana/nekodrop/releases/latest' }
            'NoBridge*' { $todo += 'Run the NekoDrop setup again and tick "AI assistant (MCP)".' }
        }
        if ((Get-Content "$temp\neko.txt" -Raw) -notlike 'Devices*') { $todo += 'In NekoDrop, open the lightning bolt (AI assistant) and set "Allow changes" to "Always".' }
    }
    if (Get-Process MiniBin -ErrorAction SilentlyContinue) { $todo += 'Close and uninstall MiniBin. Bar Bin takes its place.' }
} finally { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ''
if ($failed.Count) { Write-Host "$($failed.Count) part(s) did not work. Run this file again, or report it: https://github.com/rix1337/winrust-profile-name/issues" -ForegroundColor Red }
else { Write-Host 'All done.' -ForegroundColor Green }
if ($todo) { Write-Host 'Left for you:'; $todo | ForEach-Object { Write-Host "  - $_" } }
exit $failed.Count
