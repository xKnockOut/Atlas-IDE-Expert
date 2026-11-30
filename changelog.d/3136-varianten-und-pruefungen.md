### Behoben

- Routinen mit einer Fassung je Plattform oder Compiler (`{$IFDEF CPUX64} asm … end; {$ELSE} begin … end; {$ENDIF}`, ebenso zwei Köpfe mit gemeinsamem Rumpf) ergeben im Baum aus allen Zweigen keine Syntaxfehler mehr: Die weiteren Fassungen hängen an derselben Routine. Umgestaltungen, Referenzen und Umbenennen lesen solche Dateien damit vollständig (#3136).
- Umgestaltungen (Boolean umkehren, Property aus Zugriffsmethoden, Typalias, Signatur ändern, Methode ohne Self, Klasse/Oberklasse/Interface herauslösen, Klasse verschieben, Variable umwandeln) brechen in Dateien mit `{$IFDEF}`-Zweigen nicht mehr mit „parst nach der Änderung nicht mehr“ ab: Vorher und nachher werden gleich geparst, nur neue Syntaxfehler zählen (#3136).
