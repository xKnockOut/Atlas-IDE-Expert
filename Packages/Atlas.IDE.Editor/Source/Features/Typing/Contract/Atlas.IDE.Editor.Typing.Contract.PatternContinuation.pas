/// <summary>Vertrag von „Muster fortsetzen“: Nachschlagen, Vorschlag und Rechnungen für den Editorteil.</summary>
/// <remarks>
/// Vertrag von „Muster fortsetzen“ (#671): die Typen und Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.PatternContinuation) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Internals.PatternContinuation; Atlas.IDE.Editor.Typing.Providers.PatternContinuation stellt
/// das als IAtlasPatternContinuationRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.PatternContinuation;

interface

uses
  System.SysUtils;

const
  /// <summary>Befehl des Servers: Werte des Aufzählungstyps an einer Stelle.</summary>
  cAtlasEnumValuesCommand = 'atlas.server.enumValues';

type
  /// <summary>Werte des Aufzählungstyps, zu dem AMember gehört (in Deklarationsreihenfolge); nil, wenn unbekannt.
  /// ALine, ACharacter: Stelle des Werts im Text (0-basiert).</summary>
  TAtlasEnumLookup = reference to function(const AMember: string; ALine, ACharacter: Integer): TArray<string>;

  /// <summary>Gibt es den Bezeichner AName im Text bzw. Projekt?</summary>
  TAtlasNameExists = reference to function(const AName: string): Boolean;

  TAtlasPatternSuggestion = record
    /// <summary>Die neue Zeile ohne Einzug.</summary>
    Text: string;
    /// <summary>Einzug der Musterzeilen.</summary>
    Indent: string;
    /// <summary>Freie Felder: Zeichen in Text vor der Stelle zwischen den Hochkommas eines leeren Strings.</summary>
    Fields: TArray<Integer>;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasPatternContinuationRules = interface
    ['{4B151D9F-B069-4D04-AACC-41FA5D660D5A}']
    /// <summary>Vorschlag für die leere Zeile ALine (0-basiert) aus den Zeilen darüber; False ohne Muster.
    /// AEnums und AExists dürfen nil sein.</summary>
    function Suggest(const ALines: TArray<string>; ALine, AMinLines: Integer; const AEnums: TAtlasEnumLookup;
      const AExists: TAtlasNameExists; out ASuggestion: TAtlasPatternSuggestion): Boolean;
    /// <summary>Werte eines Aufzählungstyps aus AText, der AMember enthält ("TState = (stA, stB);"); nil ohne.
    /// </summary>
    function LocalEnumValues(const AText, AMember: string): TArray<string>;
    /// <summary>Kommt AName in AText als ganzes Wort vor (Groß-/Kleinschreibung egal)?</summary>
    function ContainsWord(const AText, AName: string): Boolean;
    /// <summary>JSON-Argumente [uri, position] für atlas.server.enumValues (Zeile und Zeichen 0-basiert).</summary>
    function EnumArguments(const AUri: string; ALine, ACharacter: Integer): string;
  end;

implementation

end.
