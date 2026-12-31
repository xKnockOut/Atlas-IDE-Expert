/// <summary>Vertrag der gelernten Vorschläge (#1890): Muster, Lernzähler und Rechnungen für den Editorteil.</summary>
/// <remarks>Umgesetzt von Atlas.IDE.Editor.Typing.Providers.Learned (Rechnungen) und .Providers.LearnedStore
/// (Lernzähler samt Datei).</remarks>
unit Atlas.IDE.Editor.Typing.Contract.Learned;

interface

uses
  System.JSON;

const
  cAtlasLearnedListCommand = 'atlas.server.learnedPatterns';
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

  /// <summary>Zuschlag je Muster aus den Lernzählern (Kennung, Punkte).</summary>
  TAtlasLearnedAdjust = record
    Id: string;
    By: Integer;
  end;

  /// <summary>Lernzähler je Projektgruppe und Muster mit ihrer Datei; jede Änderung wird gleich gespeichert. Nur im
  /// Hauptthread.</summary>
  IAtlasLearnedStore = interface
    ['{FF84761C-85D8-41FD-BBB5-EFE21E41DDBB}']
    /// <summary>Übernimmt die Projektgruppe der IDE; für sie gelten IsOff, Counts, SetOff und Forget.</summary>
    procedure UpdateGroup;
    /// <summary>Vorschlag AId wurde übernommen; zählt für die Projektgruppe der IDE, wenn aus der Nutzung gelernt
    /// wird.</summary>
    procedure Accepted(const AId: string);
    /// <summary>Vorschlag AId wurde verworfen; zählt wie Accepted.</summary>
    procedure Rejected(const AId: string);
    /// <summary>Zuschläge aller Muster der Projektgruppe der IDE für suggestNext; AFromUsage False: nur abgeschaltete.
    /// </summary>
    function AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
    /// <summary>Schaltet Muster AId in der Gruppe ab (AOff True) oder wieder an.</summary>
    procedure SetOff(const AId: string; AOff: Boolean);
    /// <summary>Ist Muster AId in der Gruppe abgeschaltet?</summary>
    function IsOff(const AId: string): Boolean;
    /// <summary>Zähler von AId vergessen; der Schalter bleibt.</summary>
    procedure Forget(const AId: string);
    /// <summary>Wie oft AId in der Gruppe übernommen und verworfen wurde.</summary>
    procedure Counts(const AId: string; out AAccepted, ARejected: Integer);
  end;

  /// <summary>Rechnungen der gelernten Vorschläge für den Editorteil.</summary>
  IAtlasLearnedRules = interface
    ['{744C165F-5448-47A3-888A-272F37045D67}']
    /// <summary>Argumente für learnedPatterns als JSON-Text.</summary>
    function ListArguments(const AUri: string): string;
    /// <summary>Antwort von learnedPatterns; ungültige Einträge fallen weg.</summary>
    function ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
  end;

implementation

end.
