### Neu
- Prüfregel `metric-routine-span` (#4390, nur im Profil `strict` oder eingeschaltet): meldet eine Routine, die samt ihren lokalen Routinen mehr als 120 Codezeilen hat (`max`). `metric-method-length` zählt lokale Routinen nicht mit und sieht solche Routinen nicht.

### Geändert
- `setlength-in-loop` (#4389): Meldung und Beschreibung behaupten nicht mehr, dass das Array in jedem Durchlauf kopiert wird. Unter Free Pascal gemessen wächst der Aufwand linear, und `A := A + [X]` kostet dasselbe wie `SetLength`; deshalb meldet die Regel das Anhängen weiterhin nicht.
