### Behoben

- `{$IF}` mit Konstanten der Unit (`const cShift = 32;` vor `{$IF cShift = 32}`) und mit `SizeOf` einer Aufzählung der Datei (aus der Anzahl der Werte und `{$Z}`/`{$MINENUMSIZE}`) ist jetzt entschieden: Nur der passende Zweig gilt, Routinen stehen nicht mehr doppelt in Gliederung und Index. Die Teilwerte im Hover nennen „Konstante der Datei“ bzw. „Aufzählung der Datei“. Bleibt eine Bedingung unbekannt, meldet Atlas in ihren Zweigen keine Syntaxfehler mehr (#3133).
