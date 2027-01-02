/// <summary>Contract des Framework-Features Scip: Nachrichten eines SCIP-Index als Records.</summary>
/// <remarks>
/// Contract des Framework-Features Scip (#3959): die Teile eines Index im offenen Format SCIP (scip.proto von
/// Sourcegraph), die der Export braucht. Dokumente mit Vorkommen (Bereich, Symbol, Rollen) und Symbolinformationen
/// (Hover-Text, Beziehungen, Art), Metadaten des Laufs. Positionen zählen wie im Index ab 0 in UTF-16-Einheiten.
/// </remarks>
unit Atlas.Common.Scip.Contract;

interface

uses
  Atlas.Common.Documents.Contract;

const
  /// <summary>Rolle eines Vorkommens (SymbolRole): Definition des Symbols.</summary>
  cScipRoleDefinition = $1;
  /// <summary>Rolle eines Vorkommens: Import, etwa der Eintrag einer uses-Liste.</summary>
  cScipRoleImport = $2;
  /// <summary>Rolle eines Vorkommens: schreibender Zugriff.</summary>
  cScipRoleWriteAccess = $4;
  /// <summary>Rolle eines Vorkommens: lesender Zugriff.</summary>
  cScipRoleReadAccess = $8;

type
  /// <summary>Schreibweise von ARelativePath (mit Schrägstrichen, relativ zur Wurzel) auf der Platte; unverändert,
  /// wenn es die Datei dort nicht gibt. Läuft auf mehreren Threads zugleich.</summary>
  TScipSpelling = reference to function(const ARelativePath: string): string;

  /// <summary>Vorkommen eines Symbols in einem Dokument.</summary>
  TScipOccurrence = record
    Range: TTextRange;
    Symbol: string;
    /// <summary>Summe der Rollen cScipRole…; 0 = Verwendung.</summary>
    Roles: Integer;
  end;

  /// <summary>Beziehung eines Symbols zu einem anderen, etwa Vorfahr oder umgesetztes Interface.</summary>
  TScipRelationship = record
    Symbol: string;
    IsReference: Boolean;
    IsImplementation: Boolean;
    IsTypeDefinition: Boolean;
    IsDefinition: Boolean;
  end;

  /// <summary>Angaben zu einem Symbol: Hover-Text, Beziehungen, Art (SymbolInformation.Kind) und Anzeigename.
  /// </summary>
  TScipSymbolInformation = record
    Symbol: string;
    /// <summary>Absätze in Markdown, der erste meist die Signatur als Codeblock.</summary>
    Documentation: TArray<string>;
    Relationships: TArray<TScipRelationship>;
    Kind: Integer;
    DisplayName: string;
  end;

  /// <summary>Eine Quelldatei mit ihren Vorkommen und den in ihr definierten Symbolen.</summary>
  TScipDocument = record
    /// <summary>Pfad relativ zur Wurzel des Projekts, mit Schrägstrichen.</summary>
    RelativePath: string;
    Occurrences: TArray<TScipOccurrence>;
    Symbols: TArray<TScipSymbolInformation>;
  end;

  /// <summary>Metadaten des Index: Werkzeug, Aufruf und Wurzel des Projekts als file-URI.</summary>
  TScipMetadata = record
    ToolName: string;
    ToolVersion: string;
    Arguments: TArray<string>;
    ProjectRoot: string;
  end;

implementation

end.
