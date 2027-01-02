### Behoben
- Fehlerbericht, Prüfprofil, Absturzfall und Metriken enthalten in der englischen Ausgabe keine deutschen Wörter mehr
- Das Skript zum Nachstellen eines Absturzes findet den Server auch in einem Ordner mit Umlauten
- Der Abgleich mit dem Compiler nennt die Zahl der übereinstimmenden Symbole richtig; ein Symbol mit mehreren Abweichungen zählte bisher mehrfach ab
- Lokale Routinen in einer Assembler-Routine zählen nicht mehr bei der Routine davor
- Ausnahmen aus den Modulen von Atlas kommen mit Aufrufliste ins Protokoll, nicht nur die aus dem Basis-Package
- Alle Quellen der Benachrichtigungen haben einen lesbaren Namen
- Ein madExcept-Bericht mit einer zu großen Zeilennummer lässt sich lesen
