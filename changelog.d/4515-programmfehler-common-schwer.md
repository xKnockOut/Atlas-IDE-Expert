### Behoben
- Das Diagnosepaket enthält Werte zu Schlüsseln wie „kennwort“, „cookie“ oder „privateKey“ nicht mehr im Klartext, und der Absturzfall entfernt Benutzer und Kennwort auch aus Adressen in JSON-Listen (#4515).
- Die Korrektur „Exit mit Liste“ greift nur noch, wenn die Anweisung allein in der Zeile steht und an keiner Bedingung hängt, auch mit Kommentarzeilen dazwischen (#4516).
- Beim Umbenennen einer Komponente behalten Ereignismethoden anderer Komponenten ihren Namen (`Button1` und `Button10Click`) (#4543).
- Neue Units kommen in die uses-Klausel der `.dpr`, auch wenn der Quelltext `Contains(…)` aufruft (#4544).
- Pfade mit `&` ergeben in `.dproj` und `.groupproj` gültiges XML, und vorhandene Projekte mit `&` im Pfad werden gefunden (#4545, #4546). `CoreLib.dproj` in den Abhängigkeiten verdeckt `Lib.dproj` nicht mehr (#4586).
- Beim Aufteilen einer Formular-Unit bleiben die `.dproj` weiterer Projekte gültig, und die neue Unit bekommt keinen Formularkommentar (#4547).
