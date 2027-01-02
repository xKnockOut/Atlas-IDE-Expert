### Behoben
- Delphi 2007: `{$IFDEF VER180}` gilt als gesetzt, wie beim Compiler (#4620)
- Korpusliste: `memoryMb` mit 0 oder einem negativen Wert nimmt die Vorgabe (#4620)
- Minimalfall: Dieselbe Unit heißt in allen uses-Zweigen und als Qualifizierer gleich, und kein anderer Name trifft ihren neuen Namen (#4620)
- Minimalfall: Verworfene Stummel stehen in der Liste der übersprungenen Stufen, die neue uses-Klausel steht immer vor den Stummeln, und Units aus dem uses der implementation fehlen ihnen nicht mehr (#4620)
- Muster in Unterdrückungen: Eine Zahl zählt nur zum Aufruf, in dessen Klammern sie steht; umbenannte Regeln erscheinen in Mustern und Statistik unter ihrer heutigen Kennung (#4620)
- Ein langsamer Prüflauf am alten Text verdrängt die Treffer des neueren nicht mehr (#4620)
