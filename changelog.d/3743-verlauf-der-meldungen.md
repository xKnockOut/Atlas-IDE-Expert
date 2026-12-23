### Neu
- Meldungen zu meinen Issues (`issues.notify`) bleiben in der Benachrichtigungszentrale stehen, gelesen oder ungelesen, auch nach einem Neustart der IDE, bis ihre Frist abläuft (`issues.notify.historyDays`, Vorgabe 30 Tage, höchstens 365; 0 = nur für diese Sitzung). Jede Meldung ist ein eigener Eintrag, auch bei mehr als zehn auf einmal, mit dem neuesten Kommentar als Zitat; „Öffnen“ markiert sie als gelesen und entfernt sie nicht. Höchstens 200 je Tracker-Verbindung, gespeichert ohne Token in `notify-history.json`; „Liste leeren“ löscht auch diesen Verlauf. Mehrere IDE-Fenster gleichen ihn untereinander ab, ohne eine Meldung zu verlieren oder doppelt aufzunehmen (#3743)
- Benachrichtigungszentrale: Filter „Alle“, „Ungelesen“, „Gelesen“ und „Als gelesen“ an jedem ungelesenen Eintrag, ohne dass sich die Liste schließt; bei der Quelle „Issues“ steht die Frist im Kopf („Aufbewahren: 30 Tage“) (#3743)

### Geändert
- Benachrichtigungszentrale: Die Liste ist breiter. Ungelesene Einträge haben einen Punkt und einen fetten Titel statt einer Hinterlegung, gelesene sind gedämpft; Aktionen stehen als Links hinter dem Text statt als Knöpfe darunter, Zeiten als „vor 5 Min.“ oder „gestern, 16:40“. „Alle als gelesen markieren“ steht im Kopf statt unten; es gilt wie „Liste leeren“ nur der gewählten Quelle (#3743)

### Tests
- DUnitX-Tests für den Verlauf der Meldungen (JSON, Frist, Höchstzahl, zwei IDE-Fenster, Neustart, beschädigte und gesperrte Datei, Zentrale aus), den Verlauf je Quelle in der Zentrale samt Entladen des Moduls, den Lesefilter, die Zeitangaben und die Liste (#3743)
