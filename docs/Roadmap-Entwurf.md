# Roadmap

Stand 12.12.2026. Je Version ein Meilenstein auf GitHub; die Zuordnung der Issues steht dort. Patch-Versionen
(2.x.y) enthalten nur Fehlerbehebungen. Ungeplante Ideen tragen das Label `backlog`, Vorschläge ohne Issue stehen in
#1274. Atlas bleibt beim RAD-Studio-Plugin, andere Editoren sind nicht geplant.

## 2.5.0: Tests und Build

Kandidat 2.5.0-rc.1 vorbereitet (12.12.2026); 2.5.0 folgt nach Delphi-Bau und Handtests.

- Tests: Zeitgrenzen, Mutationslauf, Zweigabdeckung, eigenschaftsbasierte Tests (#2397 bis #2408, #2617 bis #2629).
- Build, Build-Pipeline und Release-Wächter (#2297 bis #2303, #2618, #2624, #2631, #2634 bis #2642, #2659, #2661).
- Befunde im Alltag: Baseline-Ansicht, Fehlalarm melden, Vorschau vor dem Einschalten (#2569 bis #2614).

## 2.6.0: Team

- Tracker und YouTrack (#2434 bis #2457, #2461, #2643 bis #2646).
- Versionsverwaltung: Merge-Konflikte (#1892), Vergleich nach Klassen (#2055), Prüfung vor dem Commit (#2585) und
  weitere.
- CI: #1431 bis #1435, #107, #1902, „Nur neuer Code“ (#2374).

## 2.7.0: Designer, Architektur, Bedienung und Hilfe

- Formular-Designer und Objektinspektor (#2410 bis #2415, #2554 bis #2568, #2575, #2660).
- Architektur und Analyse: Abhängigkeitsmatrix, Modulverträge, Package-Zuschnitt (#2567, #2572, #2599 bis #2601).
- Einstellungen, Befehlspalette und Hilfe (#2590 bis #2597, #2647 bis #2650, #2657).

## 2.8.0: KI

- KI-Funktionen im Editor und in den Fenstern: Doku-Kommentare füllen (#3598), Konfliktblöcke auflösen (#3599),
  nächste Änderung vorschlagen (#3601), Namensvorschläge beim Umbenennen (#3611).
- KI-Quellen und eigene Befehle: verbundener MCP-Client über Sampling (#3600), eigene KI-Befehle global und je
  Projekt (#3610), Protokoll der KI-Anfragen von Atlas (#3612).

## 3.0: Plattform

Größere Schritte, die Schnittstellen ändern dürfen: Atlas-SDK (#1459), Komponenten-Werkbank (#1463), eigene Prüfregeln
(#73, #279, #280). Dazu AtlasUpdate: Atlas entfernen und reparieren (#1885, erster Stand auf Branch `uninstall-1885`).

AtlasServer unter Linux als unterstützte Plattform (#2070): Release-Datei für Linux x86_64 (#2071), DUnitX-Tests
unter FPC/Linux in der CI (#2072), Doku zu Installation und Grenzen (#2073). Das IDE-Plugin bleibt Windows-only.

## Erschienen

- 2.0.0: Umbau auf Base und Module. 2.0.1: Optionen je Package.
- 2.1.0: Editor, Navigation und Formular-Designer.
- 2.2.0: Debuggen, Testen und Lecks; 2.2.1 bis 2.2.5 Korrekturen.
- 2.3.0: Fundament und KI-Assistent; 2.3.1 bis 2.3.4 Korrekturen.
- 2.4.0: Editor, Navigation, Suche, Refactoring; Module nach Host-Rollen (Vorabversionen rc.1 und rc.2).
- 2.4.1: Korrekturen zu 2.4.0 (Suchleiste, Hover auf VCL-Klassen, Atlas-Doku).
- 2.4.2: Korrekturen zu 2.4.1 (Index neben einem MCP-Server, globale Einstellungen, Designer, Rinne).
