# Tries the built program on a throwaway Windows machine. For CI only: it gives the signed-in user another full name.
param([Parameter(Mandatory)][string]$Exe, [string]$Out = 'shots')
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'This is meant for CI.' }
New-Item -ItemType Directory -Force $Out | Out-Null
$Exe = (Resolve-Path $Exe).Path
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Shot($name) {
    $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $i = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    [System.Drawing.Graphics]::FromImage($i).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $i.Save("$((Resolve-Path $Out).Path)\$name.png")
}
function Check($what, $ok) { if ($ok) { Write-Host "ok   $what" } else { Shot 'failed'; throw "FAILED: $what" } }
function Run { $p = Start-Process $Exe ($args -join ' ') -PassThru; [void]$p.Handle; if (-not $p.WaitForExit(20000)) { Shot 'failed'; throw "FAILED: $args hangs" }; $p.ExitCode }
function State { [void](Run --check state.txt); $h = @{}; Get-Content state.txt | ForEach-Object { $k, $v = $_ -split '=', 2; $h[$k] = $v }; $h }
$other = "Grace H$([char]0xF6)pper"
$folder = $env:USERPROFILE; $real = Split-Path $folder -Leaf; $ini = "$folder\desktop.ini"
# what other programs see: the shell's list of C:\Users, read by a new process each time
function Listed {
    $b = powershell -NoProfile -Command "[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes(((New-Object -ComObject Shell.Application).NameSpace('$(Split-Path $folder)').Items() | Where-Object Path -eq '$folder').Name))"
    [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($b))
}

Set-LocalUser $env:USERNAME -FullName 'Ada Lovelace'
$marks = (Get-Item $folder -Force).Attributes
Write-Host "before: $((State).shown), listed as $(Listed), $marks"
Check 'the folder shows its real name at first' ((Listed) -eq $real)
Check 'nothing to undo is no error' ((Run --undo --quiet) -eq 0)

Check 'applies' ((Run --apply --quiet) -eq 0)
Check 'Windows shows the full name' ((Listed) -eq 'Ada Lovelace')
Check 'and says so' ((State).shown -eq 'Ada Lovelace')
Check 'the real path is as it was' ((Test-Path $folder) -and $env:USERPROFILE -eq $folder -and -not (Test-Path "$(Split-Path $folder)\Ada Lovelace"))
Set-Content "$folder\still-writable.txt" 1; Remove-Item "$folder\still-writable.txt"
Check 'the file is out of sight' ((Get-Item $ini -Force).Attributes -match 'Hidden' -and (Get-Item $ini -Force).Attributes -match 'System')
Start-Process explorer.exe (Split-Path $folder); Start-Sleep 5; Shot 'explorer-users'
Start-Process explorer.exe "$folder\Documents"; Start-Sleep 4; Shot 'explorer-address'

Check 'takes another name' ((Run --apply ('"' + $other + '"') --quiet) -eq 0)
Check 'Windows shows that' ((Listed) -eq $other)
Check 'undoes' ((Run --undo --quiet) -eq 0)
Check 'the real name is back' ((Listed) -eq $real)
Check 'no file is left' (-not (Test-Path $ini))
Check 'the marks of the folder are as before' ((Get-Item $folder -Force).Attributes -eq $marks)

# a file that was there before
[IO.File]::WriteAllText($ini, "[.ShellClassInfo]`r`nInfoTip=M$([char]0xFC)nster`r`n", [Text.Encoding]::Default)
[void](Run --apply --quiet)
Check 'works with a file that is there' ((Listed) -eq 'Ada Lovelace')
[void](Run --undo --quiet)
$left = [IO.File]::ReadAllText($ini)
Check 'and leaves the rest of it' ($left -match 'InfoTip=M.*nster' -and $left -notmatch 'LocalizedResourceName')
Remove-Item $ini -Force

$p = Start-Process $Exe -PassThru; Start-Sleep 3; Shot 'question'
Check 'asks before it does anything' (-not $p.HasExited -and -not (Test-Path $ini))
$p | Stop-Process
Write-Host 'all good'
