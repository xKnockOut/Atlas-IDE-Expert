/// <summary>Regeln des Teils Performance aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Performance;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Performance, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDePerformance: array[0..44] of string = (
    '{',
    '      "id": "string-concat-in-loop",',
    '      "name": "String-Verkettung in einer Schleife",',
    '      "description": "Eine String-Variable wird in einer Schleife schrittweise verlängert. Delphi vergrößert Strings meist an Ort und Stelle, deshalb nur mit niedriger Konfidenz und standardmäßig aus;' +
    ' bei vielen Durchläufen ist TStringBuilder schneller. Still, wenn die Variable in jedem Durchlauf vorher neu gesetzt wird, direkt im Schleifenrumpf und nicht hinter then, else oder einer case-Marke (s' +
    'ie wächst dann nicht über die Schleife)."',
    '    },',
    '{',
    '      "id": "loop-invariant-call",',
    '      "name": "Teurer Aufruf in der Schleifenbedingung",',
    '      "description": "Die Bedingung von while und until wird bei jedem Durchlauf ausgewertet. Aufrufe wie Trim oder Format und Eigenschaften wie Lines.Text werden dort jedes Mal neu berechnet; besser ' +
    'einmal vor der Schleife. Die Grenzen von for werden nur einmal ausgewertet und nicht gemeldet, ebenso .Text als Feld (Record-Feld eines Typs derselben Datei oder laut Namensauflösung ein Feld, eine Va' +
    'riable, Konstante, ein Aufzählungswert wie TXmlNodeKind.Text bzw. eine Property, die ein Feld liest), eine Property, deren Empfänger die Schleife ändert (Items[I].Text), FileExists und DirectoryExists' +
    ' (Warten auf eine Datei) und Aufrufe, deren Argument die Schleife ändert (Zuweisung, Inc, Dec, Delete, SetLength, Include, Exclude). Standardmäßig aus."',
    '    },',
    '{',
    '      "id": "missing-begin-update",',
    '      "name": "Hinzufügen in einer Schleife ohne BeginUpdate",',
    '      "description": "Items.Add, Lines.Add und ähnliche Aufrufe in einer Schleife zeichnen das Steuerelement bei jedem Aufruf neu. Die Schleife mit BeginUpdate und try … finally EndUpdate umschließen.' +
    ' Still bei Menüs (TMenuItem hat kein BeginUpdate, auch über Felder wie FParts.Menu.Items, auch in Records, die in der Klasse verschachtelt sind), bei Listen ohne Steuerelement (TObjectList<T>, TList, ' +
    'TDictionary), bei Typen im Index ohne BeginUpdate und bei for-Schleifen mit höchstens 10 Durchläufen (feste Grenzen oder ein statisches Array derselben Datei). Standardmäßig aus."',
    '    },',
    '{',
    '      "id": "setlength-in-loop",',
    '      "name": "Array wächst in der Schleife um je ein Element",',
    '      "description": "SetLength(A, Length(A) + 1) in einer Schleife fordert bei jedem Durchlauf Speicher an, eine vorab gesetzte Länge nur einmal; kann der Block nicht an Ort und Stelle wachsen, wird ' +
    'das Array dabei auch kopiert. Anhängen mit A := A + [X] kostet etwa dasselbe und wird nicht gemeldet. Die Regel meldet nur, wenn A sicher ein dynamisches Array ist (array of, TArray<T>, ein Array-Typ ' +
    'der Datei oder ein bekannter RTL-Typ wie TBytes), nie bei Strings. In einer for-Schleife ist die Anzahl bekannt: Die Meldung nennt sie, und ist A eine lokale Variable, die vor der Schleife nicht benut' +
    'zt und darin nur als A[High(A)] bzw. A[Length(A) - 1] beschrieben wird, setzt die Schnellkorrektur die Länge einmal vor der Schleife und indiziert mit der Schleifenvariable. Sonst die Werte in einer T' +
    'List<T> sammeln."',
    '    },',
    '{',
    '      "id": "linear-lookup-in-loop",',
    '      "name": "Lineare Suche in einer Liste, die in der Schleife wächst",',
    '      "description": "Contains oder IndexOf auf einer ungeordneten Liste, die in derselben Schleife wächst (Add, Insert, AddRange oder AddObject am selben Empfänger): Das Dedupe-Muster „if not L.Conta' +
    'ins(X) then L.Add(X)“ durchsucht die Liste in jeder Runde linear und wird quadratisch. Listen: TList<T>, TObjectList<T>, TList, TObjectList und TStringList; der Typ des Empfängers muss sicher bekannt ' +
    'sein. Still bei einer TStringList, deren Sorted irgendwo in der Unit gesetzt wird (die Suche ist dann binär), bei for-Schleifen mit fester Grenze (Konstanten, Low/High eines Aufzählungstyps), bei Wört' +
    'erbüchern und Mengen, wenn die Liste in der Schleife nicht wächst und bei einer Suche außerhalb einer Schleife. Keine automatische Korrektur: Groß-/Kleinschreibung und Reihenfolge entscheidet der Mens' +
    'ch. Für Mengen THashSet<T> oder TDictionary, für Reihenfolge Liste und Menge zusammen. Mittlere Konfidenz."',
    '    },',
    '{',
    '      "id": "managed-param-without-const",',
    '      "name": "Verwalteter Parameter ohne const",',
    '      "description": "Ein Wertparameter vom Typ String, Interface, dynamisches oder offenes Array oder ein Record der Datei ab minRecordSize Byte, den die Routine nie verändert. Jeder Aufruf zahlt Ref' +
    'erenzzählung bzw. Kopie; const spart beides. Verändert heißt: zugewiesen, ein Teil zugewiesen (Zeichen, Felder, Elemente), an var oder out übergeben, @Parameter, Methodenaufruf an einem Record, Laufva' +
    'riable einer for-Schleife. Die Regel meldet nur, wenn das sicher ist: Aufrufe mit unbekannter Signatur (Methoden ohne Symbolindex, Überladungen), with-Blöcke, Einfangen in anonymen Methoden, inherited' +
    ' ohne Namen und asm lassen sie schweigen. Virtuelle, dynamische, abstrakte und message-Methoden, Aufrufkonventionen, external- und exportierte Routinen, Methoden von Klassen mit Interfaces, published-' +
    'Methoden und als Wert benutzte Methoden (Ereignisse, @Routine, Formulardatei) bleiben außen vor, weil ihre Signatur von außen vorgegeben ist; Overrides nur mit ignoreOverrides = false und dann ohne Ko' +
    'rrektur. Die Korrektur ergänzt const in Rumpf und Deklaration und teilt Parametergruppen bei Bedarf. Mit den Projektdateien (IDE, MCP) zählt auch die Verwendung als Wert in Units, die diese Unit einbi' +
    'nden, etwa die Zuweisung an ein TFunc<string, …>, dessen Parameter kein const hat; ohne sie (Kommandozeile ohne Projekt) meldet solche Verweise nach der Korrektur der Compiler.",',
    '      "options": [',
    '        {',
    '          "name": "minRecordSize",',
    '          "description": "Record-Parameter ab dieser Größe in Byte melden."',
    '        },',
    '        {',
    '          "name": "ignoreOverrides",',
    '          "description": "Overrides nicht melden; ihre Signatur gibt der Vorfahr vor."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "case-insensitive-compare",',
    '      "name": "Vergleich über UpperCase oder LowerCase",',
    '      "description": "UpperCase(A) = UpperCase(B), LowerCase(A) <> ''x'', AnsiUpperCase(...) oder A.ToUpper = B.ToUpper erzeugt zwei Strings für einen Vergleich. SameText (AnsiSameText bei den Ansi-Funk' +
    'tionen und den Unicode-String-Helfern) ist kürzer und schneller. Ein Literal zählt nur, wenn die Umwandlung es nicht ändert; UpperCase(A) = LowerCase(B) und UpperCase(A) = ''ja'' bleiben unberührt, weil' +
    ' das andere Fehler sind. Ersetzt nicht die String-Helper-Modernisierung aus #71. Konfidenz hoch. Schnellkorrektur: SameText(A, B) bzw. not SameText(A, B)."',
    '    }');

implementation

end.
