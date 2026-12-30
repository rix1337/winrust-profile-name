//! What this program needs from Windows.
use std::path::{Path, PathBuf};
use windows::{
    Win32::{
        Globalization::*,
        NetworkManagement::NetManagement::*,
        Security::Authentication::Identity::{GetUserNameExW, NameDisplay},
        Storage::FileSystem::*,
        System::{Com::*, Registry::*},
        UI::{Shell::*, WindowsAndMessaging::*},
    },
    core::*,
};

const STATE: PCWSTR = w!(r"Software\Profile Name");

pub fn home() -> Option<PathBuf> {
    unsafe {
        let p = SHGetKnownFolderPath(&FOLDERID_Profile, KF_FLAG_DEFAULT, None).ok()?;
        let s = p.to_string().ok();
        CoTaskMemFree(Some(p.0.cast()));
        s.map(Into::into)
    }
}

/// The full name Windows signs the user in with, else the one in this PC's user list.
pub fn full_name() -> Option<String> {
    let mut b = [0u16; 256];
    let mut n = b.len() as u32;
    let signed_in = unsafe { GetUserNameExW(NameDisplay, Some(PWSTR(b.as_mut_ptr())), &mut n) }.then(|| String::from_utf16_lossy(&b[..(n as usize).min(b.len())]));
    signed_in.filter(|s| !s.trim().is_empty()).or_else(|| unsafe {
        let user = HSTRING::from(std::env::var("USERNAME").ok()?);
        let mut info = std::ptr::null_mut();
        let name = (NetUserGetInfo(None, &user, 10, &mut info) == 0 && !info.is_null()).then(|| (*info.cast::<USER_INFO_10>()).usri10_full_name.to_string().ok()).flatten();
        if !info.is_null() { NetApiBufferFree(Some(info.cast())); }
        name
    })
}

/// The name Windows shows for a path right now.
pub fn shown(path: &Path) -> Option<String> {
    unsafe {
        let item: IShellItem = SHCreateItemFromParsingName(&HSTRING::from(path), None).ok()?;
        let p = item.GetDisplayName(SIGDN_NORMALDISPLAY).ok()?;
        let s = p.to_string().ok();
        CoTaskMemFree(Some(p.0.cast()));
        s
    }
}

pub fn attributes(path: &Path) -> Option<u32> {
    let a = unsafe { GetFileAttributesW(&HSTRING::from(path)) };
    (a != INVALID_FILE_ATTRIBUTES).then_some(a)
}

pub fn set_attributes(path: &Path, a: u32) -> Result<()> {
    unsafe { SetFileAttributesW(&HSTRING::from(path), FILE_FLAGS_AND_ATTRIBUTES(if a == 0 { FILE_ATTRIBUTE_NORMAL.0 } else { a })) }
}

/// Text of a `desktop.ini`: UTF-16 with its mark, or in the PC's old code page.
pub fn decode(b: &[u8]) -> String {
    if let Some(rest) = b.strip_prefix(&[0xFF, 0xFE]) {
        return String::from_utf16_lossy(&rest.as_chunks::<2>().0.iter().map(|c| u16::from_le_bytes(*c)).collect::<Vec<_>>());
    }
    if b.is_empty() { return String::new(); }
    unsafe {
        let mut w = vec![0u16; MultiByteToWideChar(CP_ACP, Default::default(), b, None).max(0) as usize];
        let n = MultiByteToWideChar(CP_ACP, Default::default(), b, Some(&mut w)).max(0) as usize;
        String::from_utf16_lossy(&w[..n])
    }
}

pub fn encode(s: &str) -> Vec<u8> {
    [0xFF, 0xFE].into_iter().chain(s.encode_utf16().flat_map(u16::to_le_bytes)).collect()
}

pub fn tell_windows(folder: &Path) {
    unsafe {
        for (what, p) in [(SHCNE_UPDATEITEM, Some(folder)), (SHCNE_UPDATEDIR, folder.parent())] {
            let Some(p) = p.map(HSTRING::from) else { continue };
            SHChangeNotify(what, SHCNF_PATHW | SHCNF_FLUSH, Some(p.as_ptr().cast()), None);
        }
    }
}

// what `--undo` has to know

pub fn get(name: &str) -> Option<String> {
    let mut b = [0u16; 1024];
    let mut n = size_of_val(&b) as u32;
    let r = unsafe { RegGetValueW(HKEY_CURRENT_USER, STATE, &HSTRING::from(name), RRF_RT_REG_SZ, None, Some(b.as_mut_ptr().cast()), Some(&mut n)) };
    r.is_ok().then(|| String::from_utf16_lossy(&b[..(n as usize / 2).saturating_sub(1)]))
}

pub fn put(name: &str, value: &str) -> Result<()> {
    let v = HSTRING::from(value);
    unsafe { RegSetKeyValueW(HKEY_CURRENT_USER, STATE, &HSTRING::from(name), REG_SZ.0, Some(v.as_ptr().cast()), (v.len() as u32 + 1) * 2).ok() }
}

pub fn forget() {
    unsafe { _ = RegDeleteTreeW(HKEY_CURRENT_USER, STATE); }
}

pub fn language() -> String {
    // the one picked in WinRust, else that of Windows
    let winrust = std::env::var_os("ProgramData").and_then(|p| std::fs::read_to_string(Path::new(&p).join(r"WinRust\lang.txt")).ok()).filter(|s| !s.trim().is_empty());
    winrust.unwrap_or_else(|| {
        let mut b = [0u16; 85];
        let n = unsafe { GetUserDefaultLocaleName(&mut b) };
        String::from_utf16_lossy(&b[..(n.max(1) - 1) as usize])
    })
}

pub fn say(text: &str, flags: MESSAGEBOX_STYLE) -> bool {
    unsafe { MessageBoxW(None, &HSTRING::from(text), w!("Profile Name"), flags | MB_SETFOREGROUND) == IDYES }
}

pub fn start_com() {
    unsafe { _ = CoInitializeEx(None, COINIT_APARTMENTTHREADED); }
}
