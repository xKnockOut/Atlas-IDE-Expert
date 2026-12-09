### Behoben
- Der Hover auf eine VCL-Klasse (z. B. TButton) kommt schneller: Der erste Hover parst von jeder Vorfahr-Unit nur noch die Klassendeklaration statt der ganzen Unit, und jede Datei wird je Hover nur einmal gelesen. In einem Nachbau mit einer Kette aus großen Units sank der erste Hover von 5,6 s auf 0,7 s, jeder weitere von 0,21 s auf 0,10 s.
