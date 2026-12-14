### Behoben
- Aufgaben-Zustimmung: Vor dem Build fragt Atlas nicht mehr modal im Compile-Ereignis. Fehlt die Zustimmung zu einer Aufgabe noch, bricht der Build mit Meldung ab, die Frage kommt nach dem Ereignis, und nach „Erlauben“ baut Atlas neu; „Nicht jetzt“ lässt die folgenden Builds ohne die Aufgabe laufen (#3896).

### Tests
- Aufgaben-Zustimmung: keine Frage im Compile-Ereignis, Neubau nach „Erlauben“, offene Fragen ohne zu fragen (#3896).
