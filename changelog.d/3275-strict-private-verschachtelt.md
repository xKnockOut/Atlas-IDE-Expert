### Behoben

- Verschachtelte Typen in `strict private` bzw. `strict protected` einer Klasse (#3275): In Methoden eines anderen verschachtelten Typs (`TMyClass.TAccess.Reader`) löste die Namensauflösung `TReader`/`TWriter` als die Klassen aus `System.Classes` auf. Folge waren Fehlalarme wie `argument-count-mismatch` („Create erwartet 2 Argumente, übergeben sind 3“), Hover und Navigation zeigten auf die RTL. Wie bei dcc sehen Methoden verschachtelter Typen jetzt `strict private` der umgebenden Klasse und `protected`/`strict protected` von deren Vorfahren; die Mitgliederliste im Hover ebenso.
