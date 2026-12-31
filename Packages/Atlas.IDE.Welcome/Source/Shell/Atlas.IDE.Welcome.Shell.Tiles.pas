/// <summary>Kacheln anderer Module auf der Willkommensseite: Anmelden, Zeigen und Zurückziehen.</summary>
/// <remarks>
/// Kacheln anderer Module auf der Willkommensseite (#1455, Modulregel 2,
/// 3 und 4; Vertrag Atlas.IDE.Base.Foundation.WelcomeTiles): TAtlasIdeWelcomeTiles
/// beobachtet die Registry auf IAtlasWelcomeTile und meldet jede Kachel als
/// Bereich (IAtlasWelcomeSections) mit Fabrik (IAtlasWelcomeViews) an. Die
/// Fabrik baut einen Bereichsrahmen (Atlas.IDE.Welcome.Page.Hosting.TileFrame).
/// Zieht ein Modul seine Kachel zurück, gibt TAtlasIdeWelcomeTiles sofort alle Steuerelemente der Kachel frei und
/// meldet den Bereich ab: Danach ruft die Seite keinen Code des Moduls mehr auf (Regel 3), auch wenn sie ihre
/// Rahmen erst später neu ordnet. Der Bereich erreicht die Kachel nur über eine Verbindung
/// (IAtlasWelcomeTileLink), die das Zurückziehen kappt: Kopien des Bereichs (etwa in der Tafel bis zum nächsten
/// Rebuild) halten danach nichts mehr vom Modul und geben beim Freigeben keinen Code des entladenen Moduls frei.
/// Umgekehrt stellt es IAtlasWelcomeBoard und IAtlasWelcomeProjects bereit.
/// Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Shell.Tiles;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.TileFrame,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Adapters.Tiles;

type
  /// <summary>Verbindung eines Bereichs zu seiner Kachel; Cut beim Zurückziehen.</summary>
  IAtlasWelcomeTileLink = interface
    ['{49F9F32D-FE9F-458A-99F3-D93CE8A02A51}']
    /// <summary>Schalter der Kachel; nach Cut False.</summary>
    function Enabled: Boolean;
    /// <summary>Kachel vergessen.</summary>
    procedure Cut;
  end;

  /// <summary>Stellt ein Objekt bereit: über den Scope des Moduls, in Tests über die Registry.</summary>
  TAtlasWelcomeProvide = reference to function(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;

  TAtlasIdeWelcomeTiles = class
  private
    FRegistry: IAtlasModuleRegistry;
    FProvide: TAtlasWelcomeProvide;
    FSections: IAtlasWelcomeSections;
    FViews: IAtlasWelcomeViews;
    FWatch: TAtlasProvidedWatch;
    FTiles: TDictionary<string, IAtlasWelcomeTile>;
    FLinks: TDictionary<string, IAtlasWelcomeTileLink>;
    FFrames: TList<TAtlasWelcomeTileFrame>;
    FBoard: TAtlasWelcomeTileBoard;
    FBoardRef: IAtlasWelcomeBoard;
    FProjects: TAtlasWelcomeProjectsLink;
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
    /// <summary>Inhalt der Kachel AId geändert: ihre Ansichten lesen neu.</summary>
    procedure ContentChanged(AId: string);
    /// <summary>Titel, Schalter oder Platz der Kachel AId geändert: Bereich neu anmelden.</summary>
    procedure InfoChanged(AId: string);
    /// <summary>Stellt Tafel und Projekte für die Kacheln bereit.</summary>
    procedure ProvideServices(const AProjects: TAtlasWelcomeProjectsAccess);
    /// <summary>Nimmt Tafel und Projekte zurück; wer sie noch hält, erreicht nichts mehr.</summary>
    procedure RevokeServices;
  public
    /// <summary>ARegistry darf nil sein (dann keine Kacheln); ASections: Bereiche der Seite; AViews: Verzeichnis ihrer
    /// Frames.</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; const ASections: IAtlasWelcomeSections;
      const AViews: IAtlasWelcomeViews); overload;
    /// <summary>Wie oben; Board und Projekte stellt AProvide bereit (Scope des Moduls, Regel 4).</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; const AProvide: TAtlasWelcomeProvide;
      const ASections: IAtlasWelcomeSections;
      const AViews: IAtlasWelcomeViews); overload;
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

/// <summary>Gibt AFrame seinen Rahmen für die Kachel. Eigene Routine, damit die eingefangenen Variablen den Rahmen
/// nicht über CreateFrame hinaus festhalten.</summary>
procedure ConnectHost(AFrame: TAtlasWelcomeTileFrame);
var
  mHost: TAtlasWelcomeTileHost;
begin
  mHost := TAtlasWelcomeTileHost.Create(
    procedure
    begin
      AFrame.ViewHeightChanged;
    end);
  AFrame.Connect(mHost,
    procedure
    begin
      mHost.Cut;
    end);
end;

{ TAtlasIdeWelcomeTiles }

constructor TAtlasIdeWelcomeTiles.Create(const ARegistry: IAtlasModuleRegistry; const ASections: IAtlasWelcomeSections;
  const AViews: IAtlasWelcomeViews);
var
  mRegistry: IAtlasModuleRegistry;
begin
  mRegistry := ARegistry;
  Create(ARegistry,
    function(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration
    begin
      Result := mRegistry.Provide(AIID, AObject);
    end, ASections, AViews);
end;

constructor TAtlasIdeWelcomeTiles.Create(const ARegistry: IAtlasModuleRegistry; const AProvide: TAtlasWelcomeProvide;
  const ASections: IAtlasWelcomeSections;
  const AViews: IAtlasWelcomeViews);
begin
  inherited Create;
  FRegistry := ARegistry;
  FProvide := AProvide;
  FSections := ASections;
  FViews := AViews;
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
  FViews.Unregister(AId);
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
  FViews.Register(mId,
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
  ConnectHost(mFrame);
  mFrame.OnGone := FrameGone;
  FFrames.Add(mFrame);
  mView := nil;
  try
    mView := mTile.CreateView(mFrame.Host);
  except
    // Ohne Ansicht bleibt der Rahmen leer; die Tafel baut die übrigen Bereiche trotzdem auf.
    on E: Exception do
    begin
      TAtlasGuard.ReportProvider(Format(TAtlasWelcomeTileFrame.cSource, [AId]), E);
    end;
  end;
  mFrame.Attach(mView);
  Result := mFrame;
end;

procedure TAtlasIdeWelcomeTiles.FrameGone(AFrame: TAtlasWelcomeTileFrame);
begin
  FFrames.Remove(AFrame);
end;

procedure TAtlasIdeWelcomeTiles.ContentChanged(AId: string);
begin
  if FTiles.ContainsKey(AId) then
  begin
    FSections.Changed(AId);
  end;
end;

procedure TAtlasIdeWelcomeTiles.InfoChanged(AId: string);
var
  mTile: IAtlasWelcomeTile;
begin
  if FTiles.TryGetValue(AId, mTile) then
  begin
    FSections.Add(SectionOf(mTile, FLinks[AId]));
  end;
end;

procedure TAtlasIdeWelcomeTiles.ProvideServices(const AProjects: TAtlasWelcomeProjectsAccess);
begin
  if (FRegistry = nil) or not Assigned(FProvide) then
  begin
    Exit;
  end;
  // Eine frühere Bereitstellung zuerst kappen und zurücknehmen.
  RevokeServices;
  FBoard := TAtlasWelcomeTileBoard.Create(ContentChanged, InfoChanged);
  FBoardRef := FBoard;
  FProjects := TAtlasWelcomeProjectsLink.Create(AProjects);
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
    FBoard.Cut;
  end;
  if FProjects <> nil then
  begin
    FProjects.Cut;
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
    mFrame.OnGone := nil;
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
