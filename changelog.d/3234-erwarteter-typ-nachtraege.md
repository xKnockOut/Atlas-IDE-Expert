### Behoben

- Vervollständigung bei erwartetem Klassentyp: Nachfahren wie `TStringList` stehen auch bei leerem Präfix und ohne die Unit in uses unter „Passt zu“ (mit uses-Ergänzung); nicht passende Formularfelder folgen erst nach „Passt zu“ und „Enthält“. Ist die lokale Zielvariable oder `Result` vorher schon zugewiesen, stehen Klassentypen mit `.Create` am Ende von „Passt zu“; das Ziel der Zuweisung selbst steht bei Objekttypen unter „Weitere“ (#3234).
