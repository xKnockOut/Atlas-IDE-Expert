### Behoben
- Atlas.IDE.Designer und andere Packages übersetzen auch unter einer anderen Windows-Codepage als 1252 (#4192): Zeichenkonstanten über 127 stehen vierstellig (`#$00E4` statt `#$E4`), sonst las dcc sie als AnsiChar der Codepage (W1063, E2030 „Duplicate case label“). `Tools/Check-Delphi12.ps1` lehnt die zweistellige Form ab.
