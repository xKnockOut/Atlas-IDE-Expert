unit Core.Linter.ProjectIndex;

// Host-Rolle Core: Index der Dateien eines Ziels (Package, Ordner oder Unit wie bei --check) für --doc-coverage
// (#2428) und --doc-serve (#2429). Der Index der Gruppe wie bei --check und --query, sonst (ohne Projekt) ein eigener
// aus den Dateien. Refresh gleicht ihn mit den Dateien ab (Zeitstempel wie im MCP-Modus, #48).

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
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
  public
    /// <summary>Lädt den Index zu ATarget mit ASettings; wartet, bis er steht.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
      const ASettings: TServerSettings; const AHost: TCoreLinterHost);
    destructor Destroy; override;
    /// <summary>Übernimmt geänderte, neue und gelöschte Dateien des Ziels in den Index; True, wenn es welche gab.
    /// </summary>
    function Refresh: Boolean;
    property Index: ISymbolIndex read FIndex;
    /// <summary>Dateien des Ziels.</summary>
    property Files: TArray<string> read FFiles;
    /// <summary>Ordner, zu dem Pfade relativ ausgegeben werden.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Index.Freshness,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Core.Linter.Files,
  Core.Linter.Index;

constructor TLinterProjectIndex.Create(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const ASettings: TServerSettings; const AHost: TCoreLinterHost);
var
  mOptions: TCommandLineOptions;
  mTimings: TCheckTimings;
begin
  inherited Create;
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
    FIndex := TLinterFiles.IndexOf(FFiles, FSources);
  end;
end;

destructor TLinterProjectIndex.Destroy;
begin
  FIndex := nil;
  TLinterIndex.Release(FGroup);
  inherited;
end;

function TLinterProjectIndex.Refresh: Boolean;
var
  mChanges: TArray<TFileChange>;
begin
  mChanges := TIndexFreshness.Changes(FIndex, TDiskIndexFileSystem.Create, FFiles);
  Result := Length(mChanges) > 0;
  if not Result then
  begin
    Exit;
  end;
  if FGroup = nil then
  begin
    FIndex := TLinterFiles.IndexOf(FFiles, FSources);
    Exit;
  end;
  // Wie im MCP-Modus: Die Projekte der Gruppe teilen den Index; der Hauptarbeitsbereich übernimmt die Änderungen.
  FGroup.Main.ApplyChanges(mChanges);
  FGroup.Invalidate;
end;

end.
