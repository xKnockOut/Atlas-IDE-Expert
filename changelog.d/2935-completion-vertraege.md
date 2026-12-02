### Geändert

- Die Datentypen der Codevervollständigung (Einträge, Abgleich, Darstellung) und das Dokumentationslayout liegen jetzt in `Atlas.Plugin` (`Atlas.Plugin.Completion.*`, `Atlas.Plugin.Documentation.*`); die Schnittstellen der Vervollständigung bleiben in `Atlas.IDE.Editor.Completion.Contract` (#2935).
- Allgemeine Oberflächenbausteine liegen in den gemeinsamen Packages: Auswahl- und Unterschieddialog (`Atlas.Vcl.Forms.Choice`, `Atlas.Vcl.Forms.DiffView`), Leistensymbole (`Atlas.Plugin.Toolbar.*`, `Atlas.Vcl.Images.ToolbarGlyphs`), Dokumentationsansicht (`Atlas.Vcl.Documentation.View`) und Popup an der Schreibmarke (`Atlas.ToolsApi.Editor.CaretPopup`) (#2935).
- Die Mechanik der Code Lenses (Abruf je Textstand, Marken und Platz hinter dem Zeilenende) liegt in `Atlas.ToolsApi.EditorLines.Lens` und `Atlas.Plugin.EditorLines.*` und kennt keine Serversitzung mehr; den Abgleich reicht Base als Rückruf herein (#2935).
