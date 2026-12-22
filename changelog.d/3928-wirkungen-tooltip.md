### Neu
- Atlas-Tooltip in der IDE: über Routinen und ihren Aufrufen steht unter der Deklaration die Zeile „Wirkungen: …“ und „Erste Stelle: Datei.pas:144“; ein Klick springt zur Stelle (#3928)
- „Wirkungen“ hinter virtuellen Aufrufen und Interfaces: Atlas verfolgt bis zu 8 Umsetzungen aus dem Index und nennt sie mit „möglicherweise“ und der Umsetzung im Weg („IStore.Load → TFileStore.Load → TFile.ReadAllBytes“); sichere Stellen gehen vor (#3928)

### Behoben
- „Wirkungen“: Ein Aufruf mit `inherited` zählt nicht mehr als offener virtueller Aufruf, sondern wird verfolgt (#3928)

### Tests
- DUnitX-Tests für mögliche Ziele (Interface, virtual, abstract, zu viele Umsetzungen, `inherited`, Vorrang sicherer Stellen), die führende Stelle im JSON und die Zeilen im Atlas-Tooltip (#3928)
