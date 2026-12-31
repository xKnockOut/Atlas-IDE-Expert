/// <summary>Verdrahtet den Befund-Cache für Läufe über das ganze Projekt mit Arbeitsbereichen, Index und Typen der
/// IDE.</summary>
/// <remarks>
/// Internals-Rolle Shell: Rückrufe für Adapters.Checks.ProjectFindings (#3957). Was die Befunde einer Datei außer Units und
/// Dateien der Ordner bestimmt, steht hier im Laufschlüssel: je Arbeitsbereich Einstellungen (Benutzer, Editor,
/// atlas.json), Projektdatei mit allen ausgewerteten Eigenschaften, Defines, Namespaces, Suchpfade, Delphi-Version und
/// Namenskonvention, dazu die Typen der IDE. Den fertigen Index verlangt schon der Regelkontext: Ohne ihn schweigen
/// Regeln.
/// Zwei Herkünfte der Arbeitsbereiche (TShellProjectFindingsSource): das Register des Sprachservers für die
/// Projektprüfung und die Gruppe des MCP-Modus für get_diagnostics ohne Datei. Jede hat ihre eigene Cache-Datei, weil
/// sich ihre Laufschlüssel unterscheiden und eine die Einträge der anderen verwürfe.
/// Die Cache-Datei liegt neben dem Index-Cache des ersten Arbeitsbereichs, der einen hat; schreiben darf sie der
/// Prozess, der dessen Sperre hält. Unter der Sperre der Arbeitsbereiche nur sammeln, nie lesen oder rechnen.</remarks>
unit Shell.Composition.ProjectFindings;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Index.Contract,
  Core.Linter.FindingsKeys,
  Adapters.Checks.ProjectFindings,
  Core.WorkspaceGroup,
  Shell.Composition.Contract,
  Shell.Composition.Workspaces;

type
  /// <summary>Index über alle Arbeitsbereiche; nil, solange es keinen gibt.</summary>
  TShellProjectFindingsIndexFunc = reference to function: ISymbolIndex;

  /// <summary>Ruft AVisit mit allen Arbeitsbereichen auf.</summary>
  TShellProjectFindingsVisit = reference to procedure(const AVisit: TShellWorkspacesProc);
  /// <summary>True, wenn Projekte und Index für die Regeln fertig sind.</summary>
  TShellProjectFindingsReady = reference to function: Boolean;
  /// <summary>Text zu einem Dateinamen.</summary>
  TShellProjectFindingsPath = reference to function(const AFileName: string): string;

  /// <summary>Woher die Arbeitsbereiche eines Laufs kommen.</summary>
  TShellProjectFindingsSource = record
    Visit: TShellProjectFindingsVisit;
    Ready: TShellProjectFindingsReady;
    /// <summary>Projektdatei, mit der eine Datei geprüft wird; '' ohne.</summary>
    ProjectOf: TShellProjectFindingsPath;
    /// <summary>Cache-Datei im Ordner eines Index-Caches.</summary>
    FileBeside: TShellProjectFindingsPath;
    /// <summary>Arbeitsbereiche des Sprachservers, gelesen unter ihrer Sperre.</summary>
    class function OfRegistry(AWorkspaces: TShellWorkspaceRegistry): TShellProjectFindingsSource; static;
    /// <summary>Arbeitsbereiche des MCP-Modus.</summary>
    class function OfGroup(AGroup: TCoreWorkspaceGroup): TShellProjectFindingsSource; static;
  end;

  /// <summary>Was der Befund-Cache der Projektprüfung von der Komposition braucht.</summary>
  TShellProjectFindingsServices = record
    Logger: ILogger;
    Source: TShellProjectFindingsSource;
    Index: TShellProjectFindingsIndexFunc;
    /// <summary>Kurztext zu den Typen der IDE; nil = ohne IDE.</summary>
    IdeTypesKey: TProjectFindingsText;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TLinterTextReader;
  end;

  /// <summary>Erzeugt den Befund-Cache der Projektprüfung.</summary>
  TShellProjectFindings = class
  public
    /// <summary>Befund-Cache über AServices; gilt, solange deren Arbeitsbereiche leben.</summary>
    class function NewStore(const AServices: TShellProjectFindingsServices): IProjectFindingsCache; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Hash,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache,
  Shell.Composition.Rules,
  Core.FindingsCache,
  Core.FindingsCache.Stamps,
  Core.Workspace;

/// <summary>Angaben aller Arbeitsbereiche.</summary>
function PartsOf(const ASource: TShellProjectFindingsSource): TArray<TCoreFindingsWorkspace>;
var
  mParts: TArray<TCoreFindingsWorkspace>;
begin
  mParts := nil;
  ASource.Visit(
    procedure(const AItems: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AItems do
      begin
        mParts := mParts + [TCoreFindingsWorkspace.OfWorkspace(mWorkspace)];
      end;
    end);
  Result := mParts;
end;

/// <summary>Kurztext zu Einstellungen und Projekten aller Arbeitsbereiche und den Typen der IDE; billig, weil er bei
/// jeder Datei entsteht.</summary>
function SettingsText(const AServices: TShellProjectFindingsServices): string;
var
  mText: string;
begin
  mText := '';
  AServices.Source.Visit(
    procedure(const AItems: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AItems do
      begin
        mText := mText + '|' + mWorkspace.Root + '|' + mWorkspace.State.ProjectFileName + '|' +
          mWorkspace.Configuration.SettingsKey;
      end;
    end);
  if Assigned(AServices.IdeTypesKey) then
  begin
    mText := mText + '|' + AServices.IdeTypesKey();
  end;
  Result := mText;
end;

/// <summary>Stand für TProjectFindingsHooks.Stamp.</summary>
function StampOf(const AServices: TShellProjectFindingsServices): string;
var
  mIndex: ISymbolIndex;
begin
  Result := '';
  mIndex := AServices.Index();
  if (mIndex <> nil) and AServices.Source.Ready() then
  begin
    Result := IntToStr(mIndex.Generation) + SettingsText(AServices);
  end;
end;

/// <summary>Stand für TProjectFindingsHooks.Fingerprint: Datei und Inhalt der Projekt-Units samt den Include-Dateien,
/// mit denen der Index sie gelesen hat.</summary>
function FingerprintOf(const AServices: TShellProjectFindingsServices): string;
var
  mIndex: ISymbolIndex;
  mUnit: TUnitIndex;
  mStamp: Int64;
  mLines: TStringList;
begin
  Result := '';
  mIndex := AServices.Index();
  if mIndex = nil then
  begin
    Exit;
  end;
  mLines := TStringList.Create;
  try
    for mUnit in mIndex.Units do
    begin
      if not mUnit.Library_ then
      begin
        mLines.Add(mUnit.FileName + '|' + mUnit.Hash);
        for mStamp in mUnit.IncludeStamps do
        begin
          mLines.Add(mUnit.FileName + '|' + IntToStr(mStamp));
        end;
      end;
    end;
    // Die Reihenfolge des Index ist nicht zugesichert.
    mLines.Sort;
    Result := THashSHA2.GetHashString(mLines.Text) + SettingsText(AServices);
  finally
    mLines.Free;
  end;
end;

/// <summary>Bricht den Aufbau beim Beenden mit EAbort ab.</summary>
function CheckpointOf(const ACancelled: TFunc<Boolean>): TProc;
begin
  Result :=
    procedure
    begin
      if ACancelled() then
      begin
        raise EAbort.Create('Server endet');
      end;
    end;
end;

/// <summary>Leser für die Schlüssel, der vor jeder Datei ACheckpoint ruft.</summary>
function CancellableReader(const AReader: TLinterTextReader; const ACheckpoint: TProc): TLinterTextReader;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      ACheckpoint();
      Result := AReader(AFileName, AText);
    end;
end;

/// <summary>Nimmt die Ordner aus AParts auf, Unterordner eines schon aufgenommenen nicht noch einmal.</summary>
procedure AddRoots(const AParts: TArray<TCoreFindingsWorkspace>; AInputs: TCoreFindingsInputs);
var
  mRoots: TStringList;
  mPart: TCoreFindingsWorkspace;
  mRoot, mLast: string;
begin
  mRoots := TStringList.Create;
  try
    mRoots.Sorted := True;
    mRoots.Duplicates := dupIgnore;
    for mPart in AParts do
    begin
      if mPart.Root <> '' then
      begin
        mRoots.Add(IncludeTrailingPathDelimiter(mPart.Root));
      end;
    end;
    mLast := '';
    for mRoot in mRoots do
    begin
      if (mLast = '') or not mRoot.StartsWith(mLast, True) then
      begin
        AInputs.AddFolder(mRoot);
        mLast := mRoot;
      end;
    end;
  finally
    mRoots.Free;
  end;
end;

/// <summary>Bildet den Stand über alle Arbeitsbereiche mit den Dateiständen AStamps; nil ohne Index.</summary>
function StateOf(const AServices: TShellProjectFindingsServices; const AStamps: ICoreContentStamps;
  const ACancelled: TFunc<Boolean>): ICoreFindingsState;
var
  mIndex: ISymbolIndex;
  mParts: TArray<TCoreFindingsWorkspace>;
  mPart: TCoreFindingsWorkspace;
  mNamespaces: TArray<string>;
  mCheckpoint: TProc;
  mInputs: TCoreFindingsInputs;
begin
  Result := nil;
  mIndex := AServices.Index();
  if mIndex = nil then
  begin
    Exit;
  end;
  mParts := PartsOf(AServices.Source);
  mNamespaces := nil;
  for mPart in mParts do
  begin
    mNamespaces := mNamespaces + mPart.Namespaces;
  end;
  mCheckpoint := CheckpointOf(ACancelled);
  mInputs := TCoreFindingsInputs.Create(mIndex.Units, mNamespaces, CancellableReader(AServices.ReadText, mCheckpoint),
    AStamps);
  try
    mInputs.Checkpoint := mCheckpoint;
    for mPart in mParts do
    begin
      mInputs.AddWorkspace(mPart);
    end;
    if Assigned(AServices.IdeTypesKey) then
    begin
      mInputs.AddRunLine('ideTypes', AServices.IdeTypesKey());
    end;
    AddRoots(mParts, mInputs);
    Result := mInputs.State;
  finally
    mInputs.Free;
  end;
end;

/// <summary>Cache-Datei neben dem Index-Cache des ersten Arbeitsbereichs mit einem; '' ohne oder bei ausgeschaltetem
/// check.cache.</summary>
function CacheFileOf(const ASource: TShellProjectFindingsSource; out AWrites: Boolean): string;
var
  mFile: string;
  mWrites: Boolean;
begin
  mFile := '';
  mWrites := False;
  ASource.Visit(
    procedure(const AItems: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AItems do
      begin
        if (mFile = '') and mWorkspace.Configuration.Settings.CheckFindingsCache then
        begin
          mFile := mWorkspace.Cache.Files.ProjectFile;
          mWrites := mWorkspace.Cache.Writes;
        end;
      end;
    end);
  AWrites := mWrites;
  Result := '';
  if mFile <> '' then
  begin
    Result := ASource.FileBeside(mFile);
  end;
end;

/// <summary>Bildet den Stand über AServices. Die Dateistände bleiben im Speicher und liegen neben der Cache-Datei: Nur
/// geänderte Dateien liest der nächste Aufbau. Aufrufe laufen nacheinander (TProjectFindingsCache).</summary>
function BuildOf(const AServices: TShellProjectFindingsServices): TProjectFindingsBuild;
var
  mServices: TShellProjectFindingsServices;
  mStamps: ICoreContentStamps;
  mStampsFile: string;
begin
  mServices := AServices;
  mStamps := nil;
  mStampsFile := '';
  Result :=
    function(const ACancelled: TFunc<Boolean>): ICoreFindingsState
    var
      mFile: string;
      mWrites: Boolean;
    begin
      mFile := CacheFileOf(mServices.Source, mWrites);
      if mFile <> '' then
      begin
        mFile := TCoreContentStamps.FileBeside(mFile);
      end;
      if (mStamps = nil) or (mFile <> mStampsFile) then
      begin
        mStamps := TCoreContentStamps.Create(mFile);
        mStampsFile := mFile;
      end;
      Result := StateOf(mServices, mStamps, ACancelled);
      if mWrites then
      begin
        // Scheitert es, liest der nächste Start die Dateien noch einmal.
        mStamps.Save(mFile);
      end;
    end;
end;

/// <summary>Projektdatei des Arbeitsbereichs, mit dem AFileName geprüft wird; '' ohne.</summary>
function ProjectIn(AWorkspaces: TShellWorkspaceRegistry; const AFileName: string): string;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := '';
  System.TMonitor.Enter(AWorkspaces.Lock);
  try
    mWorkspace := AWorkspaces.Pick(AFileName);
    if mWorkspace <> nil then
    begin
      Result := mWorkspace.State.ProjectFileName;
    end;
  finally
    System.TMonitor.Exit(AWorkspaces.Lock);
  end;
end;

{ TShellProjectFindingsSource }

class function TShellProjectFindingsSource.OfRegistry(AWorkspaces: TShellWorkspaceRegistry):
  TShellProjectFindingsSource;
begin
  Result := Default(TShellProjectFindingsSource);
  Result.Visit :=
    procedure(const AVisit: TShellWorkspacesProc)
    begin
      AWorkspaces.Visit(AVisit);
    end;
  Result.Ready :=
    function: Boolean
    var
      mReason: string;
    begin
      Result := AWorkspaces.RuleProjectsComplete(mReason);
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := ProjectIn(AWorkspaces, AFileName);
    end;
  Result.FileBeside :=
    function(const AFileName: string): string
    begin
      Result := TFindingsCache.ProjectFileBeside(AFileName);
    end;
end;

class function TShellProjectFindingsSource.OfGroup(AGroup: TCoreWorkspaceGroup): TShellProjectFindingsSource;
begin
  Result := Default(TShellProjectFindingsSource);
  Result.Visit :=
    procedure(const AVisit: TShellWorkspacesProc)
    begin
      AVisit(AGroup.Workspaces);
    end;
  Result.Ready :=
    function: Boolean
    var
      mReason: string;
    begin
      Result := AGroup.Ready(mReason);
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := AGroup.WorkspaceOf(AFileName).State.ProjectFileName;
    end;
  Result.FileBeside :=
    function(const AFileName: string): string
    begin
      Result := TFindingsCache.McpFileBeside(AFileName);
    end;
end;

{ TShellProjectFindings }

class function TShellProjectFindings.NewStore(const AServices: TShellProjectFindingsServices): IProjectFindingsCache;
var
  mServices: TShellProjectFindingsServices;
  mHooks: TProjectFindingsHooks;
begin
  mServices := AServices;
  mHooks := Default(TProjectFindingsHooks);
  mHooks.Stamp :=
    function: string
    begin
      Result := StampOf(mServices);
    end;
  mHooks.Fingerprint :=
    function: string
    begin
      Result := FingerprintOf(mServices);
    end;
  mHooks.Build := BuildOf(AServices);
  mHooks.CacheFile :=
    function(out AWrites: Boolean): string
    begin
      Result := CacheFileOf(mServices.Source, AWrites);
    end;
  mHooks.NameOf :=
    function(const AFileName: string): string
    begin
      Result := AFileName + '|' + mServices.Source.ProjectOf(AFileName);
    end;
  mHooks.ReachOf :=
    function(const ARuleId: string): TRuleReach
    begin
      Result := TShellRules.Selection.ReachOf(ARuleId);
    end;
  mHooks.Log :=
    procedure(const AMessage: string)
    begin
      mServices.Logger.Warning(AMessage);
    end;
  Result := TProjectFindingsCache.Create(mHooks);
end;

end.
