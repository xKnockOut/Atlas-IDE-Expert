/// <summary>Schnittstellen der eigenen Kacheln: Auswahl für den Dialog und „Bearbeiten …“ einer Kachel.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Dialog und Kacheln liegen im Feature Page und kennen weder Tracker
/// noch Befehlspalette: Die Shell reicht beides als IAtlasOwnTileChoices hinein. Alle Aufrufe und Rückrufe im
/// Hauptthread der IDE.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.OwnTiles;

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Befehl der Befehlspalette zur Auswahl als Ziel eines Knopfs.</summary>
  TAtlasOwnTileCommand = record
    /// <summary>Kennung (Atlas.…).</summary>
    Id: string;
    /// <summary>Beschriftung ohne „Atlas: “.</summary>
    Caption: string;
  end;

  /// <summary>Kachel ATile bearbeiten lassen; False bei Abbruch.</summary>
  TAtlasOwnTileEdit = reference to function(var ATile: TAtlasOwnTile): Boolean;

  /// <summary>Auswahl für den Dialog „Kachel bearbeiten“: Verbindungen, Abfragen, Befehle und Vorschau.</summary>
  IAtlasOwnTileChoices = interface
    ['{2E6B9D14-83F7-4C05-A1D2-5B7094CE3F68}']
    /// <summary>Stellt gerade ein Tracker Abfragen bereit?</summary>
    function TrackerAvailable: Boolean;
    /// <summary>Verbindungen zum Tracker; leer ohne Tracker.</summary>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <summary>Benannte Abfragen für AConnection ('' = alle), ohne Netz.</summary>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <summary>Gespeicherte Suchen von AConnection holen; False, wenn es keine gibt. ADone kommt nicht mehr nach
    /// Forget.</summary>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Boolean;
    /// <summary>Die Abfrage von ATile einmal ausführen. Eine frühere Vorschau verfällt; ADone kommt nicht mehr nach
    /// Forget.</summary>
    procedure Preview(const ATile: TAtlasOwnTile; const ADone: TAtlasIssueQueryDone);
    /// <summary>Laufende Anfragen dieses Dialogs verwerfen.</summary>
    procedure Forget;
    /// <summary>Atlas-Befehle der Befehlspalette, nach Beschriftung sortiert.</summary>
    function Commands: TArray<TAtlasOwnTileCommand>;
  end;

implementation

end.
