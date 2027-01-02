### Behoben
- Selbsttest-Fenster ist auch gefüllt, wenn die IDE es beim Start wiederherstellt (#4628)
- „Commits aufteilen“ übernimmt ein geändertes `vcs.timeoutSeconds` ohne Neustart (#4628)
- Branches aufräumen: Die Prüfung läuft auch in Git-Repositorys mit SHA-256 (#4628)
- „Branch anlegen“ meldet `?` und `*` im Namen als ungültig, statt in einer SVN-Arbeitskopie mit Externals abzubrechen (#4628)
- Lokale Zeilen gelten in Git-Repositorys mit SHA-256 nicht mehr als übernommen (#4628)
- Submodule mit Klammern im Ordnernamen haben den richtigen Pfad (#4628)
- Grenzfälle: Die Höchstzahl 0 ergibt die Vorgabe statt eines einzigen Werts (#4628)
- `/dump` und `/assert` berücksichtigen weitere einfache Typen (#4628)
