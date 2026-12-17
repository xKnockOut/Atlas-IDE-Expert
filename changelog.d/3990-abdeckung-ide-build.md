### Behoben
- Projektaufgaben, Zustimmung zu selbst startenden Aufgaben: Fehlt die Umgebungsvariable APPDATA, lag die Ablage `task-trust.json` bisher relativ zum aktuellen Ordner (in der IDE oft der Projektordner); jetzt gilt dann der Ordner des Benutzerprofils laut System, der Pfad ist immer absolut (Teil von #3990)
- Größe der exe nach Units: Der Vergleich mit dem vorigen Build sortierte Änderungen über 2 GiB falsch bzw. brach mit Bereichsprüfung ab (Differenz von Int64 in Integer); jetzt mit CompareValue (Teil von #3990)

### Tests
- Zustimmung zu Projektaufgaben, Tasten und Statuszeilen der Projektaufgaben, Größe der exe, Compilermeldungen und Startprofile: JSON der Ablage, kaputte und nicht schreibbare Datei, Feldgrenzen des Fingerabdrucks, Filter vor dem Build, Sortierung bei Gleichstand, „Aktuelle speichern“, „Persönliche bearbeiten“ und Statusfeld bei fehlendem Profil sind jetzt unter FPC geprüft; Abdeckung von Atlas.IDE.Build wieder über der Untergrenze (Teil von #3990)
