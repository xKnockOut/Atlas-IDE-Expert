/// <summary>Rückrufe des Befund-Caches für Läufe über das ganze Projekt aus Arbeitsbereichen, Index und Typen der
/// IDE.</summary>
/// <remarks>
/// Host-Rolle Core: Rückrufe für Adapters.Checks.ProjectFindings (#3957). Was die Befunde einer Datei außer Units und
/// Dateien der Ordner bestimmt, steht hier im Laufschlüssel: je Arbeitsbereich Einstellungen (Benutzer, Editor,
/// atlas.json), Projektdatei mit allen ausgewerteten Eigenschaften, Defines, Namespaces, Suchpfade, Delphi-Version und
/// Namenskonvention, dazu die Typen der IDE. Den fertigen Index verlangt schon der Regelkontext: Ohne ihn schweigen
/// Regeln.
/// Zwei Herkünfte der Arbeitsbereiche (TCoreProjectFindingsSource): das Register des Sprachservers für die
/// Projektprüfung und die Gruppe des MCP-Modus für get_diagnostics ohne Datei. Jede hat ihre eigene Cache-Datei, weil
/// sich ihre Laufschlüssel unterscheiden und eine die Einträge der anderen verwürfe.
/// Die Cache-Datei liegt neben dem Index-Cache des ersten Arbeitsbereichs, der einen hat; schreiben darf sie der
/// Prozess, der dessen Sperre hält. Unter der Sperre der Arbeitsbereiche nur sammeln, nie lesen oder rechnen.</remarks>
unit Core.ProjectFindings.Sources;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Index.Contract,
  Core.Linter.FindingsKeys,
  Core.ProjectFindings,
  Core.WorkspaceGroup,
  Core.Workspace.Visits,
  Core.Workspace.Registry;

type
  /// <summary>Index über alle Arbeitsbereiche; nil, solange es keinen gibt.</summary>
  TCoreProjectFindingsIndexFunc = reference to function: ISymbolIndex;

  /// <summary>Ruft AVisit mit allen Arbeitsbereichen auf.</summary>
  TCoreProjectFindingsVisit = reference to procedure(const AVisit: TCoreWorkspacesProc);
  /// <summary>True, wenn Projekte und Index für die Regeln fertig sind.</summary>
  TCoreProjectFindingsReady = reference to function: Boolean;
  /// <summary>Text zu einem Dateinamen.</summary>
  TCoreProjectFindingsPath = reference to function(const AFileName: string): string;

  /// <summary>Woher die Arbeitsbereiche eines Laufs kommen.</summary>
  TCoreProjectFindingsSource = record
    Visit: TCoreProjectFindingsVisit;
    Ready: TCoreProjectFindingsReady;
    /// <summary>Projektdatei, mit der eine Datei geprüft wird; '' ohne.</summary>
    ProjectOf: TCoreProjectFindingsPath;
    /// <summary>Cache-Datei im Ordner eines Index-Caches.</summary>
    FileBeside: TCoreProjectFindingsPath;
    /// <summary>Arbeitsbereiche des Sprachservers, gelesen unter ihrer Sperre.</summary>
    class function OfRegistry(AWorkspaces: TCoreWorkspaceRegistry): TCoreProjectFindingsSource; static;
    /// <summary>Arbeitsbereiche des MCP-Modus.</summary>
    class function OfGroup(AGroup: TCoreWorkspaceGroup): TCoreProjectFindingsSource; static;
  end;

  /// <summary>Was der Befund-Cache der Projektprüfung von der Komposition braucht.</summary>
  TCoreProjectFindingsServices = record
    Logger: ILogger;
    Source: TCoreProjectFindingsSource;
    Index: TCoreProjectFindingsIndexFunc;
    /// <summary>Kurztext zu den Typen der IDE; nil = ohne IDE.</summary>
    IdeTypesKey: TProjectFindingsText;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TLinterTextReader;
    /// <summary>Reichweite der Regeln; nil = jede Regel liest fremde Rümpfe.</summary>
    ReachOf: TRuleReachOf;
  end;

  /// <summary>Bildet die Rückrufe des Befund-Caches.</summary>
  TCoreProjectFindings = class
  public
    /// <summary>Rückrufe über AServices; sie gelten, solange deren Arbeitsbereiche leben.</summary>
    class function HooksOf(const AServices: TCoreProjectFindingsServices): TProjectFindingsHooks; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Hash,
  Atlas.Common.Checks.FindingsCache,
  Core.FindingsCache,
  Core.FindingsCache.Stamps,
  Core.Workspace;

/// <summary>Angaben aller Arbeitsbereiche.</summary>
function PartsOf(const ASource: TCoreProjectFindingsSource): TArray<TCoreFindingsWorkspace>;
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
function SettingsText(const AServices: TCoreProjectFindingsServices): string;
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
function StampOf(const AServices: TCoreProjectFindingsServices): string;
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
function FingerprintOf(const AServices: TCoreProjectFindingsServices): string;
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
function StateOf(const AServices: TCoreProjectFindingsServices; const AStamps: ICoreContentStamps;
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
function CacheFileOf(const ASource: TCoreProjectFindingsSource; out AWrites: Boolean): string;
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
function BuildOf(const AServices: TCoreProjectFindingsServices): TProjectFindingsBuild;
var
  mServices: TCoreProjectFindingsServices;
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
function ProjectIn(AWorkspaces: TCoreWorkspaceRegistry; const AFileName: string): string;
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

{ TCoreProjectFindingsSource }

class function TCoreProjectFindingsSource.OfRegistry(AWorkspaces: TCoreWorkspaceRegistry):
  TCoreProjectFindingsSource;
begin
  Result := Default(TCoreProjectFindingsSource);
  Result.Visit :=
    procedure(const AVisit: TCoreWorkspacesProc)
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

class function TCoreProjectFindingsSource.OfGroup(AGroup: TCoreWorkspaceGroup): TCoreProjectFindingsSource;
begin
  Result := Default(TCoreProjectFindingsSource);
  Result.Visit :=
    procedure(const AVisit: TCoreWorkspacesProc)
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

{ TCoreProjectFindings }

class function TCoreProjectFindings.HooksOf(const AServices: TCoreProjectFindingsServices): TProjectFindingsHooks;
var
  mServices: TCoreProjectFindingsServices;
begin
  mServices := AServices;
  Result := Default(TProjectFindingsHooks);
  Result.Stamp :=
    function: string
    begin
      Result := StampOf(mServices);
    end;
  Result.Fingerprint :=
    function: string
    begin
      Result := FingerprintOf(mServices);
    end;
  Result.Build := BuildOf(AServices);
  Result.CacheFile :=
    function(out AWrites: Boolean): string
    begin
      Result := CacheFileOf(mServices.Source, AWrites);
    end;
  Result.NameOf :=
    function(const AFileName: string): string
    begin
      Result := AFileName + '|' + mServices.Source.ProjectOf(AFileName);
    end;
  Result.ReachOf := AServices.ReachOf;
  Result.Log :=
    procedure(const AMessage: string)
    begin
      mServices.Logger.Warning(AMessage);
    end;
end;

end.
