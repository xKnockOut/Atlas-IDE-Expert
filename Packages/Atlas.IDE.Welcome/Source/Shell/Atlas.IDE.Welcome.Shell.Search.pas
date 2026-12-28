/// <summary>Suchfeld der Willkommensseite in der IDE: sammelt Kandidaten und öffnet den gewählten Treffer.</summary>
/// <remarks>
/// Suchfeld der Willkommensseite in der IDE (#760): sammelt die Kandidaten
/// und öffnet den gewählten Treffer.
/// - Projekte: Favoriten und zuletzt geöffnete Projekte der IDE (Registry
///   &lt;Basis&gt;\Closed Projects, Werte File_0 …), dazu Projekte mit Index-Cache.
/// - Dateien: Units dieser Projekte aus dem Index-Cache auf der Platte
///   (%LOCALAPPDATA%\Atlas\Index, #16), ohne Server; der Ordner wird höchstens
///   alle fünf Sekunden neu durchsucht, gelesen werden nur geänderte Caches.
/// - Symbole: workspace/symbol (#20/#400) nur, wenn schon eine Sitzung läuft;
///   es wird kein Server gestartet, sonst steht dort ein Hinweis.
/// - Befehle: die Atlas-Befehle der Palette (#399, #502).
/// Enter auf Datei oder Symbol öffnet zuerst das Projekt (wenn es noch nicht
/// offen ist), dann die Datei an der Stelle. Die Taste (welcomePage.search.key,
/// Vorgabe Strg+E) setzt den Fokus ins Suchfeld, solange der Fokus in der
/// Form des Suchfelds liegt: im Fenster „Atlas-Start“ (#1114) bzw. im
/// Editorfenster, das gerade die Willkommensseite der IDE zeigt (#761); sonst
/// bleibt sie der IDE (inkrementelle Suche im Editor).</remarks>
unit Atlas.IDE.Welcome.Shell.Search;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.AppEvnts,
  Winapi.Windows,
  Winapi.Messages,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Welcome.Page.IndexFiles,
  Atlas.IDE.Welcome.Page.Search,
  Atlas.IDE.Welcome.Page.Hosting.SearchBox;

type
  TAtlasIdeWelcomeSearch = class
  private const
    cRefreshMs = 5000;
    cSymbolTimeoutMs = 2000;
  private
    FCommands: TFunc<TArray<TAtlasCommand>>;
    FRun: TProc<string>;
    FIndex: TAtlasIndexProjects;
    FRefreshed: UInt64;
    FBoxes: TList<TAtlasWelcomeSearchBox>;
    FWatch: TComponent;
    FEvents: TApplicationEvents;
    /// <summary>Nachrichten der Anwendung: Taste des Suchfelds setzt den Fokus in das sichtbare Feld.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Kandidaten zu APattern aus Projekten, Dateien, Symbolen und Befehlen; ASymbolHint: Hinweis zu den
    /// Symbolen.</summary>
    function Candidates(const APattern: string; out ASymbolHint: string): TArray<TAtlasWelcomeHit>;
    /// <summary>Projektdateien der Favoriten und zuletzt geöffneten Projekte, jedes einmal.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Sichtbares Suchfeld, das den Fokus nehmen kann; nil ohne.</summary>
    function ActiveBox: TAtlasWelcomeSearchBox;
  public
    /// <summary>ACommands: Atlas-Befehle der Palette; ARun führt einen davon aus.</summary>
    constructor Create(const ACommands: TFunc<TArray<TAtlasCommand>>; const ARun: TProc<string>);
    destructor Destroy; override;
    /// <summary>Suchfeld anbinden (Abfrage, Öffnen, Farben); mehrfach unschädlich.</summary>
    procedure Attach(ABox: TAtlasWelcomeSearchBox);
    /// <summary>Bewertete Gruppen von Treffern zu APattern.</summary>
    function Query(const APattern: string): TArray<TAtlasWelcomeSearchResult>;
    /// <summary>Öffnet den Treffer AHit: Projekt, Datei an der Stelle oder Befehl.</summary>
    procedure Open(const AHit: TAtlasWelcomeHit);
    /// <summary>Favoriten und zuletzt geöffnete Projekte der IDE, in dieser Reihenfolge.</summary>
    class function RecentProjects: TArray<string>; static;
    /// <summary>Nur die zuletzt geöffneten Projekte und Projektgruppen der IDE (Closed Projects), neueste zuerst
    /// (Bereich „Projekte“, #592).</summary>
    class function ClosedProjects: TArray<string>; static;
    /// <summary>Ablage der Index-Caches: %LOCALAPPDATA%\Atlas (wie TPath.GetCachePath des Servers).</summary>
    class function CacheRoot: string; static;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.Win.Registry,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Welcome.Page.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Welcome.Shell.IdeLayout,
  Atlas.Text.AppData;

type
  TBoxWatch = class(TComponent)
  private
    FOwner: TAtlasIdeWelcomeSearch;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

{ TBoxWatch }

procedure TBoxWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (FOwner <> nil) and (AComponent is TAtlasWelcomeSearchBox) then
  begin
    FOwner.FBoxes.Remove(TAtlasWelcomeSearchBox(AComponent));
  end;
end;

{ TAtlasIdeWelcomeSearch }

constructor TAtlasIdeWelcomeSearch.Create(const ACommands: TFunc<TArray<TAtlasCommand>>; const ARun: TProc<string>);
begin
  inherited Create;
  FCommands := ACommands;
  FRun := ARun;
  FIndex := TAtlasIndexProjects.Create(CacheRoot);
  FBoxes := TList<TAtlasWelcomeSearchBox>.Create;
  FWatch := TBoxWatch.Create(nil);
  TBoxWatch(FWatch).FOwner := Self;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasIdeWelcomeSearch.Destroy;
var
  mBox: TAtlasWelcomeSearchBox;
begin
  FEvents.Free;
  for mBox in FBoxes do
  begin
    mBox.RemoveFreeNotification(FWatch);
    mBox.OnQuery := nil;
    mBox.OnOpen := nil;
  end;
  TBoxWatch(FWatch).FOwner := nil;
  FWatch.Free;
  FBoxes.Free;
  FIndex.Free;
  inherited;
end;

procedure TAtlasIdeWelcomeSearch.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  mKey: TShortCut;
  mBox: TAtlasWelcomeSearchBox;
begin
  if ((Msg.message <> WM_KEYDOWN) and (Msg.message <> WM_SYSKEYDOWN)) or (FBoxes.Count = 0) then
  begin
    Exit;
  end;
  mKey := TShortCut(TAtlasSettings.Current.WelcomePageSearchKey);
  if (mKey = 0) or not TAtlasSettings.Current.WelcomePageSearch then
  begin
    Exit;
  end;
  if ShortCut(Word(Msg.wParam), KeyDataToShiftState(Msg.lParam)) <> mKey then
  begin
    Exit;
  end;
  mBox := ActiveBox;
  if mBox = nil then
  begin
    Exit;
  end;
  mBox.FocusSearch;
  Handled := True;
end;

function ReadProjectValues(ARegistry: TRegistry; const AKey: string): TArray<TPair<string, string>>;
var
  mNames: TStringList;
  mName: string;
begin
  Result := nil;
  if not ARegistry.OpenKeyReadOnly('\' + AKey) then
  begin
    Exit;
  end;
  mNames := TStringList.Create;
  try
    ARegistry.GetValueNames(mNames);
    for mName in mNames do
    begin
      if ARegistry.GetDataType(mName) in [rdString, rdExpandString] then
      begin
        Result := Result + [TPair<string, string>.Create(mName, ARegistry.ReadString(mName))];
      end;
    end;
  finally
    mNames.Free;
    ARegistry.CloseKey;
  end;
end;

/// <summary>Projekte aus den Registry-Schlüsseln AKeys unter der Basis der IDE, jedes einmal.</summary>
function ProjectsIn(const AKeys: array of string): TArray<string>;
var
  mRegistry: TRegistry;
  mBase, mKey, mProject: string;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mBase := TAtlasIdeWelcomeIdeLayout.IdeBaseKey;
  if mBase = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mSeen := TDictionary<string, Boolean>.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    for mKey in AKeys do
    begin
      for mProject in TAtlasWelcomeSearch.RecentProjects(ReadProjectValues(mRegistry, mBase + '\' + mKey)) do
      begin
        if not mSeen.ContainsKey(AnsiUpperCase(mProject)) then
        begin
          mSeen.Add(AnsiUpperCase(mProject), True);
          Result := Result + [mProject];
        end;
      end;
    end;
  finally
    mSeen.Free;
    mRegistry.Free;
  end;
end;

function TAtlasIdeWelcomeSearch.ProjectFiles: TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mProject: string;
  mCached: TAtlasIndexProject;

  procedure Add(const AFileName: string);
  var
    mKey: string;
  begin
    // Ein Projekt zählt einmal, egal ob als .dproj oder .dpr bekannt.
    mKey := AnsiUpperCase(ChangeFileExt(AFileName, ''));
    if mSeen.ContainsKey(mKey) then
    begin
      Exit;
    end;
    mSeen.Add(mKey, True);
    Result := Result + [AFileName];
  end;

begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mProject in RecentProjects do
    begin
      if not SameText(ExtractFileExt(mProject), '.groupproj') then
      begin
        Add(mProject);
      end;
    end;
    for mCached in FIndex.Projects do
    begin
      if FileExists(ChangeFileExt(mCached.MainFile, '.dproj')) then
      begin
        Add(ChangeFileExt(mCached.MainFile, '.dproj'));
      end
      else
      begin
        Add(mCached.MainFile);
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function TAtlasIdeWelcomeSearch.ActiveBox: TAtlasWelcomeSearchBox;
var
  mBox: TAtlasWelcomeSearchBox;
  mForm: TCustomForm;
begin
  Result := nil;
  for mBox in FBoxes do
  begin
    if not mBox.Showing or not mBox.Edit.CanFocus then
    begin
      Continue;
    end;
    // Innerste Form, nicht die oberste: Angedockt ist die oberste Form von
    // „Atlas-Start“ das Hauptfenster der IDE; die Taste gehört Atlas daher
    // nur, wenn der Fokus im Fenster selbst liegt, sonst bliebe Strg+E im
    // Editor nicht die inkrementelle Suche der IDE. Auf der Willkommensseite
    // der IDE ist es das Editorfenster; Showing gilt dort nur, solange die
    // Willkommensseite der sichtbare Reiter ist.
    mForm := GetParentForm(mBox, False);
    if mForm = nil then
    begin
      Continue;
    end;
    if (mForm = Screen.ActiveCustomForm) or
      ((Screen.ActiveControl <> nil) and mForm.ContainsControl(Screen.ActiveControl)) then
    begin
      Exit(mBox);
    end;
  end;
end;

procedure TAtlasIdeWelcomeSearch.Attach(ABox: TAtlasWelcomeSearchBox);
begin
  if ABox = nil then
  begin
    Exit;
  end;
  if FBoxes.IndexOf(ABox) < 0 then
  begin
    FBoxes.Add(ABox);
    ABox.FreeNotification(FWatch);
  end;
  ABox.Colors := TAtlasIdeStyle.Colors;
  ABox.OnQuery :=
    function(const APattern: string): TArray<TAtlasWelcomeSearchResult>
    begin
      Result := Query(APattern);
    end;
  ABox.OnOpen :=
    procedure(const AHit: TAtlasWelcomeHit)
    begin
      Open(AHit);
    end;
end;

function ProjectHits(const AProjects: TArray<string>): TArray<TAtlasWelcomeHit>;
var
  mProject: string;
begin
  Result := nil;
  for mProject in AProjects do
  begin
    Result := Result + [TAtlasWelcomeHit.Create(TAtlasWelcomeSearchGroup.Projects,
      ChangeFileExt(ExtractFileName(mProject), ''), ExtractFileDir(mProject), mProject)];
  end;
end;

function FileHit(const AProject, AFileName: string): TAtlasWelcomeHit;
var
  mDetail: string;
begin
  mDetail := ChangeFileExt(ExtractFileName(AProject), '');
  if TAtlasWelcomeIndexFiles.FormOf(AFileName) <> '' then
  begin
    mDetail := mDetail + ' · ' + TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeSearchForm);
  end;
  Result := TAtlasWelcomeHit.Create(TAtlasWelcomeSearchGroup.Files, ExtractFileName(AFileName), mDetail, AFileName);
  Result.Project := AProject;
end;

/// <summary>Treffer eines Projekts aus seinem Cache: das Projekt selbst, wenn die IDE es nicht kennt, und seine
/// .pas-Dateien, die ASeen noch nicht hat.</summary>
function IndexHits(const AProject: string; const AFiles: TArray<TAtlasIndexFile>; const ARecent: TArray<string>;
  ASeen: TDictionary<string, Boolean>): TArray<TAtlasWelcomeHit>;
var
  mEntry: TAtlasIndexFile;
begin
  Result := nil;
  // Projekte nur mit Cache, aber nicht in der Liste der IDE: trotzdem als Projekt anbieten.
  if (Length(AFiles) > 0) and (IndexText(AProject, ARecent) < 0) then
  begin
    Result := ProjectHits(TArray<string>.Create(AProject));
  end;
  for mEntry in AFiles do
  begin
    if SameText(ExtractFileExt(mEntry.FileName), '.pas') and not ASeen.ContainsKey(AnsiUpperCase(mEntry.FileName)) then
    begin
      ASeen.Add(AnsiUpperCase(mEntry.FileName), True);
      Result := Result + [FileHit(AProject, mEntry.FileName)];
    end;
  end;
end;

function SymbolHit(const ASymbol: TAtlasSymbol): TAtlasWelcomeHit;
var
  mDetail: string;
begin
  mDetail := ExtractFileName(ASymbol.FileName);
  if ASymbol.Container <> '' then
  begin
    mDetail := ASymbol.Container + ' · ' + mDetail;
  end;
  Result := TAtlasWelcomeHit.Create(TAtlasWelcomeSearchGroup.Symbols, ASymbol.Name, mDetail, ASymbol.FileName);
  Result.Line := ASymbol.Line;
  Result.Character := ASymbol.Character;
  Result.Prefiltered := True;
end;

/// <summary>Symbole: nur mit laufender Sitzung; die Willkommensseite startet keinen Server.</summary>
function SymbolHits(const APattern: string; ATimeoutMs: Integer; out AHint: string): TArray<TAtlasWelcomeHit>;
var
  mSession: TLspSession;
  mSymbols: TArray<TAtlasSymbol>;
  mSymbol: TAtlasSymbol;
begin
  Result := nil;
  AHint := '';
  mSession := TAtlasIdeResults.Session;
  if mSession = nil then
  begin
    AHint := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeSearchNoServer);
    Exit;
  end;
  if Length(Trim(APattern)) < 2 then
  begin
    Exit;
  end;
  try
    mSymbols := mSession.WorkspaceSymbols(Trim(APattern), ATimeoutMs);
  except
    // Server beschäftigt, Zeit abgelaufen oder Verbindung weg: diesmal ohne Symbole.
    on ELspClientError do
      mSymbols := nil;
  end;
  for mSymbol in mSymbols do
  begin
    Result := Result + [SymbolHit(mSymbol)];
  end;
end;

/// <summary>Atlas-Befehle; auch über ihre Kennung auffindbar ("wel" → Atlas.WelcomeStart).</summary>
function CommandHits(const ACommands: TArray<TAtlasCommand>): TArray<TAtlasWelcomeHit>;
var
  mCommand: TAtlasCommand;
  mHit: TAtlasWelcomeHit;
begin
  Result := nil;
  for mCommand in ACommands do
  begin
    mHit := TAtlasWelcomeHit.Create(TAtlasWelcomeSearchGroup.Commands,
      StringReplace(mCommand.Caption, 'Atlas: ', '', []), mCommand.ShortCut, mCommand.Id);
    mHit.Alias := StringReplace(mCommand.Id, 'Atlas.', '', []);
    Result := Result + [mHit];
  end;
end;

function TAtlasIdeWelcomeSearch.Candidates(const APattern: string; out ASymbolHint: string): TArray<TAtlasWelcomeHit>;
var
  mProject: string;
  mRecent: TArray<string>;
  mSeen: TDictionary<string, Boolean>;
  mNow: UInt64;
begin
  ASymbolHint := '';
  mNow := GetTickCount64;
  if (FRefreshed = 0) or (mNow - FRefreshed >= cRefreshMs) then
  begin
    FIndex.Refresh;
    FRefreshed := mNow;
  end;
  // Projekte: Favoriten und zuletzt geöffnete, Gruppen eingeschlossen.
  mRecent := RecentProjects;
  Result := ProjectHits(mRecent);
  // Dateien der Projekte, zuletzt geöffnete zuerst; jede Datei einmal.
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mProject in ProjectFiles do
    begin
      Result := Result + IndexHits(mProject, FIndex.FilesOf(mProject), mRecent, mSeen);
    end;
  finally
    mSeen.Free;
  end;
  if TAtlasWelcomeSettings.Current.WelcomePageSearchSymbols then
  begin
    Result := Result + SymbolHits(APattern, cSymbolTimeoutMs, ASymbolHint);
  end;
  if Assigned(FCommands) then
  begin
    Result := Result + CommandHits(FCommands());
  end;
end;

function TAtlasIdeWelcomeSearch.Query(const APattern: string): TArray<TAtlasWelcomeSearchResult>;
var
  mHits: TArray<TAtlasWelcomeHit>;
  mHint: string;
begin
  Result := nil;
  mHits := nil;
  mHint := '';
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      mHits := Candidates(APattern, mHint);
    end);
  Result := TAtlasWelcomeSearch.Search(APattern, mHits, mHint);
end;

function ProjectOpen(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
begin
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.FindModule(AFileName) <> nil);
end;

procedure TAtlasIdeWelcomeSearch.Open(const AHit: TAtlasWelcomeHit);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Actions: IOTAActionServices;
    begin
      if not Supports(BorlandIDEServices, IOTAActionServices, Actions) then
      begin
        Exit;
      end;
      case AHit.Group of
        TAtlasWelcomeSearchGroup.Projects:
          TAtlasGuard.RunIde(
            procedure
            begin
              Actions.OpenProject(AHit.Target, True);
            end);
        TAtlasWelcomeSearchGroup.Commands:
          if Assigned(FRun) then
          begin
            FRun(AHit.Target);
          end;
      else
        begin
          if (AHit.Project <> '') and FileExists(AHit.Project) and not ProjectOpen(AHit.Project) then
          begin
            TAtlasGuard.RunIde(
              procedure
              begin
                Actions.OpenProject(AHit.Project, True);
              end);
          end;
          if AHit.Line >= 0 then
          begin
            TAtlasIdeResults.Open(AHit.Target, AHit.Line, AHit.Character);
          end
          else
          begin
            TAtlasIdeNavigation.ShowFile(AHit.Target);
          end;
        end;
      end;
    end);
end;

const
  /// <summary>Registry-Schlüssel der IDE mit Projektlisten.</summary>
  cFavoriteProjects = 'Favorite Projects';
  cWelcomeFavorites = 'WelcomePage\Favorites';
  cClosedProjects = 'Closed Projects';

class function TAtlasIdeWelcomeSearch.RecentProjects: TArray<string>;
begin
  // Favoriten der Willkommensseite zuerst, dann die Liste „Wieder öffnen“.
  Result := ProjectsIn([cFavoriteProjects, cWelcomeFavorites, cClosedProjects]);
end;

class function TAtlasIdeWelcomeSearch.ClosedProjects: TArray<string>;
begin
  Result := ProjectsIn([cClosedProjects]);
end;

class function TAtlasIdeWelcomeSearch.CacheRoot: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

end.
