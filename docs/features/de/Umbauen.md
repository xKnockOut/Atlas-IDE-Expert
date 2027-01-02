# Refactorings und Code-Aktionen

Zurück zum [README](../../../README_DE.md)

Code-Aktionen öffnet Alt+Enter; alles steht auch im Menü *Atlas* und im Kontextmenü des Editors.

## Umbenennen und Signatur

- **Umbenennen** projektweit mit Vorschau, samt `.dfm`/`.fmx` und automatisch benannter Ereignis-Handler; die XML-Doku zieht mit (`<param>`, `<paramref>`, `<typeparam>`, `<typeparamref>`, `cref`); auch Typparameter (`T` in `TListe<T>` samt Rümpfen, `U` in `Suche<U>`) lassen sich umbenennen
- **Signatur ändern** im Dialog: Parameter hinzufügen, entfernen, verschieben, umbenennen, mit Vorschau; die `<param>` der XML-Doku folgen der neuen Reihenfolge, entfernte bleiben als Kommentar stehen

## Umbauten im Code

### Einfache Umbauten

- **Methode extrahieren**, auf Wunsch samt gleicher Stellen der Unit (#2054): Die zweite Aktion „Methode extrahieren und gleiche Stellen ersetzen“ findet textgleiche Anweisungsfolgen (Kommentare, Leerraum und Groß-/Kleinschreibung zählen nicht), an denen dieselbe Methode entstünde, und ersetzt sie durch denselben Aufruf; vorher lassen sich einzelne Stellen abwählen. Schalter `refactoring.extractMethodDuplicates`.
- **Variable einführen**
- **Bedingung in Funktion auslagern**
- **with auflösen**
- **case ergänzen**

### **if-Kette ⇄ case umwandeln**

- in beide Richtungen, auch Mengen und Bereiche, Kommentare bleiben

### **Bedingungen umformen**

- Bedingung umkehren mit lesbarer Verneinung
- frühen Ausstieg mit `Exit`/`Continue` einführen
- verschachtelte `if` zusammenfassen
- doppelte Verneinung entfernen

### **if-Anweisung ⇄ Bedingungsausdruck umwandeln**

- Delphi 13 `X := if C then A else B` für Zuweisungen, `Exit` und Aufrufe
- `else if`-Ketten als verschachtelte Ausdrücke
- Klammern nur wo der Vorrang sie verlangt
- `IfThen` ersetzen, das beide Zweige auswertet

### **lokale Routine ⇄ Methode umwandeln**

- Eine lokale Routine wird private Methode bzw. Routine der Unit:
  - Die genutzten Variablen der äußeren werden `var`/`const`-Parameter.
  - Die Aufrufe bekommen die Argumente.
- Eine private Methode oder Routine der Unit mit genau einem Aufrufer wird dessen lokale Routine, wahlweise ohne die Parameter, die nur Variablen des Aufrufers durchreichen.
- Vorher eine Vorschau mit der neuen Signatur.
- Ein Hinweis statt der Aktion, wenn sich die Bedeutung eines Namens ändern würde.

### **lokale Variable ⇄ Feld umwandeln**

- Eine lokale oder Inline-Variable einer Methode wird privates Feld hinter dem letzten Feld:
  - `LLineNo` → `FLineNo` mit änderbarem Namen
  - eine Initialisierung bleibt als Zuweisung
  - der Typ einer Inline-Variablen ohne Angabe wird abgeleitet
- Ein privates Feld, das nur eine Methode benutzt und dort auf jedem Weg zuerst schreibt, wird lokale Variable.
  - nicht für Felder hinter einer Property, published- oder Formularfelder
- Vorschau mit Warnungen, etwa zur geänderten Lebensdauer eines Objekts

### **anonyme Methode ⇄ Methode umwandeln**

- Eine anonyme Methode wird private Methode, in einer freien Routine eine Routine der Unit, mit einem Namen aus dem Zusammenhang wie `HandleClick` oder `CompareByName`.
  - Erfasste Variablen werden Parameter, und an der Stelle bleibt eine kurze anonyme Weiterleitung.
  - Auf Wunsch bei später laufenden Aufrufen Werte in Feldern.
- Eine private Methode, die genau einmal an ein `reference to` übergeben wird, wird wieder anonyme Methode.
  - nie bei `of object` oder Ereignissen der Formulardatei
- Die Vorschau erklärt die gewählte Form.

### **Methode ohne `Self` umwandeln**

- Eine Methode, die weder `Self` noch Instanzmitglieder nutzt, bekommt die Marke „braucht kein Self“; ein Klick darauf (oder Strg+. auf dem Kopf) bietet an, sie umzuwandeln in:
  - eine `class … static`-Methode,
  - eine class-Methode mit Aufrufen über die Klasse,
  - eine freie Routine
  - oder einen Record-Helper für den Typ ihres ersten Parameters,
- über alle Units mit Vorschau jedes geänderten Aufrufs
- wahlweise Hinweisregel `method-without-self`

### **out-Parameter zum Rückgabewert machen und zurück**

- Strg+. auf dem Kopf einer Prozedur mit genau einem `out`-Parameter macht ihn zum Rückgabewert:
  - aus `procedure Lies(AId: Integer; out AText: string)` wird `function Lies(AId: Integer): string`,
  - im Rumpf wird `AText` zu `Result`, ein bloßes `inherited;` zu `Result := inherited Lies(AId)`,
  - jeder Aufruf `Lies(1, S);` wird `S := Lies(1);`, eine eigens dafür deklarierte Variable wird auf Wunsch Inline-Variable.
- Auf einer Funktion geht es zurück: der Rückgabewert wird `out AResult: T` am Ende der Parameterliste.
  - `Result`, Zuweisungen an den Funktionsnamen und `Exit(X)` werden umgeschrieben,
  - `X := F(A)` wird `F(A, X)`, wenn `X` eine Variable desselben Typs ist, sonst kommt eine Hilfsvariable davor (Inline-Variable oder im `var`-Abschnitt),
  - ein Aufruf mitten in einem Ausdruck bekommt dieselbe Hilfsvariable.
- über alle Units, Vorfahren und Überschreibungen mit Vorschau jedes geänderten Aufrufs
- Die Aktion ist gesperrt mit Begründung, wenn die Methode an ein Ereignis gebunden oder als Methodenzeiger genutzt wird, der `out`-Parameter keinen Typ hat oder der letzte Parameter einen Standardwert hat.
- Aufrufe in Schleifenbedingungen, hinter `and`/`or` oder in einem Bedingungsausdruck lehnt der Umbau mit Datei und Zeile ab, statt die Auswertung zu ändern.
- Einstellung `refactoring.outToResult` (Vorgabe an)

### **Klasse herauslösen**

- Strg+. auf dem Kopf oder einem Mitglied einer Klasse: „Klasse aus TKunde herauslösen …“ macht gewählte Felder samt der Methoden und Properties, die nur mit ihnen arbeiten, zu einer eigenständigen Klasse, die die alte als Feld besitzt (Komposition statt Vererbung).
- Vorauswahl ab dem Mitglied an der Stelle: auf `FStrasse` sind die ganze Feldgruppe `FStrasse, FPlz, FOrt` und alles, was nur sie benutzt, angehakt; ein Mitglied, das auch anderes liest, bleibt mit dem Hinweis „nutzt auch FName“.
- Namen der Klasse und des Felds werden vorgeschlagen (`TKundeStrasse`, `FStrasse` bzw. `FKundeStrasse`), das Ziel ist dieselbe Unit oder eine neue über „Klasse in eigene Unit verschieben“.
- Weiterleitung statt Umschreiben der Aufrufer:
  - öffentliche und geschützte Methoden bleiben in der alten Klasse und rufen `FAdresse.FormatAdresse` auf,
  - Properties bleiben mit ihren Zugriffsmethoden; liest eine Property ein Feld, bekommt sie `GetOrt`/`SetOrt`,
  - die übrigen Rümpfe greifen über `FAdresse.` zu, `Self.FPlz` wird `FAdresse.FPlz`.
- Option „Aufrufer umschreiben“ statt Weiterleitung: Die alte Klasse bekommt `property Adresse: TKundenAdresse read FAdresse`, die Mitglieder wandern ganz (in der neuen Klasse public), und die Referenzsuche schreibt jeden Aufrufer im Projekt um (`Kunde.FormatAdresse` → `Kunde.Adresse.FormatAdresse`). Hat ein Mitglied eine erschlossene Stelle oder einen Verweis außerhalb von Pascal-Quelltext, bleibt es Weiterleitung, und eine Warnung nennt die Stelle.
- Das neue Feld wird in jedem Konstruktor direkt hinter `inherited` erzeugt und im Destruktor vor `inherited` freigegeben (`refactoring.freeFieldsStyle`); fehlen sie, legt Atlas `Create` bzw. bei einem Vorfahren `AfterConstruction` und `Destroy` an. Freigaben gewählter Felder wandern in einen Destruktor der neuen Klasse.
- Nicht wählbar mit Grund: published-Mitglieder, class-Mitglieder, nicht private Felder, virtuelle Methoden und Nachrichten, Methoden mit `inherited` oder `Self` allein, Index- und Array-Properties, generische Klassen.
- Abgelehnt mit Grund: Gewähltes braucht ein bleibendes Mitglied, ein Feld wird außerhalb der Klasse benutzt, ein Konstruktor benutzt Gewähltes vor dem Erzeugen.
- In der IDE zeigt der Dialog „Mitglieder herauslösen“ Name der neuen Klasse, Ziel-Unit, Feld der alten Klasse und den Haken „Aufrufer umschreiben statt weiterleiten“; die Spalte „Grund“ nennt den Hinweis („nutzt auch FName“). Wer dort ein weiteres Feld anhakt, bekommt die Methoden und Properties dazu, die nur Gewähltes benutzen.
- Vorschau aller Dateien und ein Rückgängig-Schritt; Einstellung `refactoring.extractClass` (Vorgabe an)

### **Unit aufteilen**

- Strg+. auf der Zeile `unit` einer Unit, die mehr Codezeilen hat als die Grenze von `metric-unit-length` (Leerzeilen, Kommentare und XML-Doku zählen nicht), oder „Unit aufteilen …“ im Kontextmenü des Editors.
- Der Dialog schlägt Gruppen eng verbundener Deklarationen vor (Klassen samt Methodenrümpfen bleiben zusammen); was viele Gruppen brauchen, liegt in `<Unit>.Internals`, Gruppen, die private Mitglieder der anderen brauchen, werden zusammengelegt.
- Links der Baum der Gruppen mit ihren Deklarationen und Zeilen, rechts die uses zwischen den Gruppen und die Warnungen: Zyklus im interface, viel genutzte Deklarationen, private oder geschützte Mitglieder, Deklarationen, die ins interface kommen.
- Deklarationen per Ziehen in eine andere Gruppe, F2 benennt eine Gruppe um, „Neue Gruppe“ legt eine leere an; der Server rechnet nach jeder Änderung neu. Eine Gruppe behält den Namen der Ausgangsunit.
- „Vorschau …“ zeigt alle Dateien: die neuen Units neben der alten, die verkleinerte Ausgangsunit, die uses der Units, die sie verwenden, und die Einträge in .dpr bzw. .dpk und .dproj. Ein Rückgängig-Schritt; Einstellung `refactoring.splitUnit` (Vorgabe an). Über MCP schlägt `split_unit` zusätzlich je Gruppe eine Rolle vor (Contract für Interfaces, Records und Enums, Providers für Klassen, die ein solches Interface umsetzen, Hosting für Formularklassen, Internals für die gemeinsame Gruppe, sonst Root) mit Namen nach Ausgabeartefakt.Feature.Rolle.Sache; ein verbotener Import zwischen den Rollen ist eine Warnung (`roles: false` lässt den Abschnitt weg). Alle Units über der Grenze teilt `split_units` nacheinander (größte zuerst, ohne `apply` nur der Plan; scheitert eine Unit, bleibt sie unberührt und die übrigen laufen weiter). Der Vorschlag selbst bleibt ohne Änderung; ausgeführt wird er mit `refactor` (`kind: splitUnit`, `args: {"groups": [{"unit", "members"}]}`, Vorschau mit `dryRun`).
- Begleitdateien (#3851): Andere Projektdateien (.dpr, .dpk, .dproj, etwa von Testprojekten und Servern) und Listen (.txt, .tsv) im Repository, die die Ausgangsunit zeilenweise führen, bekommen dieselbe Zeile für jede neue Unit; jede Zeile steht in der Vorschau. Dateien, die die Unit nur im Text nennen (Doku), bleiben unverändert; ein Hinweis nennt sie. Die Testunit `<Unit>.Tests` bindet die neuen Units in `uses` ein, damit `unit-without-test` hält.
- Qualifizierte Verweise `Ausgangsunit.Name` auf einen gewanderten Namen bekommen den Namen der neuen Unit als Qualifizierer, die neue Unit kommt in dieselbe `uses`-Liste. Die neuen Units übernehmen die `uses` der Ausgangsunit; nicht gebrauchte entfernt `unused-uses` (`fix_findings`). Über MCP hängt `refactor` nach dem Schreiben die neuen und behobenen Befunde der geänderten Dateien an; gebaut und getestet wird mit `build` und `get_affected_tests`.

### **Typ ändern über den Datenfluss**

- Strg+. auf einem Feld, einer Variablen, einer Inline-Variablen, einem Parameter, einem Rückgabetyp oder einer Property: „Typ ändern (FUmsatzCent: Integer) …“ fragt den neuen Typ, etwa `Int64`, `TGUID` oder `TObjectList<TPosition>`.
- Atlas folgt dem Datenfluss in beide Richtungen (Woher und Wohin) über das Projekt und ändert jede Deklaration, die denselben Wert mit demselben alten Typ hält:
  - die Property und ihren Setter-Parameter, Parameter, an die der Wert geht, lokale Variablen, die ihn zwischenspeichern, Rückgabetypen von Funktionen, die ihn liefern,
  - bei Parametern und Rückgabetypen alle Köpfe der Routine: Deklaration, Rumpf, Vorfahren, Überschreibungen und Interfaces.
- Vorschau mit Haken: jede Deklaration mit Fundort und der Stelle, über die der Wert kommt; eine abgewählte bleibt, und dort endet die Ausbreitung. In der IDE kommt die Liste nach der Frage nach dem Typ, die Stellen zum Prüfen stehen darüber und nach dem Übernehmen auch in der Meldungsansicht.
- Prüfen, nicht geändert: Ziele außerhalb des Projekts (VCL-Property, RTL-Routine), Deklarationen mit anderem Typ, Typumwandlungen, unsichere Kanten (Zeiger, `absolute`, `Move`) und Werte, die das Projekt verlassen (`IntToStr(X)`), stehen mit Grund in einer eigenen Liste.
- Vorab geprüft: Die Regeln der Gruppe „Compiler vorab“ laufen über den geänderten Text (auch `narrowing-assignment` aus dem Profil strict); was erst danach anschlägt, etwa die Zuweisung an eine abgewählte `Integer`-Variable, steht mit der Regel unter „Prüfen“.
- Steht der Name mit anderen in einer Deklaration (`FAnzahl, FRest: Integer`), wird sie geteilt; Units des neuen Typs kommen ins `uses`.
- Ausdrücke werden nicht umgeschrieben: aus `IntToStr(X)` wird nicht `GUIDToString(X)`.
- über alle Units als ein Rückgängig-Schritt; Einstellung `refactoring.changeType` (Vorgabe an)

### **Typ-Alias einführen und auflösen**

- `TList<TKunde>`, Arrays, Mengen und Methodenreferenzen bekommen einen benannten Alias vor der ersten Verwendung.
- Ersetzt wird die Stelle, jeder gleiche Ausdruck der Unit oder des Projekts, gleich nach aufgelösten Typen.
- Offene generische Parameter lehnt Atlas mit Grund ab.
- „Alias auflösen“ ersetzt `X = Y` durch `Y`, wo Delphi es annimmt, und entfernt den Alias.

### **Aufzählung mit Namenstabelle**

- `CStateNames: array[TState] of string` mit Texten aus den Elementnamen anlegen, wahlweise als resourcestring
- Kommt ein Wert dazu oder fällt einer weg, bietet jede Tabelle „Fehlenden Eintrag ergänzen“ bzw. „Überzähligen Eintrag entfernen“ an der richtigen Stelle.
- „Tabellen nachziehen“ ändert alle Tabellen über den Typ im Projekt und ergänzt `case`-Anweisungen ohne `else`, mit Vorschau.

### **Überladung anlegen**

- als Kopie direkt hinter dem Original, beide mit `overload`, danach Tab durch Parameterliste und Rumpf
- als Weiterleitung ohne den letzten Parameter, die die bestehende Überladung mit dem Standardwert seines Typs aufruft, etwa `Write(AText, llInfo)`
- `override` und `virtual` gehen nicht über, Standardparameter schreibt Atlas nie

## Löschen und Verschieben

- **Sicher löschen** (Alt+Entf):
  - Methode, Feld, Property, Typ, Konstante, Variable, Routine oder ganze Unit erst nach der Suche nach Verwendungen im Projekt, in Formularen und uses-Listen löschen
  - Überschreibungen und Freigewordenes auf Wunsch mit
  - mehrere Mitglieder einer Klasse in einem Durchgang über die Mehrfachauswahl der Gliederung (#2578): Verwendungen untereinander zählen nicht, eine Vorschau, je Datei ein Rückgängig-Schritt
- **Variable und Methode einbetten** *(experimentell)*
- **Klasse in eigene Unit verschieben** *(experimentell)*
- **uses nachziehen nach dem Umbenennen einer Unit** *(experimentell)*; hat eine betroffene Datei der Projektgruppe noch einen Merge-Konflikt, gilt das Angebot nur für das Projekt

## Klassen-Aktionen

- Interface implementieren
- Methoden überschreiben
- Getter, Setter und Feld erzeugen
- Property aus vorhandenen Zugriffsmethoden
- Interface aus einer Klasse herauslösen
- Basisklasse herauslösen
- Klasse herauslösen (Felder und Methoden in eine eigene Klasse, mit Weiterleitung)
- Mitglied in Vorfahr oder Nachfahren verschieben
- triviale Zugriffsmethode durch Feld ersetzen (einzeln oder für Unit und Projekt)
- Sichtbarkeit eines Mitglieds auf protected oder public anheben (Deklaration samt Doku-Kommentar wandert, der Abschnitt entsteht bei Bedarf)
- Methode aus einem Aufruf anlegen
- Forward-Deklaration ergänzen

## Weitere Aktionen

- **Texte:** String als `resourcestring` auslagern
- **uses:** fehlende Unit ergänzen, sortieren, ungenutzte entfernen
- **Schnellkorrekturen** zu vielen Prüfregeln, auch „Alle korrigieren“
- **Atlas-Änderungen zurücknehmen** (Strg+Alt+Z): Änderungen über mehrere Dateien als ein Schritt
