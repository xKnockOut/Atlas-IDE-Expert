/// <summary>Was die Ansichten eigener Kacheln zeigen und auslösen: Zustände und die Quelle einer Kachel.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807): Die Shell hält je Kachel eine IAtlasOwnTileSource, die Ansichten
/// (Atlas.IDE.Welcome.Page.Hosting.OwnTiles.*) zeigen nur deren Stand und melden Klicks. Sie kennen weder Tracker
/// noch Befehlspalette oder Einstellungen. IAtlasWelcomeTileExtras ergänzt den Rahmen einer Kachel modulintern um den
/// Zusatz rechts in der Titelzeile („12 · vor 2 Min.“) und sagt der Ansicht, ob es diese Zeile gibt. Alles im
/// Hauptthread der IDE.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.OwnTiles.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Stand einer Abfrage: Lauf unterwegs, geladen, gescheitert, kein Tracker da, kein Projekt offen (Abfrage
  /// ohne feste Verbindung).</summary>
  TAtlasOwnTilePhase = (Loading, Ready, Failed, NoTracker, NoProject);
{$SCOPEDENUMS OFF}

  /// <summary>Treffer einer Kachel der Art Query. Items gelten ab dem ersten geladenen Stand und bleiben auch beim
  /// Neuladen und bei einem Fehler stehen.</summary>
  TAtlasOwnTileHits = record
    /// <summary>Stand des letzten Laufs.</summary>
    Phase: TAtlasOwnTilePhase;
    /// <summary>Zeitpunkt der gezeigten Treffer (UTC); 0 = noch nie geladen.</summary>
    LoadedAt: TDateTime;
    /// <summary>Die gezeigten Treffer.</summary>
    Items: TArray<TAtlasIssueQueryItem>;
    /// <summary>Zahl aller Treffer, soweit gezählt.</summary>
    Total: Integer;
    /// <summary>Es gibt mehr als Total Treffer.</summary>
    More: Boolean;
    /// <summary>Grund des letzten Fehlers; nur bei Failed.</summary>
    ErrorText: string;
  end;

  /// <summary>Zahlen des aktiven Projekts für eine Kachel der Art Numbers; ohne „bekannt“ noch keine Zahl.</summary>
  TAtlasOwnTileNumbers = record
    /// <summary>Name des aktiven Projekts; '' ohne offenes Projekt.</summary>
    Project: string;
    /// <summary>Hat Atlas eine Datei des Projekts geprüft?</summary>
    FindingsKnown: Boolean;
    /// <summary>Fehler im Fenster „Atlas-Prüfung“.</summary>
    Errors: Integer;
    /// <summary>Warnungen im Fenster „Atlas-Prüfung“.</summary>
    Warnings: Integer;
    /// <summary>Gibt es einen Testlauf?</summary>
    TestsKnown: Boolean;
    /// <summary>Bestandene Tests des letzten Laufs.</summary>
    TestsPassed: Integer;
    /// <summary>Alle Tests des letzten Laufs.</summary>
    TestsTotal: Integer;
    /// <summary>Sind die offenen TODOs gezählt?</summary>
    TodosKnown: Boolean;
    /// <summary>Offene TODOs.</summary>
    Todos: Integer;
  end;

  /// <summary>Knopf einer Kachel der Art Links, wie er gezeigt wird.</summary>
  TAtlasOwnTileButtonInfo = record
    /// <summary>Beschriftung.</summary>
    Caption: string;
    /// <summary>Ziel als Hinweis (Adresse bzw. Name des Befehls).</summary>
    Target: string;
    /// <summary>Gibt es das Ziel? Falsch bei einem Befehl, den die Befehlspalette nicht kennt.</summary>
    Known: Boolean;
  end;

  /// <summary>Ist die Ansicht gerade zu sehen?</summary>
  TAtlasOwnTileVisible = TFunc<Boolean>;

  /// <summary>Eine eigene Kachel für ihre Ansichten.</summary>
  IAtlasOwnTileSource = interface
    ['{8E4B1C73-2D96-4F0A-B75E-61A3C9D80F24}']
    /// <summary>Die Kachel in ihrer aktuellen Fassung; Art und Angaben können sich zwischen zwei Aufrufen ändern.
    /// </summary>
    function Tile: TAtlasOwnTile;
    /// <summary>Stand der Abfrage (Query).</summary>
    function Hits: TAtlasOwnTileHits;
    /// <summary>Zahlen des aktiven Projekts (Numbers).</summary>
    function Numbers: TAtlasOwnTileNumbers;
    /// <summary>Knöpfe in ihrer Reihenfolge (Links).</summary>
    function Buttons: TArray<TAtlasOwnTileButtonInfo>;
    /// <summary>Jetzt (UTC), für das Alter der Treffer.</summary>
    function NowUtc: TDateTime;
    /// <summary>Gibt es „Bearbeiten …“?</summary>
    function CanEdit: Boolean;
    /// <summary>„Bearbeiten …“: Dialog der Kachel.</summary>
    procedure Edit;
    /// <summary>„Wiederholen“ bzw. „Aktualisieren“: jetzt laden.</summary>
    procedure Refresh;
    /// <summary>Vorschau des Treffers AKey zeigen.</summary>
    procedure OpenIssue(const AKey: string);
    /// <summary>Knopf AIndex ausführen: Webseite im Browser oder Befehl.</summary>
    procedure PressButton(AIndex: Integer);
    /// <summary>Adresse des Issues AKey im Tracker, für Links „issue:312“ einer Notiz (#1123); '' ohne Tracker.
    /// </summary>
    function IssueUrl(const AKey: string): string;
    /// <summary>Link AUrl einer Notiz im Browser öffnen; nur http und https.</summary>
    procedure OpenWeb(const AUrl: string);
    /// <summary>Kästchen ATask (ab 0) der Notiz umschalten, wenn ihr Text noch AText ist.</summary>
    procedure ToggleTask(ATask: Integer; const AText: string);
    /// <summary>Eine Ansicht hängt an der Seite; AVisible sagt, ob sie zu sehen ist. Ergebnis: Nummer für
    /// ViewGone.</summary>
    function ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
    /// <summary>Die Ansicht AView ist fort; unbekannte Nummern: nichts.</summary>
    procedure ViewGone(AView: Integer);
  end;

  /// <summary>Steuerelement einer eigenen Kachel, wie es der Host in seine Seite hängt; mit der letzten Referenz ist es
  /// frei. Der Host-Adapter erfüllt damit IAtlasWelcomeTileView und IAtlasWelcomeTileExtras.</summary>
  IAtlasOwnTileContent = interface
    ['{3C71A9E4-58D2-4B0F-8A67-D94E2F15B8C3}']
    /// <summary>In das Fenster AParent legen bzw. dort neu ausrichten: ABounds in Pixeln von AParent, APixelsPerInch
    /// der Seite. AParent 0 nimmt es heraus.</summary>
    procedure Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
    /// <summary>Höhe des Inhalts in Pixeln, ohne Titelzeile.</summary>
    function BodyHeight: Integer;
    /// <summary>Kachel neu lesen und zeichnen.</summary>
    procedure UpdateContent;
    /// <summary>Gedämpfter Text rechts in der Titelzeile; '' ohne.</summary>
    function TitleNote: string;
    /// <summary>Zeigt der Rahmen den Titel der Kachel? Gilt ab dem nächsten UpdateContent; vorher ja.</summary>
    procedure SetTitleShown(AShown: Boolean);
  end;

  /// <summary>Zusatz des Rahmens; erfüllt die Ansicht einer eigenen Kachel (IAtlasWelcomeTileView) nebenbei.
  /// </summary>
  IAtlasWelcomeTileExtras = interface
    ['{B1F50D6E-7A48-4C39-9E02-5D83F6A4C71B}']
    /// <summary>Gedämpfter Text rechts in der Titelzeile; '' ohne.</summary>
    function TitleNote: string;
    /// <summary>Zeigt der Rahmen den Titel der Kachel? Auf der Willkommensseite der IDE nicht: Dort steht nur der,
    /// unter dem sie angemeldet ist, ohne den Namen des Projekts. Gilt ab dem nächsten UpdateContent; vorher ja.
    /// </summary>
    procedure SetTitleShown(AShown: Boolean);
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was das Kontextmenü einer eigenen Kachel zusätzlich bietet.</summary>
  TAtlasOwnTileAction = (Edit, Refresh);
{$SCOPEDENUMS OFF}

  /// <summary>Menge der Befehle einer eigenen Kachel.</summary>
  TAtlasOwnTileActions = set of TAtlasOwnTileAction;

  /// <summary>Befehle eigener Kacheln für das Kontextmenü der Tafel; die Quelle für „Seite anpassen“ kann sie
  /// zusätzlich bieten.</summary>
  IAtlasOwnTileMenu = interface
    ['{2D8E5C40-91B7-4F6A-A3D2-7C0B64E9F158}']
    /// <summary>Befehle des Bereichs AId; leer, wenn er keine eigene Kachel ist.</summary>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <summary>„Bearbeiten …“ der Kachel AId.</summary>
    procedure EditTile(const AId: string);
    /// <summary>„Aktualisieren“ der Kachel AId.</summary>
    procedure RefreshTile(const AId: string);
  end;

implementation

end.
