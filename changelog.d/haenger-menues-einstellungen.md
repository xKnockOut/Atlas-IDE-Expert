### Behoben

- Diagnosebericht: Ein offenes Menü der IDE (Hauptmenü, Kontextmenüs im IDE-Stil) zählte als Hänger. Die Menüs holen nur Eingaben ab und ließen die Messnachricht des Wächters liegen; sie geht jetzt als gesendete Nachricht, die jede Nachrichtenschleife beim Warten abarbeitet. Echte Hänger (Rechnen, Platte, Sperre) meldet der Wächter weiter.
- Einstellungen speichern war bei rund tausend Einstellungen quadratisch (Liste der Namen über `IndexOf`); kurze Hänger beim Speichern und Vergleichen der Einstellungen.
- Schließen der Atlas-Seiten in Tools › Optionen: Jedes freigegebene Element meldete sich bei allen übrigen der Seite ab (quadratisch, bis knapp 1 s).
- Sprung zu Atlas › Module › … in Tools › Optionen (Suche, Übersicht) suchte im Baum der Atlas-Seite statt im Baum des Dialogs und schrieb „Optionen: Knoten Atlas › Module › … nicht im Baum TTreeView“ ins Protokoll.
