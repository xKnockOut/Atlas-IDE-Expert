### Experimentell
- `AtlasServer --export-scip` verknüpft mehr: Überschreibende Methoden und Methoden, die ein Interface umsetzen, verweisen auf die überschriebene Methode; Typparameter (`TListe#[T]`) und Units (Kopf, `uses`-Einträge, `Unit.Name`) sind eigene Symbole; Include-Dateien mit Deklarationen werden eigene Dokumente. Der Export braucht nur noch einen Teil der Zeit und rechnet mit `--threads` bzw. `checkThreads` auf mehreren Threads, mit jeder Zahl bytegleich (#3959)

### Behoben
- Umbenennen eines Typparameters nimmt auch die Rumpfköpfe verschachtelter Typen mit (`K` in `procedure TAussen<K>.TInnen<T>.Lauf`); bisher blieb dort der alte Name stehen. Heißt der Typparameter einer Methode wie der ihres Typs (`TListe<T>.Wandle<T>`), bleiben beide auch im Rumpfkopf getrennt, und Typargumente in Methodenzuordnungen (`procedure IFoo<Integer>.Bar = Baz`) gelten nicht mehr als Typparameter (#3959)

### Tests
- SCIP-Export: Überschreibungen und Interface-Methoden, Typparameter samt verdeckender Methoden, Unit-Namen in Kopf, `uses` und qualifizierten Zugriffen, Include-Dateien mehrerer Units, externe Symbole unabhängig von der Reihenfolge, Mitglieder und Klassen aus gemeinsamen Include-Dateien, gleichnamige Typen mit und ohne Typparameter, überladene generische Methoden, Packages, gleiche Bytes mit einem und vier Threads (#3959)
