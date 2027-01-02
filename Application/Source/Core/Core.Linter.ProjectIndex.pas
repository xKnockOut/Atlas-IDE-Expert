/// <summary>Index der Dateien eines Ziels für --doc-coverage, --doc-serve und --export-scip.</summary>
/// <remarks>
/// Host-Rolle Core: Index der Dateien eines Ziels (Package, Projektgruppe, Ordner oder Unit) für --doc-coverage
/// (#2428) und --doc-serve (#2429). Der Index der Gruppe wie bei --check und --query, sonst (ohne Projekt) ein eigener
/// aus den Dateien. Refresh gleicht ihn mit den Dateien ab (Zeitstempel wie im MCP-Modus, #48). TargetUnits nimmt
/// Dateien des Ziels, die in keinem Projekt der Gruppe stehen (etwa nur für den Linux-Server übersetzte Units), aus
/// einem eigenen Index dazu (#4023). IndexReady, IncludeTargetUnits, UnitChoice und NewResolver dienen --export-scip
/// (#3959): Dort sollen auch Units ohne Projekt aufeinander verweisen.</remarks>
unit Core.Linter.ProjectIndex;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SameNamedUnits,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Core.CommandLine,
  Core.WorkspaceGroup,
  Core.Linter.Host,
  Core.Linter.Settings,
  Atlas.Common.Documents.Contract;

type
  TLinterProjectIndex = class
  private
    FGroup: TCoreWorkspaceGroup;
    FIndex: ISymbolIndex;
    FFiles: TArray<string>;
    FRoot: string;
    FSources: TPascalSourceFunc;
    FFileSystem: IIndexFileSystem;
    /// <summary>Vorgabe-Codepage je Ordner (TCoreLinterHost.Encodings).</summary>
    FEncodings: IFileEncodings;
    /// <summary>Stände der Dateien beim Aufbau des eigenen Index (ohne Gruppe).</summary>
    FStamps: TArray<Int64>;
    /// <summary>Gleichnamige Units des Ziels und der Projekte; nil vor IncludeTargetUnits.</summary>
    FSameNamed: TSameNamedUnits;
    /// <summary>Füllt FFiles, FRoot und FSources zum Ziel ATarget mit ASettings; AVersions: installierte
    /// Delphi-Versionen.</summary>
    procedure CollectFiles(const ATarget: string; const ASettings: TServerSettings;
      const AVersions: TFunc<TArray<string>>);
    /// <summary>Wie CollectFiles für die Projektgruppe AGroupFile: die Dateien ihrer Projekte, jede einmal, statt der
    /// Gruppendatei.</summary>
    procedure CollectGroup(const AGroupFile: string; const ASettings: TServerSettings;
      const AVersions: TFunc<TArray<string>>);
    /// <summary>Änderungsstempel der eigenen Dateien; -1 für eine fehlende.</summary>
    function Stamps: TArray<Int64>;
    /// <summary>True, wenn sich eine der eigenen Dateien seit dem Aufbau geändert hat.</summary>
    function OwnIndexChanged: Boolean;
    /// <summary>Dateien des Ziels, die keine der Units AKnown ist.</summary>
    function MissingFiles(const AKnown: TArray<TUnitIndex>): TArray<string>;
    /// <summary>Nimmt die Dateien AFiles in den Index der Gruppe auf. Was die Projekte bisher unter ihren Unit-Namen
    /// fanden, merkt sich FSameNamed.</summary>
    procedure AddToGroup(const AFiles: TArray<string>);
    /// <summary>Nummern der Projekte der Gruppe, zu denen AFileName gehört.</summary>
    function ProjectsOf(const AFileName: string): TArray<Integer>;
  public
    /// <summary>Lädt den Index zu ATarget mit ASettings; wartet, bis er steht.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
      const ASettings: TServerSettings; const AHost: TCoreLinterHost);
    destructor Destroy; override;
    /// <summary>Übernimmt geänderte, neue und gelöschte Dateien des Ziels in den Index; True, wenn es welche gab.
    /// </summary>
    function Refresh: Boolean;
    /// <summary>Symbolindex des Ziels.</summary>
    property Index: ISymbolIndex read FIndex;
    /// <summary>Ist der Index fertig? Ohne Projekt immer; mit Projekt, wenn alle Arbeitsbereiche ihn gebaut haben
    /// (der Aufbau wartet höchstens TLinterIndex.cTimeoutMs).</summary>
    function IndexReady: Boolean;
    /// <summary>Nimmt die Units des Ziels, die in keinem Projekt der Gruppe stehen, in Index auf, damit auch
    /// Verweise auf sie auflösen, und unterscheidet gleichnamige Units (UnitChoice). Verändert den Index der Gruppe:
    /// nur für Läufe, die ihn danach für nichts anderes brauchen, einmal und vor NewResolver.</summary>
    procedure IncludeTargetUnits;
    /// <summary>Wahl unter gleichnamigen Units des Ziels und der Projekte; nil vor IncludeTargetUnits und ohne solche. Gilt, solange
    /// das Objekt lebt.</summary>
    function UnitChoice: TUnitChoiceFunc;
    /// <summary>Namensauflösung über Index, Nachladen von Bibliotheks-Units, Namensräume des Projekts und UnitChoice;
    /// gehört dem Aufrufer.</summary>
    function NewResolver: TNameResolver;
    /// <summary>Units der Dateien des Ziels (keine Bibliotheken): aus dem Index, die ihm unbekannten aus einem
    /// eigenen Index nur dieser Dateien (#4023).</summary>
    function TargetUnits: TArray<TUnitIndex>;
    /// <summary>Text von AFileName in seiner Kodierung; False, wenn er nicht lesbar ist.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Dateien des Ziels.</summary>
    property Files: TArray<string> read FFiles;
    /// <summary>Ordner, zu dem Pfade relativ ausgegeben werden.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.Index.Freshness,
  Atlas.Common.Projects.GroupOrder,
  Core.Workspace,
  Core.Linter.Files,
  Core.Linter.Index;

constructor TLinterProjectIndex.Create(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const ASettings: TServerSettings; const AHost: TCoreLinterHost);
var
  mOptions: TCommandLineOptions;
  mTimings: TCheckTimings;
begin
  inherited Create;
  FFileSystem := AHost.IndexFileSystem();
  FEncodings := AHost.Encodings;
  CollectFiles(ATarget.Target, ASettings, AHost.InstalledVersions);
  // Der Index des Projekts wie bei --check: Ziel .dproj wählt das Projekt der Gruppe.
  mOptions := AOptions;
  mOptions.CheckTarget := ATarget.Target;
  mTimings := Default(TCheckTimings);
  FGroup := TLinterIndex.Load(mOptions, ATarget.ConfigRoot, mTimings, nil, AHost);
  if Length(FGroup.AllFiles) > 0 then
  begin
    FIndex := FGroup.Index;
  end
  else
  begin
    TLinterIndex.Release(FGroup);
    FGroup := nil;
    FStamps := Stamps;
    FIndex := TLinterFiles.IndexOf(FFiles, FSources, FEncodings);
  end;
end;

procedure TLinterProjectIndex.CollectFiles(const ATarget: string; const ASettings: TServerSettings;
  const AVersions: TFunc<TArray<string>>);
begin
  if SameText(ExtractFileExt(ATarget), '.groupproj') then
  begin
    CollectGroup(TPath.GetFullPath(ATarget), ASettings, AVersions);
  end
  else
  begin
    FFiles := TLinterFiles.Collect(ATarget, ASettings, AVersions, FEncodings, FRoot, FSources);
  end;
end;

procedure TLinterProjectIndex.CollectGroup(const AGroupFile: string; const ASettings: TServerSettings;
  const AVersions: TFunc<TArray<string>>);
var
  mText, mFile, mRoot: string;
  mMember: TGroupMember;
  mSources: TPascalSourceFunc;
  mKnown: TDictionary<string, Boolean>;
  mStamp: Int64;
begin
  FRoot := ExtractFileDir(AGroupFile);
  FFiles := nil;
  FSources := TLinterFiles.DiskSourcesOf(nil, nil, FEncodings);
  if not ReadText(AGroupFile, mText) then
  begin
    Exit;
  end;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mMember in TGroupOrder.Read(AGroupFile, mText) do
    begin
      if FFileSystem.FileStamp(mMember.FileName, mStamp) then
      begin
        for mFile in TLinterFiles.Collect(mMember.FileName, ASettings, AVersions, FEncodings, mRoot, mSources) do
        begin
          if mKnown.TryAdd(TPathKeys.KeyOf(mFile), True) then
          begin
            FFiles := FFiles + [mFile];
          end;
        end;
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

function TLinterProjectIndex.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TLinterFiles.ReadText(AFileName, FEncodings, AText);
end;

function TLinterProjectIndex.Stamps: TArray<Int64>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(FFiles));
  for mIndex := 0 to High(FFiles) do
  begin
    if not FFileSystem.FileStamp(FFiles[mIndex], Result[mIndex]) then
    begin
      Result[mIndex] := -1;
    end;
  end;
end;

function TLinterProjectIndex.OwnIndexChanged: Boolean;
var
  mStamps: TArray<Int64>;
  mIndex: Integer;
begin
  mStamps := Stamps;
  Result := False;
  for mIndex := 0 to High(mStamps) do
  begin
    Result := Result or (mStamps[mIndex] <> FStamps[mIndex]);
  end;
  if Result then
  begin
    FStamps := mStamps;
    FIndex := TLinterFiles.IndexOf(FFiles, FSources, FEncodings);
  end;
end;

function TLinterProjectIndex.MissingFiles(const AKnown: TArray<TUnitIndex>): TArray<string>;
var
  mKnown: TDictionary<string, Boolean>;
  mUnit: TUnitIndex;
  mFile: string;
begin
  Result := nil;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mUnit in AKnown do
    begin
      mKnown.AddOrSetValue(TPathKeys.KeyOf(mUnit.FileName), True);
    end;
    for mFile in FFiles do
    begin
      if not mKnown.ContainsKey(TPathKeys.KeyOf(mFile)) then
      begin
        Result := Result + [mFile];
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

function TLinterProjectIndex.TargetUnits: TArray<TUnitIndex>;
var
  mMissing: TArray<string>;
begin
  Result := TDocCoverage.Select(FIndex.Units, '', FFiles);
  if FGroup = nil then
  begin
    // Der eigene Index enthält ohnehin alle Dateien des Ziels.
    Exit;
  end;
  mMissing := MissingFiles(Result);
  if mMissing <> nil then
  begin
    Result := Result + TDocCoverage.Select(TLinterFiles.IndexOf(mMissing, FSources, FEncodings).Units, '', mMissing);
  end;
end;

procedure TLinterProjectIndex.AddToGroup(const AFiles: TArray<string>);
var
  mOwn: ISymbolIndex;
  mResolver: TNameResolver;
  mUnit, mFound: TUnitIndex;
begin
  mOwn := TLinterFiles.IndexOf(AFiles, FSources, FEncodings);
  mResolver := NewResolver;
  try
    // Erst alle fragen, dann aufnehmen: Eine Unit des Ziels verdeckt im Index eine gleichnamige des Suchpfads.
    for mUnit in mOwn.Units do
    begin
      if mResolver.FindUnit(mUnit.UnitName, mFound) and SameText(mFound.UnitName, mUnit.UnitName) and
        mFound.Library_ and not TPathKeys.Same(mFound.FileName, mUnit.FileName) then
      begin
        FSameNamed.AddLibrary(mUnit.UnitName, mFound.FileName);
      end;
    end;
  finally
    mResolver.Free;
  end;
  for mUnit in mOwn.Units do
  begin
    FIndex.AddUnit(mUnit);
  end;
end;

procedure TLinterProjectIndex.IncludeTargetUnits;
var
  mUnit: TUnitIndex;
  mMissing: TArray<string>;
begin
  FreeAndNil(FSameNamed);
  FSameNamed := TSameNamedUnits.Create(ProjectsOf);
  mMissing := MissingFiles(TDocCoverage.Select(FIndex.Units, '', FFiles));
  if (FGroup <> nil) and (mMissing <> nil) then
  begin
    AddToGroup(mMissing);
  end;
  for mUnit in FIndex.Units do
  begin
    if not mUnit.Library_ then
    begin
      FSameNamed.Add(mUnit.UnitName, mUnit.FileName);
    end;
  end;
end;

function TLinterProjectIndex.ProjectsOf(const AFileName: string): TArray<Integer>;
var
  mWorkspaces: TArray<TCoreWorkspace>;
  mIndex: Integer;
begin
  Result := nil;
  if FGroup = nil then
  begin
    Exit;
  end;
  mWorkspaces := FGroup.Workspaces;
  for mIndex := 0 to High(mWorkspaces) do
  begin
    if mWorkspaces[mIndex].State.ContainsFile(AFileName) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TLinterProjectIndex.UnitChoice: TUnitChoiceFunc;
begin
  Result := nil;
  if FSameNamed <> nil then
  begin
    Result := FSameNamed.Choice();
  end;
end;

destructor TLinterProjectIndex.Destroy;
begin
  FSameNamed.Free;
  FIndex := nil;
  TLinterIndex.Release(FGroup);
  inherited;
end;

function TLinterProjectIndex.IndexReady: Boolean;
begin
  Result := (FGroup = nil) or FGroup.WaitForIndex(0);
end;

function TLinterProjectIndex.NewResolver: TNameResolver;
begin
  if FGroup = nil then
  begin
    Result := TNameResolver.Create(FIndex);
  end
  else
  begin
    Result := TNameResolver.Create(FIndex, FGroup.UnitLoader());
    Result.Namespaces := FGroup.Main.State.Namespaces;
  end;
  Result.UnitChoice := UnitChoice();
end;

function TLinterProjectIndex.Refresh: Boolean;
var
  mChanges: TArray<TFileChange>;
begin
  if FGroup = nil then
  begin
    Exit(OwnIndexChanged);
  end;
  mChanges := TIndexFreshness.Changes(FIndex, FFileSystem, FFiles);
  Result := Length(mChanges) > 0;
  if not Result then
  begin
    Exit;
  end;
  FGroup.ApplyChanges(mChanges);
end;

end.
