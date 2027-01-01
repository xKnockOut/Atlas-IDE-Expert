/// <summary>F1 zu Atlas-Elementen für Base: fragt bei jedem Aufruf den laufenden Anbieter der Hilfe.</summary>
/// <remarks>
/// F1 zu Atlas-Elementen (#1886) für Base: fragt den laufenden Anbieter von IAtlasHelpProvider
/// (Atlas.IDE.Base.Foundation.Help, Modul Hilfe) bei jedem Aufruf neu über die Registry (Regel 3: das Modul kann
/// inzwischen fort sein). AddKey hängt an einen Frame (Atlas-Fenster, Optionsseite) eine Aktion mit F1: Sie ist
/// nur aktiv, solange ein Anbieter zur Kennung unter dem Fokus eine Seite kennt; sonst geht F1 wie vorher an die
/// IDE. Jedes Atlas-Dockfenster bekommt F1 über TAtlasIdeDockWindow.OnFrameCreated: Kennung ist das Fenster
/// selbst, SetWindowTopic kann je Fenster eine genauere liefern (Atlas-Prüfung: Regel des gewählten Befunds).
/// Andere Features erreichen AddKey und SetWindowTopic über IAtlasHelpKeys (Atlas.IDE.Base.Foundation.HelpKeys,
/// Umsetzung Atlas.IDE.Base.Adapters.HelpKeys); die laufenden Anbieter reicht die Shell im Konstruktor von
/// TAtlasIdeHelp herein (#3093). Die Aktionen gehören ihren Frames und können länger leben als TAtlasIdeHelp: Sie
/// halten nur IAtlasHelpLookup, das die Freigabe leert; danach geht F1 wieder an die IDE.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.ElementHelp.Hosting.Keys;

interface

uses
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Foundation.HelpKeys;

type
  /// <summary>Kennung des Elements unter dem Fokus; False ohne.</summary>
  TAtlasHelpTopicFunc = Atlas.IDE.Base.Foundation.HelpKeys.TAtlasHelpTopicFunc;
  /// <summary>Laufende Anbieter von IAtlasHelpProvider.</summary>
  TAtlasHelpProvidersFunc = reference to function: TArray<IInterface>;

  /// <summary>Nachschlagen der Hilfe; lebt, solange eine Aktion es hält.</summary>
  IAtlasHelpLookup = interface
    ['{C3B1E0B2-6B0B-4B5C-9C0D-7D5B0C6E2F41}']
    /// <summary>Kennt ein laufendes Modul eine Seite zu ATopic?</summary>
    function Available(const ATopic: TAtlasHelpTopic): Boolean;
    /// <summary>Seite zu ATopic zeigen; False ohne Anbieter oder ohne Seite.</summary>
    function Show(const ATopic: TAtlasHelpTopic): Boolean;
    /// <summary>Genauere Kennung für das Dockfenster AWindow setzen.</summary>
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
    /// <summary>Kennung für das Dockfenster AWindow: die genauere, sonst das Fenster selbst.</summary>
    function WindowTopic(const AWindow: string): TAtlasHelpTopic;
    /// <summary>Anbieter und Kennungen fallen lassen; danach gibt es keine Hilfe mehr.</summary>
    procedure Clear;
  end;

  /// <summary>F1 in Atlas-Fenstern und Optionsseiten; gehört der Shell.</summary>
  TAtlasIdeHelp = class
  private
    FLookup: IAtlasHelpLookup;
    /// <summary>F1 für den neuen Frame des Dockfensters AWindow.</summary>
    procedure WindowFrameCreated(AWindow: string; AFrame: TCustomFrame);
  public
    /// <summary>Hilfe der Anbieter AProviders; jedes ab jetzt angelegte Dockfenster bekommt F1.</summary>
    constructor Create(const AProviders: TAtlasHelpProvidersFunc);
    destructor Destroy; override;
    /// <summary>F1 in AOwner (Frame eines Atlas-Fensters, Optionsseite): Hilfe zu ATopicOf. Die Aktion gehört
    /// AOwner und geht mit ihm.</summary>
    procedure AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
    /// <summary>Genauere Kennung für F1 im Dockfenster AWindow; ohne bzw. bei False gilt das Fenster.</summary>
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Winapi.Windows,
  Vcl.ActnList,
  Vcl.Menus,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Anbieter und Kennungen je Dockfenster bis Clear.</summary>
  THelpLookup = class(TInterfacedObject, IAtlasHelpLookup)
  private
    FProviders: TAtlasHelpProvidersFunc;
    FWindowTopics: TDictionary<string, TAtlasHelpTopicFunc>;
    /// <summary>Erster laufender Anbieter; False ohne.</summary>
    function Find(out AProvider: IAtlasHelpProvider): Boolean;
  public
    /// <summary>Nachschlagen bei AProviders.</summary>
    constructor Create(const AProviders: TAtlasHelpProvidersFunc);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Available(const ATopic: TAtlasHelpTopic): Boolean;
    /// <inheritdoc/>
    function Show(const ATopic: TAtlasHelpTopic): Boolean;
    /// <inheritdoc/>
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
    /// <inheritdoc/>
    function WindowTopic(const AWindow: string): TAtlasHelpTopic;
    /// <inheritdoc/>
    procedure Clear;
  end;

  /// <summary>Hält Aktion und Rückruf; gehört dem Frame.</summary>
  THelpKey = class(TComponent)
  private
    FLookup: IAtlasHelpLookup;
    FTopicOf: TAtlasHelpTopicFunc;
    /// <summary>F1 gilt nur, solange es zum Element unter dem Fokus eine Seite gibt.</summary>
    procedure ActionUpdate(Sender: TObject);
    /// <summary>Zeigt die Seite zum Element unter dem Fokus.</summary>
    procedure ActionExecute(Sender: TObject);
  end;

{ THelpLookup }

constructor THelpLookup.Create(const AProviders: TAtlasHelpProvidersFunc);
begin
  inherited Create;
  FProviders := AProviders;
  FWindowTopics := TDictionary<string, TAtlasHelpTopicFunc>.Create;
end;

destructor THelpLookup.Destroy;
begin
  FWindowTopics.Free;
  inherited Destroy;
end;

function THelpLookup.Find(out AProvider: IAtlasHelpProvider): Boolean;
var
  mItem: IInterface;
begin
  AProvider := nil;
  if not Assigned(FProviders) then
  begin
    Exit(False);
  end;
  for mItem in FProviders() do
  begin
    if Supports(mItem, IAtlasHelpProvider, AProvider) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function THelpLookup.Available(const ATopic: TAtlasHelpTopic): Boolean;
var
  mProvider: IAtlasHelpProvider;
begin
  Result := (ATopic.Id <> '') and Find(mProvider) and mProvider.HasHelp(ATopic);
end;

function THelpLookup.Show(const ATopic: TAtlasHelpTopic): Boolean;
var
  mProvider: IAtlasHelpProvider;
begin
  Result := False;
  if (ATopic.Id <> '') and Find(mProvider) then
  begin
    try
      Result := mProvider.ShowHelp(ATopic);
    except
      on mError: Exception do
      begin
        TAtlasGuard.Log('F1 ' + ATopic.Id + ': ' + mError.Message);
      end;
    end;
  end;
end;

procedure THelpLookup.SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
begin
  FWindowTopics.AddOrSetValue(AWindow, ATopicOf);
end;

function THelpLookup.WindowTopic(const AWindow: string): TAtlasHelpTopic;
var
  mTopicOf: TAtlasHelpTopicFunc;
begin
  if not (FWindowTopics.TryGetValue(AWindow, mTopicOf) and Assigned(mTopicOf) and mTopicOf(Result)) then
  begin
    Result.Kind := TAtlasHelpKind.Window;
    Result.Id := AWindow;
  end;
end;

procedure THelpLookup.Clear;
begin
  FProviders := nil;
  FWindowTopics.Clear;
end;

{ THelpKey }

procedure THelpKey.ActionUpdate(Sender: TObject);
var
  mTopic: TAtlasHelpTopic;
begin
  (Sender as TAction).Enabled := Assigned(FTopicOf) and FTopicOf(mTopic) and FLookup.Available(mTopic);
end;

procedure THelpKey.ActionExecute(Sender: TObject);
var
  mTopic: TAtlasHelpTopic;
begin
  if Assigned(FTopicOf) and FTopicOf(mTopic) then
  begin
    FLookup.Show(mTopic);
  end;
end;

/// <summary>Kennung des Dockfensters AWindow; eigene Routine, damit die Methodenreferenz nur ALookup hält.</summary>
function WindowTopicOf(const ALookup: IAtlasHelpLookup; const AWindow: string): TAtlasHelpTopicFunc;
begin
  Result :=
    function(out ATopic: TAtlasHelpTopic): Boolean
    begin
      ATopic := ALookup.WindowTopic(AWindow);
      Result := True;
    end;
end;

{ TAtlasIdeHelp }

constructor TAtlasIdeHelp.Create(const AProviders: TAtlasHelpProvidersFunc);
begin
  inherited Create;
  FLookup := THelpLookup.Create(AProviders);
  TAtlasIdeDockWindow.WatchFrames(WindowFrameCreated);
end;

destructor TAtlasIdeHelp.Destroy;
begin
  TAtlasIdeDockWindow.WatchFrames(nil);
  if FLookup <> nil then
  begin
    FLookup.Clear;
  end;
  inherited Destroy;
end;

procedure TAtlasIdeHelp.AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
var
  mKey: THelpKey;
  mList: TActionList;
  mAction: TAction;
begin
  if AOwner = nil then
  begin
    Exit;
  end;
  mKey := THelpKey.Create(AOwner);
  mKey.FLookup := FLookup;
  mKey.FTopicOf := ATopicOf;
  mList := TActionList.Create(AOwner);
  mAction := TAction.Create(mList);
  mAction.ActionList := mList;
  mAction.ShortCut := ShortCut(VK_F1, []);
  mAction.OnUpdate := mKey.ActionUpdate;
  mAction.OnExecute := mKey.ActionExecute;
end;

procedure TAtlasIdeHelp.SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
begin
  FLookup.SetWindowTopic(AWindow, ATopicOf);
end;

procedure TAtlasIdeHelp.WindowFrameCreated(AWindow: string; AFrame: TCustomFrame);
begin
  AddKey(AFrame, WindowTopicOf(FLookup, AWindow));
end;

end.
