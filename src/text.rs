//! What the program says, in English, German, French, Spanish and Russian.

/// key, English, German, French, Spanish, Russian. `{0}` is the name to show, `{1}` the real folder name.
const TABLE: &[[&str; 6]] = &[
    ["Ask", "Show your folder \"{1}\" as \"{0}\"?\n\nOnly the name you see changes. The real path stays the same, so no program notices.", "Ordner „{1}“ als „{0}“ anzeigen?\n\nNur der angezeigte Name ändert sich. Der echte Pfad bleibt gleich, kein Programm merkt etwas davon.", "Afficher votre dossier « {1} » sous le nom « {0} » ?\n\nSeul le nom affiché change. Le chemin réel reste le même, aucun programme n'est gêné.", "¿Mostrar tu carpeta «{1}» como «{0}»?\n\nSolo cambia el nombre que ves. La ruta real sigue igual y ningún programa lo nota.", "Показывать папку «{1}» как «{0}»?\n\nМеняется только видимое имя. Настоящий путь остаётся прежним, программы этого не заметят."],
    ["Done", "Your folder now shows as \"{0}\".\n\nWindows that are already open show it after you reopen them.", "Dein Ordner heißt jetzt „{0}“.\n\nSchon offene Fenster zeigen das, sobald du sie neu öffnest.", "Votre dossier s'affiche maintenant sous le nom « {0} ».\n\nRouvrez les fenêtres déjà ouvertes pour le voir.", "Tu carpeta se muestra ahora como «{0}».\n\nVuelve a abrir las ventanas abiertas para verlo.", "Папка теперь показана как «{0}».\n\nОткрытые окна нужно открыть заново."],
    ["AskUndo", "Your folder \"{1}\" shows as \"{0}\".\n\nShow the real name again?", "Dein Ordner „{1}“ wird als „{0}“ angezeigt.\n\nWieder den echten Namen anzeigen?", "Votre dossier « {1} » s'affiche sous le nom « {0} ».\n\nAfficher de nouveau le vrai nom ?", "Tu carpeta «{1}» se muestra como «{0}».\n\n¿Volver a mostrar el nombre real?", "Папка «{1}» показана как «{0}».\n\nВернуть настоящее имя?"],
    ["Undone", "Your folder shows its real name \"{1}\" again.", "Dein Ordner zeigt wieder den echten Namen „{1}“.", "Votre dossier affiche de nouveau son vrai nom « {1} ».", "Tu carpeta vuelve a mostrar su nombre real «{1}».", "Папка снова показана под настоящим именем «{1}»."],
    ["Same", "Your folder already has your name: \"{1}\".", "Dein Ordner trägt schon deinen Namen: „{1}“.", "Votre dossier porte déjà votre nom : « {1} ».", "Tu carpeta ya lleva tu nombre: «{1}».", "Папка уже названа вашим именем: «{1}»."],
    ["Failed", "That did not work: {0}", "Das hat nicht geklappt: {0}", "Cela n'a pas fonctionné : {0}", "No ha funcionado: {0}", "Не получилось: {0}"],
];

/// `lang`: "de", "de-AT". Anything without a translation is English.
pub fn text(lang: &str, key: &str, shown: &str, real: &str) -> String {
    let code = lang.trim().to_ascii_lowercase();
    let i = ["de", "fr", "es", "ru"].iter().position(|l| code.split(['-', '_']).next() == Some(l)).map_or(1, |i| i + 2);
    let t = TABLE.iter().find(|r| r[0] == key).map_or(key, |r| r[i]);
    // in one go: a name may itself contain "{1}"
    t.split("{0}").map(|p| p.replace("{1}", real)).collect::<Vec<_>>().join(shown)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_translation_takes_the_same_names() {
        for r in TABLE {
            for t in &r[1..] {
                for p in ["{0}", "{1}"] { assert_eq!(t.contains(p), r[1].contains(p), "{}: {t}", r[0]); }
            }
        }
        assert_eq!(text("de-AT", "Undone", "", "ada"), "Dein Ordner zeigt wieder den echten Namen „ada“.");
        assert!(text("ja", "Ask", "{1}", "ada").starts_with("Show your folder \"ada\" as \"{1}\"?"));
    }
}
