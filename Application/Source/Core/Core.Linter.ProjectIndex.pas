/// <summary>Index der Dateien eines Ziels für --doc-coverage und --doc-serve.</summary>
/// <remarks>
/// Host-Rolle Core: Index der Dateien eines Ziels (Package, Ordner oder Unit wie bei --check) für --doc-coverage
/// (#2428) und --doc-serve (#2429). Der Index der Gruppe wie bei --check und --query, sonst (ohne Projekt) ein eigener
/// aus den Dateien. Refresh gleicht ihn mit den Dateien ab (Zeitstempel wie im MCP-Modus, #48). TargetUnits nimmt
/// Dateien des Ziels, die in keinem Projekt der Gruppe stehen (etwa nur für den Linux-Server übersetzte Units), aus
/// einem eigenen Index dazu (#4023). IndexReady und NewResolver dienen --export-scip (#3959).</remarks>
unit Core.Linter.ProjectIndex;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Core.CommandLine,
  Core.WorkspaceGroup,
  Core.Linter.Host,
  Core.Linter.Settings;

type
  TLinterProjectIndex = class
  private
    FGroup: TCoreWorkspaceGroup;
    FIndex: ISymbolIndex;
    FFiles: TArray<string>;
    FRoot: string;
    FSources: TPascalSourceFunc;
    FFileSystem: IIndexFileSystem;
    /// <summary>Stände der Dateien beim Aufbau des eigenen Index (ohne Gruppe).</summary>
    FStamps: TArray<Int64>;
    /// <summary>Änderungsstempel der eigenen Dateien; -1 für eine fehlende.</summary>
    function Stamps: TArray<Int64>;
    /// <summary>True, wenn sich eine der eigenen Dateien seit dem Aufbau geändert hat.</summary>
    function OwnIndexChanged: Boolean;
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
    /// <summary>Namensauflösung über Index, Nachladen von Bibliotheks-Units und Namensräume des Projekts; gehört
    /// dem Aufrufer.</summary>
    function NewResolver: TNameResolver;
    /// <summary>Units der Dateien des Ziels (keine Bibliotheken): aus dem Index, die ihm unbekannten aus einem
    /// eigenen Index nur dieser Dateien (#4023).</summary>
    function TargetUnits: TArray<TUnitIndex>;
    /// <summary>Dateien des Ziels.</summary>
    property Files: TArray<string> read FFiles;
    /// <summary>Ordner, zu dem Pfade relativ ausgegeben werden.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.Index.Freshness,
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
  FFiles := TLinterFiles.Collect(ATarget.Target, ASettings, AHost.InstalledVersions, FRoot, FSources);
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
    FIndex := TLinterFiles.IndexOf(FFiles, FSources);
  end;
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
    FIndex := TLinterFiles.IndexOf(FFiles, FSources);
  end;
end;

/// <summary>Schlüssel einer Datei für den Vergleich: Schrägstriche angeglichen, Groß-/Kleinschreibung egal.
/// </summary>
function FileKey(const AFileName: string): string;
begin
  Result := AnsiUpperCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

function TLinterProjectIndex.TargetUnits: TArray<TUnitIndex>;
var
  mKnown: TDictionary<string, Boolean>;
  mUnit: TUnitIndex;
  mFile: string;
  mMissing: TArray<string>;
begin
  Result := TDocCoverage.Select(FIndex.Units, '', FFiles);
  if FGroup = nil then
  begin
    // Der eigene Index enthält ohnehin alle Dateien des Ziels.
    Exit;
  end;
  mMissing := nil;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mUnit in Result do
    begin
      mKnown.AddOrSetValue(FileKey(mUnit.FileName), True);
    end;
    for mFile in FFiles do
    begin
      if not mKnown.ContainsKey(FileKey(mFile)) then
      begin
        mMissing := mMissing + [mFile];
      end;
    end;
  finally
    mKnown.Free;
  end;
  if mMissing <> nil then
  begin
    Result := Result + TDocCoverage.Select(TLinterFiles.IndexOf(mMissing, FSources).Units, '', mMissing);
  end;
end;

destructor TLinterProjectIndex.Destroy;
begin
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
    Exit(TNameResolver.Create(FIndex));
  end;
  Result := TNameResolver.Create(FIndex, FGroup.UnitLoader());
  Result.Namespaces := FGroup.Main.State.Namespaces;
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
  // Wie im MCP-Modus: Die Projekte der Gruppe teilen den Index; der Hauptarbeitsbereich übernimmt die Änderungen.
  FGroup.Main.ApplyChanges(mChanges);
  FGroup.Invalidate;
end;

end.
