### Behoben

- Vervollständigung nach erwartetem Typ (#3435): Fehlt die Unit des erwarteten Typs in uses (`mList: TStrings` ohne `System.Classes`), sucht Atlas den Typ im Index. Seine Nachfahren stehen dann unter „Passt zu“ und bringen ihren uses-Eintrag mit. Unpassende Einträge werden abgeblendet, und das Ziel der Zuweisung steht unter „Weitere“.
- Vervollständigung bei `Result :=`: Die eigene Funktion steht nicht mehr unter „Passt zu“, denn ein Aufruf ohne Argumente wäre eine Rekursion (#3435).
- Vervollständigung nach `is` bzw. `as`: In Projekten mit vielen Klassen (VCL) fehlten Nachfahren wie `TBasisListe = class abstract(TStrings);` unter „Nachfahren von“. Die ersten 400 Klassen der Liste verbrauchten die Einzelprüfungen. Nachfahren aus dem Index zählen jetzt ohne Obergrenze (#3435).
