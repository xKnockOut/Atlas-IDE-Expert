/// <summary>Kacheln anderer Module auf der Willkommensseite: Anmelden, Zeigen und Zurückziehen.</summary>
/// <remarks>
/// Kacheln anderer Module auf der Willkommensseite (#1455, Modulregel 2,
/// 3 und 4; Vertrag Atlas.IDE.Base.Foundation.WelcomeTiles): TAtlasIdeWelcomeTiles
/// beobachtet die Registry auf IAtlasWelcomeTile und meldet jede Kachel als
/// Bereich (TAtlasWelcomeSections) mit Fabrik (TAtlasWelcomeViews) an. Die
/// Fabrik baut einen Bereichsrahmen mit Titelzeile; in dessen Inhaltsfläche
/// liegt eine Fläche (TArea), deren Fenster die Ansicht der Kachel bekommt
/// (Place mit Lage und Skalierung, beim Anlegen, bei jeder Größenänderung und
/// vor dem Abbau des Fensters mit 0). Zieht ein Modul seine Kachel zurück, gibt
/// TAtlasIdeWelcomeTiles sofort alle Steuerelemente der Kachel frei und meldet
/// den Bereich ab: Danach ruft die Seite keinen Code des Moduls mehr auf
/// (Regel 3), auch wenn sie ihre Rahmen erst später neu ordnet. Der Bereich
/// erreicht die Kachel nur über eine Verbindung (IAtlasWelcomeTileLink), die
/// das Zurückziehen kappt: Kopien des Bereichs (etwa in der Tafel bis zum
/// nächsten Rebuild) halten danach nichts mehr vom Modul und geben beim
/// Freigeben keinen Code des entladenen Moduls frei.
/// Umgekehrt stellt es IAtlasWelcomeBoard und IAtlasWelcomeProjects bereit.
/// Jeder Aufruf in die Ansicht einer Kachel ist Code eines anderen Moduls: Wirft
/// er, meldet die Seite den Fehler als Quelle der Kachel und ruft diese Ansicht
/// nicht mehr. Die Kachel bleibt leer, Tafel und übrige Bereiche stehen (früher
/// riss eine werfende Kachel den Aufbau der ganzen Tafel ab).
/// Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Shell.Tiles;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.TitleNote,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeWelcomeTiles = class;

  /// <summary>Verbindung eines Bereichs zu seiner Kachel; Cut beim Zurückziehen.</summary>
  IAtlasWelcomeTileLink = interface
    ['{49F9F32D-FE9F-458A-99F3-D93CE8A02A51}']
    /// <summary>Schalter der Kachel; nach Cut False.</summary>
    function Enabled: Boolean;
    /// <summary>Kachel vergessen.</summary>
    procedure Cut;
  end;

  /// <summary>Projekte des Bereichs „Projekte“; ohne Bereich (nil) leer.</summary>
  TAtlasWelcomeProjectsQuery = reference to function: TArray<TAtlasWelcomeProject>;

  /// <summary>Was IAtlasWelcomeProjects über den Bereich „Projekte“ erreicht; jedes Feld darf fehlen.</summary>
  TAtlasWelcomeProjectsAccess = record
    Projects: TAtlasWelcomeProjectsQuery;
    Selected: TFunc<string>;
    Open: TProc<string>;
    Refresh: TProc<string>;
  end;

  /// <summary>Stellt ein Objekt bereit: über den Scope des Moduls, in Tests über die Registry.</summary>
  TAtlasWelcomeProvide = reference to function(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;

  /// <summary>Bereichsrahmen einer Kachel: Titelzeile von der Seite, Inhalt von der Kachel.</summary>
  TAtlasWelcomeTileFrame = class(TAtlasWelcomeSectionFrame)
  private type
    THost = class(TInterfacedObject, IAtlasWelcomeTileHost)
    private
      FFrame: TAtlasWelcomeTileFrame;
    public
      /// <inheritdoc/>
      procedure HeightChanged;
    end;

    /// <summary>Fläche in der Inhaltsfläche, deren Fenster die Ansicht der Kachel bekommt.</summary>
    TArea = class(TWinControl)
    private
      FFrame: TAtlasWelcomeTileFrame;
    protected
      procedure CreateWnd; override;
      procedure DestroyWnd; override;
      procedure Resize; override;
    end;
  private
    FTiles: TAtlasIdeWelcomeTiles;
    FArea: TArea;
    FHost: THost;
    FHostRef: IAtlasWelcomeTileHost;
    FView: IAtlasWelcomeTileView;
    // Zusatz in der Titelzeile; nil, solange keine Ansicht einen gab.
    FNote: TAtlasWelcomeTitleNote;
    // Ein Aufruf in die Ansicht hat geworfen: keiner mehr bis zum Detach.
    FFailed: Boolean;
    /// <summary>Hängt die Ansicht AView der Kachel in den Frame.</summary>
    procedure Attach(const AView: IAtlasWelcomeTileView);
    /// <summary>AStep ruft die Ansicht der Kachel; ohne Ansicht oder nach einem Fehler nicht.</summary>
    procedure ViewCall(const AStep: TProc);
    /// <summary>Ein Aufruf in die Ansicht hat geworfen: der Sicherung als Quelle der Kachel melden, danach keiner
    /// mehr.</summary>
    procedure ViewFailed(AError: Exception);
    /// <summary>Ansicht in das Fenster der Fläche legen; ohne Fenster nichts.</summary>
    procedure PlaceView;
    /// <summary>Ansicht aus dem Fenster der Fläche nehmen, bevor es verschwindet.</summary>
    procedure UnplaceView;
    /// <summary>Zusatz der Ansicht (IAtlasWelcomeTileExtras) in die Titelzeile übernehmen; ohne Ansicht oder nach
    /// einem Fehler leer.</summary>
    procedure ShowNote;
  protected
    function BodyHeight: Integer; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure UpdateContent; override;
    /// <summary>Steuerelement der Kachel freigeben und die Ansicht vergessen; der Rahmen bleibt leer.</summary>
    procedure Detach;
    /// <summary>Hängt eine Ansicht im Frame?</summary>
    function HasView: Boolean;
    /// <summary>Fläche der Ansicht; nil ohne Ansicht.</summary>
    function Area: TWinControl;
    /// <summary>Zusatz rechts in der Titelzeile (#3807); '' ohne.</summary>
    function TitleNote: string;
  end;

  TAtlasIdeWelcomeTiles = class
  private type
    TBoard = class(TInterfacedObject, IAtlasWelcomeBoard)
    private
      FOwner: TAtlasIdeWelcomeTiles;
    public
      /// <inheritdoc/>
      procedure TileChanged(const AId: string);
      /// <inheritdoc/>
      procedure TileInfoChanged(const AId: string);
    end;

    TProjects = class(TInterfacedObject, IAtlasWelcomeProjects)
    private
      FAccess: TAtlasWelcomeProjectsAccess;
      FStopped: Boolean;
    public
      /// <inheritdoc/>
      function Projects: TArray<TAtlasWelcomeProject>;
      /// <inheritdoc/>
      function Selected: string;
      /// <inheritdoc/>
      procedure Open(const AProject: string);
      /// <inheritdoc/>
      procedure Refresh(const AProject: string);
    end;
  private
    FRegistry: IAtlasModuleRegistry;
    FProvide: TAtlasWelcomeProvide;
    FSections: IAtlasWelcomeSections;
    FWatch: TAtlasProvidedWatch;
    FTiles: TDictionary<string, IAtlasWelcomeTile>;
    FLinks: TDictionary<string, IAtlasWelcomeTileLink>;
    FFrames: TList<TAtlasWelcomeTileFrame>;
    FBoard: TBoard;
    FBoardRef: IAtlasWelcomeBoard;
    FProjects: TProjects;
    FProjectsRef: IAtlasWelcomeProjects;
    FProvided: TArray<IAtlasRegistration>;
    /// <summary>Gleicht die angemeldeten Kacheln ab: neue anmelden, weggefallene zurückziehen.</summary>
    procedure Sync;
    /// <summary>Neue Tabelle der gerade angemeldeten Kacheln nach Kennung.</summary>
    function Current: TDictionary<string, IAtlasWelcomeTile>;
    /// <summary>Zieht die Kachel AId zurück: erst ihre Steuerelemente, dann die Anmeldung.</summary>
    procedure Withdraw(const AId: string);
    /// <summary>Meldet die Kachel ATile unter AId als Bereich an.</summary>
    procedure Announce(const AId: string; const ATile: IAtlasWelcomeTile);
    /// <summary>Frame für die Kachel AId; nil ohne Kachel.</summary>
    function CreateFrame(const AId: string; AOwner: TComponent): TAtlasWelcomeSectionFrame;
    /// <summary>Frame wurde freigegeben: aus der Liste nehmen.</summary>
    procedure FrameGone(AFrame: TAtlasWelcomeTileFrame);
    /// <summary>Stellt Tafel und Projekte für die Kacheln bereit.</summary>
    procedure ProvideServices(const AProjects: TAtlasWelcomeProjectsAccess);
    /// <summary>Nimmt Tafel und Projekte zurück; wer sie noch hält, erreicht nichts mehr.</summary>
    procedure RevokeServices;
  public
    /// <summary>ARegistry darf nil sein (dann keine Kacheln); ASections: Bereiche, in Tests eigene.</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; ASections: IAtlasWelcomeSections); overload;
    /// <summary>Wie oben; Board und Projekte stellt AProvide bereit (Scope des Moduls, Regel 4).</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; const AProvide: TAtlasWelcomeProvide;
      ASections: IAtlasWelcomeSections); overload;
    destructor Destroy; override;
    /// <summary>Kacheln anmelden, auf die Registry hören, Board und Projekte bereitstellen.</summary>
    procedure Start(const AProjects: TAtlasWelcomeProjectsAccess);
    /// <summary>Alle Kacheln samt Ansichten abmelden, Dienste zurückziehen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Kennungen der angemeldeten Kacheln.</summary>
    function TileIds: TArray<string>;
    /// <summary>Lebende Rahmen der Kachel AId (mit oder ohne Ansicht).</summary>
    function FramesOf(const AId: string): TArray<TAtlasWelcomeTileFrame>;
    /// <summary>Bereich zur Kachel ATile; ihren Schalter fragt er über ALink.</summary>
    class function SectionOf(const ATile: IAtlasWelcomeTile; const ALink: IAtlasWelcomeTileLink):
      TAtlasWelcomeSection; static;
    /// <summary>Neue Verbindung zu ATile.</summary>
    class function NewLink(const ATile: IAtlasWelcomeTile): IAtlasWelcomeTileLink; static;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.Plugin.Diagnostics.Guard;

const
  // Quelle der Sicherung je Kachel: Fehler einer Kachel legen nur sie still.
  cTileSource = 'welcome.tile.%s';

type
  TTileLink = class(TInterfacedObject, IAtlasWelcomeTileLink)
  private
    FTile: IAtlasWelcomeTile;
  public
    constructor Create(const ATile: IAtlasWelcomeTile);
    function Enabled: Boolean;
    procedure Cut;
  end;

{ TTileLink }

constructor TTileLink.Create(const ATile: IAtlasWelcomeTile);
begin
  inherited Create;
  FTile := ATile;
end;

function TTileLink.Enabled: Boolean;
begin
  Result := (FTile <> nil) and FTile.Enabled;
end;

procedure TTileLink.Cut;
begin
  FTile := nil;
end;

{ TAtlasWelcomeTileFrame.THost }

procedure TAtlasWelcomeTileFrame.THost.HeightChanged;
begin
  if FFrame <> nil then
  begin
    FFrame.HeightChanged;
  end;
end;

{ TAtlasWelcomeTileFrame.TArea }

procedure TAtlasWelcomeTileFrame.TArea.CreateWnd;
begin
  inherited CreateWnd;
  if FFrame <> nil then
  begin
    FFrame.PlaceView;
  end;
end;

procedure TAtlasWelcomeTileFrame.TArea.DestroyWnd;
begin
  if FFrame <> nil then
  begin
    FFrame.UnplaceView;
  end;
  inherited DestroyWnd;
end;

procedure TAtlasWelcomeTileFrame.TArea.Resize;
begin
  inherited Resize;
  if FFrame <> nil then
  begin
    FFrame.PlaceView;
  end;
end;

{ TAtlasWelcomeTileFrame }

constructor TAtlasWelcomeTileFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHost := THost.Create;
  FHost.FFrame := Self;
  FHostRef := FHost;
end;

destructor TAtlasWelcomeTileFrame.Destroy;
begin
  FHost.FFrame := nil;
  FHostRef := nil;
  UnplaceView;
  if FArea <> nil then
  begin
    FArea.FFrame := nil;
  end;
  FView := nil;
  if FTiles <> nil then
  begin
    FTiles.FrameGone(Self);
  end;
  inherited Destroy;
end;

procedure TAtlasWelcomeTileFrame.ViewFailed(AError: Exception);
begin
  FFailed := True;
  TAtlasGuard.ReportProvider(Format(cTileSource, [SectionId]), AError);
end;

procedure TAtlasWelcomeTileFrame.ViewCall(const AStep: TProc);
begin
  if (FView = nil) or FFailed then
  begin
    Exit;
  end;
  try
    AStep();
  except
    on E: Exception do
    begin
      ViewFailed(E);
    end;
  end;
end;

function TAtlasWelcomeTileFrame.BodyHeight: Integer;
var
  mHeight: Integer;
begin
  mHeight := 0;
  ViewCall(
    procedure
    begin
      mHeight := FView.BodyHeight;
    end);
  Result := mHeight;
end;

procedure TAtlasWelcomeTileFrame.UpdateContent;
begin
  ViewCall(
    procedure
    var
      mExtras: IAtlasWelcomeTileExtras;
    begin
      if Supports(FView, IAtlasWelcomeTileExtras, mExtras) then
      begin
        mExtras.SetTitleShown(ShowTitle);
      end;
      FView.UpdateContent;
    end);
  ShowNote;
  inherited UpdateContent;
end;

procedure TAtlasWelcomeTileFrame.Attach(const AView: IAtlasWelcomeTileView);
begin
  FView := AView;
  if FView = nil then
  begin
    Exit;
  end;
  FArea := TArea.Create(Self);
  FArea.FFrame := Self;
  FArea.Align := alClient;
  FArea.Parent := Body;
  PlaceView;
  ShowNote;
end;

procedure TAtlasWelcomeTileFrame.ShowNote;
var
  mText: string;
begin
  mText := '';
  ViewCall(
    procedure
    var
      mExtras: IAtlasWelcomeTileExtras;
    begin
      if Supports(FView, IAtlasWelcomeTileExtras, mExtras) then
      begin
        mText := mExtras.TitleNote;
      end;
    end);
  if (FNote = nil) and (mText <> '') then
  begin
    FNote := TAtlasWelcomeTitleNote.CreateFor(TitleLabel);
  end;
  if FNote <> nil then
  begin
    FNote.Note := mText;
  end;
end;

procedure TAtlasWelcomeTileFrame.PlaceView;
begin
  if (FArea <> nil) and FArea.HandleAllocated then
  begin
    ViewCall(
      procedure
      begin
        FView.Place(FArea.Handle, FArea.ClientRect, FArea.CurrentPPI);
      end);
  end;
end;

procedure TAtlasWelcomeTileFrame.UnplaceView;
begin
  // Auch nach einem Fehler: Die Ansicht darf nicht im Fenster bleiben, das gleich verschwindet.
  if (FView <> nil) and (FArea <> nil) and FArea.HandleAllocated then
  begin
    try
      FView.Place(0, TRect.Empty, 0);
    except
      on E: Exception do
      begin
        ViewFailed(E);
      end;
    end;
  end;
end;

procedure TAtlasWelcomeTileFrame.Detach;
begin
  if FView = nil then
  begin
    Exit;
  end;
  UnplaceView;
  // Mit der letzten Referenz gibt das Modul sein Steuerelement frei, solange es noch geladen ist (Regel 3).
  FView := nil;
  FFailed := False;
  FreeAndNil(FArea);
  ShowNote;
  Invalidate;
end;

function TAtlasWelcomeTileFrame.Area: TWinControl;
begin
  Result := FArea;
end;

function TAtlasWelcomeTileFrame.TitleNote: string;
begin
  Result := '';
  if FNote <> nil then
  begin
    Result := FNote.Note;
  end;
end;

function TAtlasWelcomeTileFrame.HasView: Boolean;
begin
  Result := FView <> nil;
end;

{ TAtlasIdeWelcomeTiles.TBoard }

procedure TAtlasIdeWelcomeTiles.TBoard.TileChanged(const AId: string);
begin
  if (FOwner <> nil) and FOwner.FTiles.ContainsKey(AId) then
  begin
    FOwner.FSections.Changed(AId);
  end;
end;

procedure TAtlasIdeWelcomeTiles.TBoard.TileInfoChanged(const AId: string);
var
  mTile: IAtlasWelcomeTile;
begin
  if (FOwner <> nil) and FOwner.FTiles.TryGetValue(AId, mTile) then
  begin
    FOwner.FSections.Add(SectionOf(mTile, FOwner.FLinks[AId]));
  end;
end;

{ TAtlasIdeWelcomeTiles.TProjects }

function TAtlasIdeWelcomeTiles.TProjects.Projects: TArray<TAtlasWelcomeProject>;
begin
  Result := nil;
  if not FStopped and Assigned(FAccess.Projects) then
  begin
    Result := FAccess.Projects();
  end;
end;

function TAtlasIdeWelcomeTiles.TProjects.Selected: string;
begin
  Result := '';
  if not FStopped and Assigned(FAccess.Selected) then
  begin
    Result := FAccess.Selected();
  end;
end;

procedure TAtlasIdeWelcomeTiles.TProjects.Open(const AProject: string);
begin
  if not FStopped and Assigned(FAccess.Open) then
  begin
    FAccess.Open(AProject);
  end;
end;

procedure TAtlasIdeWelcomeTiles.TProjects.Refresh(const AProject: string);
begin
  if not FStopped and Assigned(FAccess.Refresh) then
  begin
    FAccess.Refresh(AProject);
  end;
end;

{ TAtlasIdeWelcomeTiles }

constructor TAtlasIdeWelcomeTiles.Create(const ARegistry: IAtlasModuleRegistry; ASections: IAtlasWelcomeSections);
var
  mRegistry: IAtlasModuleRegistry;
begin
  mRegistry := ARegistry;
  Create(ARegistry,
    function(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration
    begin
      Result := mRegistry.Provide(AIID, AObject);
    end, ASections);
end;

constructor TAtlasIdeWelcomeTiles.Create(const ARegistry: IAtlasModuleRegistry; const AProvide: TAtlasWelcomeProvide;
  ASections: IAtlasWelcomeSections);
begin
  inherited Create;
  FRegistry := ARegistry;
  FProvide := AProvide;
  FSections := ASections;
  FTiles := TDictionary<string, IAtlasWelcomeTile>.Create;
  FLinks := TDictionary<string, IAtlasWelcomeTileLink>.Create;
  FFrames := TList<TAtlasWelcomeTileFrame>.Create;
end;

destructor TAtlasIdeWelcomeTiles.Destroy;
begin
  Stop;
  FFrames.Free;
  FLinks.Free;
  FTiles.Free;
  FProvide := nil;
  inherited Destroy;
end;

procedure TAtlasIdeWelcomeTiles.Sync;
var
  mNow: TDictionary<string, IAtlasWelcomeTile>;
  mId: string;
  mKnown: IAtlasWelcomeTile;
begin
  if FWatch = nil then
  begin
    Exit;
  end;
  mNow := Current;
  try
    for mId in FTiles.Keys.ToArray do
    begin
      if not mNow.TryGetValue(mId, mKnown) or (mKnown <> FTiles[mId]) then
      begin
        Withdraw(mId);
      end;
    end;
    for mId in mNow.Keys do
    begin
      if not FTiles.ContainsKey(mId) then
      begin
        Announce(mId, mNow[mId]);
      end;
    end;
  finally
    mNow.Free;
  end;
end;

function TAtlasIdeWelcomeTiles.Current: TDictionary<string, IAtlasWelcomeTile>;
var
  mItem: IInterface;
  mTile: IAtlasWelcomeTile;
begin
  Result := TDictionary<string, IAtlasWelcomeTile>.Create;
  for mItem in FWatch.Items do
  begin
    if Supports(mItem, IAtlasWelcomeTile, mTile) then
    begin
      Result.AddOrSetValue(mTile.Info.Id, mTile);
    end;
  end;
end;

procedure TAtlasIdeWelcomeTiles.Withdraw(const AId: string);
var
  mFrame: TAtlasWelcomeTileFrame;
  mLink: IAtlasWelcomeTileLink;
begin
  // Zuerst die Steuerelemente: Nach dem Zurückziehen läuft kein Code des Moduls mehr (Regel 3).
  for mFrame in FramesOf(AId) do
  begin
    mFrame.Detach;
  end;
  TAtlasWelcomeViews.Unregister(AId);
  // Kopien des Bereichs leben weiter (Tafel bis zum nächsten Rebuild); sie dürfen die Kachel nicht mehr halten.
  if FLinks.TryGetValue(AId, mLink) then
  begin
    mLink.Cut;
  end;
  FLinks.Remove(AId);
  FTiles.Remove(AId);
  FSections.Remove(AId);
end;

procedure TAtlasIdeWelcomeTiles.Announce(const AId: string; const ATile: IAtlasWelcomeTile);
var
  mId: string;
  mLink: IAtlasWelcomeTileLink;
begin
  mId := AId;
  mLink := NewLink(ATile);
  FTiles.Add(mId, ATile);
  FLinks.Add(mId, mLink);
  TAtlasWelcomeViews.Register(mId,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    begin
      Result := CreateFrame(mId, AOwner);
    end);
  FSections.Add(SectionOf(ATile, mLink));
end;

function TAtlasIdeWelcomeTiles.CreateFrame(const AId: string; AOwner: TComponent): TAtlasWelcomeSectionFrame;
var
  mTile: IAtlasWelcomeTile;
  mFrame: TAtlasWelcomeTileFrame;
  mView: IAtlasWelcomeTileView;
begin
  Result := nil;
  if not FTiles.TryGetValue(AId, mTile) then
  begin
    Exit;
  end;
  mFrame := TAtlasWelcomeTileFrame.Create(AOwner);
  mFrame.SectionId := AId;
  mFrame.FTiles := Self;
  FFrames.Add(mFrame);
  mView := nil;
  try
    mView := mTile.CreateView(mFrame.FHostRef);
  except
    // Ohne Ansicht bleibt der Rahmen leer; die Tafel baut die übrigen Bereiche trotzdem auf.
    on E: Exception do
    begin
      TAtlasGuard.ReportProvider(Format(cTileSource, [AId]), E);
    end;
  end;
  mFrame.Attach(mView);
  Result := mFrame;
end;

procedure TAtlasIdeWelcomeTiles.FrameGone(AFrame: TAtlasWelcomeTileFrame);
begin
  FFrames.Remove(AFrame);
end;

procedure TAtlasIdeWelcomeTiles.ProvideServices(const AProjects: TAtlasWelcomeProjectsAccess);
begin
  if (FRegistry = nil) or not Assigned(FProvide) then
  begin
    Exit;
  end;
  FreeAndNil(FBoard);
  FBoard := TBoard.Create;
  FBoard.FOwner := Self;
  FBoardRef := FBoard;
  FreeAndNil(FProjects);
  FProjects := TProjects.Create;
  FProjects.FAccess := AProjects;
  FProjectsRef := FProjects;
  FProvided := [FProvide(IAtlasWelcomeBoard, FBoardRef), FProvide(IAtlasWelcomeProjects, FProjectsRef)];
end;

procedure TAtlasIdeWelcomeTiles.RevokeServices;
var
  mIndex: Integer;
begin
  // Zuerst kappen: Wer Board oder Projekte noch hält, erreicht nichts mehr.
  if FBoard <> nil then
  begin
    FBoard.FOwner := nil;
  end;
  if FProjects <> nil then
  begin
    FProjects.FStopped := True;
    FProjects.FAccess := Default(TAtlasWelcomeProjectsAccess);
  end;
  for mIndex := High(FProvided) downto 0 do
  begin
    FProvided[mIndex].Revoke;
  end;
  FProvided := nil;
  FBoard := nil;
  FBoardRef := nil;
  FProjects := nil;
  FProjectsRef := nil;
end;

procedure TAtlasIdeWelcomeTiles.Start(const AProjects: TAtlasWelcomeProjectsAccess);
begin
  if FWatch <> nil then
  begin
    Exit;
  end;
  FWatch := TAtlasProvidedWatch.Create(FRegistry, IAtlasWelcomeTile);
  FWatch.OnChanged := Sync;
  Sync;
  ProvideServices(AProjects);
end;

procedure TAtlasIdeWelcomeTiles.Stop;
var
  mId: string;
  mFrame: TAtlasWelcomeTileFrame;
begin
  if FWatch = nil then
  begin
    Exit;
  end;
  RevokeServices;
  FreeAndNil(FWatch);
  for mId in FTiles.Keys.ToArray do
  begin
    Withdraw(mId);
  end;
  // Die Rahmen gehören der Seite und leben weiter; sie melden sich nicht mehr hier ab.
  for mFrame in FFrames do
  begin
    mFrame.FTiles := nil;
  end;
  FFrames.Clear;
end;

function TAtlasIdeWelcomeTiles.TileIds: TArray<string>;
begin
  Result := FTiles.Keys.ToArray;
  TArray.Sort<string>(Result);
end;

function TAtlasIdeWelcomeTiles.FramesOf(const AId: string): TArray<TAtlasWelcomeTileFrame>;
var
  mFrame: TAtlasWelcomeTileFrame;
begin
  Result := nil;
  for mFrame in FFrames do
  begin
    if SameText(mFrame.SectionId, AId) then
    begin
      Result := Result + [mFrame];
    end;
  end;
end;

class function TAtlasIdeWelcomeTiles.NewLink(const ATile: IAtlasWelcomeTile): IAtlasWelcomeTileLink;
begin
  Result := TTileLink.Create(ATile);
end;

/// <summary>Titel der Kachel ATile als Plugin der IDE-Seite, wenn er dort anders lautet: der einer eigenen Kachel ohne
/// Projekt, sonst meldete jeder Projektwechsel sie dort neu an. '' bei Kacheln anderer Module.</summary>
function IdeTitleOf(const ATile: IAtlasWelcomeTile): string;
var
  mSource: IAtlasOwnTileSource;
begin
  Result := '';
  if Supports(ATile, IAtlasOwnTileSource, mSource) then
  begin
    Result := TAtlasOwnTileLines.Title(mSource.Tile, '');
  end;
end;

class function TAtlasIdeWelcomeTiles.SectionOf(const ATile: IAtlasWelcomeTile;
  const ALink: IAtlasWelcomeTileLink): TAtlasWelcomeSection;
var
  mInfo: TAtlasWelcomeTileInfo;
  mLink: IAtlasWelcomeTileLink;
  mColumn: TAtlasWelcomeColumn;
begin
  mInfo := ATile.Info;
  // Nur die Verbindung, nie die Kachel selbst: Der Bereich wird kopiert und überlebt das Modul.
  mLink := ALink;
  mColumn := TAtlasWelcomeColumn.Left;
  if mInfo.Column = TAtlasWelcomeTileColumn.Right then
  begin
    mColumn := TAtlasWelcomeColumn.Right;
  end;
  Result := TAtlasWelcomeSection.Create(mInfo.Id, mInfo.Title, mInfo.Order, mColumn,
    function: Boolean
    begin
      Result := mLink.Enabled;
    end);
  Result.Description := mInfo.Description;
  Result.IdeTitle := IdeTitleOf(ATile);
end;

end.
