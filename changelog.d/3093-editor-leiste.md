### Geändert

- Plugin: Die Atlas-Editorleiste heißt im Modul Atlas.IDE.Editor nach Feature und Rolle (`Atlas.IDE.Editor.Toolbar.<Rolle>.<Sache>`). Das Hosting erreicht die Entscheidungen der Leiste und die Rücksprungpunkte nur über Interfaces im Contract; Menü, Tasten und Befehlspalette rufen die Abschnittssprünge über `TAtlasToolbarActions`, der Dialog „Leiste anpassen“ kommt über die Composition des Features an die Optionsseite (#3093).
