### Tests
- Der Leckmonitor meldet keinen Speicher mehr, der keinem Test gehört: Ressourcentexte der RTL bleiben nicht mehr im Zwischenspeicher, gemerkte Fehler (Sicherung, Datendateien) werden nach jedem Test vergessen, und nach dem Setup wartet er kurz auf dessen Threads. Dazu geben gut 20 Testklassen und zwei Testhilfen ihre Felder und gemeinsamen Zwischenspeicher im TearDown frei.
