### Behoben
- Unit-Beziehungen: Mit „alle Ebenen“ legt das Fenster die Knoten tieferer Ebenen erst beim Aufklappen an. In großen Projekten hielt das Anlegen aller Ebenen die IDE bis zu 30 s an.
- Server neu starten wartet nicht mehr im Hauptthread bis zu 2 s darauf, dass sich der alte Server beendet. Das übernimmt ein eigener Thread, der den alten Server nach der Frist beendet.
- Diagnoseprotokoll und Diagnosebericht nennen bei einem Hänger unter dem obersten Atlas-Rahmen auch dessen Atlas-Aufrufer. Liegt der Rahmen tief in der RTL (etwa beim Lesen von JSON), war sonst nicht zu sehen, wer ihn auslöste.
