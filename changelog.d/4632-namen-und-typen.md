### Behoben
- Ein unfertiger generischer Methodenkopf und `inherited` außerhalb einer Routine führen nicht mehr zu einem Zugriff außerhalb des Arrays
- Record-Felder namens `Contains` oder `Requires` gelten nicht mehr als Liste eines Packages, und `unit Foo platform;` heißt `Foo`
- Die Klassenvervollständigung erzeugt den Rumpf richtig, wenn der Methodenname wie das Schlüsselwort beginnt
- Routinen, die immer mit `Abort` enden, gelten als immer auslösend
- `Cardinal shl n` hat den Typ Cardinal, und `SizeOf` zählt Record-Felder hinter `var` mit
- Typnamen mit Umlaut in generischen Klassen und `class of` mit einem verschachtelten Typ werden richtig aufgelöst
