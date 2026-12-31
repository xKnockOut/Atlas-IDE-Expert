/// <summary>Regeln des Teils Security aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Security;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Security, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDeSecurity: array[0..70] of string = (
    '{',
    '      "id": "bidi-control",',
    '      "name": "Bidirektionales Steuerzeichen",',
    '      "description": "Bidirektionale Steuerzeichen können Code anders anzeigen, als er kompiliert wird (Trojan Source); auch in Formulardateien. Richtungsmarken in RTL-Text nur mit niedriger Konfidenz' +
    '."',
    '    },',
    '{',
    '      "id": "invisible-char",',
    '      "name": "Unsichtbares Zeichen",',
    '      "description": "Unsichtbare oder Nullbreiten-Zeichen im Quelltext und in Formulardateien; in Strings und Kommentaren mittlere Konfidenz."',
    '    },',
    '{',
    '      "id": "control-char",',
    '      "name": "Steuerzeichen",',
    '      "description": "NUL- und Steuerzeichen oder ungültige UTF-8-Bytes im Quelltext und in der Formulardatei; ungültige Bytes mit genauer Zeile und Spalte. Wie dcc gilt eine Datei ohne BOM nur als UT' +
    'F-8, wenn sie ganz gültiges UTF-8 ist; eine ANSI-Datei wird nur dann auf ungültige Bytes geprüft, wenn ihre gültigen UTF-8-Folgen überwiegen. U+FFFD ist im Code ein Fehler, im String ein Hinweis, im K' +
    'ommentar kein Befund."',
    '    },',
    '{',
    '      "id": "confusable-identifier",',
    '      "name": "Verwechselbarer Bezeichner",',
    '      "description": "Bezeichner mit Zeichen aus mehreren Schriften oder Nicht-ASCII-Zeichen sind mit anderen verwechselbar."',
    '    },',
    '{',
    '      "id": "component-known-vulnerability",',
    '      "name": "Komponente mit bekannten Schwachstellen",',
    '      "description": "OSV.dev kennt Schwachstellen in einer Bibliothek oder Laufzeitdatei des Programms, oder die Fassung bekommt keine öffentlichen Updates mehr (OpenSSL 1.0.2 und 1.1.1, MySQL 5.7, P' +
    'ostgreSQL 12 …). Geprüft werden die Komponenten der Stückliste (--sbom) mit Paketkennung: bekannte DLLs neben der exe (OpenSSL, SQLite, MySQL, PostgreSQL), DLLs aus sbom.knownLibraries und Bibliotheke' +
    'n mit purl unter sbom.components. Standard aus: Erst sbom.vulnerabilities: \"osv\" in der atlas.json erlaubt den Netzzugriff; hinaus gehen nur Paketkennung und Version, kein Projektname, Pfad oder Que' +
    'lltext. Eine Antwort gilt 24 Stunden (sbom.vulnerabilityCacheHours); ohne Netz gilt die letzte mit ihrem Datum. Fehler ab Schweregrad hoch, sonst Warnung; auch nur eine Warnung, wenn OSV.dev die Fassu' +
    'ngen eines Produkts ungenau zuordnet (OpenSSL) oder die Treffer für ein ganzes Produkt samt Server gelten, die DLL aber nur dessen Client ist (PostgreSQL, MySQL). Gemeldet am Eintrag der .dpr, über de' +
    'n das Programm die Bibliothek bzw. die Unit, die die Datei lädt, zuerst erreicht. Nach einer Prüfung mit Begründung unterdrücken (// lsp-ignore: component-known-vulnerability -- nicht betroffen, weil ' +
    '…). Nur AtlasServer --check fragt OSV.dev; die Prüfwerkzeuge des MCP-Servers melden, was schon gemerkt ist, der Editor nichts. Bleibt eine Komponente ohne Antwort, steht das auf stderr. Kein Befund is' +
    't kein Beleg für Sicherheit: OSV.dev führt nicht zu jeder Fassung alle Schwachstellen auf, die es kennt, und beantwortet manche Package-URLs nie, etwa pkg:generic."',
    '    },',
    '{',
    '      "id": "security-command-injection",',
    '      "name": "Befehlsinjektion",',
    '      "description": "ShellExecute, ShellExecuteEx, CreateProcess oder WinExec erhält ein Argument, das mit +, Format oder Concat aus nicht konstanten Werten zusammengesetzt ist. Eingaben könnten weit' +
    'ere Befehle einschleusen. Ohne Datenflussanalyse wird nur dieses einfache Muster erkannt (mittlere Konfidenz)."',
    '    },',
    '{',
    '      "id": "security-path-traversal",',
    '      "name": "Pfad-Traversal",',
    '      "description": "Ein Dateizugriff (TFileStream.Create, LoadFromFile, AssignFile, TFile.*) verwendet einen Pfad aus Eingabedaten (Edit1.Text, ParamStr, Request.PathInfo; eine schlichte Variable na' +
    'mens Text oder Request zählt nicht) ohne Prüfung über TPath.GetFullPath. Nur der Pfad (erstes Argument) zählt, nicht der geschriebene Inhalt (WriteAllText(Pfad, Liste.Text)). Experimentell, bis die Da' +
    'tenflussanalyse verfügbar ist."',
    '    },',
    '{',
    '      "id": "security-weak-crypto",',
    '      "name": "Schwache Kryptografie",',
    '      "description": "MD5, SHA-1, DES oder RC4 wird verwendet. Für Prüfsummen ist das in Ordnung, für Kennwörter und Signaturen nicht. Niedrige Konfidenz, mittlere, wenn die Anweisung ein Kennwort, Ge' +
    'heimnis oder eine Signatur nennt."',
    '    },',
    '{',
    '      "id": "security-tls-verification-disabled",',
    '      "name": "TLS-Zertifikatsprüfung abgeschaltet",',
    '      "description": "Indy SSLOptions.VerifyMode := [], ein OnVerifyPeer-Handler, der immer True liefert, oder ein ValidateServerCertificate-Handler, der Accepted := True ohne Prüfung setzt."',
    '    },',
    '{',
    '      "id": "security-insecure-http",',
    '      "name": "Unverschlüsselte http://-URL",',
    '      "description": "Ein String enthält eine http://-URL. XML-Namensräume und Schema-URIs, Kommentare sowie localhost, 127.0.0.1 und [::1] sind ausgenommen. Die Korrektur ersetzt http:// durch https:' +
    '//."',
    '    },',
    '{',
    '      "id": "security-insecure-random",',
    '      "name": "Random für sicherheitsrelevante Werte",',
    '      "description": "Random wird einem Token, Kennwort, Salt, Nonce oder Schlüssel zugewiesen. Random ist vorhersagbar; einen kryptografischen Zufallsgenerator verwenden. Fehlendes Randomize behandel' +
    't #153."',
    '    },',
    '{',
    '      "id": "security-hardcoded-credential",',
    '      "name": "Zugangsdaten im Code",',
    '      "description": "Ein Kennwort, Schlüssel oder Token steht im Quelltext oder in der Formulardatei. Drei Muster in String-Literalen (Kommentare zählen nicht): Password= bzw. Pwd= mit Wert in einer ' +
    'Verbindungszeichenfolge (ConnectionString, Params, Params.Add, auch in der Formulardatei; ohne Leerzeichen vor =, damit SQL wie WHERE Password = :Pwd still bleibt), Konfidenz hoch; bekannte Schlüsself' +
    'ormate (GitHub-Token, AWS-Zugriffsschlüssel, private Schlüssel, Slack- und Google-Schlüssel) in jedem Literal, auch in resourcestring, Konfidenz hoch; ein Literal, das einem Namen auf Password, Passwd' +
    ', Passwort, Kennwort, Pwd, Secret, ApiKey, AccessKey, Token oder PrivateKey zugewiesen oder mit ihm verglichen wird (const, vorbelegte Variable, :=, =, Params.Values[''Password''], Komponenten-Property ' +
    'in der Formulardatei), Konfidenz mittel. Werte für Secret, Schlüssel und Token zählen ab acht Zeichen. Leere Werte, Platzhalter (''***'', ''xxx'', ''<…>'', ''%s'', ''{0}'', ''changeme'', :Param), Texte mit Leerze' +
    'ichen und Werte, die wie ein Schlüsselname aussehen, bleiben still. Der Befund zeigt den Wert nie im Klartext: höchstens die ersten vier Zeichen, dahinter ****. Befunde aus der Formulardatei stehen am' +
    ' Feld der Komponente in der Unit. Keine Korrektur; Zugangsdaten aus der Konfiguration, der Umgebung oder einem Tresor lesen.",',
    '      "options": [',
    '        {',
    '          "name": "patterns",',
    '          "description": "Weitere reguläre Ausdrücke für eigene Schlüsselformate (z. B. \\bACME-[0-9]{6}\\b); sie melden wie die eingebauten Formate."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "security-sql-injection",',
    '      "name": "SQL-Text aus zusammengesetzten Werten (SQL-Injection)",',
    '      "description": "SQL.Text, SQL.Add, CommandText, ExecSQL oder Open erhalten Text, der per + oder Format aus Nicht-Konstanten zusammengesetzt ist. Benutzereingaben könnten SQL einschleusen. Parame' +
    'ter verwenden (:Name, ParamByName). Konstanten, resourcestrings, IntToStr und QuotedStr zählen nicht; Benutzereingaben (TEdit.Text, TMemo.Lines) heben die Konfidenz auf hoch."',
    '    }');

implementation

end.
