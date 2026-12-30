//! The one line in a folder's `desktop.ini` that gives it another name on screen.

const SECTION: &str = "[.ShellClassInfo]";
const KEY: &str = "LocalizedResourceName";

fn is_section(line: &str) -> bool { line.trim().eq_ignore_ascii_case(SECTION) }

fn value(line: &str) -> Option<&str> {
    line.split_once('=').filter(|(k, _)| k.trim().eq_ignore_ascii_case(KEY)).map(|(_, v)| v.trim())
}

/// The lines, each with whether it is inside our section.
fn marked(text: &str) -> impl Iterator<Item = (bool, &str)> {
    let mut inside = false;
    text.lines().map(move |l| {
        if l.trim_start().starts_with('[') { inside = is_section(l); }
        (inside, l)
    })
}

pub fn name(text: &str) -> Option<String> {
    marked(text).find_map(|(inside, l)| value(l).filter(|_| inside)).map(Into::into)
}

/// `text` with this name, or without one. Everything else in it stays. Empty when nothing is left to say.
pub fn with_name(text: &str, name: Option<&str>) -> String {
    let mut lines: Vec<&str> = marked(text).filter(|&(inside, l)| !(inside && value(l).is_some())).map(|(_, l)| l).collect();
    let ours = name.map(|n| format!("{KEY}={n}"));
    if let Some(line) = &ours {
        let at = lines.iter().position(|l| is_section(l)).unwrap_or_else(|| {
            lines.push(SECTION);
            lines.len() - 1
        });
        lines.insert(at + 1, line);
    }
    if lines.iter().all(|l| l.trim().is_empty() || is_section(l)) { return String::new(); }
    lines.join("\r\n") + "\r\n"
}

/// A name fit for one line. An `@` at the start would make Windows look for a text in a program file.
pub fn clean(name: &str) -> String {
    let one: String = name.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    one.trim_start_matches(|c: char| c == '@' || c.is_whitespace()).trim_end().chars().take(100).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_new_file_gets_the_section_and_the_name() {
        let t = with_name("", Some("Ada Lovelace"));
        assert_eq!(t, "[.ShellClassInfo]\r\nLocalizedResourceName=Ada Lovelace\r\n");
        assert_eq!(name(&t).as_deref(), Some("Ada Lovelace"));
        assert_eq!(with_name(&t, None), "");
    }

    #[test]
    fn what_was_there_stays() {
        let old = "[.shellclassinfo]\r\nIconResource=a.ico,0\r\nlocalizedresourcename = Old\r\n[ViewState]\r\nLocalizedResourceName=not ours\r\n";
        assert_eq!(name(old).as_deref(), Some("Old"));
        let new = with_name(old, Some("Ada"));
        assert_eq!(new, "[.shellclassinfo]\r\nLocalizedResourceName=Ada\r\nIconResource=a.ico,0\r\n[ViewState]\r\nLocalizedResourceName=not ours\r\n");
        assert_eq!(with_name(&new, Some("Ada")), new);
        assert_eq!(with_name(&new, None), "[.shellclassinfo]\r\nIconResource=a.ico,0\r\n[ViewState]\r\nLocalizedResourceName=not ours\r\n");
        assert_eq!(name("[ViewState]\nLocalizedResourceName=x\n"), None);
        assert!(with_name("[ViewState]\r\nMode=\r\n", Some("Ada")).ends_with("Mode=\r\n[.ShellClassInfo]\r\nLocalizedResourceName=Ada\r\n"));
    }

    #[test]
    fn a_name_is_one_harmless_line() {
        assert_eq!(clean(" @%SystemRoot%\\x.dll,-1"), "%SystemRoot%\\x.dll,-1");
        assert_eq!(clean("Ada\r\n[x]"), "Ada  [x]");
        assert_eq!(clean("  Ada Lovelace "), "Ada Lovelace");
        assert_eq!(clean("\u{7}@@"), "");
    }
}
