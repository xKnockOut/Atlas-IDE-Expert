### Tests
- Fenster „Atlas-Doku“ ohne VCL: Verlauf leeren, geladene Seiten (`HasPage`, `PageAddresses`, `ClearPages`), Sichtbarkeit `published`, Verweis auf die eigene Unit bzw. auf Unbekanntes, Typ ohne sichtbare Lücke im Filter „Nur undokumentiert“, Überladungen, Vorfahren/Interfaces/Nachfahren als Verweise, mehrere Beschreibungen, weitere XMLDoc-Abschnitte, Fundort ohne Zeile; die Frist des Baums (`TreeWait`) läuft jetzt auch unter FPC (Teil von #3990)
- Texttabellen der Fenster des Moduls Prüfregeln: `Fmt` setzt die Werte in den Text der Sprache von Base ein (Teil von #3990)
