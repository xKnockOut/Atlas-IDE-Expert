unit Atlas.IDE.Welcome.Shell.Tiles.Tests;

// Tests zu TAtlasIdeWelcomeTiles (#1455): Kacheln anderer Module erscheinen als
// Bereich mit Fabrik, sobald ein Modul sie bereitstellt, bekommen das Fenster
// der Inhaltsfläche, sobald es eins gibt, und verschwinden samt Ansicht,
// sobald es sie zurückzieht; Board und Projekte erreichen
// nach dem Stopp nichts mehr. Kopien eines Bereichs (die Tafel hält sie bis
// zum nächsten Rebuild) halten die zurückgezogene Kachel nicht fest. Eine
// werfende Kachel bleibt leer, ohne den Aufbau der Seite abzubrechen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdeWelcomeTilesTests = class
  public
    [Test]
    procedure TileBecomesSection;
    [Test]
    procedure RevokedTileFreesItsControls;
    [Test]
    procedure BoardAndProjectsStopWithTiles;
    [Test]
    procedure SectionCopyDoesNotHoldRevokedTile;
    /// <summary>Wirft die Ansicht einer Kachel (etwa „kein übergeordnetes Fenster“), bleibt ihr Rahmen leer: kein
    /// Fehler an die Tafel, danach kein Aufruf mehr in die Ansicht; wirft schon CreateView, gibt es den Rahmen ohne
    /// Ansicht.</summary>
    [Test]
    procedure FailingTileLeavesPageStanding;
    /// <summary>Gibt die Ansicht einen Zusatz für die Titelzeile, steht er dort: gelesen beim Anhängen und mit jedem
    /// UpdateContent, leer nach dem Zurückziehen (#3807).</summary>
    [Test]
    procedure TitleNoteOfViewAppearsInTitleBar;
    /// <summary>Wirft der Zusatz, bleibt er leer, und die Ansicht wird nicht mehr gerufen.</summary>
    [Test]
    procedure FailingTitleNoteStaysEmpty;
    /// <summary>Die Ansicht erfährt mit jedem UpdateContent, ob der Rahmen einen Titel zeigt: auf der Tafel ja, auf der
    /// Willkommensseite der IDE nicht.</summary>
    [Test]
    procedure ViewKnowsWhetherTheFrameShowsATitle;
    /// <summary>Zahlen-Kachel als Plugin der IDE: Der Titel bleibt beim Projektwechsel gleich (sonst würde das Plugin
    /// jedes Mal neu angemeldet) und ändert sich erst beim Umbenennen.</summary>
    [Test]
    procedure PluginTitleOfNumbersHasNoProject;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.TileFrame,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.OwnTiles.TestSupport,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Adapters.Tiles,
  Atlas.IDE.Welcome.Shell.Tiles,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Providers.Sections;

type
  TFakeTile = class;

  TFakeView = class(TInterfacedObject, IAtlasWelcomeTileView)
  private
    FTile: TFakeTile;
  public
    constructor Create(ATile: TFakeTile);
    destructor Destroy; override;
    procedure Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
    function BodyHeight: Integer;
    procedure UpdateContent;
  end;

  /// <summary>Ansicht mit Zusatz für die Titelzeile.</summary>
  TFakeNoteView = class(TFakeView, IAtlasWelcomeTileExtras)
  public
    /// <inheritdoc/>
    function TitleNote: string;
    /// <inheritdoc/>
    procedure SetTitleShown(AShown: Boolean);
  end;

  TFakeTile = class(TInterfacedObject, IAtlasWelcomeTile)
  public
    On_: Boolean;
    LastHost: IAtlasWelcomeTileHost;
    /// <summary>Lebende Ansichten, Aufrufe von Place und UpdateContent, letztes Fenster aus Place.</summary>
    Views: Integer;
    Places: Integer;
    Updates: Integer;
    Heights: Integer;
    /// <summary>BodyHeight bzw. CreateView werfen.</summary>
    FailHeight: Boolean;
    FailCreate: Boolean;
    LastParent: THandle;
    /// <summary>Mit Zusatz: dessen Text, und ob er wirft.</summary>
    WithNote: Boolean;
    Note: string;
    FailNote: Boolean;
    /// <summary>Was die Ansicht zuletzt über die Titelzeile erfuhr: "ja", "nein"; '' = noch nichts.</summary>
    Titled: string;
    /// <summary>Wird beim Freigeben True gesetzt; nil = keiner.</summary>
    Freed: PBoolean;
    destructor Destroy; override;
    function Info: TAtlasWelcomeTileInfo;
    function Enabled: Boolean;
    function CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
  end;

  /// <summary>Eigene Kachel, wie die Seite sie sieht: Titel mit Projekt.</summary>
  TFakeOwnWelcomeTile = class(TFakeOwnTile, IAtlasWelcomeTile)
  public
    /// <summary>Titel für die Tafel.</summary>
    Title: string;
    /// <inheritdoc/>
    function Info: TAtlasWelcomeTileInfo;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
  end;

const
  cTileId = 'test.tile';

{ TFakeView }

constructor TFakeView.Create(ATile: TFakeTile);
begin
  inherited Create;
  FTile := ATile;
  Inc(FTile.Views);
end;

destructor TFakeView.Destroy;
begin
  Dec(FTile.Views);
  inherited Destroy;
end;

procedure TFakeView.Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
begin
  Inc(FTile.Places);
  FTile.LastParent := AParent;
end;

function TFakeView.BodyHeight: Integer;
begin
  Inc(FTile.Heights);
  if FTile.FailHeight then
  begin
    raise Exception.Create('Element hat kein übergeordnetes Fenster');
  end;
  Result := 77;
end;

procedure TFakeView.UpdateContent;
begin
  Inc(FTile.Updates);
end;

{ TFakeNoteView }

function TFakeNoteView.TitleNote: string;
begin
  if FTile.FailNote then
  begin
    raise Exception.Create('Zusatz nicht lesbar');
  end;
  Result := FTile.Note;
end;

procedure TFakeNoteView.SetTitleShown(AShown: Boolean);
begin
  FTile.Titled := 'nein';
  if AShown then
  begin
    FTile.Titled := 'ja';
  end;
end;

{ TFakeOwnWelcomeTile }

function TFakeOwnWelcomeTile.Info: TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  Result.Id := cTileId;
  Result.Title := Title;
end;

function TFakeOwnWelcomeTile.Enabled: Boolean;
begin
  Result := True;
end;

function TFakeOwnWelcomeTile.CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
begin
  Result := nil;
end;

{ TFakeTile }

destructor TFakeTile.Destroy;
begin
  if Freed <> nil then
  begin
    Freed^ := True;
  end;
  inherited Destroy;
end;

function TFakeTile.Info: TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  Result.Id := cTileId;
  Result.Title := 'Kachel';
  Result.Description := 'Zeigt etwas.';
  Result.Order := 42;
  Result.Column := TAtlasWelcomeTileColumn.Right;
end;

function TFakeTile.Enabled: Boolean;
begin
  Result := On_;
end;

function TFakeTile.CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
begin
  LastHost := AHost;
  if FailCreate then
  begin
    raise Exception.Create('Ansicht nicht angelegt');
  end;
  if WithNote then
  begin
    Result := TFakeNoteView.Create(Self);
  end
  else
  begin
    Result := TFakeView.Create(Self);
  end;
end;

function NewAccess(const ASelected: string): TAtlasWelcomeProjectsAccess;
begin
  Result := Default(TAtlasWelcomeProjectsAccess);
  Result.Selected :=
    function: string
    begin
      Result := ASelected;
    end;
end;

function FirstOf(const ARegistry: IAtlasModuleRegistry; const AIID: TGUID): IInterface;
var
  mAll: TArray<IInterface>;
begin
  Result := nil;
  mAll := ARegistry.FindAll(AIID);
  if Length(mAll) > 0 then
  begin
    Result := mAll[0];
  end;
end;

{ TAtlasIdeWelcomeTilesTests }

procedure TAtlasIdeWelcomeTilesTests.TileBecomesSection;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mProvided: IAtlasRegistration;
  mSection: TAtlasWelcomeSection;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    Assert.AreEqual(0, Integer(Length(mTiles.TileIds)), 'ohne Modul keine Kachel');
    mTile := TFakeTile.Create;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mTile as IAtlasWelcomeTile);
    Assert.AreEqual(1, Integer(Length(mTiles.TileIds)), 'Kachel kommt später');
    Assert.IsTrue(mSections.Find(cTileId, mSection));
    Assert.AreEqual('Kachel', mSection.Title);
    Assert.AreEqual('Zeigt etwas.', mSection.Description);
    Assert.AreEqual(42, mSection.Order);
    Assert.AreEqual<TAtlasWelcomeColumn>(TAtlasWelcomeColumn.Right, mSection.Column);
    Assert.IsFalse(mSection.IsEnabled, 'Schalter der Kachel');
    mTile.On_ := True;
    Assert.IsTrue(mSection.IsEnabled);
    Assert.IsTrue(mViews.Exists(cTileId));
    mProvided.Revoke;
    Assert.AreEqual(0, Integer(Length(mTiles.TileIds)));
    Assert.IsFalse(mSections.Find(cTileId, mSection), 'Bereich abgemeldet');
    Assert.IsFalse(mViews.Exists(cTileId), 'Fabrik abgemeldet');
  finally
    mTiles.Free;
    mSections := nil;
  end;
  mSection := Default(TAtlasWelcomeSection);
  mProvided := nil;
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.RevokedTileFreesItsControls;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mForm: TForm;
  mFrame: TAtlasWelcomeSectionFrame;
  mArea: TWinControl;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mForm := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mForm := TForm.CreateNew(nil);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    mFrame := mViews.CreateView(cTileId, nil);
    Assert.IsNotNull(mFrame);
    Assert.AreEqual(cTileId, mFrame.SectionId);
    Assert.AreEqual(1, mTile.Views);
    Assert.AreEqual(0, mTile.Places, 'ohne Fenster kein Place');
    mFrame.Parent := mForm;
    mArea := (mFrame as TAtlasWelcomeTileFrame).Area;
    Assert.AreSame(mFrame.Body, mArea.Parent, 'Fläche in der Inhaltsfläche');
    mArea.HandleNeeded;
    Assert.IsTrue(mTile.Places > 0, 'Place, sobald die Fläche ein Fenster hat');
    Assert.IsTrue(mTile.LastParent = mArea.Handle, 'Fenster der Fläche');
    mFrame.UpdateContent;
    Assert.AreEqual(1, mTile.Updates);
    Assert.AreEqual(1, Integer(Length(mTiles.FramesOf(cTileId))));
    mProvided.Revoke;
    Assert.IsTrue(mTile.LastParent = 0, 'vor dem Abbau aus dem Fenster genommen');
    Assert.AreEqual(0, mTile.Views, 'Ansicht freigegeben');
    Assert.IsFalse((mFrame as TAtlasWelcomeTileFrame).HasView);
    Assert.AreEqual(0, mFrame.Body.ControlCount);
    mFrame.UpdateContent;
    Assert.AreEqual(1, mTile.Updates, 'danach nichts mehr');
    mFrame.Free;
    Assert.AreEqual(0, Integer(Length(mTiles.FramesOf(cTileId))));
  finally
    mForm.Free;
    mTiles.Free;
    mSections := nil;
  end;
  mTile.LastHost := nil;
  mKeep := nil;
  mProvided := nil;
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.BoardAndProjectsStopWithTiles;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mProjects: IAtlasWelcomeProjects;
  mBoard: IAtlasWelcomeBoard;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess('C:\P\Kasse.dproj'));
    Assert.IsTrue(Supports(FirstOf(mRegistry, IAtlasWelcomeProjects), IAtlasWelcomeProjects, mProjects));
    Assert.IsTrue(Supports(FirstOf(mRegistry, IAtlasWelcomeBoard), IAtlasWelcomeBoard, mBoard));
    Assert.AreEqual('C:\P\Kasse.dproj', mProjects.Selected);
    Assert.AreEqual(0, Integer(Length(mProjects.Projects)), 'Feld fehlt: leer');
    mTiles.Stop;
    Assert.IsNull(FirstOf(mRegistry, IAtlasWelcomeProjects), 'zurückgezogen');
    Assert.AreEqual('', mProjects.Selected, 'nach dem Stopp nichts mehr');
    mBoard.TileChanged(cTileId);
    mBoard.TileInfoChanged(cTileId);
    Assert.AreEqual(0, Integer(Length(mSections.All)));
  finally
    mTiles.Free;
    mSections := nil;
  end;
  mProjects := nil;
  mBoard := nil;
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.SectionCopyDoesNotHoldRevokedTile;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mCopy: TAtlasWelcomeSection;
  mFreed: Boolean;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mFreed := False;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mTile.Freed := @mFreed;
    mTile.On_ := True;
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    // Wie die Tafel: eine Kopie des Bereichs, die das Abmelden überlebt.
    Assert.IsTrue(mSections.Find(cTileId, mCopy));
    Assert.IsTrue(mCopy.IsEnabled);
    mProvided.Revoke;
    mProvided := nil;
    mKeep := nil;
    // Das Modul hat seine Kachel losgelassen: Sie ist frei, obwohl die Kopie noch lebt (sonst gäbe die Tafel sie
    // erst nach dem Entladen des Moduls frei).
    Assert.IsTrue(mFreed, 'Kachel nicht mehr gehalten');
    Assert.IsFalse(mCopy.IsEnabled, 'Kopie erreicht die Kachel nicht mehr');
  finally
    mTiles.Free;
    mSections := nil;
  end;
  mCopy := Default(TAtlasWelcomeSection);
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.FailingTileLeavesPageStanding;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mFrame: TAtlasWelcomeSectionFrame;
  mHeight: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mFrame := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    mFrame := mViews.CreateView(cTileId, nil);
    Assert.IsTrue((mFrame as TAtlasWelcomeTileFrame).HasView);
    mTile.FailHeight := True;
    mHeight := mFrame.PreferredHeight;
    Assert.IsTrue(mHeight >= 0, 'Höhe ohne Fehler an die Tafel');
    Assert.AreEqual(1, mTile.Heights);
    Assert.IsTrue(mFrame.PreferredHeight >= 0, 'zweite Höhe ohne Fehler');
    mFrame.UpdateContent;
    Assert.AreEqual(1, mTile.Heights, 'danach kein Aufruf mehr in die Ansicht');
    Assert.AreEqual(0, mTile.Updates);
    FreeAndNil(mFrame);
    // Wirft schon das Anlegen der Ansicht: Rahmen ohne Ansicht statt Fehler.
    mTile.FailCreate := True;
    mFrame := mViews.CreateView(cTileId, nil);
    Assert.IsNotNull(mFrame);
    Assert.IsFalse((mFrame as TAtlasWelcomeTileFrame).HasView);
    FreeAndNil(mFrame);
    mProvided.Revoke;
    Assert.AreEqual(0, mTile.Views, 'Ansicht freigegeben');
  finally
    mFrame.Free;
    mTiles.Free;
    mSections := nil;
  end;
  mTile.LastHost := nil;
  mKeep := nil;
  mProvided := nil;
  mRegistry := nil;
  // Die Fehler der Kachel zählt die gemeinsame Sicherung (TAtlasGuard.Fuse) prozessweit.
  TAtlasGuard.Fuse.ResetAll;
end;

procedure TAtlasIdeWelcomeTilesTests.TitleNoteOfViewAppearsInTitleBar;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mFrame: TAtlasWelcomeSectionFrame;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mFrame := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mTile.WithNote := True;
    mTile.Note := 'Loading …';
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    mFrame := mViews.CreateView(cTileId, nil);
    Assert.AreEqual('Loading …', (mFrame as TAtlasWelcomeTileFrame).TitleNote, 'beim Anhängen');
    mTile.Note := '12 · 2 min ago';
    mFrame.UpdateContent;
    Assert.AreEqual('12 · 2 min ago', (mFrame as TAtlasWelcomeTileFrame).TitleNote, 'mit neuem Inhalt');
    mProvided.Revoke;
    Assert.AreEqual('', (mFrame as TAtlasWelcomeTileFrame).TitleNote, 'nach dem Zurückziehen leer');
    mFrame.UpdateContent;
    Assert.AreEqual('', (mFrame as TAtlasWelcomeTileFrame).TitleNote);
    Assert.AreEqual(0, mTile.Views, 'Ansicht freigegeben');
  finally
    mFrame.Free;
    mTiles.Free;
    mSections := nil;
  end;
  mTile.LastHost := nil;
  mKeep := nil;
  mProvided := nil;
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.FailingTitleNoteStaysEmpty;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mFrame: TAtlasWelcomeSectionFrame;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mFrame := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mTile.WithNote := True;
    mTile.FailNote := True;
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    mFrame := mViews.CreateView(cTileId, nil);
    Assert.AreEqual('', (mFrame as TAtlasWelcomeTileFrame).TitleNote);
    mFrame.UpdateContent;
    Assert.AreEqual(0, mTile.Updates, 'danach kein Aufruf mehr in die Ansicht');
  finally
    mFrame.Free;
    mTiles.Free;
    mSections := nil;
  end;
  mTile.LastHost := nil;
  mKeep := nil;
  mProvided := nil;
  mRegistry := nil;
  TAtlasGuard.Fuse.ResetAll;
end;

procedure TAtlasIdeWelcomeTilesTests.ViewKnowsWhetherTheFrameShowsATitle;
var
  mRegistry: IAtlasModuleRegistry;
  mSections: IAtlasWelcomeSections;
  mViews: IAtlasWelcomeViews;
  mTiles: TAtlasIdeWelcomeTiles;
  mTile: TFakeTile;
  mKeep: IAtlasWelcomeTile;
  mProvided: IAtlasRegistration;
  mFrame: TAtlasWelcomeSectionFrame;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mSections := nil;
  mTiles := nil;
  mFrame := nil;
  try
    mSections := TAtlasWelcomeSectionList.Create;
    mViews := TAtlasWelcomeViews.Create;
    mTiles := TAtlasIdeWelcomeTiles.Create(mRegistry, mSections, mViews);
    mTiles.Start(NewAccess(''));
    mTile := TFakeTile.Create;
    mTile.WithNote := True;
    mKeep := mTile;
    mProvided := mRegistry.Provide(IAtlasWelcomeTile, mKeep);
    mFrame := mViews.CreateView(cTileId, nil);
    mFrame.UpdateContent;
    Assert.AreEqual('ja', mTile.Titled);
    mFrame.ShowTitle := False;
    mFrame.UpdateContent;
    Assert.AreEqual('nein', mTile.Titled);
  finally
    mFrame.Free;
    mTiles.Free;
    mSections := nil;
  end;
  mTile.LastHost := nil;
  mTile.Titled := '';
  mKeep := nil;
  mProvided := nil;
  mRegistry := nil;
end;

procedure TAtlasIdeWelcomeTilesTests.PluginTitleOfNumbersHasNoProject;
var
  mTile: TFakeOwnWelcomeTile;
  mKeep: IAtlasWelcomeTile;
  mSection: TAtlasWelcomeSection;
begin
  mTile := TFakeOwnWelcomeTile.Create;
  mKeep := mTile;
  mTile.Tile_.Kind := TAtlasOwnTileKind.Numbers;
  mTile.Tile_.Title := 'Atlas numbers';
  mTile.Title := 'Atlas numbers · App';
  mSection := TAtlasIdeWelcomeTiles.SectionOf(mKeep, TAtlasIdeWelcomeTiles.NewLink(mKeep));
  Assert.AreEqual('Atlas numbers · App', mSection.Title, 'Tafel');
  Assert.AreEqual('Atlas numbers', mSection.PluginTitle, 'Seite der IDE');
  mTile.Title := 'Atlas numbers · Lib';
  mSection := TAtlasIdeWelcomeTiles.SectionOf(mKeep, TAtlasIdeWelcomeTiles.NewLink(mKeep));
  Assert.AreEqual('Atlas numbers', mSection.PluginTitle, 'Projektwechsel');
  mTile.Tile_.Title := 'Zahlen';
  mTile.Title := 'Zahlen · Lib';
  mSection := TAtlasIdeWelcomeTiles.SectionOf(mKeep, TAtlasIdeWelcomeTiles.NewLink(mKeep));
  Assert.AreEqual('Zahlen', mSection.PluginTitle, 'umbenannt');
end;

end.
