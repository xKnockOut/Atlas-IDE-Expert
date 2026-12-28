### Behoben
- Update aus dem Quelltext (Delphi 12) scheitert nicht mehr, wenn der Pfad des Benutzerprofils Umlaute, `%` oder `&` enthält: Der Pfad steht in keiner Batchdatei und keiner Befehlszeile mehr, und `update.log` zeigt die Ausgabe von MSBuild mit lesbaren Umlauten (#4371).
- Signierte Releases geben `WebView2Loader.dll` mit der Signatur von Microsoft weiter, statt sie umzusignieren; AtlasUpdate nimmt die Datei von diesem Herausgeber an, alle übrigen EXE, BPL und DLL weiter nur von dem eigenen (#4373).
