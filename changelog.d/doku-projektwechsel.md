### Neu
- Fenster „Atlas-Doku“ (#2430): In einer Projektgruppe stehen die Projekte oben, je mit Abdeckung, und ihre Units darunter; eine Unit mehrerer Projekte steht unter jedem. `atlas/docTree` nennt dazu die Projekte (`projects`).

### Behoben
- Fenster „Atlas-Doku“ (#2430): Nach einem Projektwechsel zeigte es weiter Baum und Seite des vorigen Projekts. Es lädt jetzt neu und zeigt einen Baum erst, wenn er das aktive Projekt nennt; der Server gibt einen älteren Baum nur noch zum selben Projekt als `stale` aus.
