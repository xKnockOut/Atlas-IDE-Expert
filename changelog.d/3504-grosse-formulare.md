### Behoben

- Große Formulare (#3504): Die Werkzeuge der Designer-Leiste (Lückengriffe, Größe mehrerer Steuerelemente, Schnellleiste, Verwendungen) lesen Auswahl und Formular nur noch nach einer Meldung des Designers statt alle 200 ms, linear statt quadratisch; der Knopf „Nichtvisuelle Komponenten“ fragt die IDE-Aktion höchstens einmal je Sekunde. Im Leerlauf rechnet die Leiste nichts mehr.
- Klammerpaare in großen Units (#3504): Die Analyse nach einer Änderung braucht etwa ein Drittel der Zeit (Rechenzeichen sind keine Token mehr, Wörter ohne Bedeutung für die Paare werden nicht weiter geprüft, Zeilen ohne Tab werden nicht kopiert).
- Einfrier-Wächter (#3504): Der Hook der Nachrichtenschleifen aus den Plugin-Zeiten zählt nicht mehr als „Atlas im Aufrufstapel“; Hänger der IDE beim Öffnen großer Formulare wurden so Atlas zugeschrieben. Die Atlas-Struktur meldet beim Neuaufbau des Baums Leeren, Einfügen und Aufklappen einzeln.
