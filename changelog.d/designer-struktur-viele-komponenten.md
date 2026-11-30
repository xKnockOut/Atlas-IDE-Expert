### Behoben

- Atlas-Struktur bei vielen Komponenten schneller: Der Baum entsteht über Nachschlagetabellen statt über quadratische Suchen (2 700 Komponenten vorher über 3 s, jetzt wenige Millisekunden), der 300-ms-Takt liest Eigenschaften und Klassenkette je Klasse einmal statt je Komponente, Aufklappen und Markieren laufen den Baum nur einmal durch. Die Leiste „Datenbindung“ ordnet persistente Felder über die Namen der Datenmengen zu und sucht Eigenschaften je Klasse einmal; die Auswahl des Designers wird ohne wiederholtes Anhängen gelesen.
