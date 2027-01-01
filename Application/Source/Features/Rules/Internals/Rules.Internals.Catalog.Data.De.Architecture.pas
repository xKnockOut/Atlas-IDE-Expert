/// <summary>Regeln des Teils Architecture aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Architecture;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Architecture, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDeArchitecture: array[0..120] of string = (
    '{',
    '      "id": "forbidden-uses",',
    '      "name": "Verbotene uses-Beziehung",',
    '      "description": "Ein uses-Eintrag verletzt eine Schichtregel unter \"layers\" in atlas.json, z. B. darf *.Common.* nicht Vcl.* verwenden.",',
    '      "options": [',
    '        {',
    '          "name": "layers",',
    '          "description": "Schichtregeln: [{\"from\": Glob, \"deny\": [Globs], \"allow\": [Globs]}]."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "uses-cycle",',
    '      "name": "Zirkuläre Unit-Referenz über uses",',
    '      "description": "Ein uses-Eintrag führt über die uses-Listen anderer Units zurück zur eigenen Unit. Liegt jede Kante des Zyklus im interface-Abschnitt, lehnt der Compiler ihn ab (wie F2047; eine ' +
    'Unit, die sich selbst nennt, wie F2092), und der Befund ist ein Fehler; nur dann nennt die Meldung den Code (#1383); Zyklen mit mindestens einer implementation-Kante erlaubt Delphi, sie koppeln die Un' +
    'its aber eng (Initialisierungsreihenfolge, Neuübersetzen, Testen) und erscheinen mit dem Schweregrad der Regel (Option implementation). Die Meldung zeigt den vollständigen kürzesten Pfad (A → B → C → ' +
    'A), der Befund-Hover jede Kante mit ihrem Abschnitt. Grundlage ist der gemeinsame Uses-Graph über den Symbolindex (#268), inaktive Zweige der bedingten Kompilierung ausgeblendet; die geprüfte Unit zäh' +
    'lt mit ihrem Editor-Stand. Still ohne Projekte (Linter, Datei ohne Projekt), solange Projekte laden oder der Index unvollständig ist, und für Units, die der Uses-Graph nicht kennt.",',
    '      "options": [',
    '        {',
    '          "name": "implementation",',
    '          "description": "Auch Zyklen mit mindestens einer Kante im implementation-Abschnitt melden (vom Compiler erlaubt)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "architecture-role-import",',
    '      "name": "Import verletzt die Rollenmatrix",',
    '      "description": "Ein uses-Eintrag verletzt die Importmatrix des Rollenkonzepts (Ausgabeartefakt, Feature, Rolle: Contract, Internals, Providers, Adapters, Composition, Hosting). Standardmäßig aus' +
    '; in atlas.json mit der Option \"prefixes\" einschalten. Genehmigte Ausnahmen stehen unter \"allow\" als \"Quelle -> Ziel\"-Globs. Testunits (mit DUnitX, DUnit oder TestInsight im uses) prüft die Rege' +
    'l nicht.",',
    '      "options": [',
    '        {',
    '          "name": "prefixes",',
    '          "description": "Präfixe der Ausgabeartefakte, z. B. \"Atlas.Common\"; ohne Angabe meldet die Regel nichts."',
    '        },',
    '        {',
    '          "name": "hostRoles",',
    '          "description": "Erste Namenssegmente der Host-Units ohne Präfix."',
    '        },',
    '        {',
    '          "name": "hostedFeatures",',
    '          "description": "Hosted-Features der Anwendung: erstes Namenssegment ohne Präfix; sie importieren nur Foundation und Framework-Features, nie einander."',
    '        },',
    '        {',
    '          "name": "domainPackages",',
    '          "description": "Fachcode-Packages des Plugins (Base und die Module); ihre Units heißen <Package>.<Host-Rolle>.* oder <Package>.<Feature>.<Rolle>.* und folgen Host- und Hosted-Feature-Matrix.' +
    '"',
    '        },',
    '        {',
    '          "name": "basePackage",',
    '          "description": "Fachcode-Package, das für jedes andere Fachcode-Package zum Host zählt; Hosted-Features eines Moduls sehen nur seine Foundation."',
    '        },',
    '        {',
    '          "name": "frameworks",',
    '          "description": "Framework-Units als Name oder Namensanfang vor einem Punkt (z. B. \"Vcl\", \"ToolsAPI\"); nur Hosting und Host-Rollen binden sie ein."',
    '        },',
    '        {',
    '          "name": "allow",',
    '          "description": "Genehmigte Ausnahmen \"Quelle -> Ziel\" (beide Globs)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "architecture-contract-content",',
    '      "name": "Klasse in einer Contract-Unit",',
    '      "description": "Eine Contract-Unit deklariert im interface eine Klasse. Contracts enthalten nur Records, Interfaces, Aufzählungen und Ausnahmen. Standardmäßig aus; in atlas.json mit der Option \' +
    '"prefixes\" einschalten. Genehmigte Ausnahmen stehen unter \"allow\" als \"Unit.Typ\"-Globs. Testunits prüft die Regel nicht.",',
    '      "options": [',
    '        {',
    '          "name": "prefixes",',
    '          "description": "Präfixe der Ausgabeartefakte, z. B. \"Atlas.Common\"."',
    '        },',
    '        {',
    '          "name": "domainPackages",',
    '          "description": "Fachcode-Packages des Plugins (Base und die Module); ihre Units heißen <Package>.<Host-Rolle>.* oder <Package>.<Feature>.<Rolle>.* und folgen Host- und Hosted-Feature-Matrix.' +
    '"',
    '        },',
    '        {',
    '          "name": "basePackage",',
    '          "description": "Fachcode-Package, das für jedes andere Fachcode-Package zum Host zählt; Hosted-Features eines Moduls sehen nur seine Foundation."',
    '        },',
    '        {',
    '          "name": "allow",',
    '          "description": "Genehmigte Ausnahmen \"Unit.Typ\" als Glob."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "architecture-feature-cycle",',
    '      "name": "Zyklus zwischen Features",',
    '      "description": "Ein uses-Eintrag schließt einen Zyklus zwischen Features desselben Ausgabeartefakts (Atlas.Core.Lsp verwendet Atlas.Core.Hover, das wieder Atlas.Core.Lsp verwendet) oder läuft ge' +
    'gen eine Richtung aus \"directions\". Es zählt jeder uses-Eintrag, interface und implementation, auch auf Contract-Units. Standardmäßig aus; in atlas.json mit der Option \"prefixes\" einschalten. Best' +
    'ehende Zyklen stehen unter \"known\" als schrumpfende Liste: Ein Zyklus innerhalb eines Eintrags bleibt still. Tools/Check-PackageDependencies.ps1 prüft dasselbe und meldet zusätzlich Einträge, die ni' +
    'cht mehr stimmen. Testunits prüft die Regel nicht.",',
    '      "bad": "unit Atlas.Core.Lsp.Session;\ninterface\nuses Atlas.IDE.Editor.Hover.Contract; // Atlas.IDE.Editor.Hover.View verwendet Atlas.Core.Lsp.Contract",',
    '      "good": "unit Atlas.Core.Lsp.Session;\ninterface\nuses Atlas.Core.Lsp.Contract; // Hover meldet sich über einen Vertrag von Lsp an",',
    '      "options": [',
    '        {',
    '          "name": "prefixes",',
    '          "description": "Präfixe der Ausgabeartefakte, z. B. \"Atlas.Core\"; das Feature ist das nächste Namenssegment. Ohne Angabe meldet die Regel nichts."',
    '        },',
    '        {',
    '          "name": "known",',
    '          "description": "Bekannte Zyklen \"Präfix: Feature, Feature\"; schrumpft mit der Zeit."',
    '        },',
    '        {',
    '          "name": "directions",',
    '          "description": "Richtungen \"Präfix: A < B < C\" (B und C dürfen A verwenden, nicht umgekehrt) und \"Präfix: A | B\" (keine Kante zwischen A und B)."',
    '        },',
    '        {',
    '          "name": "knownEdges",',
    '          "description": "Bekannte Kanten gegen eine Richtung \"Quelle -> Ziel\" (Unit-Namen); schrumpft mit der Zeit."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "forbidden-symbol",',
    '      "name": "Verbotenes Symbol verwendet",',
    '      "description": "Eine Liste unter \"symbols\" in atlas.json verbietet Routinen, Typen, Konstanten, Felder, Properties, Aufzählungswerte oder Bezeichner, jeweils mit Meldung und Ersatz. Verglichen' +
    ' wird über die Namensauflösung, nicht über Text: System.SysUtils.FileExists trifft auch FileExists, aber nicht eine eigene Methode gleichen Namens. Ein Eintrag darf den Namen ab einer Punktgrenze kürz' +
    'en (TThread.Queue) und * enthalten. Bezeichner aus System ohne Quelltext (Writeln, Halt) gelten als System.<Name>. Ist der linke Teil eines qualifizierten Namens gar nicht auflösbar (Unit nicht indexi' +
    'ert), wird der geschriebene Name mit dem Ende des Eintrags verglichen. Ebenso gilt ein einfacher, nicht auflösbarer Name als Unit.Name einer eingebundenen, aber nicht indexierten Unit (CreateProcess b' +
    'ei uses Winapi.Windows ohne RTL-Quelltext). Je Eintrag: kind (routine, type, constant, field, property, enumValue, identifier = nach Namen ohne Auflösung), message, replacement, severity, units (Muste' +
    'r der Unit-Namen, \"!\" schließt aus), firstArgument (nur mit diesem ersten Argument, z. B. nil) und allowFirstArgument (erlaubt mit diesem ersten Argument, z. B. ErrOutput); beide vergleichen den Tex' +
    't des Arguments oder den Namen seines Typs (TextFile). Standard aus und ohne Liste stumm; im Profil strict an. Sicherheit hoch. Schnellkorrektur: durch den konfigurierten Ersatz ersetzen.",',
    '      "options": [',
    '        {',
    '          "name": "symbols",',
    '          "description": "Tabelle der verbotenen Symbole, ein Objekt je Eintrag: name (qualifiziert, * erlaubt), kind (routine, type, constant, field, property, enumValue oder identifier), message, re' +
    'placement, severity, units (Muster, ! schließt aus), firstArgument und allowFirstArgument (Texte oder Typnamen des Arguments)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "co-change-missing",',
    '      "name": "Begleitänderung fehlt",',
    '      "description": "Eine Datei wurde geändert, die eine Regel unter coChange in atlas.json mit when nennt, aber keine Datei, auf die then passt, wurde mitgeändert (match any: zu keinem Muster; match' +
    ' all: nicht zu jedem), verglichen mit der Basis von AtlasServer --check . --changed [<Basis>] bzw. --diff <Ref> (Git und SVN). Typische Paare: README und Übersetzung, Schema und erzeugte Doku, Vertrag' +
    's-Interface und seine Versionsnummer. Muster sind Globs relativ zum Ordner von atlas.json (*, **, ?); eine Umbenennung zählt als Änderung des neuen Pfads, gelöschte Dateien und Dateien außerhalb des O' +
    'rdners zählen nicht. Gemeldet an der geänderten Datei A in Zeile 1, mit den fehlenden Mustern, dem Index der Regel (coChange[n]) und why. Ohne Basis keine Prüfung (Hinweis auf stderr), ohne coChange s' +
    'chweigt die Regel."',
    '    }');

implementation

end.
