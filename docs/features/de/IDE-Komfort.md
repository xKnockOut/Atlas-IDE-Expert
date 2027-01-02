# IDE-Komfort

Zurück zum [README](../../../README_DE.md)

<a id="window-atlasstart"></a>
## Atlas-Willkommensseite

- auf der Willkommensseite der IDE (einzeln oder als ein Bereich „Atlas“ oben, abschaltbar mit `welcomePage.ideWelcomePage`)
- und unabhängig davon im andockbaren Fenster *Atlas-Start* (*Ansicht › Atlas-Start*, Befehlspalette)
  - öffnet sich, sobald das letzte Projekt geschlossen ist, mit `welcomePage.openOnStart` auch beim Start der IDE
- mit Bereichen: Weiterarbeiten, Projekte mit Schnellaktionen, Projektverlauf, Nicht gesichert, Projekt einrichten, Testergebnisse, Meine Issues, Neu in Atlas, Atlas entdecken, Hilfe und Rückmeldung
- Suchfeld und freies Layout

### Eigene Kacheln

- eigene Kacheln unter den eingebauten Bereichen, ohne Delphi-Code (`welcomePage.widgets.enabled`, höchstens 12):
  - **Abfrage**: Treffer einer benannten Abfrage oder einer gespeicherten YouTrack-Suche; Klick öffnet die Issue-Vorschau
  - **Notiz**: Markdown mit Kästchen zum Abhaken
  - **Links**: Knöpfe für Webadressen (nur `http(s)`) und Atlas-Befehle; Programme starten sie nie
  - **Zahlen**: Fehler, Warnungen, bestandene Tests und offene TODOs des aktiven Projekts, ohne Netz
- anlegen unter *Tools › Optionen › Atlas › Willkommensseite › Eigene Kacheln*: „Neu ▾“, „Bearbeiten …“, „Kopieren“, „Entfernen“, „Hoch“, „Runter“, Häkchen zum Anzeigen
- auf der Seite ziehen, ausblenden und wieder hinzufügen wie die eingebauten; Kontextmenü „Bearbeiten …“, „Ausblenden“, „Aktualisieren“
- Treffer, Kästchen und Links auch mit Pfeiltasten, Enter und Leertaste
- jedes Layout merkt sich, welche eigenen Kacheln es zeigt
- Abfragen laden nur, solange die Kachel zu sehen ist, eine nach der anderen; nach dem Start steht sofort der letzte Stand da, eine geänderte Abfrage lädt gleich neu
- Kacheln für alle im Team stehen in der Projektdatei `.atlas` unter `welcomeTiles`; jeder kann sie für sich ausblenden oder kopieren:

```json
"welcomeTiles": [{"id": "shop-links", "title": "Team", "type": "links", "links": [
  {"caption": "Wiki", "url": "https://wiki.example.com"},
  {"caption": "Code abfragen", "command": "Atlas.Query"}]}]
```

Einstellungen: `welcomePage.widgets.enabled`, `welcomePage.widgets.items`, `welcomePage.widgets.hidden`; alle Felder stehen in [RAD-Studio.md](../../RAD-Studio.md)

## Issue-Tracker (GitHub, YouTrack)

### Grundlagen und Verbindungen

- „Meine Issues“ auf der Willkommensseite, Issue beginnen mit Branch und Commit-Präfix
- alle Tracker-Einstellungen unter `issues.*` auf der eigenen Seite *Tools › Optionen › Atlas › Issue-Tracker* (frühere `welcomePage.issues.*`-Werte übernimmt Atlas beim ersten Start)
- mehrere Tracker-Verbindungen nebeneinander (`issues.connections`) mit Token-Zustand und „Prüfen“, das Token nur im Anmeldespeicher von Windows
- persönliche Zuordnung von Delphi-Projekten, Projektgruppen oder Ordnern zu Verbindung und Tracker-Projekt (`issues.projects`, die `.atlas` gewinnt), mit „Kein Tracker für dieses Projekt – zuordnen …“ in „Meine Issues“
- Arbeitskopien je Tracker-Projekt (`issues.projects[].paths`, Spalte „Arbeitskopien“): „Beginnen“ legt den Branch in der ersten an und öffnet danach das Projekt; „Prüfen“ zeigt Art und Branch je Ordner
- Versionsfeld je YouTrack-Projekt (`issues.projects[].versionField`, Feld „Versionsfeld“): leer gilt das Feld „behoben in“ (z. B. „Fix versions“), sonst das einzige Versionsfeld; „Werte vom Tracker laden“ schlägt die Felder des Projekts vor. GitHub nimmt Meilensteine und braucht kein Feld
- „Vorschlagen …“ findet Arbeitskopien dort, wo Atlas schon war: Arbeitskopie der Zeile, svn:externals bzw. Submodule, Projekte der Gruppe und bei GitHub die zuletzt geöffneten Projekte mit passendem origin, auch Worktrees (`issues.suggestPaths`)
- Klappliste „Projekt: … ▾“ in „Meine Issues“: „Automatisch“ (nach dem Delphi-Projekt) oder ein festes Tracker-Projekt, unabhängig vom geöffneten Ordner (`issues.projectPicker`, gemerkt in `issues.welcomeProject`)
- „Alle Tracker-Projekte“: eine Gruppe je Tracker-Projekt mit Trefferzahl, höchstens `issues.allProjects.perGroup` Zeilen, eine Abfrage für alle, Hinweis nur bei der Gruppe ohne Zugang (`issues.allProjects`)
- „Alle zusammen“ (`issues.allTogether`): eine Liste über alle Tracker-Projekte und Verbindungen
  - je Zeile eine Marke für die Quelle; „Beginnen“, Vorschau und Browser gelten dem Projekt der Zeile
  - gemeinsamer Filter (nur offene, mir zugewiesen, Label bzw. Tag) und gemeinsame Sortierung (zuletzt geändert, offene zuerst, Quelle); beides gilt bis zum Ende der IDE
  - für „mir zugewiesen“ fragt Atlas einmal je Verbindung den Anmeldenamen und merkt ihn lokal
  - ist eine Verbindung nicht erreichbar, steht sie als Hinweis unter der Liste, die übrigen bleiben stehen
- Rechte vorab (`issues.rights`): Bedienelemente, für die im Tracker ein Recht fehlt, sind gleich grau, mit Schloss und Grund als Tooltip („Kein Recht ‚Issue bearbeiten‘ in ATL“)
  - gesperrt werden „Beginnen“ (nur, wenn es den Tracker nachführt), Kommentar, „Anhängen …“, Unteraufgabe und Verknüpfung, Checkliste, die Felder der Feldleiste, Ziehen und „Mir zuweisen“ im Board, der Zustand in der Statusleiste, „Prüfen …“, Zeitbuchung und „Neues Issue“; „Als Kommentar anhängen“ bei bekannten Fehlern im Debugger fehlt ohne das Recht
  - „Beenden“ bleibt immer bedienbar; im Dialog sind nur die Abschnitte gesperrt, die der Tracker ablehnen würde
  - YouTrack nennt die Rechte über den Hub, GitHub über die Rolle im Repository (in archivierten ist alles gesperrt); eigene Issues darf man in beiden meist auch ohne dieses Recht ändern
  - gelesen wird im Hintergrund; „Aktualisieren“ in „Meine Issues“, im Issue-Fenster oder im Board und ein neuer Zugang lesen sie neu
  - Karten aus GitHub Projects lassen sich immer ziehen, das Projekt hat eigene Rechte; „Weiterarbeiten“ auf einem gemerkten Branch ist nie gesperrt
  - sind die Rechte nicht bekannt (kein Zugriff auf den Hub), bleibt alles bedienbar; Workflow-Regeln können auch mit Recht ablehnen

### Abfragen

- mehrere benannte Abfragen (`issues.queries`, je Verbindung und Tracker-Projekt) mit Klappliste im Kopf von „Meine Issues“ (`issues.queryPicker`)
- Trefferzahl hinter jeder Abfrage (`issues.counts.queries`): vom Tracker gezählt, ohne die Issues zu laden, alle zehn Minuten und mit „Jetzt abfragen“; aus = nur die Zahl der zuletzt geladenen Liste
- in YouTrack gespeicherte Suchen (`issues.savedQueries`) unter „Aus YouTrack“, als „meine“ oder „geteilt“ gekennzeichnet:
  - die gewählte Suche merkt sich Atlas je Projekt; gibt es sie nicht mehr, gilt die erste passende Abfrage
  - „In Atlas übernehmen“ kopiert eine Suche in die eigenen Abfragen, dort lässt sie sich ändern
- „Zusätzlich filtern …“ grenzt die gewählte Abfrage ein, bis die IDE endet: Enter wendet an, Esc hebt auf
- mehrere Issues mit einem Befehl ändern (`issues.bulkCommands`): „Auswählen“ über der Liste zeigt an jeder Zeile ein Kästchen
  - Klick oder Strg+Klick hakt eine Zeile an, Umschalt+Klick einen Bereich; „Alle Treffer (37)“ holt auch die Issues, die die Kachel nicht zeigt (höchstens 100); Esc beendet die Auswahl
  - „Befehl …“ öffnet den Dialog: YouTrack-Befehle in der Sprache des Servers mit Vorschlägen, bei GitHub `label:`, `assignee:` und `milestone:`, mit `-` davor zum Entfernen
  - vor dem Anwenden prüft Atlas den Befehl, zeigt alle betroffenen Issues und fragt nach; ohne Rückfrage ändert es nichts
  - höchstens 50 Issues je Lauf, eins nach dem anderen, mit „5 von 12“ und „Anhalten“
  - hinter jedem Issue steht das Ergebnis: geändert, abgelehnt mit Grund oder unklar; was nicht geändert ist, bleibt ausgewählt
- Hilfe beim Tippen (`issues.queryAssist`) im Dialog „Abfrage bearbeiten“, in der Tabelle „Abfragen“ der Einstellungen, in „Zusätzlich filtern“ und bei der Issue-Suche der Befehlspalette:
  - Vorschläge für Felder und Werte in der Sprache des YouTrack-Servers; Enter oder Tab übernimmt
  - eine Wellenlinie unter dem, was der Tracker nicht versteht, mit „Meintest du …“
  - bei GitHub die bekannten Suchwörter ohne Netz; ohne Verbindung keine Hilfe und keine Meldung
- die frühere einzelne Abfrage wird „Standard“
- Dialog „Abfrage bearbeiten“ mit Vorlagen (YouTrack auf Deutsch und Englisch) und „Testen“:
  - nennt die Ursache (kein Token, abgelehnt, Projekt unbekannt, Abfrage abgelehnt mit der Meldung des Trackers, Antwort nicht lesbar) samt gesendeter Abfrage
- „Prüfen“ erkennt eine deutsche YouTrack-Oberfläche, die Vorgabe-Abfrage folgt ihr

<a id="window-atlasissue"></a>
### Issue-Vorschau

- im andockbaren Fenster *Atlas-Issue* (`issues.preview`: Klick auf ein Issue in „Meine Issues“ oder *Issue anzeigen …*)
- mit Beschreibung als Markdown, Feldern, Kommentaren, Anhängen, verknüpften Issues, Zurück/Vor
- 7 Tage Zwischenspeicher ohne Netz
- Tags (YouTrack) bzw. Labels (GitHub) als Chips in den Farben des Trackers unter dem Titel (`issues.tags`):
  - „+“ öffnet eine filterbare Liste ohne die schon gesetzten, „×“ entfernt ein Tag; ohne Zugang oder Recht (GitHub: mindestens Triage) nur Anzeige
  - lehnt der Tracker ab, steht sein Grund im Fenster und die Tags bleiben
  - klein auch in den Zeilen von „Meine Issues“ und auf den Karten des Boards
  - ein Klick auf einen Chip grenzt „Meine Issues“ auf dieses Tag ein (`tag: {Name}` bzw. `label:Name`, zusätzlich zur gewählten Abfrage), auf dem Board füllt er das Suchfeld
- „★ Beobachten“ in der Leiste setzt den Stern in YouTrack, „★ Beobachtet“ nimmt ihn zurück; in „Meine Issues“ stehen „Beobachten“ und „Nicht mehr beobachten“ im Kontextmenü (GitHub hat nichts Vergleichbares)
- Kommentare mit eingeschränkter Sichtbarkeit tragen ein Schloss, die Namen der Gruppen bzw. Benutzer und einen farbigen Rand (YouTrack)
- Feldleiste zum Ändern der Felder (`issues.preview.fields`), rechts neben dem Inhalt, im schmalen Fenster unter dem Kopf:
  - YouTrack: alle eigenen Felder in der Reihenfolge des Projekts, dahinter Boards und Projekt; GitHub: Zuständige, Labels und Meilenstein, die Felder eines GitHub-Projekts fehlen noch
  - Klick auf den Wert (Tastatur: Tab, dann Enter) öffnet die Auswahl: Werteliste mit Suche und „Ich“ oben bei Personen, Häkchen bei mehreren Werten, sonst eine Eingabe, die Atlas vor dem Schreiben prüft; Esc verwirft
  - ein Zustand mit festen Übergängen zeigt nur die erlaubten; „Mit Kommentar …“ oder Strg+Klick fragt vorher nach einem Kommentar
  - die Änderung geht sofort an den Tracker; lehnt er ab, bleibt der alte Wert, und seine Meldung steht unter dem Feld
  - ein Wechsel des Projekts fragt vorher nach, weil sich die Kennung des Issues ändert
  - ohne Token, Verbindung oder das nötige Recht im Tracker (`issues.rights`) nur lesbar; das Schloss nennt im Tooltip den Grund
  - `issues.preview.hiddenFields` blendet Felder aus, z. B. „Geschätzter Aufwand, Subsystem“
- Issue-Kennungen in Beschreibung und Kommentaren als Links (`issues.preview.issueLinks`):
  - `#42`, `owner/repo#42` und `ATL-12` wie im Code erkannt, nicht in Codeblöcken; Kürzel nur aus eingetragenen Tracker-Projekten
  - Klick öffnet das Ziel in der Vorschau, auch aus einer anderen Verbindung mit deren Token; ohne Zugang im Browser
  - dahinter der Zustand aus dem Zwischenspeicher, z. B. „#42 (offen)“; unbekannte lädt Atlas nach dem Issue nacheinander nach, höchstens 20
- Checklisten (`- [ ]`) zum Abhaken direkt in der Vorschau mit Fortschritt „3/5“ in Kopfzeile und Statusfeld (`issues.preview.checklists`, `issues.checklistStatus`)
- Textfelder aus YouTrack als eigene Abschnitte unter der Beschreibung (`issues.preview.textFields`, einzelne ausblenden mit `issues.preview.hiddenTextFields`):
  - Akzeptanzkriterien (`issues.acceptanceFields`) lassen sich abhaken und ergänzen, der Kopf zeigt „Akzeptanz 1/3“
  - „Beenden …“ nennt offene Akzeptanzkriterien ganz oben, sperrt aber nichts; „Anzeigen“ springt in der Vorschau dorthin
- Punkte der Checkliste mit Tests verknüpfen (`issues.checklistTests`, mit dem Modul Tests):
  - Rechtsklick auf den Punkt: „Mit Test verknüpfen …“ (Fenster „Tests wählen“ mit Suche) oder „Test am Cursor verknüpfen“
  - hinter dem Punkt eine Marke je Test mit dem letzten Stand (grün, rot, nicht gelaufen); Klick springt zum Test, Doppelklick führt ihn aus
  - sind alle Tests eines offenen Punkts grün: „1 Punkt ist jetzt durch Tests belegt · Abhaken“, auf Wunsch nach einem Lauf dieser Tests ohne Rückfrage (`issues.checklistTests.autoCheck`, Vorgabe aus)
  - ein abgehakter Punkt mit rotem Test bekommt eine Marke und bleibt abgehakt
  - „Beenden“ nennt Punkte ohne Test und mit rotem Test, hält aber nicht auf
  - die Verknüpfungen liegen nur auf diesem Rechner; steht ein Punkt nicht mehr in der Beschreibung, wird seine Verknüpfung als verwaist gezeigt und lässt sich lösen
- Abhängigkeiten und Unteraufgaben als Baum (`issues.preview.links`):
  - hängt ab von, blockiert
  - Unteraufgaben mit Fortschritt 2/3
  - Unteraufgabe anlegen und verknüpfen direkt aus der Vorschau
- Warnung beim „Beginnen“, solange ein blockierendes Issue offen ist (`issues.warnBlocked`)
- Reiter *Entwicklung* (`issues.preview.development`):
  - die Branches des Issues (Vorsprung/Rückstand, Wechseln)
  - Commits (Diff, Sprung zur Änderung)
  - Pull Requests mit CI-Ampel (GitHub) bzw. mit Autor und Zustand aus der VCS-Anbindung von YouTrack, dort auch die verknüpften Änderungen
  - die geänderten Units nach Projekt
- Reiter *Verlauf* (`issues.preview.history`):
  - wer wann was geändert hat, das Neueste oben, mit altem (durchgestrichen) und neuem Wert; der Tooltip nennt den genauen Zeitpunkt
  - „Nur Felder“ blendet Kommentare, Verknüpfungen, Erwähnungen, Anhänge, Titel und Beschreibung aus, „Alles“ zeigt sie
  - „Ältere …“ lädt bei YouTrack die nächsten 50 Einträge; bei GitHub kommt der ganze Verlauf auf einmal, höchstens 1000 Einträge (bei mehr fehlen die neuesten, das steht darunter)
- Bilder der Personen (`issues.avatars`) in Kommentaren, Verlauf und Feldleiste, auf den Karten im Board, in „Meine Issues“, in der Personensuche des Kommentar-Editors und in Meldungen:
  - ohne Bild ein Kreis mit Initialen, die Farbe je Person immer dieselbe; aus: nur Namen
  - die Feldleiste zeigt den Kreis bei genau einer Person im Feld
  - geladen wird im Hintergrund, nur per https vom eingetragenen Server bzw. vom Bildserver von GitHub; die Bilder bleiben 7 Tage auf der Platte
- Stimmen und Reaktionen (`issues.reactions`):
  - im Kopf die Zahl der Stimmen („▲ 7 Stimmen“), ein Klick stimmt ab bzw. nimmt die eigene Stimme zurück; bei GitHub zählt dafür die Reaktion „+1“ am Issue
  - für das eigene Issue lässt YouTrack keine Stimme zu, dann ist das Abzeichen gesperrt; der Tooltip nennt den Grund
  - unter jedem Kommentar die Reaktionen mit Anzahl und den Personen im Tooltip, „＋“ öffnet die Auswahl
  - die Änderung ist sofort zu sehen und geht gleich an den Tracker; lehnt er ab, gilt wieder der alte Stand, und der Grund steht in der Fehlerzeile
  - Reagieren braucht im Tracker dasselbe Recht wie Kommentieren (`issues.rights`)
  - „Meine Issues“ zeigt die Stimmen je Zeile; „Nach Stimmen sortieren“ im Kontextmenü bzw. die Sortierung „Stimmen“ bei „Alle zusammen“ stellt die meisten nach oben

### Issues im Code

- hinter `unit …;` steht, wie viele offene Issues die Unit erwähnen, mit den ersten drei Kennungen (`issues.counts.editor`):
  - ein Klick zeigt sie in „Meine Issues“, ohne diesen Bereich im Ergebnisfenster
  - gefragt wird nur für sichtbare Units und höchstens alle zehn Minuten; ohne Treffer oder Verbindung kein Hinweis
- Issue-Kennungen wie `ATL-123` oder `#42` in Kommentaren gepunktet unterstrichen (`issues.codeLinks`):
  - mit Kurzvorschau beim Überfahren
  - Strg+Klick in die Vorschau
  - eigenes Rechtsklick-Menü
- Zeilenhistorie (`issues.blameLinks`, Git `log -L` und SVN):
  - zeigt die Kennungen der Commit-Nachricht, ihr Hover Titel und Zustand je Kennung
  - Strg+Klick öffnet die Vorschau
  - *Issues zu dieser Methode* listet alle Issues, deren Commits die Methode (bzw. Unit) am Cursor geändert haben, mit Anzahl der Commits und Unterschied
- Pull Request zum Commit im Hover der Zeilenhistorie (`issues.blame.pullRequests`, ab 2.6.0, nur GitHub):
  - nennt Nummer, Titel und Zustand (offen, Entwurf, gemergt, geschlossen); ein Klick öffnet ihn im Browser, *Begründung anzeigen …* seinen Text in der Issue-Vorschau
  - Issues, die der Pull Request schließt („Closes #412“ im Text oder bei GitHub unter „Development“ verknüpft), stehen mit Titel und Zustand darunter
  - Atlas fragt erst beim Überfahren, im Hintergrund und je Commit einmal; erneut nur, solange ein Pull Request offen ist (höchstens täglich) oder es noch keinen gibt (je nach Alter des Commits täglich, wöchentlich oder monatlich). Ohne Netz, ohne Token oder an der Grenze der API bleibt der Hover wie ohne diese Funktion.
  - Mit YouTrack als Tracker braucht es zusätzlich eine Verbindung zu GitHub; das Repository liest Atlas aus `origin`. Ist `origin` ein Fork, fehlen Pull Requests, die nur das ursprüngliche Repository kennt.
- Hinter einem Merge zeigt der Hover den Commit, der die Zeile wirklich geändert hat, und nennt den Merge („Merge r48302 übersprungen“, ab 2.6.0): bei SVN über die Merge-Verfolgung (`svn:mergeinfo`), bei Git den Merge-Commit, der den Commit in den Branch gebracht hat
- Offene Issues, die eine Unit nennen (`issues.mentions`, Vorgabe aus; GitHub und YouTrack):
  - gesucht wird in Titel und Beschreibung, auf Wunsch auch in Kommentaren (`issues.mentions.comments`), nach dem Namen der Unit, nach `TKlasse` und `TKlasse.Methode`, nach `Datei.pas:120` und nach Permalinks auf Zeilen (mit Commit; ein Verweis auf einen Branch zählt wie `Datei.pas:120`)
  - es zählen nur Units des Projekts und Klassen, die der Server genau einer dieser Units zuordnet; dafür muss der Atlas-Server laufen; eine gleichnamige Datei außerhalb des Projekts bleibt ohne Leiste und Marken
  - in einer Projektgruppe zählt bei gleichen Namen das aktive Projekt; was nur ein anderes Projekt der Gruppe enthält, zählt auch. Mit `index.projectGroup` aus kommen die Units eines Projekts dazu, sobald es aktiv ist und eine Datei davon offen war
  - eine Leiste über dem Editor nennt Anzahl und Kennungen, „Anzeigen“ öffnet die Liste, „Für diese Unit ausblenden“ hält auch nach einem Neustart
  - hinter dem Kopf einer genannten Klasse oder Methode stehen bis zu drei Marken mit der Kennung, mit Kurzvorschau, Strg+Klick und Menü wie bei den Kennungen in Kommentaren; ab welcher Genauigkeit, sagt `issues.mentions.minimumKind` (`unit`, `symbol`, `line`)
  - *Offene Issues zu dieser Unit* zeigt Issues und Stellen im Ergebnisfenster und blendet eine ausgeblendete Leiste wieder ein
  - geholt wird höchstens stündlich im Hintergrund und bei „Tracker jetzt abfragen“ in „Meine Issues“; Atlas merkt sich nur Kennung, Titel und die genannten Stellen, nicht den Text der Issues
  - eine Zeilenangabe ohne Commit ordnet Atlas keiner Methode zu, weil sie sich auf einen alten Stand bezieht; ein Permalink trifft die Methode, die in seinem Stand an der Zeile stand

### Issue anlegen

- „Issue anlegen …“ aus dem Editor (Auswahl bzw. TODO unter dem Cursor, Fundstelle, Methode, Branch, Codeausschnitt als eigenes Häkchen) und aus Befunden der Atlas-Prüfung
- mit Vorschau vor dem Senden
- danach `// TODO ATL-130: …` im Code, Kennung in der Zwischenablage
- Fehler-Issue aus einem Absturz- oder Leckbericht und aus der Exception-Leiste (#2643):
  - Titel aus Exception-Klasse, oberster eigener Routine und Meldung, ohne Adressen, Zahlen und Pfade
  - eigene Rahmen als `Datei.pas:Zeile`, bei GitHub als Verweis ins Repository, sobald der Commit auf dem Server liegt und der Tracker zum Repository der Arbeitskopie gehört; der volle Stapel eingeklappt
  - Version von Atlas und Delphi, Plattform, Branch und Commit; der Stand des letzten lokalen Builds (`build.sourceInfo`) geht vor dem der Arbeitskopie und heißt im Entwurf auch so, denn ein eingefügter Bericht kann von einer anderen Programmversion stammen; mit nicht eingecheckten Änderungen gebaut steht „geändert“ dabei, und Verweise ins Repository entfallen
  - Abschnitte „Schritte“, „Erwartet“ und „Tatsächlich“; Pfade, Benutzer- und Rechnernamen bleiben draußen
  - Typ bzw. GitHub-Vorlage für Fehler ist vorgewählt; die Teile landen in den Feldern der Vorlage (`{finding}`, `{stack}`, `{version}` in `issues.github.templateFields`)
- Ähnliche Issues, bevor ein Duplikat entsteht (#3805): Kasten „Gibt es schon?“ unter dem Titel, der dem Tippen verzögert folgt
  - bis zu fünf Treffer mit Kennung, Titel, Zustand und Alter, offene zuerst, erledigte gedämpft
  - gesucht wird nach den stärksten Begriffen des Titels, ohne brauchbaren Titel nach der Ausnahme oder der ersten Zeile der Beschreibung, nie nach dem, was eine GitHub-Vorlage mitbringt; bei einem Fehler-Issue nach Exception-Klasse und Routine, solange der vorgeschlagene Titel steht
  - „Öffnen“ zeigt das Issue im Fenster „Atlas-Issue“, mit Strg im Browser; der Dialog bleibt offen
  - „Stattdessen kommentieren“ schließt den Dialog ohne Anlegen und öffnet das Issue mit Titel und Text des Entwurfs im Kommentarfeld; gesendet wird erst dort (`issues.preview`, `issues.syncState`)
  - „Anlegen“ bleibt immer möglich; die Suche läuft im Hintergrund, bei einem Fehler des Trackers fehlt nur der Kasten
  - passt der Dialog mit Kasten, Vorlage und Hinweisen nicht auf den Bildschirm, rollen die Felder; Stand und Knöpfe bleiben sichtbar
- Fehlerbericht prüfen, bevor er hinausgeht (#2646): Zeilen „Hinweise“ unter der Beschreibung, die dem Tippen kurz verzögert folgen
  - nur bei Fehlern: Typ bzw. Label „Bug“, „Fehler“ und ähnliche oder eine Vorlage mit diesem Namen, Typ oder Label
  - keine Version genannt: Knopf fügt die des aktiven Projekts aus den Projektoptionen ein, die von Atlas nur im Repository von Atlas oder wenn die Vorlage `{version}` nutzt
  - Schritte, erwartetes und tatsächliches Verhalten fehlen oder sind leer, Schritte ohne Nummern: einfügen, ausfüllen, nummerieren
  - Zwischenüberschriften gehören zu ihrem Abschnitt, ebenso eine zweite Kopfzeile derselben Art wie in der Standardvorlage von GitHub
  - Pfade, Benutzer- und Rechnernamen: anonymisieren nach den Regeln der Fehlerberichte; Bibliothekspfade von Delphi und Verweise in das GitHub-Repository des Trackers bleiben
  - GitHub-Formular: leere Pflichtfelder stehen in den Hinweisen, ihre Beschriftung in der Warnfarbe
  - „Anlegen“ bleibt immer möglich, Strg+Z nimmt die Änderung eines Knopfs zurück

Einstellungen: `issues.create`, `issues.create.includeCode`, `issues.create.fromCrash`, `issues.create.bugCheck`, `issues.create.duplicates`

### Beginnen, Beenden, Kommentieren

- „Beenden“ prüft zuerst, ob das Issue fertig ist (`issues.finishCheck`), im Fenster „#1926 beenden“:
  - **Checkliste:** erledigt und gesamt, offene Punkte im Wortlaut
  - **Betroffene Tests** zu den geänderten Units mit dem letzten Ergebnis (`issues.finishCheck.tests`); „Jetzt laufen lassen“ führt genau diese aus, bei mehreren Testprojekten je Klick die des nächsten
    - Ergebnisse von vor der letzten Änderung zählen nicht als grün, auch nicht, wenn danach ein altes Testprogramm ohne Build lief (`tests.buildFirst` aus); Tests mit `[Ignore]` zählen gar nicht
    - geänderte Units, die in keinem offenen Projekt liegen, nennt das Fenster; zu ihnen sind keine Tests bekannt
    - sind alle Tests nötig, liest Atlas ihre Units beim ersten Mal im Hintergrund; so lange wird der Abschnitt noch geprüft
  - **Befunde in geänderten Zeilen** gegen den Abzweigpunkt des Branches, Doppelklick springt zur Stelle (`issues.finishCheck.findings`)
  - verglichen wird mit `issues.branchBase`, ohne Angabe mit dem Hauptzweig des Projekts, sonst mit main bzw. master; zweigen neue Branches vom Stand auf dem Server ab (`vcs.branch.git.base`), zählt zuerst dieser
  - bei SVN und auf einem Branch ohne eigene Commits zählen nur nicht übertragene Änderungen, das steht dabei
  - geprüft wird nur die erste Arbeitskopie des Projekts (`issues.projects`, `paths`); die weiteren nennt das Fenster als nicht geprüft und sagt dann „Alles Geprüfte ist grün“ statt „Alles grün“
  - ungespeicherte Quelltexte der Arbeitskopie nennt das Fenster; Tests und Befunde gelten dann nicht als geprüft
  - geprüft wird der Stand beim Öffnen; wer danach weitere Dateien ändert, öffnet das Fenster neu
  - die Prüfung läuft im Hintergrund, die IDE bleibt bedienbar; was nach `issues.finishCheck.timeoutSeconds` (20 s) fehlt, steht als „nicht geprüft“ da
  - „Beenden“, wenn alles Geprüfte grün ist, sonst „Trotzdem beenden“; „Ohne Prüfung beenden“ geht, solange etwas fehlt oder rot ist
  - **Einschätzung KI-Anbieter (Vermutung)**, Vorgabe aus (`assistants.finishCheck`): welche Punkte der Checkliste die Änderung vermutlich belegt, je Punkt Datei, Zeile und Grund oder „nicht erkennbar“; Doppelklick springt zur Stelle
    - sie hakt nichts ab, ändert weder Urteil noch Knöpfe, und „Beenden“ wartet nicht auf sie; „nicht erkennbar“ heißt nicht, dass der Punkt fehlt
    - an den Anbieter gehen die ersten 45 Punkte der Checkliste (wie viele übrig sind, steht dabei), Namen und Methoden der geänderten Units und Include-Dateien (Pfade nur innerhalb der Arbeitskopie) und ihre geänderten Zeilen in gekürzter Form, zusammen höchstens 48.000 Zeichen, eine Anfrage je Beenden; auch neue Units, die noch nicht versioniert sind, gehören dazu
    - Dateien unter `assistants.exclude` bleiben hier; wie viele das sind, steht dabei. Das gilt auch, wenn Git die Arbeitskopie anders nennt als die IDE (subst- und Netzlaufwerke); im Zweifel bleibt eine Datei hier
    - Atlas zeigt nur Stellen, die wirklich zu den gesendeten Zeilen gehören; erfundene fallen weg
    - `issues.finishCheck.timeoutSeconds` zählt für sie ab ihrem eigenen Beginn; langsamen lokalen Modellen mehr Zeit geben (wirkt bis 60 s, so lange wartet Atlas höchstens auf eine Antwort)
- mit `issues.syncState`:
  - „Beginnen“ setzt Zustand, Zuweisung und Kommentar im Tracker.
  - „Beenden“ öffnet einen Dialog mit Zielzustand, Kommentar ({branch}, {commits}, {pr}) und Übergabe.
  - Die Vorschau hat ein Kommentarfeld (Strg+Enter).
- erweiterter Kommentar-Editor (`issues.commentEditor`) in Vorschau und Beenden-Dialog:
  - `@` schlägt Tracker-Benutzer vor, `#` und `ATL-` Issues
  - Strg+B/Strg+I/Strg+Umschalt+K formatieren
  - Reiter Vorschau
  - Textbausteine mit {branch}, {commit}, {issue} und {version} (`issues.commentSnippets`)
  - Entwürfe je Issue
- Sichtbarkeit von Kommentaren (YouTrack): Klappliste „Für alle“ oder eine Gruppe
  - am Kommentarfeld des Issue-Fensters, in „Beenden …“, „Prüfen …“, „Mit Kommentar …“ in der Statusleiste, beim Verschieben im Board und bei „An Issue anhängen …“
  - bei „An Issue anhängen …“ gilt die Wahl für den Kommentar; die Dateien sehen alle, die das Issue sehen
  - Vorgabe je Tracker-Projekt (`issues.projects`, Feld `commentVisibility`); die Wahl gilt, bis das Fenster geschlossen wird
  - gibt es die Gruppe nicht mehr, wird nichts gesendet und der Text bleibt stehen; für alle sichtbar wird ein eingeschränkter Kommentar nie
  - GitHub kennt keine Sichtbarkeit, dort fehlt die Liste

### Zeiterfassung

- mit `issues.timeTracking` erfasst Atlas die Arbeitszeit je Issue:
  - Statusfeld „ATL-123 · 1:25“
  - Leerlauf hält an, Pause, Korrigieren, *Offene Zeitbuchungen …*
- bietet beim Beenden an, sie in YouTrack als Work Item zu buchen (gerundet, Arbeitstyp, Text aus den Commits; GitHub als Kommentar)
- bei YouTrack zeigt *Offene Zeitbuchungen …* im Reiter „Diese Woche“ die schon gebuchte Zeit je Issue, Arbeitstyp und Tag (`issues.timeWeek`); geladen wird erst dort, gespeichert nichts

<a id="window-atlasboard"></a>
### Board und Sprint

- Board im andockbaren Fenster *Atlas-Board* (`issues.board`):
  - aktueller Sprint des YouTrack-Agile-Boards bzw. des GitHub-Projekts als Spalten mit Karten
  - „Nur meine“, Suche
  - Ziehen ändert nach Rückfrage den Zustand im Tracker und folgt dem Workflow von YouTrack:
    - unter einer Zustandsmaschine löst Atlas den passenden Übergang aus wie das Board von YouTrack
    - Spalten, die der Workflow ausschließt, leuchten nicht auf
    - die Statuszeile nennt die erlaubten Übergänge
  - Klick öffnet die Vorschau, Doppelklick beginnt
- Bereich *Sprint* auf der Startseite (`welcomePage.sprint`):
  - aktueller Sprint mit Resttagen, eigenen Zahlen, „Team übrig“ und Burndown
  - bei YouTrack folgt der Burndown dem Bericht des Sprints und sinkt auch, wenn Issues entfernt oder Schätzungen verkleinert werden (`issues.sprint.report`); Atlas liest den Bericht nur und rechnet ohne ihn selbst
  - Vergleich mit dem Vorsprint und Velocity der letzten drei Sprints
  - Klick auf die Zahlen filtert „Meine Issues“
- Bereich *Versionen* (GitHub: *Meilensteine*) auf der Startseite (`welcomePage.versions`) und im Fenster *Atlas-Board*:
  - je unveröffentlichter Version Name, Release-Datum, Balken erledigt/offen/blockiert und Zahlen, die früheste zuerst
  - Klick oder Enter zeigt die offenen Issues der Version in „Meine Issues“; zeigt der Bereich das Projekt gerade nicht oder ist er ausgeschaltet, öffnet sich die Version im Browser. Das Kontextmenü öffnet die Version im Browser
  - *v2.2.0 als veröffentlicht markieren …* bzw. *Meilenstein v2.2.0 schließen …* fragt vorher nach; sind noch Issues offen, bietet Atlas danach an, sie zu verschieben
  - *3 offene Issues verschieben …* zeigt die Issues zum An- und Abwählen und die Zielversion; geschrieben wird erst nach der Bestätigung, andere Versionen eines Issues bleiben
  - abgelehnte Issues nennt die Meldung mit Grund, ein laufendes Verschieben lässt sich abbrechen
  - fehlt das Recht dazu, ist der Befehl gesperrt und nennt den Grund im Tooltip

<a id="window-atlasflowmap"></a>
### Ablauf-Karte

- Fenster *Atlas-Ablauf* (Ansicht › Atlas › Ablauf, Befehl *Atlas.FlowMap*, `issues.flowMap`, nur YouTrack):
  - genutzte Übergänge zwischen den Zuständen mit Anzahl, mittlere Verweildauer je Zustand, offene und eigene Issues
  - Liste „Liegt lange“: Issues, die länger als `issues.flowMap.stuckDays` Tage im selben Zustand stehen
  - Zeitraum `issues.flowMap.days` (7–365 Tage)
  - *Als Markdown kopieren* legt Zustände, Übergänge und „Liegt lange“ als Tabellen samt Stand der Daten in die Zwischenablage, das Kontextmenü auch als JSON

### Suche in der Befehlspalette

Issues in der Befehlspalette suchen (`issues.paletteSearch`: `#Text`, `#42` oder `ATL-12`). Ein leeres `#` zeigt die zuletzt geöffneten.

| Taste | Wirkung |
|---|---|
| Enter | Vorschau |
| Strg+Enter | beginnen |
| Umschalt+Enter | Browser |
| Strg+C | Kennung kopieren |

### Meldungen und Anhänge

- Meldungen zu meinen Issues (`issues.notify`):
  - neue Kommentare, Zuweisungen und Zustandswechsel in der Benachrichtigungszentrale
  - „Öffnen“ springt zum neuen Kommentar
  - was gemeldet wird, sagt `issues.notify.scope`: mir zugewiesen, von mir erstellt, beobachtet (YouTrack), erwähnt; mehrere sind möglich
  - erwähnt mich jemand mit `@` in Kommentar oder Beschreibung, kommt eine eigene Meldung, auch zu fremden Issues; eigene Erwähnungen und solche in Codeblöcken zählen nicht
  - Punkt in „Meine Issues“ bis zum Öffnen
  - Verlauf (#3743, `issues.notify.historyDays`, Vorgabe 30 Tage, höchstens 365): jede Meldung bleibt als eigener Eintrag stehen, gelesen oder ungelesen, auch nach einem Neustart der IDE; „Öffnen“ markiert sie nur als gelesen; 0 = nur für diese Sitzung
- *An Issue anhängen …* (`issues.attach`: Atlas-Menü, Befehlspalette, Vorschaufenster, Statusfeld) schickt in einem Schritt:
  - Bildschirmfoto des laufenden Programms oder des Formulars im Designer (mit Rahmen, Pfeil und Schwärzen)
  - Logdatei (letzte N Zeilen)
  - Debug-Notiz und Exception-Verlauf
  - YouTrack bekommt die Dateien als Anhänge samt Kommentar, GitHub die Texte als Kommentar und die Bilder über die Zwischenablage

## Versionsverwaltung (Git, SVN)

### Seite in den Optionen

Eigene Seite *Tools › Optionen › Atlas › Versionsverwaltung* (#1285) mit:

- Art (`vcs.provider`: automatisch, Git, SVN, aus)
- eigenem Pfad zu git.exe bzw. svn.exe (`vcs.git.path`, `vcs.svn.path`, leer = PATH und übliche Ordner)
  - Ein eigener Pfad gilt allein; fehlt die Datei, sagt Atlas das statt ein anderes Programm zu nehmen.
- „Prüfen“ mit Version und Fundort
- Zeitlimit je Aufruf (`vcs.timeoutSeconds`)
- dem Stand des aktuellen Projekts (Arbeitskopie, Branch bzw. Pfad, Revision, Herkunft der Einstellung)

Die Werte gelten auch für `atlas --changed`.

### Tabelle *Projekte* (#1286, `vcs.projects`)

- legt Art und Hauptbranch je `.dproj`, `.groupproj` oder Ordner fest (z. B. eine Zeile je Paketordner aus SVN-Externals)
- Reihenfolge (dieselbe wie die Tracker-Zuordnung):
  1. der Abschnitt `vcs` der `.atlas`
  2. dann die Zeile der `.dproj`
  3. der geöffneten Projektgruppe
  4. der längste passende Ordner
- Änderungsmarken nehmen die Zeile des Ordners der Unit.
- „Beginnen“ in *Meine Issues* zweigt vom Hauptbranch ab, eingehende Commits greifen darauf zurück.

### Tabelle *Server* (#1287)

- prüft auf Klick, ob Atlas den Server ohne Rückfrage erreicht (`git ls-remote`, `svn info ^/`, 10 s): erreichbar, Anmeldung nötig, nicht erreichbar, kein Server
- *Anmelden …* öffnet eine Konsole, in der Git Credential Manager bzw. SVN fragen und die Anmeldung speichern; Atlas speichert keine Zugangsdaten.
- Abruf, Pull und Push fragen nie nach (`GIT_TERMINAL_PROMPT=0`, `GCM_INTERACTIVE=never`).
- Fehlt die Anmeldung, zeigt *Weiterarbeiten* „Anmeldung am Server nötig – prüfen …“ statt einer leeren Liste.

### *Branch anlegen …* (#1288)

Aufruf: Befehlspalette, Kontextmenü von *Projekte* und „Beginnen“ in *Meine Issues*, solange `vcs.branch.confirm` an ist. Der Dialog zeigt:

- Name
- Basis (Git: origin/main, lokales main, aktueller Branch; SVN: Hauptbranch @ HEAD mit der Revision vom Server oder die Arbeitskopie @ ihrer Revision)
- die SVN-Nachricht
- unter *Was passiert* genau die git- bzw. svn-Befehle, die Atlas danach ausführt, Schritte auf dem Server markiert
- svn:externals werden genannt

#### SVN-Branches (#1290)

- SVN-Branches liegen neben dem Trunk des Projekts (`vcs.branch.svn.location`, Vorgabe `{projektwurzel}/branches/{name}`, aus `^/Kasse/trunk` wird `^/Kasse/branches/<Name>`)
- mit Quelle (HEAD oder Arbeitskopie, Warnung bei gemischter Revision)
- „Danach“: umschalten, frisch in einen Ordner daneben auschecken, den Atlas dann zum Öffnen anbietet, oder nichts
- Commit-Nachricht (`{kennung} Branch für {titel}`)

#### Externals (#1291)

- Die Gruppe „Externals (n)“ zeigt jede Zeile aus `svn:externals` mit Ordner und Quelle und lässt sie:
  - auf die Revision ihrer Arbeitskopie festschreiben,
  - unverändert lassen
  - oder mitverzweigen (das Package wird neben seinen eigenen Trunk kopiert, z. B. `^/Packages/Drucken/branches/<Name>`, und die External-Zeile im neuen Branch über eine schlanke Arbeitskopie umgeschrieben).
- Externals mit fester Revision bleiben.
- Externals aus fremden Repositories und Datei-Externals werden nie mitverzweigt.
- Vorgaben im Unterpunkt *Externals*:
  - `vcs.externals.onBranch`: festschreiben, lassen, fragen
  - `vcs.externals.suggestBranch`: bei lokalen Änderungen, nie, immer
  - `vcs.externals.rules`: eine Regel je Quelle, die längste passende gewinnt
- Festgeschrieben wird ab svn 1.9 mit `svn copy --pin-externals`, wenn alles festgeschrieben wird.
- Nach dem Umschalten baut Atlas den Index neu auf.

#### Git-Optionen fürs Anlegen (#1289, `vcs.branch.git.*`, Gruppe *Git* auf der Seite und im Dialog)

| Option | Werte |
|---|---|
| Basis | `remote` (Vorgabe; vorher `git fetch <Remote> <Hauptbranch>`, scheitert das, fragt Atlas nach dem Dialog „Vom lokalen Stand abzweigen?“ mit dem Zustand des Servers, ohne Dialog bricht es ab), `local` oder `current` |
| Push | `later` oder `now` (`git push --set-upstream`; scheitert nur der Push, bleibt der lokale Branch und die Meldung nennt den Grund) |
| offene Änderungen | `carry`, `stash` (`git stash push --include-untracked -m "Atlas: vor <Name>"`) oder `ask` (mitnehmen, beiseitelegen, abbrechen) |
| `worktree` | legt den Branch in einem eigenen Ordner an (`git worktree add`, `worktreeFolder` mit `{repo}`, `{name}`, `{kennung}`, Vorgabe `..\{repo}-{kennung}`) und bietet danach an, dieselbe `.groupproj` bzw. `.dproj` von dort zu öffnen; einen vorhandenen Ordner lehnt Atlas ab |

Mit `local`, `later`, `carry` und ohne worktree bleibt alles wie bisher.

### „Arbeitskopien …“ (#1292)

- im Projektmenü der Willkommensseite und Atlas-Menü
- zeigt Wurzel, jedes svn-External und jedes Git-Submodul mit Pfad im Repository, Revision („· fest“ bei festgeschriebenen Externals), Änderungen und nach „Server prüfen“ die neuen Commits
- Doppelklick öffnet den Ordner.
- Das Kontextmenü aktualisiert alle, nur diese oder schreibt die Revision fest (mit Rückfrage, ohne Commit).
- „Nicht gesichert“ nennt jede Arbeitskopie mit ihren Änderungen.
- Pull bekommt ein Untermenü „mit/ohne Externals“.

Einstellungen: `vcs.externals.show`, `vcs.externals.update` (mit, ohne, fragen)

### Merge-Risiken vor dem Zusammenführen (#3637)

- **Hauptbranch zusammenführen** und **Merge-Risiken prüfen** in der Befehlspalette (nur Git, Git ab 2.38)
- prüft im Hintergrund wie [`AtlasServer --merge-risks`](Kommandozeile.md), was erst nach dem Zusammenführen nicht mehr passt: geänderte Signaturen, entfernte oder umbenannte Namen und Units, Textkonflikte
- ohne Risiko führt „Hauptbranch zusammenführen“ gleich zusammen
- mit Risiko erscheint über dem Code-Editor eine Leiste „Nach dem Zusammenführen mit <Hauptbranch> passen n Stellen nicht mehr“ mit
  - *Anzeigen*: Stellen und Textkonflikte im Ergebnisfenster, je Stelle mit dem Commit der Gegenseite
  - *Trotzdem zusammenführen* (nicht bei Textkonflikten; die löst man nach einem Merge mit Git selbst)
  - *✕*: schließen, ohne zusammenzuführen
- Nach dem Beenden eines Issues prüft Atlas von selbst (ohne Abruf vom Server); passt alles, steht nur eine Zeile in der Meldungsansicht.
- Zusammengeführt wird nur ohne geänderte und ungespeicherte Dateien. Lehnt Git ab, nimmt Atlas den Versuch zurück und sagt, ob die Arbeitskopie wieder wie vorher ist.

Einstellung: `vcs.mergeRisks` (Vorgabe an). Aus: keine Leiste, und „Hauptbranch zusammenführen“ führt ohne Prüfung zusammen.

### Merge-Konflikte auflösen (#1892)

Enthält eine Datei Konfliktblöcke von Git oder SVN (Zwei- oder Dreiwege), zeigt der Editor sie farbig: die eigene Fassung grün, die andere blau, Basis und Marken grau, passend zum hellen oder dunklen Thema.

- Hinter der ersten Marke jedes Blocks stehen die Knöpfe **Meine**, **Andere**, **Beide** und **Vergleichen**. Eine Wahl ist ein Rückgängig-Schritt.
- *Vergleichen* zeigt beide Fassungen nebeneinander, bei Dreiwege-Marken dazwischen die Basis; auch dort lässt sich eine Fassung übernehmen.
- Die Atlas-Statusleiste zeigt „2 Konflikte“ für alle Dateien der Projektgruppe, die laut `git status` bzw. `svn status` im Konflikt stehen. Ein Klick springt zum nächsten Block, reihum durch alle Dateien, ein Rechtsklick zeigt die Liste der Dateien. Projektdateien (`.dproj`, `.groupproj`) zählen mit, der Sprung lässt sie aus: Die IDE zeigt sie nicht als Text, die Liste nennt die Zeile.
- Befehlspalette: „Nächster Merge-Konflikt“ (`Atlas.NextConflict`) und „Merge-Konflikte …“ (`Atlas.MergeConflicts`), beide auch auf eine Taste legbar.
- Nach dem letzten Block einer Datei fragt Atlas, ob es sie speichern und als gelöst markieren soll (`git add` bzw. `svn resolve --accept working`; SVN räumt dabei `.mine` und `.rNNN` weg). `vcs.conflicts.markResolved`: fragen, nie, immer.
- Öffnet die IDE eine Unit, deren Formular (`.dfm`, `.fmx`) noch Marken enthält, zeigt Atlas das Formular als Text am ersten Block, mit denselben Farben und Knöpfen. Danach lädt es der Designer wieder (Alt+F12).
- Kompilieren und Erzeugen halten an, solange Units, Formulare oder der Projektquelltext vollständige Blöcke enthalten; das Meldungsfenster nennt jede Stelle mit Sprung (`vcs.conflicts.blockBuild`).

Einstellungen (Seite *Versionsverwaltung*): `vcs.conflicts.enabled`, `vcs.conflicts.blockBuild`, `vcs.conflicts.markResolved`. Ausgeschaltet oder ohne das Modul Versionsverwaltung bleibt die Prüfregel `merge-conflict-marker` mit ihren Schnellkorrekturen aktiv.

### Vergleichsbasis der Änderungsmarken (#898, `editor.gitGutter.base`)

Womit die Änderungsmarken vergleichen, unter Git und SVN gleich:

| Basis | Git | SVN |
|---|---|---|
| Letzter Stand der Arbeitskopie (Vorgabe) | `HEAD` | `BASE` |
| Neuester Stand im Repository | `@{upstream}` | `HEAD` |
| Anderer Branch | Name des Branches | Name des Branches |
| Abzweigpunkt vom Hauptbranch | `merge-base` | Kopierpunkt des Branches |

- Der Befehl *Änderungsmarken vergleichen mit …* nennt die jetzige Basis und fragt nach einer anderen. Er steht in der Befehlspalette, unter *Atlas › Versionsverwaltung* und im Kontextmenü des Editors, dort nur in Dateien mit Änderungsmarken.
- Die Wahl gilt für die geöffnete Projektgruppe und bleibt nach einem Neustart erhalten (`%LOCALAPPDATA%\Atlas\compare-base.json`). Für alle anderen gilt `editor.gitGutter.base` (Seite *Editor*). Den Hauptbranch liest Atlas aus `vcs.projects` bzw. der `.atlas`.
- Mit einer anderen Basis nennt das Fenster zum alten Stand sie im Titel, etwa „Stand: Abzweigpunkt von „main““; *Zurücksetzen* holt den Text aus dieser Basis. Die Marken in Übersichtsleiste und Minimap folgen.
- Unter SVN sucht Atlas den anderen Branch neben `trunk` unter `branches`; ein anderer Ort aus `vcs.branch.svn.location` gilt dafür nicht. Liegt der eigene Branch in einem Unterordner (`branches/features/x`), geht der Vergleich mit einem anderen Branch nur, wenn er selbst ausgecheckt ist, nicht das ganze Repository.
- Gibt es die Basis nicht (Branch gelöscht, kein Upstream) oder antwortet der Server nicht, meldet Atlas das einmal und vergleicht mit der Arbeitskopie. Eine Datei, die es in der Basis noch nicht gab, ist ganz grün.

### Alter Stand über dem Code (#898, `editor.gitInlineDiff`)

Zeigt einen geänderten Block an seiner Stelle im Editor statt in einem Fenster daneben, unter Git und SVN gleich.

- Ein Klick auf die Änderungsmarke klappt den Block auf: Der alte Stand steht direkt am Block, die neuen Zeilen sind hinterlegt, geänderte Wörter auf beiden Seiten kräftiger (bei sehr großen Blöcken nur die Zeilen).
- Die Kopfzeile nennt Block und Vergleichsbasis und bietet *Zurücksetzen*, *Block stagen*, *Beiseitelegen*, *Nach Methoden vergleichen*, *Vorige ↑*, *Nächste ↓* und *Schließen*. Ein Klick auf die Basis fragt nach einer anderen.
- Es ist immer nur ein Block offen. Er folgt dem Bildlauf und schließt mit Esc, mit einem Klick auf dieselbe Marke oder sobald sich der Text ändert.
- *Block auf- oder zuklappen*, *Block zurücksetzen* und *Block stagen* gelten für den Block am Cursor und stehen in der Befehlspalette; Auf- und Zuklappen auch unter *Atlas › Versionsverwaltung* und im Kontextmenü des Editors. Eigene Tasten legt das Fenster *Atlas – Tastenkürzel* fest (`keys.commands`).
- Aus (`editor.gitInlineDiff`): Der Klick öffnet wie bisher das kleine Fenster zum alten Stand.

### Block stagen (#898, `editor.gitStageHunks`)

Nimmt unter Git einen einzelnen Block in den Staging-Bereich auf; Quelltext und Datei bleiben, wie sie sind.

- *Block stagen* steht am aufgeklappten Block, im kleinen Fenster zum alten Stand, in der Befehlspalette und im Kontextmenü des Editors.
- Aufgenommen wird der Text im Editor, auch wenn er noch nicht gespeichert ist. Ein schon aufgenommener Block hat eine gestrichelte Marke.
- Steht im Staging-Bereich an derselben Stelle schon etwas anderes, lässt Atlas ihn, wie er ist, und nennt den Grund in der Meldungsansicht.
- Es geht nur, solange die Änderungsmarken mit der Arbeitskopie vergleichen. SVN kennt keinen Staging-Bereich; der Befehl fehlt dort.

<a id="window-atlasshelf"></a>
### Block beiseitelegen (#898, `editor.shelveHunks`)

Nimmt einen geänderten Block aus dem Quelltext und hebt ihn auf, unter Git und SVN gleich.

- *Beiseitelegen* steht am aufgeklappten Block neben *Zurücksetzen*. *Block beiseitelegen* gibt es dazu in der Befehlspalette, unter *Atlas › Versionsverwaltung* und im Kontextmenü des Editors, dort nur in einem geänderten Block. Der Block verlässt den Quelltext als ein Rückgängig-Schritt und erst, wenn er gespeichert ist.
- Das Fenster *Atlas-Beiseitegelegt* (*Beiseitegelegte Blöcke*) zeigt die Blöcke der geöffneten Projektgruppe mit Methode, Stelle, Zeitpunkt und Name; darunter stehen Vergleichsbasis, Revision und die Zeilen.
- *Wieder anwenden* setzt den Block ein, auch wenn darüber Zeilen dazugekommen sind. Hat sich die Umgebung geändert, öffnet Atlas den Vergleich zwischen jetzigem Quelltext und Block und ändert nichts.
- *Zurückholen* (Strg+Z) macht das letzte *Verwerfen* oder *Wieder anwenden* in der Liste rückgängig, bis zum Neustart der IDE.
- Die Blöcke liegen als `.patch`-Dateien unter `%LOCALAPPDATA%\Atlas\Beiseite`, je Projektgruppe in einem Ordner, und überstehen einen Neustart. Ist die Funktion aus, bleiben sie liegen.

### Offene Dateien je Branch (#513, `vcs.sessionPerBranch`)

Atlas merkt sich je Projektgruppe und Branch, welche Dateien offen sind, und stellt sie nach einem Wechsel des Branchs wieder her, unter Git und SVN (`svn switch`) gleich.

| Wert | Nach dem Wechsel |
|---|---|
| `ask` (Vorgabe) | Ein Hinweis bietet *Wiederherstellen*, *Nicht jetzt* und *Immer automatisch* an; er hält die Arbeit nicht auf. |
| `auto` | Atlas stellt die Sitzung ohne Frage wieder her. |
| `off` | Atlas merkt sich nichts; vorhandene Sitzungen bleiben liegen. |

- Zur Sitzung gehören die Dateien in der Reihenfolge der Reiter, die aktive Datei, Cursor, oberste sichtbare Zeile und eingeklappte Bereiche.
- Es zählt der Stand vor dem Wechsel, auch wenn ein anderes Programm den Branch wechselt. Steht die Projektgruppe beim Öffnen auf einem anderen Branch als zuletzt, gilt das auch als Wechsel. Ein kurzer Besuch, bei dem Sie nichts öffnen oder schließen, überschreibt keine gespeicherte Sitzung.
- Der Hinweis erscheint, sobald die IDE vorn liegt. Solange ein Dialog offen ist oder die IDE compiliert, wartet Atlas mit dem Wiederherstellen.
- Wiederherstellen schließt andere unveränderte Dateien. Geänderte und noch nie gespeicherte Dateien sowie Projektdateien bleiben offen. Dateien, die schon offen sind, behalten den Platz ihres Reiters. Was es im neuen Branch nicht gibt oder sich nicht öffnen lässt, überspringt Atlas und nennt die Zahl. Den Quelltext eines Projekts öffnet es nur, wenn das Projekt in der Projektgruppe ist.
- *Sitzung des Branchs speichern* und *Sitzung des Branchs wiederherstellen* stehen in der Befehlspalette und unter *Atlas › Versionsverwaltung*.
- Die Sitzungen liegen unter `%LOCALAPPDATA%\Atlas\Sessions`, nicht im Repository. Ohne Repository und bei losgelöstem HEAD gibt es keine. Ist dieselbe Projektgruppe in zwei IDEs offen, gilt die zuletzt gespeicherte.

### Lokaler Verlauf (#4005, `vcs.localHistory`)

Atlas hält den Quelltext auf diesem Rechner mit der Zeit fest, unabhängig von Git und SVN: jeden gespeicherten Stand und dazu Marken an den Stellen, zu denen man später zurück möchte.

**Was festgehalten wird**

- Der Verlauf gilt für einen Ordner: die Wurzel der Arbeitskopie des aktiven Projekts, ohne Versionsverwaltung den Ordner der Projektgruppe bzw. des Projekts. Beim Wechsel des aktiven Projekts folgt er dessen Ordner.
- Jedes Speichern einer im Editor offenen Textdatei in diesem Ordner, zu einer Unit auch ihr Formular (`.dfm`, `.fmx`). Mehrere Dateien auf einmal („Alle speichern“) ergeben einen Stand. Ändert ein anderes Programm eine offene Datei, zählt das ebenso.
- Einen *Ausgangsstand*, sobald Sie eine Datei zum ersten Mal ändern, die der Verlauf noch nicht kennt: So lässt sich auch der Stand vor der ersten Änderung zurückholen.
- Nicht dabei: `.git`, `.svn`, `__history`, `__recovery`, die Ausgabe- und DCU-Ordner der geöffneten Projekte, eigene Masken, Binärdateien und Dateien über 8 MB.

**Marken**

| Marke | Wann |
|---|---|
| Build ok, Build mit Fehlern | Nach einem Build, den Sie auslösen; die Projekte einer Projektgruppe ergeben eine Marke mit Plattform und Konfiguration. Hintergrund-Prüfungen zählen nicht. |
| Tests grün, Tests rot | Nach einem Testlauf, mit Anzahl. Ein Lauf ohne Tests zählt nicht. |
| Vor Atlas-Umbau | Vor Umbenennen, Refactorings und anderen Änderungen durch Atlas an mehreren Dateien oder Stellen, mit dem Namen des Umbaus. Einfügehilfen beim Tippen setzen keine. |
| Vor einem Befehl | Vor `git pull`, `checkout`, `merge`, `stash` und `svn update`, `switch`, `merge`, wenn Atlas sie ausführt. |
| Eigene Marke | Mit *Marke setzen …* im Fenster (Strg+M), in der Befehlspalette oder unter *Atlas › Versionsverwaltung*, mit einem Namen. |
| Vor Rücknahme | Bevor das Fenster Dateien auf einen Stand zurückbringt. |

- Zu einer Marke gehören auch ungespeicherte Änderungen im Editor, die Projektdateien und Dateien, die ein anderes Programm geändert oder gelöscht hat.
- Das Festhalten läuft im Hintergrund. Vor einem Befehl von Git oder SVN wartet Atlas kurz auf die Marke; gelingt sie nicht, läuft der Befehl trotzdem. Ein voller oder schreibgeschützter Datenträger stört Speichern, Build und Umbau nicht, der Fehler steht im Protokoll.
- Befehle, die Sie im Terminal, über die Versionsverwaltung der IDE oder in einem anderen Programm ausführen, setzen keine Marke.

**Einstellungen** (Seite *Versionsverwaltung*, Gruppe „Lokaler Verlauf“)

| Einstellung | Bedeutung |
|---|---|
| `vcs.localHistory` | Aufzeichnen (Vorgabe an). Abschalten hält alles an, der bisherige Verlauf bleibt liegen. |
| `vcs.localHistory.days` | Tage, die einfache Stände bleiben (Vorgabe 7). Marken bleiben viermal so lange, der jüngste Inhalt jeder Datei immer. Der Stand vor einer Änderung bleibt ab der Änderung so viele Tage, auch wenn er selbst älter ist. |
| `vcs.localHistory.maxMB` | Höchstgröße je Ordner in MB (Vorgabe 500). Darüber fallen zuerst die ältesten einfachen Stände weg, dann die ältesten Marken. |
| `vcs.localHistory.exclude` | Masken zum Auslassen, durch Semikolon getrennt, z. B. `*.rc;Generated` (Vorgabe leer). Was eine neue Maske trifft, verschwindet beim nächsten Aufräumen auch aus dem bisherigen Verlauf. |

Der Verlauf liegt unter `%LOCALAPPDATA%\Atlas\LocalHistory`, je Ordner in einem eigenen, und verlässt den Rechner nicht. Aufgeräumt wird im Hintergrund beim Start und höchstens stündlich. Gibt es einen Ordner nicht mehr, etwa einen gelöschten Worktree, verschwindet auch sein Verlauf, sobald die Aufbewahrung für Marken seit der letzten Aufzeichnung abgelaufen ist; ein abgezogenes Laufwerk zählt nicht als gelöscht.

Festgehalten werden alle Textdateien des Ordners, die im Editor offen sind, auch von Git ignorierte. Die Inhalte sind gepackt, aber nicht verschlüsselt: Dateien mit Kennwörtern nehmen Sie mit `vcs.localHistory.exclude` aus, z. B. `.env;*.pem`.

<a id="window-atlaslocalhistory"></a>
#### Fenster „Atlas-Lokaler Verlauf“

„Lokalen Verlauf anzeigen“ im Atlas-Menü (Abschnitt *Versionsverwaltung*), in der Befehlspalette oder *Ansicht › Atlas › Lokaler Verlauf* öffnet das andockbare Fenster „Atlas-Lokaler Verlauf“. Es zeigt die gespeicherten Stände und die Marken des Ordners und bringt Dateien auf einen davon zurück.

- Oben die Stände, der jüngste zuerst, mit Zeit, Ereignis und Zahl der Dateien; Marken beginnen mit ◆. Die Auswahl grenzt auf Marken, Build, Tests, Umbauten oder eigene Marken ein, das Suchfeld auf Dateien und Marken. Darunter stehen Zahl der Stände und Marken, Tage, belegter Platz und Ordner.
- Unten die Dateien, die sich mit dem gewählten Stand geändert haben, und gedämpft die, die sich erst danach geändert haben. „+4 −1“ zählt die Zeilen, die seit dem Stand dazugekommen und weggefallen sind; sonst steht dort „unverändert“, „gelöscht“ oder „neu“. Ungespeicherte Änderungen im Editor zählen mit.
- „Vergleichen“ (Enter, Doppelklick) zeigt die gewählte Datei: Stand gegen jetzt.
- „Zurücknehmen ▾“ bringt *diese Datei* oder *alle Dateien* des Verlaufs auf den Stand. Strg+Z tut dasselbe: in der Dateiliste für die gewählte Datei, in der Liste der Stände für alle. Atlas zeigt vorher eine Vorschau und setzt die Marke „vor Rücknahme“; hat sich eine Datei bis dahin geändert, nimmt es nichts zurück.
- Gelöschte Dateien legt die Rücknahme wieder an, trägt sie aber in kein Projekt ein: Den Eintrag bringt die Projektdatei des Stands zurück, wenn Sie alle Dateien zurücknehmen. Was es zum Stand noch nicht gab, löscht sie nicht.
- Dateien, deren damaligen Inhalt der Verlauf nicht kennt, die Ihre Masken inzwischen auslassen oder die jetzt über 8 MB groß sind, lässt sie, wie sie sind. Alles Ausgelassene nennt das Fenster.
- Kodierung und Zeilenenden bleiben. Enthält eine nicht geöffnete Datei jetzt nur ASCII ohne BOM, kommt mit den Umlauten auch die Kodierung des Stands zurück.
- Ein Formular, das im Designer offen ist, müssen Sie vorher schließen oder als Text anzeigen. Gehört ein Formular zur Rücknahme, schreibt Atlas nicht geöffnete Dateien direkt, statt sie im Editor zu öffnen.
- Ist eine Datei schreibgeschützt, ändert Atlas nichts und nennt sie. Bricht die Rücknahme mittendrin ab, steht im Fenster, wie viele Dateien schon zurückgenommen sind und wie Sie das rückgängig machen.
- Eine Rücknahme ist eine Änderung wie jede von Atlas: „Letzte Atlas-Änderung zurücknehmen“ macht sie rückgängig, bei einer einzelnen offenen Datei Strg+Z im Editor.
- „Marke setzen …“ (Strg+M) setzt eine eigene Marke. F5 liest neu; neue Stände zeigt das Fenster von selbst. Esc leert die Suche.

### Unterschiede nach Struktur (#3954, `vcs.structureView`)

<a id="window-atlasstructureview"></a>Der Betrachter „Atlas (Struktur)“ steht neben den Betrachtern der IDE zur Auswahl, wo sie Unterschiede zeigt (Reiter *Verlauf*, *Unterschiede*). Er öffnet das andockbare Fenster „Atlas-Strukturvergleich“ und sagt, was sich an Klassen und Methoden geändert hat, statt Zeile für Zeile:

```text
~  TKasse.Buchen(Currency)     geändert (+12 −4)
→  TKasse.ParseBon(string)     verschoben nach Kasse.Bon.pas, Rumpf gleich
✎  FTimeout → FTimeoutMs       nur umbenannt, 7 Stellen
+  TKasse.Storno               neu
4 Änderungen · 18 unverändert, ausgeblendet
```

- Unten steht der Zeilenunterschied nur des gewählten Elements, bei einem überall ersetzten Bezeichner die Stellen mit Zeilennummer.
- Enter oder Doppelklick zeigt die Stelle im Editor, „Zeilenvergleich …“ (Strg+T) beide Stände der ganzen Datei.
- Deklaration und Rumpf einer Methode sind eine Zeile. Methoden stehen mit ihren Parametertypen da; so sind Überladungen zu unterscheiden, und bei geänderten Parametern stehen beide Fassungen: `Buchen(Integer) → Buchen(Integer, string)`.
- „Geändert und in der Datei verschoben“ nennt beides. Hat sich nur die Sichtbarkeit oder der Abschnitt geändert, steht dort `private → public`.
- Auch Units in uses-Klauseln haben eigene Zeilen. Was zu keinem Element gehört, etwa Direktiven, Kopfkommentar und Name der Unit, steht zusammen unter „Übriges“.
- „Nur umbenannt“ heißt: Im Element sind nur Bezeichner überall durch andere ersetzt, und ihre Deklarationen heißen jetzt auch so. Steht an einer Stelle nur ein anderer Name, etwa `True` statt `False`, gilt das Element als geändert.
- „Verschoben nach …“ nennt Atlas nur beim Vergleich der Arbeitskopie mit HEAD bzw. BASE: Nur dann steht fest, welche anderen Units zur selben Änderung gehören (höchstens 50). Bei Sicherungen und älteren Fassungen steht das Element als entfernt.
- Projekte (`.dpr`) und Packages (`.dpk`) vergleicht Atlas wie Units. Lässt sich ein Stand wegen eines Syntaxfehlers nicht lesen oder läuft der Atlas-Server nicht, steht der Grund im Fenster und darunter der Zeilenvergleich.
- Der Vergleich läuft im Hintergrund auf dem Atlas-Server; die IDE wartet nicht darauf. Es ist derselbe wie im Fenster „Atlas-Vergleich“.

<a id="window-atlasbranches"></a>
### Branch-Übersicht und Aufräumen (#2586, `vcs.branches.show`)

„Branches anzeigen“ im Atlas-Menü (Abschnitt *Versionsverwaltung*), in der Befehlspalette oder *Ansicht › Atlas › Branches* öffnet das andockbare Fenster „Atlas-Branches“ mit den Branches des aktiven Projekts, Git und SVN.

- Die Liste nennt je Branch Stand, voraus und zurück gegenüber der *Basis* (Vorgabe: Hauptbranch), letzten Commit, Autor und Issue. Zuerst steht die Liste, Stand und Abstand folgen Branch für Branch im Hintergrund. *Anzeige* und Suchfeld grenzen ein.
- „Umschalten“ (Enter, Doppelklick) wechselt auf den Branch; bei lokalen Änderungen fragt Atlas vorher, ebenso, wenn sie sich nicht feststellen lassen. Gibt es im Editor ungespeicherte Dateien der Arbeitskopie, schaltet Atlas nicht um und bittet darum, sie zuerst zu speichern. Zu einem entfernten Git-Branch ohne lokalen entsteht dabei der lokale mit Upstream.
- „Gemergte löschen …“ (Strg+G) und „Auswahl löschen …“ (Entf) zeigen zuerst einen Dialog mit allen Befehlen. „Entfernte auch“ und `git branch -D` für gleichwertig enthaltene Branches sind darin eigene, ausgeschaltete Häkchen; bei SVN steht dort die Commit-Nachricht. „Gemergte löschen …“ lässt `main`, `master`, `develop`, `trunk` und den Standardbranch des Servers immer stehen, auch wenn der Hauptbranch des Projekts ein anderer ist; einzeln gewählt lassen sie sich löschen.
- Nach der Bestätigung liest Atlas den Stand noch einmal. Branches, die seit der Anzeige neue Commits haben, nicht mehr gemergt, inzwischen ausgecheckt oder verschwunden sind, bleiben stehen und werden genannt. Entfernte Git-Branches müssen dabei in der Basis auf einem der Server (Remotes) enthalten sein, nicht nur in der lokalen; hat kein Remote die Basis, bleiben sie stehen. Hat der Server einen Branch schon nicht mehr (GitHub löscht ihn oft nach dem Pull Request), entfernt Atlas nur die lokale Kopie (`git branch -d -r`).
- Vor dem Löschen hängt Atlas die letzten Stände mit dem Befehl zum Wiederherstellen an die Datei `Atlas\deleted-branches.txt` unter `%LOCALAPPDATA%` an (Kontextmenü „Wiederherstellungsliste öffnen“). Lässt sie sich nicht schreiben, wird nichts gelöscht. Nach `git branch -D` gehören die Commits oft zu keinem Branch mehr; `git gc` räumt solche weg (Vorgabe: wenn sie älter als zwei Wochen sind), deshalb zeitnah wiederherstellen.
- SVN: Die Liste zeigt den Ordner der Branches, der Trunk steht nicht darin; zurück auf den Trunk geht es außerhalb des Fensters.

Einstellung: `vcs.branches.show` (Vorgabe an) blendet Befehl und Fenster aus.

Was gilt:

- Git: lokale und entfernte Branches mit Spitze, aktuellem Branch und gelöschtem Upstream („gone“, nur ein Hinweis), Worktrees aus `git worktree list` mit Ordner.
- Stand je Branch gegenüber der Basis: voraus/zurück (`git rev-list --left-right --count`), „ganz enthalten“ (kein Commit voraus), „gleichwertig enthalten“ (Squash- oder Rebase-Merge: `git merge-tree --write-tree` ergibt den Baum der Basis, ab git 2.41 und ohne Merge-Treiber aus `.gitattributes`) oder „nicht gemergt“.
- SVN: Branches am Ort aus `vcs.branch.svn.location` ohne das letzte Stück `{name}` (aus `{projektwurzel}/branches/{name}` und `^/Kasse/trunk` wird `^/Kasse/branches`), voraus/zurück über `svn mergeinfo --show-revs eligible` in beide Richtungen; keine offenen Revisionen = gemergt. Hat der Branch außer dem Anlegen keine eigene Revision und die Basis auch nichts von ihm übernommen, heißt der Stand „ohne eigene Commits“: Er steht nicht unter „Gemergte löschen“, lässt sich aber einzeln löschen. Ohne Merge-Tracking übernommene Branches bleiben „nicht gemergt“.
- Aufräumen: Gesperrt sind der aktuelle Branch, der Hauptbranch, die Basis und Branches in einem Worktree, je samt dem gleichnamigen lokalen bzw. entfernten Branch, dazu nicht gemergte und unbekannte; gleichwertig enthaltene nur nach eigener Bestätigung (`git branch -D`), entfernte Git-Branches nur mit „Entfernte auch“ (`git push --force-with-lease=… <remote> --delete …`): Hat inzwischen jemand neue Commits auf den Server geschoben, lehnt git das Löschen ab. `git branch -d` vergleicht mit dem verfolgten Branch auf dem Server, ohne einen solchen mit dem aktuellen; wo es ablehnen würde, steht `git branch -D` mit eigenem Häkchen. SVN löscht mit `svn delete <Branch-URL> -m "<Nachricht>"` und ändert damit den Server.
- Vor dem Ausführen stehen alle Befehle fest; dazu gibt es eine Wiederherstellungsliste mit Branch, letzter Spitze und Befehl (`git branch <Name> <SHA>`, `git push origin <SHA>:refs/heads/<Name>`, `svn copy "^/…/<Name>@<Revision>" "^/…/<Name>@"`). Namen mit Sonderzeichen stehen in Anführungszeichen; zu Namen mit `"`, `“`, `”`, `„`, `%`, `$`, `!`, `\` oder einem Gravis fehlt der Befehl, weil eine Shell sie auch dort auswertet, Name und Stand stehen trotzdem da.

### Commit-Nachricht vorschlagen (#2587)

„Commit-Nachricht vorschlagen“ im Atlas-Menü (Abschnitt *Versionsverwaltung*) oder in der Befehlspalette schlägt für das aktive Projekt eine Commit-Nachricht aus den nicht übertragenen Änderungen vor, ohne KI. Die erste Zeile nennt das aktuelle Issue mit Präfix (`issues.commitPattern`) und Titel, darunter stehen die geänderten Symbole.

- Ist der Commit-Dialog der IDE offen und sein Feld leer oder nur mit dem Präfix des Issues gefüllt, trägt Atlas den Vorschlag dort ein, sonst kommt er in die Zwischenablage. Vorhandener Text wird nie ersetzt. Die Meldungsansicht sagt, wo der Vorschlag steht.
- „Commit-Dialog der IDE mit dem Vorschlag füllen“ (`vcs.commitMessage.fillDialog`, ab Werk aus) füllt das Feld unter denselben Bedingungen schon beim Öffnen des Dialogs.
- „Commit-Nachricht mit KI-Assistent verfeinern …“ zeigt den Text des Commit-Dialogs bzw. den Vorschlag in einem eigenen Dialog. Erst „Verfeinern“ schickt diesen Text an den eingerichteten Anbieter, erst „Übernehmen“ ersetzt ihn. Quelltext und Diff gehen nicht mit. Passt das Projekt oder eine der geänderten Dateien zu `assistants.exclude`, geht nichts hinaus, und der Dialog nennt die Datei. Ohne Anbieter fehlt der Befehl.
- Die Open Tools API nennt das Projekt eines Commit-Dialogs nicht. Der Vorschlag gilt deshalb immer für das aktive Projekt und nimmt alle Änderungen seiner Arbeitskopie auf, auch im Dialog abgewählte Dateien.

Das MCP-Werkzeug `suggest_commit_message` liefert denselben Vorschlag (Git: Index, Arbeitsverzeichnis und neue Dateien gegenüber HEAD; SVN: gegenüber BASE samt unversionierter Dateien und Ordner), für Git und SVN im selben Aufbau:

```text
Kasse: Belege lassen sich erneut drucken (#412)

- Kasse.Drucken: neu TBelegDrucker.Erneut, geändert TBelegDrucker.Drucke
- Kasse.Belege: geändert TBelegListe.Auswahl
- Einstellungen: neu kasse.druck.kopien
- Tests: neu Kasse.Tests.Drucken (4 Tests)
- Changelog: 412-belege.md
```

- Erste Zeile: in der IDE das aktuelle Issue, beim Werkzeug der übergebene Titel (`title`), sonst leer zum Ausfüllen.
- Je Unit die neuen, geänderten und entfernten Klassen, Methoden und Routinen; Felder, Konstanten, Variablen und Properties nur gezählt („2 Felder/Konstanten“), mehr als acht Namen je Zustand ebenso („geändert 14 Symbole“). Mitglieder einer neuen oder entfernten Klasse stehen nicht einzeln da.
- „Geändert“ ordnet die geänderten Zeilen den Symbolen zu wie *Betroffene Tests* (#1353); Leerzeilen, Kommentare und Einrückung zählen nicht. Eine Änderung außerhalb jedes Symbols (uses, initialization) ergibt „Unit: geändert“, eine `.dfm`/`.fmx` die Formularklasse („Kasse.Main (Formular): geändert TMainForm“), eine `.inc` die Datei. Eine neue Datei ohne Klassen und Routinen steht als „neu“ da.
- Gelöschte Units erscheinen mit ihren Klassen und Routinen als entfernt.
- Umbenannte Units nennen den alten Namen („Kasse.Beleg: umbenannt aus Kasse.Drucken“), in einen anderen Ordner verschobene und dabei geänderte stehen als „verschoben“ da. Nur verschobene Dateien kommen in eine gemeinsame Zeile („Verschoben: Eins, Zwei“), ab neun als Anzahl. Das gilt für `git mv` und `svn move`, auch von ganzen Ordnern.
- Eigene Zeilen für neue Einstellungen (neue `x-key` in `*.schema.json`), neue DUnitX-Tests je Testunit und Changelog-Fragmente (`changelog.d/*.md`).
- Die Wörter folgen der Sprache von Atlas (Deutsch oder Englisch).

<a id="window-atlasunitcompare"></a>
### Änderungen prüfen (#2585)

„Änderungen prüfen“ im Atlas-Menü (Abschnitt *Versionsverwaltung*), in der Befehlspalette (`Atlas.CheckChanges`) und im Kontextmenü der Projektverwaltung prüft alle nicht übertragenen Änderungen der Arbeitskopie vor dem Commit. Die Prüfung läuft im laufenden Atlas-Server, ungespeicherte Texte zählen mit. Sie meldet dieselben Befunde wie `AtlasServer --check <Ordner> --diff HEAD --include-uncommitted`.

- Umfang: Git gegenüber HEAD samt Index und neuen Dateien, SVN gegenüber BASE; die ganze Arbeitskopie, nicht nur die Projekte der Gruppe. Zu einer geänderten `.dfm`/`.fmx` prüft Atlas die Unit mit, zu einer geänderten `.inc` die Units, die sie einbinden.
- Das Ergebnis steht im Fenster „Atlas-Ergebnisse“: je Datei eine Gruppe mit „✖“ und Anzahl der Befunde, „✓“ ohne Befund oder „–“ für Dateien, die Atlas nicht prüft, und gelöschte. Dateien mit Befunden stehen vorn, Enter und Doppelklick springen an die Stelle.
- Ist eine Projektdatei (`.dproj`, `.dpr`, `.dpk`) oder die `atlas.json` geändert, prüft die Kommandozeile alle Units, die IDE weiter nur die geänderten. Eine Hinweiszeile im Ergebnis nennt die Dateien.
- Die Atlas-Statusleiste zeigt „Änderungen werden geprüft: 12 von 40“ (ein Klick bricht ab), danach „✓ Änderungen sauber“ (grün) oder „2 Befunde in Änderungen“ (gelb, mit Fehlern rot; ein Klick zeigt das Ergebnis). Die Zeile gilt nur für den geprüften Stand: Sie verschwindet, sobald eine Datei der Arbeitskopie gespeichert wird, sich ein ungespeicherter Text oder eine geprüfte Datei auf der Platte ändert, nach einem Commit oder Wechsel des Branchs und mit einem Projekt aus einer anderen Arbeitskopie.
- Läuft der Server noch nicht oder lädt er Projekte und Index, wartet die Prüfung und beginnt dann von selbst; auch das lässt sich mit einem Klick auf die Statuszeile abbrechen.
- „Beim Öffnen des Commit-Dialogs der IDE prüfen“ (`vcs.checkChanges.beforeCommit`, ab Werk aus) startet die Prüfung einmal je Dialog. Gibt es Befunde, kommt ein Hinweis mit „Anzeigen“. Der Commit wartet nie darauf und wird nie verhindert. Die Open Tools API nennt das Projekt des Dialogs nicht; geprüft wird die Arbeitskopie des aktiven Projekts.
- „Nur Befunde in geänderten Zeilen melden“ (`vcs.checkChanges.changedLinesOnly`, ab Werk aus) lässt Befunde weg, die in einer geänderten Datei schon vorher da waren. Neue Dateien zählen ganz, fehlende Begleitänderungen (`coChange`) immer.

### Nach Klassen und Methoden vergleichen (#2055, `vcs.structuredDiff`)

„Mit HEAD vergleichen (nach Methoden)“ im Atlas-Menü (Abschnitt *Versionsverwaltung*), in der Befehlspalette oder *Ansicht › Atlas › Vergleich nach Methoden* öffnet das andockbare Fenster „Atlas-Vergleich“. Es vergleicht zwei Stände einer Unit nach uses, Typen, Klassen mit ihren Membern, Routinen, Initialisierung und Finalisierung statt nach Zeilen. Wer Methoden umsortiert, sieht dort keine Änderung.

- Stand: der letzte Commit (Git HEAD, SVN BASE) gegen die Arbeitskopie, oder der Abzweigpunkt des Branchs. Beim Abzweigpunkt stehen alle geänderten Units des Branchs im Baum; ihre Texte vergleicht Atlas nacheinander. Solange das Fenster ausgeblendet oder hinter einem anderen Reiter ist, wartet der Lauf und geht danach weiter. Im Speicher bleiben nur die Texte der gewählten Unit; eine andere liest Atlas beim Wählen neu. Ist sie seit dem Vergleich geändert, steht sie mit einem Hinweis ganz nach Zeilen da, F5 vergleicht neu.
- Links der Baum: Unit, Klasse, Eintrag mit seinem Zustand (geändert, neu, entfernt, verschoben mit Richtung, umbenannt?; nach einem Wechsel des Abschnitts mit altem und neuem, etwa private → public). „umbenannt?“ heißt: anderer Name, sonst gleich oder fast gleich. Die Überschrift zählt zusammen, etwa „1 geändert · 3 verschoben · 1 neu · 0 entfernt“.
- „Nur Änderungen“ blendet gleiche Einträge aus, „Verschobene ausblenden“ die nur verschobenen (Vorgabe aus `vcs.structuredDiff.hideMoved`).
- Rechts stehen nur die Zeilen des gewählten Eintrags, entfernte und neue farbig, darüber seine Lage vorher und nachher. Der Vergleich der ganzen Unit lässt lange gleiche Strecken weg. Strg+C kopiert die markierten Zeilen, F7 und F8 springen zur vorigen und nächsten Änderung, F5 liest neu. Enter, Doppelklick oder „Zur Stelle“ öffnet den Eintrag im Editor.
- Lässt sich ein Stand nicht zerlegen oder läuft der Atlas-Server nicht, zeigt Atlas den Vergleich der ganzen Unit nach Zeilen und nennt den Grund.
- Ungespeicherte Änderungen im Editor zählen mit.
- *Nach Methoden vergleichen* steht auch am Block der Änderungsmarken, solange sie gegen den letzten Commit vergleichen, und unter dem Commit der Zeilenhistorie; dort zeigt es die Unit vor und nach diesem Commit.
- Wo die IDE Unterschiede zeigt (Reiter *Verlauf*, *Unterschiede*), steht „Atlas-Vergleich“ als Betrachter zur Auswahl und vergleicht die beiden gewählten Fassungen.

Einstellungen: `vcs.structuredDiff` (Vorgabe an) blendet Befehl, Fenster, *Nach Methoden vergleichen* und den Betrachter ein, `vcs.structuredDiff.hideMoved` (Vorgabe an) lässt nur Verschobenes beim Öffnen weg.

<a id="window-atlascommitsplit"></a>
### Änderungen in Commits aufteilen (#2589, `vcs.commitSplit`) *(experimentell)*

„Änderungen in Commits aufteilen“ im Atlas-Menü (Abschnitt *Versionsverwaltung*), in der Befehlspalette oder *Ansicht › Atlas › Commits aufteilen* öffnet das andockbare Fenster „Atlas-Commits aufteilen“. Es ordnet die nicht übertragenen Änderungen des aktiven Projekts nach Zusammenhang zu Gruppen, aus denen auf Klick Commits werden, unter SVN Änderungslisten.

- Oben stehen die Gruppen in der Reihenfolge der Commits mit ihren Blöcken (Datei, Zeilen, Symbol), darunter die Nachricht der gewählten Gruppe. Was schon im Index liegt (`git add`), bildet die erste Gruppe.
- Bei vielen geänderten Dateien dauert der Vorschlag länger. Das Fenster zeigt dann den Schritt und wie viele Dateien fertig sind; „Abbrechen“ hört auf. Die IDE bleibt bedienbar.
- Umsortieren: Blöcke in eine andere Gruppe ziehen oder mit „Verschieben nach“ (Strg+M), „Neue Gruppe“, Gruppen mit Strg+↑/↓ in der Reihenfolge verschieben, Entf nimmt Blöcke nicht mit auf. Enter bzw. Doppelklick zeigt den Block im Editor.
- F2 springt in die erste Zeile der Nachricht, den Titel der Gruppe. Eine selbst geschriebene Nachricht bleibt beim Umsortieren stehen, die übrigen rechnet Atlas neu.
- Beim erneuten Öffnen vergleicht Atlas die Aufteilung mit den Dateien. Haben sie sich geändert, steht ein neuer Vorschlag da. Eine von Hand geänderte Aufteilung bleibt dagegen mit einer Warnung stehen, bis „Neu vorschlagen“ sie ersetzt.
- Verwendet eine Gruppe Bezeichner, die erst eine spätere Gruppe einführt oder die nicht aufgenommen sind, steht das mit ⚠ an der Gruppe und über dem Baum: Der Commit ließe sich allein nicht bauen.
- „Commits anlegen“ legt genau die gezeigten Commits an, mit den Hooks des Repositorys. Dateien im Arbeitsverzeichnis bleiben, wie sie sind; übrig bleiben genau die nicht aufgenommenen Blöcke. Haben sich die Dateien oder die Auswahl (`git add`) seit dem Vorschlag geändert oder läuft ein Merge oder Rebase, legt Atlas nichts an. Dateien, deren Kodierung sich geändert hat, und Dateien mit eigenem Git-Filter lassen sich nicht nach Blöcken teilen; sie erscheinen als ganze Datei, ebenso Dateien über 5 MB. Geänderte Dateien in Submodulen fehlen, ebenso Dateien, die sich nur in den Zeilenenden unterscheiden, wenn Git sie angleicht. Lehnt ein Hook einen Commit ab, stehen HEAD und Index wieder wie davor. Kommt beim Anlegen ein fremder Commit dazu oder wechselt der Branch, hört Atlas auf und nimmt nichts zurück.
- „Rückgängig“ stellt HEAD und Index genau so wieder her, wie sie vor dem Anlegen waren, auch nach einem Neustart der IDE. Es geht, solange kein weiterer Commit dazugekommen, keiner davon übertragen und seitdem nichts ausgewählt ist. Dateien fasst es nicht an: Hat ein Hook oder ein anderes Programm sie seit dem Anlegen geändert, nennt die Meldung sie und die Referenz, unter der der Stand davor samt neuen Dateien liegt (`refs/atlas/split-backup/…`). Eine Sicherung, die eine Meldung genannt hat, überschreibt kein späteres Aufteilen; sie bleibt, bis `git update-ref -d <Referenz>` sie löscht, und `git for-each-ref refs/atlas/split-backup` zeigt alle. Endet die IDE mitten im Anlegen, weist das Fenster beim nächsten Öffnen darauf hin, und „Rückgängig“ räumt auf.
- SVN überträgt nur ganze Dateien. Jede Gruppe wird deshalb eine Änderungsliste „Atlas 1: …“, und eine Datei kommt mit allen Blöcken in die erste Gruppe, die einen davon enthält. Nicht versionierte Dateien und solche in eigenen Änderungslisten bleiben außen vor. Übertragen wird danach je Liste, etwa mit `svn commit --changelist`. Dateien aus neuen, verschobenen oder gelöschten Ordnern kommen in keine Liste, weil SVN sie nur mit dem Ordner überträgt (`svn commit <Ordner>`), fehlende Dateien erst nach `svn delete`; die Meldung nennt sie.
- Ungespeicherte Dateien im Editor fehlen in der Aufteilung; das Fenster weist darauf hin.

Einstellung: `vcs.commitSplit` (Vorgabe aus) blendet Befehl und Fenster ein.

Mit `split: true` liefert das MCP-Werkzeug `suggest_commit_message` denselben Vorschlag als Text. Übernommen wird dabei nichts.

```text
Vorgeschlagene Commits: 2, übernommen wird nichts.

Commit 1 von 2: Umbenennung cTimeout → cTimeoutMs
Grund: dieselbe Ersetzung in 2 Blöcken
Blöcke: Src/Kasse.Konst.pas:4, Src/Kasse.Drucken.pas:4
Nachricht:
Umbenennung cTimeout → cTimeoutMs

- Kasse.Drucken: geändert Warte
- Kasse.Konst: neu 1 Feld/Konstante, entfernt 1 Feld/Konstante

Commit 2 von 2: Änderung an Kasse.Drucken
…
```

- Atlas zerlegt jede geänderte Datei in Blöcke (wie `find_breaking_change`, #4003; Dateien, die kein Pascal-Quelltext sind, sind ein Block) und ordnet sie in dieser Reihenfolge:
  1. **Umbenennung:** Blöcke, die sich nur durch dieselbe Ersetzung eines Namens unterscheiden, je Ersetzung ein Commit über alle Dateien; erst ab zwei Blöcken, eine einzelne Ersetzung ist eine gewöhnliche Änderung.
  2. **Änderung:** die übrigen Blöcke, gekoppelt wie bei `find_breaking_change` (Deklaration und Verwendung, neue Routine und Aufruf, uses-Änderung mit ihrer Unit). Eine Testunit (`Kasse.Belege.Tests`) kommt zur geprüften Unit (`Kasse.Belege`).
  3. **Doku und Changelog** (`*.md`, `*.txt`): bei genau einer Änderung dort hinein, sonst ein eigener Commit.
  4. **Formatierung:** Blöcke, in denen sich nur Leerraum ändert.
- Je Commit: Titel, Grund, die Blöcke als `Pfad:Zeile` im neuen Stand und die Nachricht im Aufbau oben, verglichen mit dem Stand nach den Commits davor.

## Bedienung

| Funktion | Tastenkürzel |
|---|---|
| **Befehlspalette** für alle Atlas-Befehle | Strg+Umschalt+P |
| **Atlas-Statusfeld** mit Indexfortschritt und Schnellschaltern | Strg+Umschalt+Alt+A |
| **Benachrichtigungszentrale** sammelt Hinweise von Builds, Prüfungen, Server und Issue-Tracker | Strg+Umschalt+Alt+N |
| **Markierung suchen** | F3 bzw. Umschalt+F3 |

- **Benachrichtigungszentrale:**
  - Filter nach Quelle und nach „Alle“, „Ungelesen“, „Gelesen“; ungelesene Einträge haben einen Punkt und einen fetten Titel
  - „Als gelesen“ am Eintrag, „Alle als gelesen markieren“ und „Liste leeren“ für die gewählte Quelle; bei „Issues“ steht im Kopf auch, wie lange die Meldungen bleiben
  - bei „Issues“ und „Alle Quellen“ löscht „Liste leeren“ auch den gespeicherten Verlauf der Issues
- **Änderungsmarken** in der Rinne gegenüber Git HEAD bzw. SVN BASE oder einer gewählten [Vergleichsbasis](#vergleichsbasis-der-änderungsmarken-898-editorgitgutterbase)
- **Leiste über erzeugten Dateien** (`vcs.generatedFiles`, Vorgabe an, #3855): Steht die Datei in `Tools/CI/generated-files.json` ihres Repositorys, zeigt der Editor „Diese Datei wird erzeugt von …“. *Befehl kopieren* legt den Aufruf des Skripts in die Zwischenablage, *Änderungen verwerfen* lädt nach einer Rückfrage den Stand des Hauptbranches in den Editor (Strg+Z nimmt es zurück, gespeichert wird erst von Hand), *Quelle öffnen* zeigt das Skript. Dateien der Liste `mixed` (z. B. `README.md`) sind von Hand gepflegt und bekommen keine Leiste.
- **Atlas-Fenster unter *Ansicht › Atlas*** (`commands.viewMenu.windows`): Jedes andockbare Atlas-Fenster lässt sich dort öffnen, wie die Fenster der IDE unter *Ansicht*. Direkt darin stehen *Prüfung*, *Ergebnisse*, *Gliederung*, *Atlas-Server* und die Fenster der Module (etwa Willkommensseite, Architektur, Hotspots, Unit-Beziehungen, Abfrage, Ersetzen, Lesezeichen, Tests, Compiler-Schalter, Board und Ablauf-Karte); die Fenster des Debuggers stehen im Untermenü *Debuggen* (auch ohne offenes Projekt, damit sich das Layout einrichten lässt), *Atlas-Struktur* und *Ereignis-Karte* im Untermenü *Designer*. Ein Eintrag erscheint nur, solange seine Funktion an ist; die Fenster der Designer-Leiste brauchen dazu die Designer-Leiste (`editor.designerBar`). Ein offenes Fenster holt der Eintrag nach vorn, er schließt es nicht.
- **Stilles Neuladen** extern geänderter Dateien

<a id="window-atlasserverstatus"></a>
## Fenster „Atlas-Server“ (#1356, `server.statusWindow`)

Aufruf: *Atlas › Hilfe und Diagnose*, Befehl `Atlas.ServerStatus`, Klick auf die Zeile *Server* im Statusfenster, Doppelklick auf den Status in der Atlas-Statusleiste.

- Prozess, Version, Laufzeit, Zustand (lädt, bereit, prüft) und Neustarts der Sitzung
- Speicher je Bereich (Symbole, Verwendungen, Bibliotheks-Units, Syntaxbäume, offene Dokumente, Rest) als Balken gegen das Budget mit dem Hinweis „Verwendungen werden ausgelagert“
- die 10 langsamsten Units und Regeln des letzten Prüflaufs, die langsamsten Anfragen, Warteschlange und Cache-Treffer
- unter dem letzten Prüflauf, was der Befund-Cache beigetragen hat (#3957): übernommene, nur mit projektweiten Regeln und ganz geprüfte Dateien, in Klammern die Gründe für die ganze Prüfung (neu, geändert, verwendete Unit geändert, Unterdrückung, abweichende projektweite Befunde)
- Doppelklick öffnet die Unit bzw. die Regeleinstellungen.
- Es liest den Status, den die Statuszeilen ohnehin alle 5 s holen, und nur, solange es zu sehen ist.
- *Aktualisieren* fragt sofort, *Index neu aufbauen*.
- *Diagnosepaket erstellen …* schreibt nach einer Vorschau eine ZIP-Datei mit Fehlerbericht (#108), Status, Protokoll der Sitzung und mit `--trace` dem Trace der letzten Minuten, anonymisiert wie der Fehlerbericht und nie mit Zugangsdaten.

<a id="window-atlasdiagnostics"></a>
## Zeiten des Plugins im Diagnosefenster (`diagnosticMode.pluginTimings`, `diagnosticMode.slowThresholdMs`)

Im Diagnosemodus zeigt „Atlas-Diagnose“, was in Atlas gerade langsam ist:

| Reiter | Inhalt |
|---|---|
| *Hauptthread* | wie sehr Atlas die IDE in den letzten 60 s belegt hat, eigene Zeit je Funktion (Aufrufe, Summe, Mittel, Maximum, Aufrufe ab der Schwelle, Anteil) und die letzten 200 langsamen Aufrufe mit der laufenden Atlas-Aktion; Kontextmenü *Nur X zeigen*, *bis zum Neustart ausschalten*, *Zeile kopieren* |
| *Hauptthread je Modul* | je Modul von Atlas (Package) die Zeit im Hauptthread in den letzten 60 s, die Spitzen ab 50 ms und der häufigste Eintrag; ab dem elften Modul eine Sammelzeile, darunter die Zeit von Atlas insgesamt. Klick auf eine Überschrift sortiert, Doppelklick zeigt die Einträge des Moduls seit Start (Aufrufe, Summe, Mittel, Maximum) |
| *Server* | jede Anfrage mit Anzahl, Mittel, Maximum, wie oft der Hauptthread wartete und wie lange im Mittel, Zeitüberschreitungen, Abbrüchen und Fehlern |
| *Hintergrund* | Arbeitszeit jeder Quelle der Vervollständigung im Arbeitsthread und wie oft sie zu langsam war |
| *Hänger* | die Meldungen des Einfrier-Wächters der Sitzung und ob Atlas beteiligt war |
| *Vervollständigung* | das bisherige Fenster |
| *Stabilität* | der Verlauf aus dem Stabilitätsbuch (#4016, siehe unten): Balken je Tag, Tabelle je Version, Ereignisse des gewählten Tags |

- *Anhalten*, *Zurücksetzen* und *Bericht kopieren* (ohne Quelltext und Dateinamen)
- Ausgeschaltet läuft kein Messpunkt
- *Hauptthread je Modul* (#3925, `diagnostics.mainThreadByModule`, Vorgabe an) misst eigenständig, auch ohne Diagnosemodus, damit ein Diagnosepaket die Minuten vor einem Hänger zeigt:
  - ein Eintrag ist ein Timer, ein Notifier, ein Befehl, ein eingereihter Aufruf oder eine Serverantwort; sein Name ist die Methode, die ihn anlegt. Ruft ein Modul in ein anderes, zählt die Zeit nur dort
  - Zeit in modalen Dialogen und in Aufrufen der IDE zählt nicht; offene Kontextmenüs sind nur ausgenommen, solange der Diagnosemodus die Plugin-Zeiten misst, sonst nennt die Zeile mit der Gesamtzeit, dass sie mitzählen. Öffnet ein modaler Dialog einen zweiten, zählt dessen Zeit mit
  - Timer und Rückrufe der IDE, die nicht durch die Fehlersicherung von Atlas laufen, fehlen; Rückrufe, die der Kern umhüllt, zählen für `Atlas.IDE.Base`
  - nach dem Abmelden eines Moduls verschwindet es aus der Tabelle
  - *Anhalten* hält auch diesen Reiter an (gemessen wird weiter), *Zurücksetzen* beginnt auch seine Messung neu

Der Reiter *Stabilität* zeigt Wochen statt der laufenden Sitzung und braucht `diagnosticMode.pluginTimings` nicht:

- Filter nach Zeitraum (7, 30 oder 90 Tage), Version und Ereignisart; sie wirken sofort
- je Tag ein gestapelter Balken der Ereignisarten, senkrechte Linien an den Versionsgrenzen; ein Klick wählt den Tag
- *Je Version*: Tage, Abstürze, Hänger über 1 s, Abschaltungen, Neustarts des Servers und interne Compilerfehler je Atlas- und Delphi-Version; Bremsungen zählen nicht als Abschaltung
- *Ereignisse am …*: Enter kopiert die Einzelheiten, Strg+C die Zeile, ein Doppelklick auf einen Hänger zeigt ihn im Reiter *Hänger*, solange er dort noch steht
- *Bericht kopieren* kopiert die Auswertung samt den gewählten Filtern, *Verlauf leeren …* löscht alle Ereignisse nach einer Rückfrage
- Im schmalen Fenster stehen die Reiter in mehreren Zeilen; die Tabelle *Je Version* behält die Breite ihrer Zahlen und rollt waagerecht (auch mit ← und →)

<a id="analyze-diagnostic-package"></a>
## Diagnosepaket auswerten (#3636)

Die Hänger im Diagnosepaket von „Problem melden“ (ZIP) oder in `atlas.log` wertet das MCP-Werkzeug `analyze_report` aus (Beispiel: „Werte das Diagnosepaket `atlas-diagnose.zip` aus“):

- Die Hänger stehen nach Ursache gruppiert, die längste Gesamtzeit zuerst: je Gruppe Anzahl, Gesamt- und Höchstzeit, die Aktion von Atlas und die Atlas-Rahmen bzw. das Modul der IDE, in dem der Hänger stand, dazu GDI- und USER-Objekte und Adressraum während des längsten Hängers (#4010), wenn das Protokoll sie nennt.
- Je Gruppe ein Urteil: *neu*, *bekannt (#Issue)*, *behoben in Version x* (ist das Paket älter: „nach dem Update weg“; steht die Ursache in einem Paket ab dieser Version noch, sagt die Auswertung es) oder *nicht Atlas* (offenes Menü der IDE, Haken der Nachrichtenschleife, Wartezeit in IDE-Teilen).
- Der Abschnitt „Nicht in Atlas lösbar“ sammelt die Ursachen in IDE und Umgebung; Einträge ohne Atlas-Aufrufer bekommen einen Hinweis, wie man sie eingrenzt.
- Die Urteile stammen aus `known-hangs.json`, die jeder Release neben `AtlasServer` mitbringt (Quelle `Setup/known-hangs.json`, Schema `schemas/known-hangs.schema.json`, geprüft von `Tools/Check-KnownHangs.ps1`). Ist die Datei kaputt oder fehlt, läuft die Auswertung ohne Urteile und nennt den Grund.
- Routinen in Atlas-Rahmen erkennt die Auswertung nur mit den Symbolen der Version des Pakets (Map-Datei, Argumente `map`, `exe` oder `project`); ohne sie ordnet sie nach Aktion und Modul zu und sagt es.
- Enthält das Paket `main-thread.json` (#3925), folgt der Abschnitt „Hauptthread je Modul“ mit den zehn teuersten Modulen der letzten 60 s.
- Die Ausgabe enthält nichts, was nicht schon im Paket steht: keine Fensternamen, Pfade oder Benutzernamen (#1478).
- Eine neue bekannte Ursache ergänzt man in `Setup/known-hangs.json`: `id`, `origin` (`atlas`, `ide`, `environment`), woran man sie erkennt (`activity`, `routines`, `module`), `issue`, `fixedIn` (nur bei `atlas`) und Titel und Erklärung auf Deutsch und Englisch; bei mehreren Treffern gilt der erste Eintrag.

## Robustheit

- kein Fehler in Atlas erreicht die IDE
- Hänger-Wächter mit Protokoll
- Stacktraces mit Unit und Zeile für jeden abgefangenen Fehler
- Prüfregeln und Editorfunktionen vertragen beliebig tief verschachtelte Ausdrücke ohne Rekursion (eine Unit jenseits des Netzes von 100000 Ebenen bekommt den Hinweis `unit-too-deep`, statt still ihre Befunde zu verlieren)
- eine wiederholt fehlerhafte Funktion wird einzeln abgeschaltet (mit Benachrichtigung zum Wiedereinschalten), die übrigen laufen weiter
- Hänger-Sicherung je Funktion (#4009, `diagnostics.hangGuard`, Vorgabe an): Steht die IDE wiederholt in derselben Atlas-Funktion, bremst Atlas sie erst und schaltet sie dann ab
  - gezählt werden Hänger ab `diagnostics.hangGuardThresholdMs` (Vorgabe 1000 ms) innerhalb von zehn Minuten; kürzere als `robustness.hangThresholdMs` sieht der Wächter gar nicht, es gilt also der größere der beiden Werte. Es zählt nur die Zeit, die der Hauptthread in der Funktion selbst stand; ein langer Hänger der IDE, an dessen Ende kurz eine Atlas-Funktion lief, zählt nicht
  - erster und zweiter Hänger: Die Funktion arbeitet im doppelten, danach im vierfachen Takt und zeigt Änderungen entsprechend später. Das können Designer-Leiste, Atlas-Struktur, Ereignis-Karte, Unit-Beziehungen und die Problemliste; bei allen anderen wird nur gezählt
  - dritter Hänger: Die Funktion ist bis zum Neustart der IDE abgeschaltet, die übrigen laufen weiter
  - jede Stufe steht in der Benachrichtigungszentrale mit Funktion, Dauer und Schwelle, dazu „Stapel kopieren“, „Normaler Takt“ bzw. „Wieder einschalten“ (beides beginnt die Zählung neu) und „Schwelle …“; Protokoll und Stabilitätsbuch halten sie fest (Bremsung und Abschaltung als eigene Ereignisarten)
  - nicht gezählt werden Zeit der IDE selbst, Übersetzen, modale Dialoge und Hänger ohne laufende Atlas-Funktion
  - Hänger in einem Befehl, den der Benutzer selbst ausgelöst hat, stehen nur im Protokoll: Sie bremsen die Funktion nicht und schalten sie nicht ab
- Speicher der IDE (#4010): Zeile „Speicher“ im Atlas-Statusfeld (Kennung `atlas.memory`, ausblendbar über `statusField.hidden`), alle 5 s neu gemessen
  - Tooltip: Adressraum (in der 32-Bit-IDE mit dem größten freien Block), GDI- und USER-Objekte mit Grenze, Anteil und Zuwachs seit Beginn der Sitzung. Die Grenze kommt aus der Registry von Windows (`GDIProcessHandleQuota`, `USERProcessHandleQuota`), ohne Eintrag gilt 10 000
  - ab `diagnostics.handleWarnPercent` (Vorgabe 80 %, 0 = nie) rät Atlas einmal je Sitzung, zu speichern und die IDE neu zu starten: An der Grenze zeichnet sie schwarze Flächen und kann keine Fenster mehr anlegen
  - Hängerbericht und Diagnosepaket enthalten den Stand
  - im Diagnosemodus schreibt Atlas nach dem Schließen eines Atlas-Fensters und nach dem Entladen eines Moduls den Unterschied zum Stand beim Öffnen ins Protokoll; wächst er bei jedem Durchgang desselben Fensters, nennt es der Tooltip. Die Werte sind geschätzt, weil auch die IDE nebenbei Handles anlegt
- Serverabstürze stehen mit Ursache (Exit-Code, stderr) im Protokoll, und ein Server, der zweimal gleich abstürzt, wird nicht in einer Schleife neu gestartet
- abgesicherter Start nach einem Absturz (ein langsamer Start ist keiner: Statt beim nächsten Start Funktionen abzuschalten, nennt Atlas, wie lange es den Start aufgehalten hat und welche seiner Teile am längsten brauchten; eine IDE mit `ATLAS_NO_SESSION_MARKER=1`, etwa eine per Skript gestartete Bau-IDE, zählt weder selbst als Absturz noch wertet sie Abstürze anderer aus)
- Stabilitätsbuch (#4016): Abstürze der IDE (mit der zuletzt fehlerhaften Funktion), Hänger über der Schwelle, Abschaltungen durch die Sicherung, Bremsungen durch die Hänger-Sicherung (#4009), Abstürze des Servers und interne Compilerfehler (nur die Codes, mit dem belegten Adressraum) stehen mit Zeit, Atlas- und Delphi-Version als je eine Zeile in `%LOCALAPPDATA%\Atlas\stability.jsonl`, gemeinsam für alle Delphi-Versionen; Projekt-, Unit- und Dateinamen kommen nicht hinein, gesendet wird nichts. Abschaltbar mit `diagnostics.stabilityLog`, Aufbewahrung `diagnostics.stabilityDays` (Vorgabe 90 Tage); das Diagnosepaket nimmt die letzten 30 Tage mit. Ein Absturz steht zur Zeit des letzten Lebenszeichens der Sitzung (auf etwa zwei Minuten genau), nicht zur Zeit des nächsten Starts. Sitzungen mit `ATLAS_NO_SESSION_MARKER=1` fehlen als Absturz
- eigene Datendateien (Favoriten, Verläufe, Lesezeichen, Notizen …) werden in einem Schritt ersetzt, eine beschädigte liegt danach als `.defekt` daneben statt still überschrieben zu werden
- Fehlerbericht zum Anhängen
- Anonyme Diagnose (#1478): Protokolle von Plugin und Server, Fehlerbericht, Status, Diagnosepaket und `--timings` nennen Projekte, Units, Pfade, Benutzer und Meldungen nur als `name#N`, `datei#N`, `text#N`; Klarnamen nur nach ausdrücklicher Wahl (`diagnostics.log.names`, „Fehlerbericht anonymisieren“ aus, `--log-names`), im Paket vermerkt. Vor dem Speichern zeigt Atlas jede Datei des Pakets.
- Tastenkonflikte mit anderen Erweiterungen (GExperts, CnPack, MMX) werden erkannt
- Abstürze von Anfragen im Server:
  - jeder Absturz einer Anfrage im Server wird als nachstellbarer Fall gesichert (`%LOCALAPPDATA%\Atlas\crash`: Anfrage, letzte Nachrichten, Schnappschuss der Datei, Einstellungen ohne Zugangsdaten, Aufrufstapel, `wiederholen.cmd` für `AtlasServer --replay`; `Tools/New-CrashTest.ps1` macht daraus einen DUnitX-Test)
  - die Meldung nach dem Neustart nennt Methode, Datei, Zeile und Ausnahme mit „Fall öffnen“ und „Issue anlegen“
  - als Sicherheitsnetz überspringt der Server eine Anfrage, die an derselben unveränderten Datei zweimal abgestürzt ist, sichtbar in Statusleiste und Prüffenster

Einstellungen: `server.crashCases`, `server.crashSkip`

## Weiteres

- **Update-Prüfung** nur nach Zustimmung; **Update-Installer** (#1519): „Jetzt aktualisieren“ lädt und prüft das Update im Hintergrund, ein Konsolenfenster spielt es beim Schließen der IDE ein, mit Auswahl der Module, Rückfall und Ergebnis beim nächsten Start (`updates.install`, `updates.channel`, `updates.newModules`); Delphi 12 bekommt es aus dem Quelltext gebaut
- **Barrierefreiheit:** Listen und Tooltips für UI Automation lesbar
