### Neu
- Eigenschaftstests mit Zufallseingaben (#2629): Die Hilfs-Unit `Atlas.Testing.Properties` (`Setup\Vorlagen`, MIT, nur RTL und DUnitX) beschreibt, was für alle Eingaben gelten soll (`TProperty.Check<T>(Erzeuger, Läufe, Eigenschaft)`), erzeugt Zufallseingaben mit festem Startwert (Zahlen, Text mit Unicode und Steuerzeichen, Felder, Auswahl, Pascal-Quelltext) und verkleinert eine Verletzung auf den kleinsten Fall. Im Fenster „Atlas-Tests“ legt *Als [TestCase] übernehmen* den verkleinerten Fall als festen Test neben die Eigenschaft (`TProperty.Pin`, ein Rückgängig-Schritt). Atlas prüft damit selbst Formatierer, Tokenizer und Parser; die Prüfregel `dunitx-test-without-assert` zählt `TProperty.Check` als Prüfung.

### Behoben
- Formatierer: Steht in einer Zeile ein Kommentar vor Code (`(**){$}try`), rückte zweimaliges Formatieren anders ein als einmaliges; die Einrückung richtet sich jetzt nach dem ersten Code der Zeile (gefunden durch die Eigenschaftstests).
