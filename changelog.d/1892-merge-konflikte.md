### Neu
- Grundlage für das Auflösen von Merge-Konflikten (#1892, erster Teil): `Atlas.Common` erkennt Konfliktblöcke von Git und SVN (Zwei- und Dreiwege, CRLF/LF), meldet offene und verschachtelte Marken und löst Blöcke einzeln oder alle mit der eigenen, der anderen oder beiden Fassungen auf, ohne die Zeilenenden zu ändern; für Formulardateien nennt es das Objekt um einen Block, die darin deklarierten Objekte und ob die Datei nach einer Wahl wieder lesbar ist. Regel, Editoranzeige und Formular-Öffnen folgen.
### Tests
- DUnitX-Tests für Git- und SVN-Blöcke, Zeilenenden, Auflösen einzeln und gesamt, verirrte Marken, ähnliche Zeilen sowie Objektpfad, deklarierte Objekte und Lesbarkeit von Formulardateien (#1892).
