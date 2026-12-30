use crate::{ini, text::text, win};
use std::{fs, io, path::Path};
use windows::Win32::UI::WindowsAndMessaging::*;

const READONLY: u32 = 1;
const HIDDEN_SYSTEM: u32 = 2 | 4;

/// Changes the line in the folder's `desktop.ini`, with everything else in it as it was.
fn write_name(home: &Path, name: Option<&str>) -> io::Result<()> {
    let file = home.join("desktop.ini");
    let old = match fs::read(&file) {
        Ok(b) => b,
        Err(e) if e.kind() == io::ErrorKind::NotFound => vec![],
        Err(e) => return Err(e),
    };
    let new = ini::with_name(&win::decode(&old), name);
    let was = win::attributes(&file);
    if was.is_some() { win::set_attributes(&file, 0)?; } // a hidden file cannot be written over
    if new.is_empty() {
        return if was.is_some() { fs::remove_file(&file) } else { Ok(()) };
    }
    let r = fs::write(&file, win::encode(&new));
    win::set_attributes(&file, was.unwrap_or(0) | HIDDEN_SYSTEM)?;
    r
}

fn apply(home: &Path, name: &str) -> io::Result<()> {
    let now = win::attributes(home).unwrap_or(0);
    if win::get("Name").is_none() {
        let old = fs::read(home.join("desktop.ini")).map(|b| win::decode(&b)).unwrap_or_default();
        win::put("OldName", &ini::name(&old).unwrap_or_default())?;
        win::put("ReadOnly", if now & READONLY != 0 { "1" } else { "0" })?;
    }
    win::put("Name", name)?;
    write_name(home, Some(name))?;
    // Windows looks into desktop.ini only for folders with this mark. It does not protect anything in them.
    win::set_attributes(home, now | READONLY)?;
    win::tell_windows(home);
    Ok(())
}

fn undo(home: &Path) -> io::Result<()> {
    if win::get("Name").is_none() { return Ok(()); }
    write_name(home, win::get("OldName").filter(|n| !n.is_empty()).as_deref())?;
    if win::get("ReadOnly").as_deref() == Some("0") {
        win::set_attributes(home, win::attributes(home).unwrap_or(0) & !READONLY)?;
    }
    win::forget();
    win::tell_windows(home);
    Ok(())
}

/// The exit code: 0 done, 1 failed.
pub fn run() -> i32 {
    win::start_com();
    let args: Vec<String> = std::env::args_os().skip(1).map(|a| a.to_string_lossy().into_owned()).collect();
    let at = |a: &str| args.iter().position(|x| x.eq_ignore_ascii_case(a));
    let quiet = at("--quiet").is_some();
    let after = |a: &str| at(a).and_then(|i| args.get(i + 1)).filter(|v| !v.starts_with("--"));
    let lang = win::language();
    let say = |key: &str, shown: &str, real: &str, flags| !quiet && win::say(&text(&lang, key, shown, real), flags);
    let Some(home) = win::home() else {
        say("Failed", "%USERPROFILE%", "", MB_ICONWARNING);
        return 1;
    };
    let real = home.file_name().unwrap_or_default().to_string_lossy().into_owned();
    if let Some(file) = after("--check") {
        let t = format!("shown={}\nset={}\n", win::shown(&home).unwrap_or_default(), win::get("Name").unwrap_or_default());
        return i32::from(fs::write(file, t).is_err());
    }
    let current = win::get("Name");
    let name = ini::clean(&after("--apply").cloned().or_else(win::full_name).unwrap_or_default());
    let asked = at("--apply").is_some();
    let back = at("--undo").is_some() || at("--uninstall").is_some();
    let result = if back || (!asked && current.is_some()) {
        if !back && !say("AskUndo", current.as_deref().unwrap_or_default(), &real, MB_YESNO | MB_ICONQUESTION | MB_DEFBUTTON2) { return 0; }
        undo(&home).map(|()| "Undone")
    } else if name.is_empty() || name == real {
        say("Same", "", &real, MB_ICONINFORMATION);
        return 0;
    } else {
        if !asked && !say("Ask", &name, &real, MB_YESNO | MB_ICONQUESTION) { return 0; }
        apply(&home, &name).map(|()| "Done")
    };
    match result {
        Ok(key) => {
            say(key, &name, &real, MB_ICONINFORMATION);
            0
        }
        Err(e) => {
            say("Failed", &e.to_string(), &real, MB_ICONWARNING);
            1
        }
    }
}
