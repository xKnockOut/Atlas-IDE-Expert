unit Atlas.IDE.Editor.Typing.Contract.Learned;

// Vertrag der gelernten Vorschläge (#1890): Muster, Vorschlag und Anfrage an den Server, die Lernzähler und die
// Rechnungen, die der Editorteil (Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions, .Hosting.LearnedList)
// braucht. Gerechnet wird in Atlas.IDE.Editor.Typing.LearnedSuggestions und .LearnedUsage;
// Atlas.IDE.Editor.Typing.Providers.Learned stellt das als IAtlasLearnedRules bereit.

interface

uses
  System.JSON;

const
  cAtlasLearnedSuggestCommand = 'atlas.server.suggestNext';
  cAtlasLearnedListCommand = 'atlas.server.learnedPatterns';
  /// <summary>Beim Tippen: lieber kein Vorschlag als ein später.</summary>
  cAtlasLearnedTimeoutMs = 1500;
  /// <summary>Für die Liste darf es länger dauern.</summary>
  cAtlasLearnedListTimeoutMs = 10000;

type
  /// <summary>Beleg eines Musters: Datei und Zeile (0-basiert).</summary>
  TAtlasLearnedEvidence = record
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Muster aus atlas.server.suggestNext bzw. atlas.server.learnedPatterns.</summary>
  TAtlasLearnedPattern = record
    Id: string;
    Trigger: string;
    /// <summary>Folge in einer Zeile (nur in der Liste).</summary>
    Text: string;
    Count: Integer;
    Total: Integer;
    Share: Integer;
    /// <summary>Aus suggestions.patterns in atlas.json.</summary>
    Team: Boolean;
    Evidence: TArray<TAtlasLearnedEvidence>;
  end;

  /// <summary>Vorschlag für die leere Zeile Line (0-basiert).</summary>
  TAtlasLearnedSuggestion = record
    Pattern: TAtlasLearnedPattern;
    Line: Integer;
    /// <summary>Zeilen, die die leere Zeile ersetzen, mit Einrückung.</summary>
    Lines: TArray<string>;
    CursorLine: Integer;
    CursorCharacter: Integer;
  end;

  /// <summary>Zuschlag je Muster aus den Lernzählern (Kennung, Punkte).</summary>
  TAtlasLearnedAdjust = record
    Id: string;
    By: Integer;
  end;

  /// <summary>Anfrage an suggestNext.</summary>
  TAtlasLearnedRequest = record
    Uri: string;
    /// <summary>Die neue, leere Zeile (0-basiert).</summary>
    Line: Integer;
    TabSize: Integer;
    InsertSpaces: Boolean;
    MinCount: Integer;
    MinShare: Integer;
    Adjust: TArray<TAtlasLearnedAdjust>;
  end;

  /// <summary>Lernzähler je Projektgruppe und Muster (Atlas.IDE.Editor.Typing.LearnedUsage).</summary>
  IAtlasLearnedUsage = interface
    ['{FF84761C-85D8-41FD-BBB5-EFE21E41DDBB}']
    /// <summary>Projektgruppe, für die die folgenden Zähler gelten.</summary>
    procedure SetGroup(const AGroup: string);
    procedure Accepted(const AId: string);
    procedure Rejected(const AId: string);
    procedure SetOff(const AId: string; AOff: Boolean);
    function IsOff(const AId: string): Boolean;
    /// <summary>Zähler von AId vergessen; der Schalter bleibt.</summary>
    procedure Forget(const AId: string);
    procedure Counts(const AId: string; out AAccepted, ARejected: Integer);
    /// <summary>Zuschläge aller Muster der Gruppe für suggestNext.</summary>
    function AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
    procedure Clear;
    /// <summary>Liest den gespeicherten Text; False bei ungültigem Inhalt.</summary>
    function FromJson(const AText: string): Boolean;
    function ToJson: string;
    /// <summary>Seit dem letzten MarkSaved geändert?</summary>
    function Changed: Boolean;
    procedure MarkSaved;
  end;

  /// <summary>Rechnungen der gelernten Vorschläge für den Editorteil.</summary>
  IAtlasLearnedRules = interface
    ['{744C165F-5448-47A3-888A-272F37045D67}']
    /// <summary>Neue, leere Lernzähler.</summary>
    function NewUsage: IAtlasLearnedUsage;
    /// <summary>Argumente für learnedPatterns als JSON-Text.</summary>
    function ListArguments(const AUri: string): string;
    /// <summary>Antwort von learnedPatterns; ungültige Einträge fallen weg.</summary>
    function ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
  end;

implementation

end.
