### Behoben
- „Wirkungen“ und „Kann auslösen“: Bei Überladungen und gleichnamigen lokalen Routinen zählt der Rumpf der aufgerufenen Routine statt des ersten mit demselben Namen, auch hinter virtuellen Aufrufen und Interfaces
- „Wirkungen“ und „Kann auslösen“: Der Aufruf eines Methodenzeigers ohne Klammern (`AProc;`) zählt als nicht verfolgt; in „Wirkungen“ steht dann „unvollständig“ statt „kein VCL“, ebenso bei `FProcs[0]();`
- „Wirkungen“: „kein VCL“ steht nicht mehr da, wenn Aufrufe unter der vierten Ebene ungelesen blieben
- „Wirkungen“: Geerbte Bibliotheksmethoden wie `TIdHTTP.Get`, `TEvent.WaitFor` oder `TMemoryStream.SaveToFile` zählen auch dann als Netzzugriff, Warten oder Datei-IO, wenn eine Basisklasse sie deklariert
- „Wirkungen“ und „Kann auslösen“: In großen Units mit vielen Nachfahren und virtuellen Aufrufen bleibt der Hover nicht mehr ohne Antwort und `get_declaration` braucht nicht mehr über eine Minute; auch die Suche nach Umsetzungen ist dort schneller
- Ausgabe zur Stelle (`find_output_source`, Ereignisprotokoll): Die erste Suche hängt bei Units mit Tausenden Texten oder Routinen nicht mehr sekundenlang
