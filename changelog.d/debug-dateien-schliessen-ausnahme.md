### Behoben

- Debuggen: Das Schließen der vom Debugger geöffneten Dateien nach der Sitzung (bzw. des Vorschau-Reiters) löste in der IDE „Exception text#4“ aus (`TOTAClass.BeforeDestruction`). Atlas hielt beim Schließen noch eine Referenz auf den Editorpuffer der Datei; ein Wächtertest stellt sicher, dass keine Routine beim Schließen eines Moduls einen Editor oder Puffer hält.
