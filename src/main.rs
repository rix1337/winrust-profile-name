//! Profile Name: shows the user folder (`C:\Users\adalo`) under the account's full name ("Ada Lovelace").
//! The folder itself is not renamed. It gets the line in `desktop.ini` that Windows has for names on screen.
#![windows_subsystem = "windows"]
#![cfg_attr(not(windows), allow(dead_code))]

mod ini;
mod text;

#[cfg(windows)]
mod app;
#[cfg(windows)]
mod win;

#[cfg(windows)]
fn main() {
    std::process::exit(app::run());
}

#[cfg(not(windows))]
fn main() {
    eprintln!("Profile Name runs on Windows.");
}
