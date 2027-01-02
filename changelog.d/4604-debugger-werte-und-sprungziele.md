### Behoben
- Werte ändern nimmt UInt64 bis 18446744073709551615 an (#4604)
- Laufzeit zwischen Haltepunkten: Der Verlauf nennt einen Halt ohne Quelltext so, statt „0“ bzw. den Programmstart zu zeigen (#4604)
- Abgeschaltete Logpunkte sind in der Rinne grau (#4604)
- „kein Zugriff auf Wert“: Was nur eine lokale Routine deklariert oder verwendet, zählt nicht mehr als lokal für die äußere (#4604)
- Vervollständigung in Ausdrücken mit Zeilenumbruch fragt an der richtigen Stelle (#4604)
- Methoden-Haltepunkte nehmen generische Parametertypen wie `TDictionary<string, Integer>` an (#4604)
- Gezielt hineinspringen findet Getter und Setter auch bei mehrzeiligen Eigenschaften und zeigt Text und Empfänger bei unbekannten und geerbten Aufrufen (#4604)
- Bedingungen vorausschauen endet nicht mehr an einer Schleife mit Break oder Continue (#4604)
