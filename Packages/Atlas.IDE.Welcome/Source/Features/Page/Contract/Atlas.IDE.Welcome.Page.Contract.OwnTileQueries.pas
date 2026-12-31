/// <summary>Vertrag für Treffer und Zahlen eigener Kacheln zwischen Shell und Feature.</summary>
/// <remarks>
/// Eigene Kacheln der Arten Query und Numbers (#3807): Was die Shell vom Feature braucht, ohne dessen Logik selbst
/// einzubinden. Umgesetzt in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.OwnTileQueries;

interface

uses
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  /// <summary>Stände und Läufe aller Kacheln der Art Query.</summary>
  IAtlasOwnTileQueries = interface
    ['{DAE459A6-A507-5E07-8662-4264A85CF5CA}']
    /// <summary>Kachel AId zeigt ATile im Projekt AProject ('' = keins offen). Neu oder mit anderer Anfrage: der
    /// gespeicherte Stand, sonst bleibt alles.</summary>
    procedure Define(const AId: string; const ATile: TAtlasOwnTile; const AProject: string);
    /// <summary>Kachel AId ist fort.</summary>
    procedure Drop(const AId: string);
    /// <summary>Kachel AId laden, wenn sie fällig ist.</summary>
    procedure LoadIfDue(const AId: string);
    /// <summary>Kachel AId jetzt laden (Wiederholen, Aktualisieren), außer ein Lauf ist schon unterwegs.</summary>
    procedure LoadNow(const AId: string);
    /// <summary>Der Tracker ist gekommen, gegangen oder ein anderer.</summary>
    procedure ProviderChanged;
    /// <summary>Stand der Kachel AId; leer für unbekannte.</summary>
    function HitsOf(const AId: string): TAtlasOwnTileHits;
    /// <summary>Vorschau des Issues AKey der Kachel AId; ohne Tracker nichts.</summary>
    procedure OpenIssue(const AId, AKey: string);
    /// <summary>Löscht die gespeicherten Stände persönlicher Kacheln, die nicht in APersonal stehen, und die lange
    /// nicht geschriebenen der .atlas.</summary>
    procedure CleanUp(const APersonal: TArray<string>);
  end;

  /// <summary>Zählt die Zahlen einer Kachel der Art Numbers zusammen.</summary>
  IAtlasOwnTileCounts = interface
    ['{3280DBA4-819F-5458-A3EB-C8131179B361}']
    /// <summary>Fehler und Warnungen aller Dateien unter AFolder nach ANumbers.</summary>
    procedure CountFindings(const AFolder: string;
      var ANumbers: TAtlasOwnTileNumbers);
    /// <summary>Tests und TODOs nach ANumbers aus den Zusammenfassungen des aktiven Projekts, seines Testprojekts und
    /// der Projektgruppe (leer, wo es keine gibt).</summary>
    procedure TakeSummaries(const AActive, ATests, AGroup: TAtlasProjectSummary;
      var ANumbers: TAtlasOwnTileNumbers);
  end;

implementation

end.
