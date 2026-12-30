<p align="center"><img src="media/icon.png" width="96" alt="Profile Name"></p>
<h1 align="center">Profile Name</h1>
<p align="center">Shows <code>C:\Users\adalo</code> as <b>Ada Lovelace</b>.</p>

<p align="center"><img src="media/explorer.png" width="560" alt="The folder C:\Users in Windows Explorer, with Ada Lovelace in it"></p>

If you sign in to Windows with a Microsoft account, Windows names your user folder after the first five letters of your e-mail address. This small program shows it under your full name instead, in Windows Explorer and in the windows for opening and saving files.

**The folder is not renamed.** Its real path stays the same, so no program notices. The new name is one line in the folder's `desktop.ini`, which is how Windows itself shows "Documents" in your language.

## Install

1. Download `profile-name-x64.zip` (or `profile-name-arm64.zip`) from the [latest release](https://github.com/rix1337/winrust-profile-name/releases/latest) and extract it.
2. Run `profile-name.exe` and click **Yes**.

It does its work once and does not stay in memory. The exe is not signed, so SmartScreen may warn about it. No admin rights, no network access.

Run it again to bring the real name back, or do that before you delete it.

| Command | What it does |
|---|---|
| `profile-name.exe --apply ["Another Name"]` | Shows the full name of your account, or this one, without asking |
| `profile-name.exe --undo` | Shows the real name again |
| `--quiet` | Added to one of these: no messages |

## Everything at once, for WinRust

[`Install.cmd`](https://github.com/rix1337/winrust-profile-name/releases/latest/download/Install.cmd) installs, or updates, with one double-click:

- [Bar Bin](https://github.com/rix1337/winrust-bar-bin), a Recycle Bin for the tray, and lets it start with Windows
- [NekoDrop Bar](https://github.com/rix1337/winrust-nekodrop), the AirDrop panel, and lets it start with Windows
- Profile Name, and applies it
- your full name in [WinRust](https://github.com/HuhDept/WinRust) itself: Start menu, Settings, and the desktop, tabs and address bar of its Explorer

If Windows does not know your full name yet, which happens with local accounts, it asks for it and saves it in your Windows account.

WinRust itself needs changed files, because WinRust reads the short name inside its own programs. It is an **unofficial build** of the released version with [one patch](winrust), made by [a public workflow](.github/workflows/winrust.yml), and Windows asks for permission before it is installed. Only the WinRust parts you already have are replaced. WinRust keeps updating itself as usual; an update without the fix brings the short name back in WinRust until the [fix is part of WinRust](https://github.com/HuhDept/WinRust/issues/4940). The other three are not touched by WinRust updates.

## Build

`cargo build --release` on Windows with Rust 1.95 or later. `cargo test` also runs on other systems. `cargo run --example icons` redraws the icon.

## License

[MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at your option. The patch in `winrust` is under WinRust's own terms, which are the same two.
