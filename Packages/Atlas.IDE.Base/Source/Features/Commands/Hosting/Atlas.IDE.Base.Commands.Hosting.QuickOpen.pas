/// <summary>Datei und Symbol schnell öffnen: das Fenster der Befehlspalette mit Dateien der Projekte und
/// Symbolen.</summary>
/// <remarks>
/// Datei und Symbol schnell öffnen (#503) in der IDE: das Fenster der
/// Befehlspalette (TAtlasPaletteWindow) mit eigener Reihenfolge (Presorted) und
/// ohne Wartezeit, nur bei "#" mit Tipppause wie die Symbolsuche (#400).
/// - Quellen: Projekte der Gruppe (sonst das aktive) mit Projektdatei, .dpr bzw.
///   .dpk, eingetragenen Units samt Formular; Ordner der Projektdateien und die
///   Suchpfade ($(…) aufgelöst wie bei „Suchpfade prüfen“, #759); mit
///   quickOpen.librarySources auch $(BDS)\source.
/// - Die Liste baut TAtlasQuickOpenList im Hintergrund auf: beim Anmelden, wenn
///   ein Projekt geöffnet oder geschlossen wird bzw. das aktive wechselt, und vor
///   jedem Öffnen des Fensters (nur neu, wenn sich die Quellen geändert haben).
/// - Zuletzt geöffnete Dateien zählt ein IDE-Beobachter (alle Wege, nicht nur
///   dieses Fenster) in %LOCALAPPDATA%\Atlas\quickopen.json.
/// - "@" fragt die Gliederung der obersten Datei einmal je Fenster ab, "#" bei
///   jeder Eingabe workspace/symbol, ":123" springt in der obersten Datei.
/// Das Objekt gehört der Kompositionswurzel; ein noch offenes Fenster bleibt nach seiner Freigabe leer.
/// Fehler nur ins Diagnoseprotokoll, nie als Dialog.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.QuickOpen;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Commands.Hosting.QuickOpenList;

type
  TAtlasIdeQuickOpen = class
  private
    FSessionOf: TFunc<TLspSession>;
    FList: TAtlasQuickOpenList;
    FRecent: TAtlasCommandHistory;
    FNotifierIndex: Integer;
    FRefreshQueued: Boolean;
    /// <summary>Gilt bis zur Freigabe: IDE-Beobachter, eingereihter Aufbau und offenes Fenster prüfen sie.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Aktuelle Sitzung des Servers; nil ohne.</summary>
    function Session: TLspSession;
    /// <summary>Meldet den Beobachter für geöffnete Dateien und Projektwechsel bei der IDE an.</summary>
    procedure AddNotifier;
    /// <summary>Die IDE hat eine Datei geöffnet: in den Verlauf.</summary>
    procedure Opened(const AFileName: string);
    /// <summary>Liste nach dem Laden des Projekts neu aufbauen; mehrere Meldungen ergeben einen Aufbau.</summary>
    procedure QueueRefresh;
    /// <summary>Datei der zuletzt geöffneten Einträge unter AppData.</summary>
    class function RecentFile: string; static;
  public
    /// <summary>Beobachter anmelden und die Dateiliste im Hintergrund aufbauen; ASessionOf liefert die Sitzung des
    /// Servers (nil ohne).</summary>
    constructor Create(const ASessionOf: TFunc<TLspSession>);
    /// <summary>Beobachter abmelden, Verlauf speichern, auf den Aufbau warten.</summary>
    destructor Destroy; override;
    /// <summary>Quellen neu bestimmen und die Liste bei Änderung neu aufbauen (Hauptthread).</summary>
    procedure Refresh;
    /// <summary>Fenster zeigen; aus, solange quickOpen.enabled aus ist.</summary>
    procedure Show;
    /// <summary>Höchstens AMax zuletzt geöffnete Dateien (Kleinschrift), neueste zuerst (#2288).</summary>
    function RecentFiles(AMax: Integer): TArray<TAtlasHistoryItem>;
    /// <summary>AFileName aus dem Verlauf nehmen (#2288).</summary>
    procedure ForgetRecent(const AFileName: string);
  end;

implementation

uses
  System.Types,
  System.Math,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Results.Plan,
  Atlas.IDE.Base.Commands.Hosting.QuickOpenTarget,
  Atlas.IDE.Base.Commands.Hosting.Texts,
  Atlas.Vcl.Commands.Palette,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Text.AppData;

const
  cSymbolTimeoutMs = 1500;
  cProjectSymbolDelayMs = 150;

type
  /// <summary>Beobachter der IDE; nach der Freigabe des Besitzers (AAlive) ohne Wirkung.</summary>
  TIdeNotifier = class(TNotifierObject, IOTAIDENotifier)
  private
    FOwner: TAtlasIdeQuickOpen;
    FAlive: IAtlasRequestAlive;
  public
    constructor Create(AOwner: TAtlasIdeQuickOpen; const AAlive: IAtlasRequestAlive);
    procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
    procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
    procedure AfterCompile(Succeeded: Boolean); overload;
  end;

function IsProjectFile(const AFileName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := (mExtension = '.dproj') or (mExtension = '.groupproj') or (mExtension = '.dpr') or (mExtension = '.dpk');
end;

{ TIdeNotifier }

constructor TIdeNotifier.Create(AOwner: TAtlasIdeQuickOpen; const AAlive: IAtlasRequestAlive);
begin
  inherited Create;
  FOwner := AOwner;
  FAlive := AAlive;
end;

procedure TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
var
  mName: string;
begin
  if not FAlive.Alive then
  begin
    Exit;
  end;
  mName := FileName;
  // Keine Exception an die IDE (#493).
  TAtlasGuard.Run(TAtlasFeature.Palette,
    procedure
    begin
      if (NotifyCode = ofnFileOpened) and TAtlasQuickOpen.IsListed(mName) then
      begin
        FOwner.Opened(mName);
      end;
      // Projektwechsel: nach dem Laden neu aufbauen (die IDE meldet vor dem Einlesen der Units).
      if (NotifyCode = ofnActiveProjectChanged) or (((NotifyCode = ofnFileOpened) or
        (NotifyCode = ofnFileClosing)) and IsProjectFile(mName)) then
      begin
        FOwner.QueueRefresh;
      end;
    end);
end;

procedure TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ Quellen }

function OpenFiles: TArray<string>;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mIndex, mFileIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      Result := Result + [mModule.ModuleFileEditors[mFileIndex].FileName];
    end;
  end;
end;

procedure AddProject(const AProject: IOTAProject; var ASources: TAtlasQuickOpenSources; ALibrary: Boolean);
var
  mIndex: Integer;
  mInfo: IOTAModuleInfo;
  mMain, mFolder: string;
  mMains: array[0..1] of string;
  mContext: TAtlasProjectContext;
  mVariable: TAtlasPathVariable;
  mSkipped: TArray<string>;
  mMacros: TAtlasPathMacros;
begin
  if AProject = nil then
  begin
    Exit;
  end;
  mFolder := ExtractFileDir(AProject.FileName);
  ASources.ProjectFiles := ASources.ProjectFiles + [AProject.FileName];
  mMains[0] := ChangeFileExt(AProject.FileName, '.dpr');
  mMains[1] := ChangeFileExt(AProject.FileName, '.dpk');
  for mMain in mMains do
  begin
    if FileExists(mMain) then
    begin
      ASources.ProjectFiles := ASources.ProjectFiles + [mMain];
    end;
  end;
  for mIndex := 0 to AProject.GetModuleCount - 1 do
  begin
    mInfo := AProject.GetModule(mIndex);
    if (mInfo = nil) or (mInfo.FileName = '') then
    begin
      Continue;
    end;
    ASources.ProjectFiles := ASources.ProjectFiles + TAtlasQuickOpen.ModuleFiles(mInfo.FileName, mInfo.FormName,
      function(AFileName: string): Boolean
      begin
        Result := FileExists(AFileName);
      end);
    ASources.Folders := ASources.Folders + [ExtractFileDir(mInfo.FileName)];
  end;
  ASources.Folders := ASources.Folders + [mFolder];
  mContext := TAtlasCommandsServices.ProjectContext(AProject);
  if mContext.Project = '' then
  begin
    Exit;
  end;
  mMacros := TAtlasCommandsServices.ProjectMacros(mContext);
  // Mit (): Variable liefert eine Funktion; ohne Klammern wäre es die Methode selbst.
  mVariable := mMacros.Variable();
  mSkipped := nil;
  ASources.Folders := ASources.Folders + TAtlasPathExpansion.ExpandPaths(mContext.SearchPaths, mFolder, mVariable,
    mSkipped);
  if ALibrary and (mMacros.Value('BDS') <> '') and (Length(ASources.LibraryFolders) = 0) then
  begin
    ASources.LibraryFolders := [TPath.Combine(mMacros.Value('BDS'), 'source')];
  end;
end;

function CurrentSources: TAtlasQuickOpenSources;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
  mLibrary_: Boolean;
begin
  Result := Default(TAtlasQuickOpenSources);
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mLibrary_ := TAtlasSettings.Current.QuickOpenLibrary;
  mGroup := mServices.MainProjectGroup;
  if (mGroup <> nil) and (mGroup.ProjectCount > 0) then
  begin
    Result.Root := ExtractFileDir(mGroup.FileName);
    if Result.Root = '' then
    begin
      Result.Root := ExtractFileDir(mGroup.Projects[0].FileName);
    end;
    for mIndex := 0 to mGroup.ProjectCount - 1 do
    begin
      AddProject(mGroup.Projects[mIndex], Result, mLibrary_);
    end;
  end
  else if mServices.GetActiveProject <> nil then
  begin
    Result.Root := ExtractFileDir(mServices.GetActiveProject.FileName);
    AddProject(mServices.GetActiveProject, Result, mLibrary_);
  end;
end;

{ Einträge }

function Command(const AId, ACaption, APath, AShortCut: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Path := APath;
  Result.ShortCut := AShortCut;
end;

/// <summary>Eintrag mit Ziel: Datei in Description, "Zeile:Zeichen" (0-basiert, Zeile -1 = nur öffnen) in Id.
/// So braucht OnExecute keinen Zustand des Fensters, das sich beim Ausführen schon freigibt.</summary>
function Target(const AFileName: string; ALine, ACharacter: Integer; const ACaption, APath,
  AShortCut: string): TAtlasCommand;
begin
  Result := Command(TAtlasQuickOpenTarget.IdOf(ALine, ACharacter), ACaption, APath, AShortCut);
  Result.Description := AFileName;
end;

function OriginText(AOrigin: TAtlasQuickOpenOrigin): string;
begin
  case AOrigin of
    TAtlasQuickOpenOrigin.Project:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenOriginProject);
    TAtlasQuickOpenOrigin.SearchPath:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenOriginSearchPath);
  else
    Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenOriginLibrary);
  end;
end;

type
  /// <summary>Zustand eines offenen Fensters; gehört dem Fenster und geht mit ihm.</summary>
  TWindowState = class(TComponent)
  private
    FQuickOpen: TAtlasIdeQuickOpen;
    FWindow: TAtlasPaletteWindow;
    FFileSymbols: TArray<TAtlasSymbol>;
    FFileSymbolsRead: Boolean;
    FTop: string;
    FOpen: TArray<string>;
  public
    /// <summary>AWindow ist zugleich Eigentümer: Der Zustand geht mit dem Fenster.</summary>
    constructor Create(AQuickOpen: TAtlasIdeQuickOpen; AWindow: TAtlasPaletteWindow); reintroduce;
    /// <summary>Besitzer der Liste; gilt nur, solange seine Marke lebt (Show prüft sie vor jeder Abfrage).</summary>
    property QuickOpen: TAtlasIdeQuickOpen read FQuickOpen;
    property Window: TAtlasPaletteWindow read FWindow;
    property FileSymbols: TArray<TAtlasSymbol> read FFileSymbols write FFileSymbols;
    property FileSymbolsRead: Boolean read FFileSymbolsRead write FFileSymbolsRead;
    property Top: string read FTop write FTop;
    property Open: TArray<string> read FOpen write FOpen;
  end;

constructor TWindowState.Create(AQuickOpen: TAtlasIdeQuickOpen; AWindow: TAtlasPaletteWindow);
begin
  inherited Create(AWindow);
  FQuickOpen := AQuickOpen;
  FWindow := AWindow;
end;

/// <summary>Treffer unter den Dateien; solange die Liste entsteht und leer ist, ein Hinweis.</summary>
function FileResults(AWindow: TWindowState; const AParsed: TAtlasQuickOpenQuery): TArray<TAtlasCommand>;
var
  mFiles: TAtlasQuickOpenFiles;
  mIndex: Integer;
  mLine: Integer;
begin
  Result := nil;
  mFiles := AWindow.QuickOpen.FList.Files;
  if (Length(mFiles) = 0) and AWindow.QuickOpen.FList.Building then
  begin
    Result := [Command('', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenBuilding), '', '')];
    Exit;
  end;
  mLine := TAtlasQuickOpenTarget.FileLine(AParsed.Line);
  for mIndex in TAtlasQuickOpen.Order(mFiles, AParsed.Text, AWindow.Open, AWindow.QuickOpen.FRecent) do
  begin
    Result := Result + [Target(mFiles[mIndex].FileName, mLine, 0, mFiles[mIndex].Name,
      ExtractFileDir(mFiles[mIndex].RelativePath), OriginText(mFiles[mIndex].Origin))];
  end;
end;

/// <summary>Sprung zu einer Zeile der obersten Datei; ohne Editor oder Zeile ein Hinweis.</summary>
function LineResults(AWindow: TWindowState; const AParsed: TAtlasQuickOpenQuery): TArray<TAtlasCommand>;
begin
  if AWindow.Top = '' then
  begin
    Result := [Command('', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenNoEditor), '', '')];
  end
  else if AParsed.Line = 0 then
  begin
    Result := [Command('', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenLineHint),
      ExtractFileName(AWindow.Top), '')];
  end
  else
  begin
    Result := [Target(AWindow.Top, AParsed.Line - 1, 0,
      TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.QuickOpenLine, [AParsed.Line]), ExtractFileName(AWindow.Top), '')];
  end;
end;

/// <summary>Symbole der obersten Datei, beim ersten Mal vom Server gelesen und dann im Fenster gemerkt.</summary>
procedure ReadFileSymbols(AWindow: TWindowState);
var
  mCurrent: TLspSession;
begin
  if AWindow.FileSymbolsRead then
  begin
    Exit;
  end;
  AWindow.FileSymbolsRead := True;
  mCurrent := AWindow.QuickOpen.Session;
  if mCurrent = nil then
  begin
    Exit;
  end;
  try
    AWindow.FileSymbols := mCurrent.DocumentSymbols(AWindow.Top, cSymbolTimeoutMs);
  except
    on ELspClientError do
      AWindow.FileSymbols := nil;
  end;
end;

/// <summary>Treffer unter den Symbolen der obersten Datei; ohne Editor ein Hinweis.</summary>
function FileSymbolResults(AWindow: TWindowState; const AParsed: TAtlasQuickOpenQuery): TArray<TAtlasCommand>;
var
  mSymbols: TArray<TAtlasSymbol>;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  if AWindow.Top = '' then
  begin
    Result := [Command('', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenNoEditor), '', '')];
    Exit;
  end;
  ReadFileSymbols(AWindow);
  mSymbols := AWindow.FileSymbols;
  SetLength(mNames, Length(mSymbols));
  for mIndex := 0 to High(mSymbols) do
  begin
    mNames[mIndex] := mSymbols[mIndex].Name;
  end;
  for mIndex in TAtlasQuickOpen.OrderSymbols(mNames, AParsed.Text) do
  begin
    Result := Result + [Target(mSymbols[mIndex].FileName, mSymbols[mIndex].Line,
      mSymbols[mIndex].Character, mSymbols[mIndex].Name, mSymbols[mIndex].Container,
      TAtlasResults.SymbolBadge(mSymbols[mIndex].Kind))];
  end;
end;

/// <summary>Symbole des ganzen Projekts vom Server; leer ohne Sitzung oder Suchtext.</summary>
function ProjectSymbolResults(AWindow: TWindowState; const AParsed: TAtlasQuickOpenQuery): TArray<TAtlasCommand>;
var
  mCurrent: TLspSession;
  mSymbols: TArray<TAtlasSymbol>;
  mIndex: Integer;
begin
  Result := nil;
  mCurrent := AWindow.QuickOpen.Session;
  if (mCurrent = nil) or (AParsed.Text = '') then
  begin
    Exit;
  end;
  // "fn(…)" geht unverändert an workspace/symbol; der Server sucht dann nach Signatur (#2610).
  try
    mSymbols := mCurrent.WorkspaceSymbols(AParsed.Text, cSymbolTimeoutMs);
  except
    on ELspClientError do
      mSymbols := nil;
  end;
  if AParsed.Signature and (mSymbols = nil) then
  begin
    Result := [Command('', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenSignatureNone), '', '')];
    Exit;
  end;
  for mIndex := 0 to Min(High(mSymbols), TAtlasQuickOpen.cMaxResults - 1) do
  begin
    Result := Result + [Target(mSymbols[mIndex].FileName, mSymbols[mIndex].Line, mSymbols[mIndex].Character,
      mSymbols[mIndex].Name, TAtlasResultsPlan.SymbolPlace(mSymbols[mIndex]),
      TAtlasResults.SymbolBadge(mSymbols[mIndex].Kind))];
  end;
end;

function Query(AWindow: TWindowState; const APattern: string): TArray<TAtlasCommand>;
var
  mParsed: TAtlasQuickOpenQuery;
begin
  Result := nil;
  mParsed := TAtlasQuickOpenQuery.Parse(APattern, TAtlasSettings.Current.QuickOpenSignatures);
  // Nur "#" und "fn(" fragen bei jedem Zeichen den Server; dort mit Tipppause.
  if mParsed.Mode = TAtlasQuickOpenMode.ProjectSymbols then
  begin
    AWindow.Window.QueryDelay := cProjectSymbolDelayMs;
  end
  else
  begin
    AWindow.Window.QueryDelay := 0;
  end;
  case mParsed.Mode of
    TAtlasQuickOpenMode.Files:
      Result := FileResults(AWindow, mParsed);
    TAtlasQuickOpenMode.Line:
      Result := LineResults(AWindow, mParsed);
    TAtlasQuickOpenMode.FileSymbols:
      Result := FileSymbolResults(AWindow, mParsed);
    TAtlasQuickOpenMode.ProjectSymbols:
      Result := ProjectSymbolResults(AWindow, mParsed);
  end;
end;

/// <summary>Was in den Treffern hervorgehoben wird; ein Signaturmuster steht nicht im Namen (#2610).</summary>
function HighlightOf(const APattern: string): string;
var
  mParsed: TAtlasQuickOpenQuery;
begin
  mParsed := TAtlasQuickOpenQuery.Parse(APattern, TAtlasSettings.Current.QuickOpenSignatures);
  if mParsed.Signature then
  begin
    Result := '';
  end
  else
  begin
    Result := mParsed.Text;
  end;
end;

/// <summary>Ziel von ACommand öffnen und in ARecent (nil ohne) zählen.</summary>
procedure OpenTarget(const ACommand: TAtlasCommand; ARecent: TAtlasCommandHistory);
var
  mTarget: TAtlasQuickOpenTarget;
begin
  if not TAtlasQuickOpenTarget.TryParse(ACommand.Id, ACommand.Description, mTarget) then
  begin
    Exit;
  end;
  if ARecent <> nil then
  begin
    ARecent.Executed(TAtlasQuickOpen.RecentKey(mTarget.FileName));
  end;
  if mTarget.GoesToLine then
  begin
    TAtlasIdeNavigation.GoToLocation(mTarget.FileName, mTarget.Line, mTarget.Character);
  end
  else
  begin
    TAtlasIdeNavigation.ShowFile(mTarget.FileName);
  end;
end;

{ TAtlasIdeQuickOpen }

constructor TAtlasIdeQuickOpen.Create(const ASessionOf: TFunc<TLspSession>);
const
  cRecentKind = 'Verlauf von Schnell öffnen';
begin
  inherited Create;
  FNotifierIndex := -1;
  FAlive := TAtlasRequestAlive.Create;
  FSessionOf := ASessionOf;
  FRecent := TAtlasCommandHistory.Create;
  FList := TAtlasQuickOpenList.Create(
    function(const AFolder: string; ARecursive: Boolean): TArray<string>
    begin
      Result := TAtlasQuickOpen.ListFolder(AFolder, ARecursive);
    end);
  // Fehlt, unbrauchbar oder gesperrt: leer weiter; TAtlasDataFile legt Unbrauchbares als quickopen.json.defekt
  // beiseite und protokolliert, eine gesperrte Datei schreibt SaveToFile nicht.
  FRecent.Kind := cRecentKind;
  FRecent.LoadFromFile(RecentFile);
  AddNotifier;
  if TAtlasSettings.Current.QuickOpen then
  begin
    Refresh;
  end;
end;

destructor TAtlasIdeQuickOpen.Destroy;
var
  mServices: IOTAServices;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  // RemoveNotifier gibt die Referenz der IDE frei und damit den Beobachter (#493).
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  if FRecent <> nil then
  begin
    try
      FRecent.SaveToFile(RecentFile);
    except
      on E: Exception do
        TAtlasDataFile.ReportNotWritten(FRecent.Kind, E);
    end;
  end;
  FList.Free;
  FRecent.Free;
  inherited Destroy;
end;

procedure TAtlasIdeQuickOpen.AddNotifier;
var
  mServices: IOTAServices;
  mNotifier: IOTAIDENotifier;
begin
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mNotifier := TIdeNotifier.Create(Self, FAlive);
    FNotifierIndex := mServices.AddNotifier(mNotifier);
  end;
end;

procedure TAtlasIdeQuickOpen.Opened(const AFileName: string);
begin
  FRecent.Executed(TAtlasQuickOpen.RecentKey(AFileName));
end;

procedure TAtlasIdeQuickOpen.QueueRefresh;
var
  mAlive: IAtlasRequestAlive;
begin
  if FRefreshQueued then
  begin
    Exit;
  end;
  FRefreshQueued := True;
  mAlive := FAlive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Palette,
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      FRefreshQueued := False;
      Refresh;
    end);
end;

function TAtlasIdeQuickOpen.Session: TLspSession;
begin
  Result := TLspSession.From(FSessionOf);
end;

function TAtlasIdeQuickOpen.RecentFiles(AMax: Integer): TArray<TAtlasHistoryItem>;
begin
  Result := FRecent.Recent(AMax);
end;

procedure TAtlasIdeQuickOpen.ForgetRecent(const AFileName: string);
begin
  FRecent.Remove(TAtlasQuickOpen.RecentKey(AFileName));
end;

class function TAtlasIdeQuickOpen.RecentFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'quickopen.json');
end;

procedure TAtlasIdeQuickOpen.Refresh;
begin
  FList.Refresh(CurrentSources);
end;

procedure TAtlasIdeQuickOpen.Show;
var
  mPalette: TAtlasPaletteWindow;
  mWindow: TWindowState;
  mArea: TRect;
  mAlive: IAtlasRequestAlive;
begin
  if not TAtlasSettings.Current.QuickOpen then
  begin
    Exit;
  end;
  // Das Fenster gehört der Anwendung und kann länger leben als dieses Objekt.
  mAlive := FAlive;
  Refresh;
  mPalette := TAtlasPaletteWindow.CreatePalette(Application, nil, nil, TAtlasIdeStyle.Colors);
  mWindow := TWindowState.Create(Self, mPalette);
  mWindow.Top := TAtlasEditorBuffer.TopFileName;
  mWindow.Open := OpenFiles;
  if TAtlasSettings.Current.QuickOpenSignatures then
  begin
    mPalette.Prompt := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenPromptSignature);
  end
  else
  begin
    mPalette.Prompt := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.QuickOpenPrompt);
  end;
  mPalette.Presorted := True;
  mPalette.QueryDelay := 0;
  mPalette.OnHighlight :=
    function(APattern: string): string
    begin
      Result := HighlightOf(APattern);
    end;
  mPalette.OnQuery :=
    function(APattern: string): TArray<TAtlasCommand>
    begin
      Result := nil;
      if mAlive.Alive then
      begin
        Result := Query(mWindow, APattern);
      end;
    end;
  mPalette.OnExecute :=
    procedure(ACommand: TAtlasCommand)
    var
      Recent: TAtlasCommandHistory;
    begin
      Recent := nil;
      if mAlive.Alive then
      begin
        Recent := FRecent;
      end;
      OpenTarget(ACommand, Recent);
    end;
  mPalette.SetCommands(Query(mWindow, ''));
  mArea := TAtlasCommandsServices.PopupArea;
  mPalette.ShowOver(mArea);
end;

end.
