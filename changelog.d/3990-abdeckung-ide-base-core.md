### Behoben
- Module: Warf ein Hörer der Registry, während ein Modul etwas bereitstellte, gehörte die Bereitstellung nicht dem Modul; nach seinem Abmelden blieb sein Objekt in der Registry zurück, auch nachdem das Package entladen war (Teil von #3990)

### Tests
- Objektgalerie (Kategorie Atlas): Anmelden der Assistenten der laufenden Module, Ausführen über die Id des Befehls, Folgen von Registry und `generate.galleryWizards`, erneuter Versuch nach unvollständigem Anmelden, Uninstall (Teil von #3990)
- Build-Pipeline: Fehler in Meldungen, Bewertung und Bekanntgabe stehen im Ergebnis, die Aufrufe ohne Registry erreichen die von Base; Modul-Hosting: StopAll, Fehler beim Stoppen eines zurückgezogenen Teils, doppelter Teilname; Details des abgesicherten Modus, Wiederverwendung freier Plätze im Mausverlauf (Teil von #3990)
- Zugang zur Versionsverwaltung ohne Modul (Null-Objekt) und Weiterleitung jedes Aufrufs an den gebundenen Dienst; die Tests der Modul-Registry und des Metrikberichts laufen unter FPC und zählen zur Abdeckung, die beiden Registry-Tests, die die Modulverwaltung von Base brauchen, stehen jetzt bei deren Tests (Teil von #3990)
