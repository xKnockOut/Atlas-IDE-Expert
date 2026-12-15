### Experimentell
- Prüfregel `field-lock-inconsistent` (#3920, nur Profil `strict`): meldet ein Feld, das eine Klasse an mindestens zwei Stellen unter derselben Sperre schreibt (TMonitor, TCriticalSection, TSpinLock, TMultiReadExclusiveWriteSynchronizer, EnterCriticalSection, auch auf Objekten aus `TAtlasSharedLock.New`), an anderer Stelle aber ohne. Konstruktor, Destruktor, `AfterConstruction` und `BeforeDestruction` zählen nicht; private Methoden, die nur unter der Sperre aufgerufen werden, gelten als geschützt; `// lock-free: <Grund>` an der Felddeklaration schaltet das Feld ab.

### Tests
- DUnitX-Tests für `field-lock-inconsistent` (Treffer, Sperrarten, Gegenbeispiele, Grenzfälle).
