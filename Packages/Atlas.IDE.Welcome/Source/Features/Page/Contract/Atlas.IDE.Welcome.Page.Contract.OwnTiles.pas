/// <summary>Schnittstellen der eigenen Kacheln: Auswahl für den Dialog und „Bearbeiten …“ einer Kachel.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Dialog und Kacheln liegen im Feature Page und kennen weder Tracker
/// noch Befehlspalette: Die Shell reicht beides als IAtlasOwnTileChoices hinein. Eingaben
/// prüft IAtlasOwnTileInputRules (Atlas.IDE.Welcome.Page.Contract.Rules). Alle Aufrufe und Rückrufe im
/// Hauptthread der IDE.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.OwnTiles;

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.OwnTiles.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Was für „OK“ im Dialog „Kachel bearbeiten“ noch fehlt oder nicht stimmt; None = nichts.</summary>
  TAtlasOwnTileMissing = (None, Title, Query, Rows, Text, Links);
{$SCOPEDENUMS OFF}

  /// <summary>Befehl der Befehlspalette zur Auswahl als Ziel eines Knopfs.</summary>
  TAtlasOwnTileCommand = record
    /// <summary>Kennung (Atlas.…).</summary>
    Id: string;
    /// <summary>Beschriftung ohne „Atlas: “.</summary>
    Caption: string;
  end;

  /// <summary>Knöpfe einer Links-Kachel mit Auswahl.</summary>
  IAtlasOwnTileLinkList = interface
    ['{EC4F80D1-481F-46E0-A6F3-069A40C81F7E}']
    /// <summary>Beschriftung des Befehls AId; '', wenn es ihn gerade nicht gibt.</summary>
    function CommandCaption(const AId: string): string;
    /// <summary>Weblink anhängen; False, wenn AAddress keine Webadresse mit http(s) ist.</summary>
    function AddUrl(const ACaption, AAddress: string): Boolean;
    /// <summary>Befehl ACommand (Index in der Auswahl) anhängen; außerhalb der Auswahl nichts.</summary>
    procedure AddCommand(ACommand: Integer);
    /// <summary>Gewählten Knopf ändern; bei einem Befehl nur die Beschriftung. False ohne Auswahl oder ohne
    /// gültige Webadresse.</summary>
    function Change(const ACaption, AAddress: string): Boolean;
    /// <summary>Gewählten Knopf entfernen; gewählt ist danach der nächste.</summary>
    procedure Remove;
    /// <summary>Beschriftung des Knopfs AIndex, ohne eigene die Adresse bzw. der Befehl.</summary>
    function Caption(AIndex: Integer): string;
    /// <summary>Lesezugriff von Links.</summary>
    function GetLinks: TArray<TAtlasOwnTileLink>;
    /// <summary>Lesezugriff von Selected.</summary>
    function GetSelected: Integer;
    /// <summary>Schreibzugriff von Selected; begrenzt auf die vorhandenen Knöpfe.</summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>Die Knöpfe in ihrer Reihenfolge.</summary>
    property Links: TArray<TAtlasOwnTileLink> read GetLinks;
    /// <summary>Gewählter Knopf, -1 ohne.</summary>
    property Selected: Integer read GetSelected write SetSelected;
  end;

  /// <summary>Eingaben des Dialogs „Kachel bearbeiten“: was fehlt, Angaben für die Ablage, Knopfliste.</summary>
  IAtlasOwnTileInputRules = interface
    ['{B48A341B-00DE-49E7-BB17-E40044B80F78}']
    /// <summary>Die erste Angabe von ATile, die fehlt oder nicht stimmt, in der Reihenfolge des Dialogs.</summary>
    function Missing(const ATile: TAtlasOwnTile): TAtlasOwnTileMissing;
    /// <summary>ATile für den Dialog: Vorgaben für Zeilen und Takt, leerer Titel, wenn die Kachel wie ihre Abfrage
    /// heißt.</summary>
    function ForDialog(const ATile: TAtlasOwnTile): TAtlasOwnTile;
    /// <summary>ATile für die Ablage: aufgeräumter Titel und Text, nur die Angaben der gewählten Art.</summary>
    function Clean(const ATile: TAtlasOwnTile): TAtlasOwnTile;
    /// <summary>Auswahl für „Aktualisieren alle“ in Minuten, aufsteigend; ACurrent ist immer dabei.</summary>
    function RefreshMinutes(ACurrent: Integer): TArray<Integer>;
    /// <summary>Knopfliste mit ALinks; ACommands sind die Befehle zur Auswahl.</summary>
    function NewLinkList(const ALinks: TArray<TAtlasOwnTileLink>;
      const ACommands: TArray<TAtlasOwnTileCommand>): IAtlasOwnTileLinkList;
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
