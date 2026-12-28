/// <summary>Eigene Kacheln der Willkommensseite: mit den Einstellungen abgleichen, laden, melden, handeln.</summary>
/// <remarks>
/// Verwaltung der eigenen Kacheln (#3807), ohne VCL und Open Tools API; alles von außen kommt über
/// TAtlasOwnTilesAccess (die Umsetzung in der IDE steht in Atlas.IDE.Welcome.Shell.OwnTiles.Host).
/// - Jede Kachel ist ein IAtlasWelcomeTile wie die anderer Module. Ihr Objekt bleibt dasselbe, solange es ihre Kennung
///   gibt: Titel, Inhalt und Art werden darin getauscht, damit die Seite Rahmen und Ansicht behält.
/// - Ausgeblendete Kacheln bleiben angemeldet (Enabled aus), damit „Bereich hinzufügen“ sie anbietet. Ist der
///   Schalter für eigene Kacheln aus, gibt es keine Kachel, keinen Netzzugriff und keinen Zeitgeber.
/// - Geladen und gezählt wird nur für Kacheln, die gerade zu sehen sind. Der Zeitgeber läuft nur, solange die Ansicht
///   einer Kachel hängt, die sich von selbst ändert (alles außer Notizen).
/// - Eine Änderung wird nur gemeldet, wenn die Kachel danach anders aussieht (Stempel je Kachel).
/// - Klicks wirken nach dem Ereignis der Ansicht (Later): Ein Befehl oder Dialog darf die Seite umbauen.
/// - Das Ziel eines Knopfs wird unmittelbar vor dem Ausführen noch einmal geprüft: nur http und https (TWebAddress)
///   und Befehle, die die Befehlspalette kennt. Handgeänderte Einstellungen starten so nie ein Programm.
/// - Anmelden und Melden lassen die Seite neu abgleichen, was hier wieder Sync ruft: Der verschachtelte Aufruf merkt
///   nur vor, der äußere wiederholt sich.
/// Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTiles;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.OwnTileQueries,
  Atlas.IDE.Welcome.Shell.OwnTiles.Sources,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Meldet eine Kachel bei der Seite an.</summary>
  TAtlasOwnTileProvide = reference to function(const ATile: IAtlasWelcomeTile): IAtlasRegistration;

  /// <summary>Änderung an den Einstellungen: bekommt die gespeicherten, liefert die neuen.</summary>
  TAtlasOwnTilesChange = TFunc<TAtlasPluginSettings, TAtlasPluginSettings>;

  /// <summary>Zugänge der Verwaltung; außer Folder ist jeder belegt.</summary>
  TAtlasOwnTilesAccess = record
    /// <summary>Kachel anmelden.</summary>
    Provide: TAtlasOwnTileProvide;
    /// <summary>Geltende Einstellungen.</summary>
    Settings: TFunc<TAtlasPluginSettings>;
    /// <summary>Gespeicherte Einstellungen ändern.</summary>
    Change: TProc<TAtlasOwnTilesChange>;
    /// <summary>Eigene Kacheln der .atlas des aktiven Projekts (JSON); '' ohne.</summary>
    Team: TFunc<string>;
    /// <summary>Aktives Projekt (.dproj); '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Tracker, wenn er gerade da ist; sonst nil.</summary>
    Tracker: TFunc<IAtlasIssueQueries>;
    /// <summary>Jetzt (UTC).</summary>
    NowUtc: TFunc<TDateTime>;
    /// <summary>Ordner des Zwischenspeichers.</summary>
    Folder: string;
    /// <summary>Zahlen des Projekts neu zusammenzählen (ohne Project).</summary>
    Numbers: TFunc<string, TAtlasOwnTileNumbers>;
    /// <summary>Ändert sich mit den Befunden; ohne Änderung wird nicht neu gezählt.</summary>
    NumbersVersion: TFunc<Integer>;
    /// <summary>Beschriftung eines Befehls der Befehlspalette; '' für unbekannte.</summary>
    CommandCaption: TFunc<string, string>;
    /// <summary>Befehl ausführen.</summary>
    RunCommand: TProc<string>;
    /// <summary>Webadresse im Browser öffnen.</summary>
    OpenWeb: TProc<string>;
    /// <summary>Der Seite melden: Inhalt der Kachel geändert.</summary>
    TileChanged: TProc<string>;
    /// <summary>Der Seite melden: Titel, Schalter oder Platz der Kachel geändert.</summary>
    InfoChanged: TProc<string>;
    /// <summary>Etwas nach dem laufenden Ereignis ausführen.</summary>
    Later: TProc<TProc>;
    /// <summary>Zeitgeber an- oder ausschalten; er ruft Tick.</summary>
    Ticking: TProc<Boolean>;
    /// <summary>Baut die Ansicht einer Kachel; hält die Quelle.</summary>
    NewView: TFunc<IAtlasOwnTileSource, IAtlasWelcomeTileHost, IAtlasWelcomeTileView>;
  end;

  TAtlasIdeOwnTiles = class;

  /// <summary>Etwas mit der noch lebenden Verwaltung tun.</summary>
  TAtlasOwnTilesStep = reference to procedure(AOwner: TAtlasIdeOwnTiles);

  /// <summary>Verbindung für Aufgeschobenes; Cut am Ende der Verwaltung.</summary>
  IAtlasOwnTilesLink = interface
    ['{5F0A7E92-3C4B-4D18-9B67-E2D1845CA370}']
    /// <summary>Die Verwaltung; nil nach ihrem Ende.</summary>
    function Owner: TAtlasIdeOwnTiles;
    /// <summary>Verwaltung vergessen.</summary>
    procedure Cut;
  end;

  /// <summary>Eine eigene Kachel für die Seite und für ihre Ansichten. Nach Cut leer und wirkungslos.</summary>
  TAtlasIdeOwnTile = class(TInterfacedObject, IAtlasWelcomeTile, IAtlasOwnTileSource)
  private type
    /// <summary>Eine hängende Ansicht.</summary>
    TView = record
      /// <summary>Nummer für ViewGone.</summary>
      Id: Integer;
      /// <summary>Ist sie zu sehen?</summary>
      Visible: TAtlasOwnTileVisible;
    end;
  private
    FOwner: TAtlasIdeOwnTiles;
    FId: string;
    FTile: TAtlasOwnTile;
    FTitle: string;
    FShown: Boolean;
    FOrder: Integer;
    FStamp: string;
    FViews: TArray<TView>;
    FLastView: Integer;
    /// <summary>Hängt die Ansicht AView? Stelle in FViews, sonst -1.</summary>
    function IndexOfView(AView: Integer): Integer;
  public
    /// <summary>Kachel AId der Verwaltung AOwner.</summary>
    constructor Create(AOwner: TAtlasIdeOwnTiles; const AId: string);
    /// <summary>Verwaltung vergessen; danach erreicht die Kachel nichts mehr.</summary>
    procedure Cut;
    /// <summary>Hängt eine Ansicht an der Seite?</summary>
    function HasViews: Boolean;
    /// <summary>Ist eine Ansicht zu sehen?</summary>
    function IsVisible: Boolean;
    { IAtlasWelcomeTile }
    /// <inheritdoc/>
    function Info: TAtlasWelcomeTileInfo;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
    { IAtlasOwnTileSource }
    /// <inheritdoc/>
    function Tile: TAtlasOwnTile;
    /// <inheritdoc/>
    function Hits: TAtlasOwnTileHits;
    /// <inheritdoc/>
    function Numbers: TAtlasOwnTileNumbers;
    /// <inheritdoc/>
    function Buttons: TArray<TAtlasOwnTileButtonInfo>;
    /// <inheritdoc/>
    function NowUtc: TDateTime;
    /// <inheritdoc/>
    function CanEdit: Boolean;
    /// <inheritdoc/>
    procedure Edit;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure OpenIssue(const AKey: string);
    /// <inheritdoc/>
    procedure PressButton(AIndex: Integer);
    /// <inheritdoc/>
    procedure OpenWeb(const AUrl: string);
    /// <inheritdoc/>
    procedure ToggleTask(ATask: Integer; const AText: string);
    /// <inheritdoc/>
    function ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
    /// <inheritdoc/>
    procedure ViewGone(AView: Integer);
  end;

  /// <summary>Alle eigenen Kacheln der Willkommensseite.</summary>
  TAtlasIdeOwnTiles = class
  private type
    /// <summary>Angemeldete Kachel.</summary>
    TEntry = record
      /// <summary>Kennung auf der Seite.</summary>
      Id: string;
      /// <summary>Die Kachel.</summary>
      Tile: TAtlasIdeOwnTile;
      /// <summary>Hält die Kachel am Leben.</summary>
      Life: IAtlasOwnTileSource;
      /// <summary>Ihre Anmeldung; nil, solange sie läuft.</summary>
      Registration: IAtlasRegistration;
    end;
  private const
    // Hinter den eingebauten Bereichen und den Kacheln anderer Module.
    cFirstOrder = 1000;
  private
    FAccess: TAtlasOwnTilesAccess;
    FEntries: TList<TEntry>;
    FQueries: TAtlasOwnTileQueries;
    FLink: IAtlasOwnTilesLink;
    FOnEdit: TAtlasOwnTileEdit;
    FProject: string;
    FPersonals: TAtlasOwnTilePersonals;
    FNumbers: TAtlasOwnTileNumberCount;
    FSyncing: Boolean;
    FAgain: Boolean;
    FTickPending: Boolean;
    FTicking: Boolean;
    /// <summary>AStep nach dem laufenden Ereignis, außer die Verwaltung ist dann zu Ende.</summary>
    procedure Later(const AStep: TAtlasOwnTilesStep);
    /// <summary>Tick nach dem laufenden Ereignis; mehrere Wünsche ergeben einen.</summary>
    procedure LaterTick;
    /// <summary>Stelle der Kachel AId; -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Ein Durchlauf des Abgleichs.</summary>
    procedure SyncOnce;
    /// <summary>Kachel ATile an die Verwaltung und die Seite geben; AShown: eingeblendet.</summary>
    procedure Take(const ATile: TAtlasOwnTile; AShown: Boolean; var AOrder: Integer);
    /// <summary>Kachel an der Stelle AIndex abmelden.</summary>
    procedure Remove(AIndex: Integer);
    /// <summary>Gelöschte persönliche Kacheln feststellen (Einstellungstext AItems); ihre Plätze und
    /// Zwischenspeicher gehen später.</summary>
    procedure NoteDeleted(const AItems: string);
    /// <summary>Plätze der Kacheln AIds vergessen, Zwischenspeicher ohne Kachel löschen.</summary>
    procedure CleanUp(const AIds: TArray<string>);
    /// <summary>Zeitgeber laufen lassen, solange er gebraucht wird.</summary>
    procedure UpdateTicking;
    /// <summary>Was die Kachel ATile gerade zeigt, als Vergleichstext.</summary>
    function StampOf(ATile: TAtlasIdeOwnTile): string;
    /// <summary>Der Seite melden, wenn die Kachel ATile jetzt anders aussieht.</summary>
    procedure Compare(ATile: TAtlasIdeOwnTile);
    /// <summary>Zahlen des aktiven Projekts, gezählt nur bei neuen Befunden.</summary>
    function CurrentNumbers: TAtlasOwnTileNumbers;
    /// <summary>Knopf ALink ausführen, wenn es sein Ziel gibt.</summary>
    procedure Press(const ALink: TAtlasOwnTileLink);
    /// <summary>Dialog der Kachel AId zeigen und ihr Ergebnis speichern.</summary>
    procedure RunEdit(const AId: string);
    /// <summary>Kästchen ATask der Notiz AId umschalten und speichern, wenn ihr Text noch AText ist.</summary>
    procedure RunToggle(const AId: string; ATask: Integer; const AText: string);
    /// <summary>Kachel AId jetzt laden bzw. zählen.</summary>
    procedure RunRefresh(const AId: string);
  public
    /// <summary>Verwaltung mit den Zugängen AAccess; die Kacheln kommen mit Sync.</summary>
    constructor Create(const AAccess: TAtlasOwnTilesAccess);
    /// <summary>Meldet alle Kacheln ab; danach erreicht nichts mehr die Zugänge.</summary>
    destructor Destroy; override;
    /// <summary>Kacheln mit Einstellungen, .atlas und aktivem Projekt abgleichen.</summary>
    procedure Sync;
    /// <summary>Sichtbare Kacheln laden, wenn fällig, und Änderungen melden (Zeitgeber).</summary>
    procedure Tick;
    /// <summary>Die Abfrage der Kachel AId hat einen neuen Stand.</summary>
    procedure QueryChanged(const AId: string);
    /// <summary>Der Tracker ist gekommen, gegangen oder ein anderer.</summary>
    procedure TrackerChanged;
    /// <summary>Tests oder TODOs eines Projekts sind neu.</summary>
    procedure NumbersChanged;
    /// <summary>Befehle der Kachel AId für das Kontextmenü; leer für fremde.</summary>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <summary>„Bearbeiten …“ der Kachel AId, nach dem laufenden Ereignis.</summary>
    procedure EditTile(const AId: string);
    /// <summary>„Aktualisieren“ der Kachel AId, nach dem laufenden Ereignis.</summary>
    procedure RefreshTile(const AId: string);
    /// <summary>Quelle der Ansichten der Kachel AId; nil ohne.</summary>
    function SourceOf(const AId: string): IAtlasOwnTileSource;
    /// <summary>Dialog „Kachel bearbeiten“; nil: Es gibt kein „Bearbeiten …“. Kacheln der .atlas zeigt er nur an, sein
    /// Ergebnis gilt für sie nicht.</summary>
    property OnEdit: TAtlasOwnTileEdit read FOnEdit write FOnEdit;
  end;

implementation

uses
  System.StrUtils,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Layouts,
  Atlas.IDE.Welcome.Page.OwnTileCache,
  Atlas.IDE.Welcome.Page.OwnTileSettings,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Text.WebAddress,
  Atlas.IDE.Welcome.Page.Settings;

type
  /// <summary>Umsetzung von IAtlasOwnTilesLink.</summary>
  TLink = class(TInterfacedObject, IAtlasOwnTilesLink)
  private
    FOwner: TAtlasIdeOwnTiles;
  public
    /// <summary>Verbindung zu AOwner.</summary>
    constructor Create(AOwner: TAtlasIdeOwnTiles);
    /// <inheritdoc/>
    function Owner: TAtlasIdeOwnTiles;
    /// <inheritdoc/>
    procedure Cut;
  end;

/// <summary>Bleibt der Inhalt von AOld in ANew gleich (Titel und Schalter ausgenommen)?</summary>
function SameContent(const AOld, ANew: TAtlasOwnTile): Boolean;
var
  mTile: TAtlasOwnTile;
begin
  mTile := ANew;
  mTile.Title := AOld.Title;
  mTile.Enabled := AOld.Enabled;
  Result := AOld.SameAs(mTile);
end;

/// <summary>Ist das Ziel von ALink erreichbar? ACommand: Beschriftung seines Befehls, '' für unbekannte.</summary>
function IsReachable(const ALink: TAtlasOwnTileLink; const ACommand: string): Boolean;
begin
  if ALink.Kind = TAtlasOwnTileLinkKind.Url then
  begin
    Result := TWebAddress.IsValid(ALink.Target);
  end
  else
  begin
    Result := ACommand <> '';
  end;
end;

/// <summary>Knöpfe von ATile, wie sie mit den Zugängen AAccess gezeigt werden.</summary>
function ButtonsOf(const ATile: TAtlasOwnTile; const AAccess: TAtlasOwnTilesAccess): TArray<TAtlasOwnTileButtonInfo>;
var
  mLink: TAtlasOwnTileLink;
  mCommand: string;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATile.Links));
  for mIndex := 0 to High(ATile.Links) do
  begin
    mLink := ATile.Links[mIndex];
    mCommand := '';
    if mLink.Kind = TAtlasOwnTileLinkKind.Command then
    begin
      mCommand := AAccess.CommandCaption(mLink.Target);
    end;
    Result[mIndex].Target := mLink.Target;
    if mCommand <> '' then
    begin
      Result[mIndex].Target := mCommand;
    end;
    Result[mIndex].Caption := mLink.Caption;
    if mLink.Caption = '' then
    begin
      Result[mIndex].Caption := Result[mIndex].Target;
    end;
    Result[mIndex].Known := IsReachable(mLink, mCommand);
  end;
end;

/// <summary>Name des Projekts AProject (.dproj); '' ohne.</summary>
function NameOfProject(const AProject: string): string;
begin
  // ExtractFileName trennt unter Windows nur an \.
  Result := ChangeFileExt(AProject.Substring(AProject.LastIndexOfAny(['\', '/']) + 1), '');
end;

/// <summary>Meldung einer Abfrage an AOwner als Methodenreferenz.</summary>
function ChangedOf(AOwner: TAtlasIdeOwnTiles): TProc<string>;
begin
  Result :=
    procedure(AId: string)
    begin
      AOwner.QueryChanged(AId);
    end;
end;

{ TAtlasIdeOwnTile }

constructor TAtlasIdeOwnTile.Create(AOwner: TAtlasIdeOwnTiles; const AId: string);
begin
  inherited Create;
  FOwner := AOwner;
  FId := AId;
end;

procedure TAtlasIdeOwnTile.Cut;
begin
  FOwner := nil;
  FShown := False;
  FViews := nil;
end;

function TAtlasIdeOwnTile.IndexOfView(AView: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FViews) do
  begin
    if FViews[mIndex].Id = AView then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasIdeOwnTile.HasViews: Boolean;
begin
  Result := FViews <> nil;
end;

function TAtlasIdeOwnTile.IsVisible: Boolean;
var
  mView: TView;
begin
  Result := False;
  for mView in FViews do
  begin
    Result := Result or (Assigned(mView.Visible) and mView.Visible());
  end;
end;

function TAtlasIdeOwnTile.Info: TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  Result.Id := FId;
  Result.Title := FTitle;
  Result.Description := TAtlasOwnTileLines.Description(FTile);
  Result.Order := FOrder;
end;

function TAtlasIdeOwnTile.Enabled: Boolean;
begin
  Result := FShown;
end;

function TAtlasIdeOwnTile.CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
begin
  Result := nil;
  if (FOwner <> nil) and Assigned(FOwner.FAccess.NewView) then
  begin
    Result := FOwner.FAccess.NewView(Self, AHost);
  end;
end;

function TAtlasIdeOwnTile.Tile: TAtlasOwnTile;
begin
  Result := FTile;
end;

function TAtlasIdeOwnTile.Hits: TAtlasOwnTileHits;
begin
  Result := Default(TAtlasOwnTileHits);
  if FOwner <> nil then
  begin
    Result := FOwner.FQueries.HitsOf(FId);
  end;
end;

function TAtlasIdeOwnTile.Numbers: TAtlasOwnTileNumbers;
begin
  Result := Default(TAtlasOwnTileNumbers);
  if FOwner <> nil then
  begin
    Result := FOwner.CurrentNumbers;
  end;
end;

function TAtlasIdeOwnTile.Buttons: TArray<TAtlasOwnTileButtonInfo>;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := ButtonsOf(FTile, FOwner.FAccess);
  end;
end;

function TAtlasIdeOwnTile.NowUtc: TDateTime;
begin
  Result := 0;
  if FOwner <> nil then
  begin
    Result := FOwner.FAccess.NowUtc();
  end;
end;

function TAtlasIdeOwnTile.CanEdit: Boolean;
begin
  Result := (FOwner <> nil) and Assigned(FOwner.FOnEdit);
end;

procedure TAtlasIdeOwnTile.Edit;
begin
  if FOwner <> nil then
  begin
    FOwner.EditTile(FId);
  end;
end;

procedure TAtlasIdeOwnTile.Refresh;
begin
  if FOwner <> nil then
  begin
    FOwner.RefreshTile(FId);
  end;
end;

procedure TAtlasIdeOwnTile.OpenIssue(const AKey: string);
var
  mId, mKey: string;
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  mId := FId;
  mKey := AKey;
  FOwner.Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.FQueries.OpenIssue(mId, mKey);
    end);
end;

procedure TAtlasIdeOwnTile.PressButton(AIndex: Integer);
var
  mLink: TAtlasOwnTileLink;
begin
  if (FOwner = nil) or (AIndex < 0) or (AIndex > High(FTile.Links)) then
  begin
    Exit;
  end;
  // Den Knopf merken, nicht seine Stelle: Bis er wirkt, kann sich die Reihe geändert haben.
  mLink := FTile.Links[AIndex];
  FOwner.Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.Press(mLink);
    end);
end;

procedure TAtlasIdeOwnTile.OpenWeb(const AUrl: string);
var
  mLink: TAtlasOwnTileLink;
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  mLink := TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, '', AUrl);
  FOwner.Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.Press(mLink);
    end);
end;

procedure TAtlasIdeOwnTile.ToggleTask(ATask: Integer; const AText: string);
var
  mId, mText: string;
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  mId := FId;
  mText := AText;
  FOwner.Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.RunToggle(mId, ATask, mText);
    end);
end;

function TAtlasIdeOwnTile.ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
var
  mView: TView;
begin
  Result := 0;
  if FOwner = nil then
  begin
    Exit;
  end;
  Inc(FLastView);
  mView.Id := FLastView;
  mView.Visible := AVisible;
  SetLength(FViews, Length(FViews) + 1);
  FViews[High(FViews)] := mView;
  FOwner.UpdateTicking;
  FOwner.LaterTick;
  Result := FLastView;
end;

procedure TAtlasIdeOwnTile.ViewGone(AView: Integer);
var
  mIndex: Integer;
begin
  mIndex := IndexOfView(AView);
  if mIndex < 0 then
  begin
    Exit;
  end;
  Delete(FViews, mIndex, 1);
  if FOwner <> nil then
  begin
    FOwner.UpdateTicking;
  end;
end;

{ TLink }

constructor TLink.Create(AOwner: TAtlasIdeOwnTiles);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TLink.Owner: TAtlasIdeOwnTiles;
begin
  Result := FOwner;
end;

procedure TLink.Cut;
begin
  FOwner := nil;
end;

{ TAtlasIdeOwnTiles }

constructor TAtlasIdeOwnTiles.Create(const AAccess: TAtlasOwnTilesAccess);
var
  mQueries: TAtlasOwnTileQueriesAccess;
begin
  inherited Create;
  FAccess := AAccess;
  FLink := TLink.Create(Self);
  FEntries := TList<TEntry>.Create;
  FPersonals := TAtlasOwnTilePersonals.Create;
  FNumbers := TAtlasOwnTileNumberCount.Create(AAccess.NumbersVersion, AAccess.Numbers);
  mQueries := Default(TAtlasOwnTileQueriesAccess);
  mQueries.Provider := AAccess.Tracker;
  mQueries.NowUtc := AAccess.NowUtc;
  mQueries.Folder := AAccess.Folder;
  mQueries.Changed := ChangedOf(Self);
  FQueries := TAtlasOwnTileQueries.Create(mQueries);
end;

destructor TAtlasIdeOwnTiles.Destroy;
begin
  // Das Abmelden gleicht die Seite ab, die dabei wieder Sync rufen kann: Ab hier wirkt es nicht mehr.
  FSyncing := True;
  if FLink <> nil then
  begin
    FLink.Cut;
  end;
  if FEntries <> nil then
  begin
    while FEntries.Count > 0 do
    begin
      Remove(FEntries.Count - 1);
    end;
    UpdateTicking;
  end;
  FQueries.Free;
  FNumbers.Free;
  FPersonals.Free;
  FEntries.Free;
  inherited Destroy;
end;

/// <summary>AStep, der nur läuft, solange ALink eine Verwaltung hat.</summary>
function StepOf(const ALink: IAtlasOwnTilesLink; const AStep: TAtlasOwnTilesStep): TProc;
var
  mLink: IAtlasOwnTilesLink;
  mStep: TAtlasOwnTilesStep;
begin
  mLink := ALink;
  mStep := AStep;
  Result :=
    procedure
    begin
      if mLink.Owner <> nil then
      begin
        mStep(mLink.Owner);
      end;
    end;
end;

procedure TAtlasIdeOwnTiles.Later(const AStep: TAtlasOwnTilesStep);
begin
  FAccess.Later(StepOf(FLink, AStep));
end;

procedure TAtlasIdeOwnTiles.LaterTick;
begin
  if FTickPending then
  begin
    Exit;
  end;
  FTickPending := True;
  Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.FTickPending := False;
      AOwner.Tick;
    end);
end;

function TAtlasIdeOwnTiles.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FEntries.Count - 1 do
  begin
    if SameText(FEntries[mIndex].Id, AId) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasIdeOwnTiles.Sync;
begin
  if FSyncing then
  begin
    FAgain := True;
    Exit;
  end;
  FSyncing := True;
  try
    repeat
      FAgain := False;
      SyncOnce;
    until not FAgain;
  finally
    FSyncing := False;
  end;
  UpdateTicking;
  if FTicking then
  begin
    LaterTick;
  end;
end;

procedure TAtlasIdeOwnTiles.SyncOnce;
var
  mSettings: TAtlasPluginSettings;
  mTiles: TArray<TAtlasOwnTileEntry>;
  mKeep: TList<string>;
  mIndex, mOrder: Integer;
begin
  mSettings := FAccess.Settings();
  FProject := FAccess.Project();
  NoteDeleted(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems);
  mTiles := TAtlasOwnTileSettings.Entries(mSettings, FAccess.Team());
  mKeep := TList<string>.Create;
  try
    for mIndex := 0 to High(mTiles) do
    begin
      mKeep.Add(TAtlasOwnTiles.TileId(mTiles[mIndex].Tile));
    end;
    for mIndex := FEntries.Count - 1 downto 0 do
    begin
      if not MatchText(FEntries[mIndex].Id, mKeep.ToArray) then
      begin
        Remove(mIndex);
      end;
    end;
  finally
    mKeep.Free;
  end;
  mOrder := cFirstOrder;
  for mIndex := 0 to High(mTiles) do
  begin
    Take(mTiles[mIndex].Tile, mTiles[mIndex].Shown, mOrder);
  end;
end;

procedure TAtlasIdeOwnTiles.Remove(AIndex: Integer);
var
  mEntry: TEntry;
begin
  mEntry := FEntries[AIndex];
  FEntries.Delete(AIndex);
  FQueries.Drop(mEntry.Id);
  // Erst die Seite lösen lassen, solange die Kachel antwortet, dann die Verbindung kappen.
  if mEntry.Registration <> nil then
  begin
    mEntry.Registration.Revoke;
  end;
  mEntry.Tile.Cut;
end;

procedure TAtlasIdeOwnTiles.Take(const ATile: TAtlasOwnTile; AShown: Boolean; var AOrder: Integer);
var
  mEntry: TEntry;
  mIndex: Integer;
  mTitle: string;
  mHead, mContent: Boolean;
begin
  mEntry := Default(TEntry);
  mEntry.Id := TAtlasOwnTiles.TileId(ATile);
  mIndex := IndexOf(mEntry.Id);
  if mIndex >= 0 then
  begin
    mEntry := FEntries[mIndex];
  end
  else
  begin
    mEntry.Tile := TAtlasIdeOwnTile.Create(Self, mEntry.Id);
    mEntry.Life := mEntry.Tile;
  end;
  // Plätze wachsen mit der Reihenfolge; wer schon richtig steht, behält seinen, sonst gälte jede folgende Kachel nach
  // dem Löschen einer als geändert.
  if mEntry.Tile.FOrder >= AOrder then
  begin
    AOrder := mEntry.Tile.FOrder;
  end;
  mTitle := TAtlasOwnTileLines.Title(ATile, NameOfProject(FProject));
  mHead := (mEntry.Tile.FTitle <> mTitle) or (mEntry.Tile.FShown <> AShown) or (mEntry.Tile.FOrder <> AOrder);
  mContent := not SameContent(mEntry.Tile.FTile, ATile);
  mEntry.Tile.FTile := ATile;
  mEntry.Tile.FTitle := mTitle;
  mEntry.Tile.FShown := AShown;
  mEntry.Tile.FOrder := AOrder;
  Inc(AOrder);
  if AShown and (ATile.Kind = TAtlasOwnTileKind.Query) then
  begin
    FQueries.Define(mEntry.Id, ATile, FProject);
  end
  else
  begin
    FQueries.Drop(mEntry.Id);
  end;
  if mIndex < 0 then
  begin
    // Vor dem Anmelden in die Liste: Die Seite fragt schon dabei nach der Kachel.
    mIndex := FEntries.Add(mEntry);
    mEntry.Registration := FAccess.Provide(mEntry.Tile);
    FEntries[mIndex] := mEntry;
    Exit;
  end;
  if mHead then
  begin
    FAccess.InfoChanged(mEntry.Id);
  end;
  if mContent then
  begin
    mEntry.Tile.FStamp := StampOf(mEntry.Tile);
    FAccess.TileChanged(mEntry.Id);
  end
  else if mEntry.Tile.HasViews then
  begin
    Compare(mEntry.Tile);
  end;
end;

procedure TAtlasIdeOwnTiles.NoteDeleted(const AItems: string);
var
  mGone: TArray<string>;
begin
  if FPersonals.Take(AItems, mGone) then
  begin
    Later(
      procedure(AOwner: TAtlasIdeOwnTiles)
      begin
        AOwner.CleanUp(mGone);
      end);
  end;
end;

procedure TAtlasIdeOwnTiles.CleanUp(const AIds: TArray<string>);
var
  mIds: TArray<string>;
  mSettings: TAtlasPluginSettings;
begin
  mIds := AIds;
  TAtlasOwnTileCache.Cleanup(FAccess.Folder, FPersonals.Ids, FAccess.NowUtc());
  mSettings := FAccess.Settings();
  if TAtlasWelcomeSettings.From(TAtlasWelcomeCustomizing.Forgotten(mSettings, mIds)).WelcomePageLayouts <>
    TAtlasWelcomeSettings.From(mSettings).WelcomePageLayouts then
  begin
    FAccess.Change(
      function(AStored: TAtlasPluginSettings): TAtlasPluginSettings
      begin
        Result := TAtlasWelcomeCustomizing.Forgotten(AStored, mIds);
      end);
  end;
end;

procedure TAtlasIdeOwnTiles.UpdateTicking;
var
  mEntry: TEntry;
  mNeeded: Boolean;
begin
  mNeeded := False;
  for mEntry in FEntries do
  begin
    mNeeded := mNeeded or (mEntry.Tile.HasViews and (mEntry.Tile.FTile.Kind <> TAtlasOwnTileKind.Note));
  end;
  if mNeeded <> FTicking then
  begin
    FTicking := mNeeded;
    FAccess.Ticking(mNeeded);
  end;
end;

function TAtlasIdeOwnTiles.StampOf(ATile: TAtlasIdeOwnTile): string;
var
  mHits: TAtlasOwnTileHits;
  mNumbers: TAtlasOwnTileNumbers;
  mButton: TAtlasOwnTileButtonInfo;
begin
  Result := '';
  case ATile.FTile.Kind of
    TAtlasOwnTileKind.Query:
      begin
        mHits := FQueries.HitsOf(ATile.FId);
        Result := Format('%d|%.8f|%s|%s', [Ord(mHits.Phase), mHits.LoadedAt, mHits.ErrorText,
          TAtlasOwnTileLines.QueryNote(mHits, FAccess.NowUtc())], TFormatSettings.Invariant);
      end;
    TAtlasOwnTileKind.Links:
      begin
        for mButton in ButtonsOf(ATile.FTile, FAccess) do
        begin
          Result := Result + mButton.Caption + '|' + mButton.Target + '|' + BoolToStr(mButton.Known) + '|';
        end;
      end;
    TAtlasOwnTileKind.Numbers:
      begin
        mNumbers := CurrentNumbers;
        Result := Format('%s|%d %d %d|%d %d %d|%d %d', [mNumbers.Project, Ord(mNumbers.FindingsKnown),
          mNumbers.Errors, mNumbers.Warnings, Ord(mNumbers.TestsKnown), mNumbers.TestsPassed, mNumbers.TestsTotal,
          Ord(mNumbers.TodosKnown), mNumbers.Todos]);
      end;
    TAtlasOwnTileKind.Note:
      // Eine Notiz ändert sich nur mit ihrer Einstellung.
      Result := '';
  end;
end;

procedure TAtlasIdeOwnTiles.Compare(ATile: TAtlasIdeOwnTile);
var
  mStamp: string;
begin
  mStamp := StampOf(ATile);
  if mStamp <> ATile.FStamp then
  begin
    ATile.FStamp := mStamp;
    FAccess.TileChanged(ATile.FId);
  end;
end;

procedure TAtlasIdeOwnTiles.QueryChanged(const AId: string);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  if mIndex >= 0 then
  begin
    Compare(FEntries[mIndex].Tile);
  end;
end;

procedure TAtlasIdeOwnTiles.Tick;
var
  mEntry: TEntry;
begin
  for mEntry in FEntries.ToArray do
  begin
    if mEntry.Tile.IsVisible then
    begin
      if mEntry.Tile.FTile.Kind = TAtlasOwnTileKind.Query then
      begin
        FQueries.LoadIfDue(mEntry.Id);
      end;
      Compare(mEntry.Tile);
    end;
  end;
end;

procedure TAtlasIdeOwnTiles.TrackerChanged;
begin
  FQueries.ProviderChanged;
  LaterTick;
end;

procedure TAtlasIdeOwnTiles.NumbersChanged;
begin
  FNumbers.Forget;
  LaterTick;
end;

function TAtlasIdeOwnTiles.CurrentNumbers: TAtlasOwnTileNumbers;
begin
  Result := FNumbers.OfProject(FProject);
  Result.Project := NameOfProject(FProject);
end;

procedure TAtlasIdeOwnTiles.Press(const ALink: TAtlasOwnTileLink);
begin
  if ALink.Kind = TAtlasOwnTileLinkKind.Url then
  begin
    if IsReachable(ALink, '') then
    begin
      FAccess.OpenWeb(ALink.Target);
    end;
  end
  else if IsReachable(ALink, FAccess.CommandCaption(ALink.Target)) then
  begin
    FAccess.RunCommand(ALink.Target);
  end;
end;

function TAtlasIdeOwnTiles.ActionsOf(const AId: string): TAtlasOwnTileActions;
var
  mIndex: Integer;
begin
  Result := [];
  mIndex := IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  if Assigned(FOnEdit) then
  begin
    Include(Result, TAtlasOwnTileAction.Edit);
  end;
  if FEntries[mIndex].Tile.FTile.Kind in [TAtlasOwnTileKind.Query, TAtlasOwnTileKind.Numbers] then
  begin
    Include(Result, TAtlasOwnTileAction.Refresh);
  end;
end;

procedure TAtlasIdeOwnTiles.EditTile(const AId: string);
var
  mId: string;
begin
  mId := AId;
  Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.RunEdit(mId);
    end);
end;

procedure TAtlasIdeOwnTiles.RunEdit(const AId: string);
var
  mIndex: Integer;
  mTile: TAtlasOwnTile;
  mEdit: TAtlasOwnTileEdit;
  mLink: IAtlasOwnTilesLink;
begin
  mIndex := IndexOf(AId);
  if (mIndex < 0) or (not Assigned(FOnEdit)) then
  begin
    Exit;
  end;
  mTile := FEntries[mIndex].Tile.FTile;
  mTile.Links := Copy(mTile.Links);
  mEdit := FOnEdit;
  mLink := FLink;
  // Der Dialog ist modal: Endet das Modul inzwischen, gibt es diese Verwaltung danach nicht mehr.
  if (not mEdit(mTile)) or (mLink.Owner = nil) or (mTile.Source <> TAtlasOwnTileSource.Personal) then
  begin
    Exit;
  end;
  FAccess.Change(
    function(AStored: TAtlasPluginSettings): TAtlasPluginSettings
    begin
      Result := TAtlasOwnTileSettings.WithTile(AStored, mTile);
    end);
end;

procedure TAtlasIdeOwnTiles.RefreshTile(const AId: string);
var
  mId: string;
begin
  mId := AId;
  Later(
    procedure(AOwner: TAtlasIdeOwnTiles)
    begin
      AOwner.RunRefresh(mId);
    end);
end;

procedure TAtlasIdeOwnTiles.RunRefresh(const AId: string);
var
  mIndex: Integer;
begin
  FQueries.LoadNow(AId);
  mIndex := IndexOf(AId);
  if (mIndex >= 0) and (FEntries[mIndex].Tile.FTile.Kind = TAtlasOwnTileKind.Numbers) then
  begin
    FNumbers.Forget;
    Compare(FEntries[mIndex].Tile);
  end;
end;

procedure TAtlasIdeOwnTiles.RunToggle(const AId: string; ATask: Integer; const AText: string);
var
  mId, mText: string;
  mSettings: TAtlasPluginSettings;
begin
  mId := AId;
  mText := AText;
  mSettings := FAccess.Settings();
  if TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, mId, ATask, mText)).WelcomePageWidgetsItems =
    TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems then
  begin
    Exit;
  end;
  FAccess.Change(
    function(AStored: TAtlasPluginSettings): TAtlasPluginSettings
    begin
      Result := TAtlasOwnTileSettings.WithTask(AStored, mId, ATask, mText);
    end);
end;

function TAtlasIdeOwnTiles.SourceOf(const AId: string): IAtlasOwnTileSource;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOf(AId);
  if mIndex >= 0 then
  begin
    Result := FEntries[mIndex].Life;
  end;
end;

end.
