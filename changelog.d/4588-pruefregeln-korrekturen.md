### Behoben
- Prüfregel `redundant-assigned-free` (#4524): Die Korrektur löscht keine Kommentare und Compileranweisungen mehr. Steht im ersetzten Bereich eine, meldet die Regel nur.
- Prüfregel `redundant-begin-end` (#4525): Kommentare im Block bleiben beim Entfernen von `begin` und `end` stehen. Mit Compileranweisungen im Block meldet die Regel nur.
- Prüfregel `stream-wrapper-owns-nothing` (#4588): kein Fehlalarm mehr, wenn die Variable einen vorhandenen Strom bekommt.
- Korrekturen an Projektdateien und `atlas.json` (#4588): Ändert sich die Datei nach der Prüfung, rechnet Atlas die Korrektur neu, statt sie an der alten Stelle einzusetzen.
- Prüfregel `thread-unsafe-increment` (#4588): findet Zähler auch ohne Leerzeichen (`FEins:=FEins+1`) und mit der 1 vorn.
- Prüfregel `redundant-parens` (#4588): Aus `if(A)then` wird `if A then` statt `ifAthen`.
- Prüfregel `dunitx-duplicate-attribute` (#4588): bricht bei `[Test, Category('x')]` hinter `[Test]` nicht mehr ab.
- Prüfregeln `unused-private-member`, `unused-public-member`, `property-accessor-invalid` und `property-redeclaration-invalid` (#4588): Die Schalter `{$I-}` und `{$I+}` gelten nicht mehr als Include-Datei. Bisher schwiegen die Regeln dort.
