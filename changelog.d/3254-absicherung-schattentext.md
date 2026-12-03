### Neu

- Freigabe absichern nach `.Create` (#3254): Nach `Result := TKlasse.Create;` in einer Funktion bieten die Vervollständigung und das Tippen von `try` `try … except Result.Free; raise; end;` an (das Ergebnis wird nur bei einer Ausnahme freigegeben). Enter hinter `X := TKlasse.Create;` zeigt die Absicherung als grauen Schattentext in der neuen Zeile, Tab übernimmt, Weitertippen verwirft; nicht, wenn schon ein `try` folgt, `X` freigegeben oder weitergereicht wird, und nicht bei Feldern. Abschaltbar über `suggestions.guard` (Optionsseite „Vervollständigung“).
