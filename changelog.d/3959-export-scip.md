### Experimentell
- `AtlasServer --export-scip <Datei>` schreibt den Symbolindex des Ziels aus `--check` als SCIP-Datei für die präzise Code-Navigation in Sourcegraph (Stufe 1): Vorkommen je Unit mit Symbol und Rolle (Definition, schreibend, lesend) wie `find_references`, Signatur und Kurzdoku als Hover, Vorfahren und Interfaces als Implementierungen, Bibliothekssymbole extern ohne Quelltext; stabile Symbolnamen samt Parametertypen bei Überladungen; eigener Protobuf-Schreiber ohne fremde Bibliothek (#3959)

### Tests
- Protobuf-Schreiber und SCIP-Kodierung mit bekannten Bytefolgen, Symbolnamen, Export gegen `find_references` (Deklaration, Verwendungen, schreibende Zugriffe), Überladungen, externe und lokale Symbole, Schalter `--export-scip` (#3959)
