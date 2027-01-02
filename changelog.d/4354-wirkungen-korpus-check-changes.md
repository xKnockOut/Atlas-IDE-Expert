### Behoben
- Code-Abfragen, Verwendungen: Ein Feld `array of record … end` beendet nicht mehr den Klassenrumpf; überschriebene Methoden dahinter stehen wieder in Muster und Beispiel (#4354)
- Auflösungsgüte: Das Beenden des Servers wartet bei großen Projektgruppen nicht mehr, bis die Defines aller uses-Hüllen gesammelt sind (#4354)
- Wirkungen: Ein Methodenzeiger in Klammern oder in einem Vergleich (`if (FPruefer) then`) zählt als Aufruf, „kein VCL“ steht dann nicht mehr da (#4354)
- Wirkungen: Die Zeitgrenze greift auch in Rümpfen, die nur aus Aufrufen bestehen (#4354)
- Korpuslauf: Projekte, die nur in einem der beiden Läufe einen Symbolindex hatten, werden nicht verglichen, sondern genannt (#4354)
- uses nachziehen nach dem Umbenennen einer Unit: Lehnt der Server die Projektgruppe wegen eines Merge-Konflikts ab, fragt Atlas nach dem Projekt allein (#4354)
- `check_changes`: Eine neue Unit gilt auch mit dem Namen ohne Namespace als gefunden (`uses Neu;` für `Firma.Neu.pas`) (#4354)
- `check_changes`: Der Bericht nennt Beispiele ausgelassener Regeln und verweist für sie auf `check_code` (#4354)
