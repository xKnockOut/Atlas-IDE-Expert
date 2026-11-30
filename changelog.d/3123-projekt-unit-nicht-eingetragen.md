### Neu

- Prüfregel `project-unit-not-listed` (Warnung): meldet Units aus dem Projektordner, die das Programm über `uses` erreicht, die aber weder in der `.dpr` noch als `DCCReference` in der `.dproj` stehen. Die Meldung nennt die Kette (`Haupt → Kunden.Daten`), die Schnellkorrektur trägt die Unit in beide Dateien ein. Nur projektweit, nicht beim Tippen (#3123).
