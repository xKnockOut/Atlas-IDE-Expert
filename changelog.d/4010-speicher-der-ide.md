### Neu
- Speicher der IDE (#4010): Das Atlas-Statusfeld zeigt Adressraum, GDI- und USER-Objekte der IDE, der Tooltip der Zeile dazu Grenze, Anteil und Zuwachs seit Beginn der Sitzung und in der 32-Bit-IDE den größten freien Block. Ab `diagnostics.handleWarnPercent` (Vorgabe 80 %, 0 = nie) rät Atlas einmal je Sitzung, zu speichern und die IDE neu zu starten.
- Hängerbericht und Diagnosepaket nennen GDI- und USER-Objekte und den Adressraum; `analyze_report` zeigt je Ursache den Stand während des längsten Hängers (#4010).
- Im Diagnosemodus steht im Protokoll, wie viele GDI- und USER-Objekte ein Atlas-Fenster nach dem Schließen und ein Modul nach dem Entladen zurücklässt (#4010).

### Tests
- Tests für Grenzen, Anteile, Texte, den einmaligen Hinweis, die Beobachtung von Fenstern und Modulen und die Werte in Hängerbericht und Diagnosepaket (#4010).
