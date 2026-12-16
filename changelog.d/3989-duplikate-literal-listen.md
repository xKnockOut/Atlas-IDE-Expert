### Geändert
- `--check-duplicates=structure`: Routinen, deren Rumpf nur eine Literal-Liste ist (`Result := [...]`, `TArray<string>.Create(...)` oder verkettete Literale, ohne Deklarationen, Aufrufe und weitere Anweisungen), gelten nicht mehr als strukturgleiche Kopien; gleich lange Listen von Schaltern oder Beispielzeilen haben nichts gemeinsam (#3989)

### Tests
- Literal-Listen ohne Form, Listen mit Aufruf, Bedingung, Deklaration oder weiterer Anweisung behalten ihre Form (#3989)
