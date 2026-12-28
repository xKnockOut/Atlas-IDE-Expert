/// <summary>Größe der exe nach Units für den Serverbefehl atlas.server.exeSize.</summary>
/// <remarks>
/// Host-Rolle Core: Größe der exe nach Units (#559) für das Plugin (Serverbefehl atlas.server.exeSize). Bildet die
/// Stückliste des Projekts im Speicher (TCoreSbom mit DryRun: Units mit Herkunft, Pfad der Map-Datei), liest die
/// Segmentliste der detaillierten Map-Datei zeilenweise und macht daraus die Größen je Unit, gruppiert nach Herkunft
/// (Projekt, Bibliothek, Delphi-Installation). Der Host liefert den Dateizugriff; Core erzeugt ihn nicht selbst
/// (docs/Architektur.md, „Importregeln“).</remarks>
unit Core.ExeSize;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.ExeSize.Contract,
  Core.Sbom;

type
  TCoreExeSizeRequest = record
    /// <summary>.dproj, .groupproj oder Ordner wie bei der Stückliste.</summary>
    Target: string;
    /// <summary>Konfiguration; '' = Release.</summary>
    Config: string;
    /// <summary>Plattform; '' = Win32.</summary>
    Platform: string;
    /// <summary>Schwelle in Bytes für „klein“; unter 0 die Vorgabe (64).</summary>
    Threshold: Int64;
  end;

  TCoreExeSizeEntry = record
    ProjectFile: string;
    Config: string;
    Platform: string;
    MapState: TExeSizeMapState;
    /// <summary>Die Map ist älter als die Quellen: Sie beschreibt vielleicht einen früheren Stand.</summary>
    MapStale: Boolean;
    MapFile: string;
    Report: TExeSizeReport;
  end;

  TCoreExeSize = class
  public
    /// <summary>Größen je Projekt; False mit Grund in AError wie bei TCoreSbom.Run. Fehlt die Map-Datei oder ist sie
    /// nicht detailliert, ist das kein Fehler: MapState sagt es.</summary>
    class function Run(const ARequest: TCoreExeSizeRequest; const ASettings: TServerSettings;
      const AHost: TCoreSbomHost; out AEntries: TArray<TCoreExeSizeEntry>; out AError: string): Boolean; static;
    /// <summary>Antwort des Serverbefehls: {"entries": [{project, config, platform, state, stale, mapFile, total,
    /// threshold, groups: [{origin, units, total}], units: [{name, code, data, bss, tls, total, origin, small,
    /// initOnly}]}]}.</summary>
    class function ToJson(const AEntries: TArray<TCoreExeSizeEntry>): string; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.ExeSize.Map,
  Atlas.Common.ExeSize.Report,
  Atlas.Common.Sbom.Contract;

const
  cOrigins: array[TExeSizeOrigin] of string = ('project', 'library', 'installation', 'unknown');
  cStates: array[TExeSizeMapState] of string = ('ok', 'noMap', 'notDetailed', 'unreadable');

type
  /// <summary>Herkunft und Quelldatei der Units der Stückliste, nach Namen in Kleinschreibung.</summary>
  TUnitIndex = class
  private
    FUnits: TDictionary<string, TSbomUnit>;
  public
    constructor Create(const ADocument: TSbomDocument);
    destructor Destroy; override;
    function OriginOf(const AName: string): TExeSizeOrigin;
    function SourceOf(const AName: string): string;
  end;

{ TUnitIndex }

constructor TUnitIndex.Create(const ADocument: TSbomDocument);
var
  mUnit: TSbomUnit;
begin
  inherited Create;
  FUnits := TDictionary<string, TSbomUnit>.Create;
  for mUnit in ADocument.Units do
  begin
    FUnits.AddOrSetValue(LowerCase(mUnit.Name), mUnit);
  end;
end;

destructor TUnitIndex.Destroy;
begin
  FUnits.Free;
  inherited Destroy;
end;

function TUnitIndex.OriginOf(const AName: string): TExeSizeOrigin;
var
  mUnit: TSbomUnit;
begin
  Result := TExeSizeOrigin.Unknown;
  if FUnits.TryGetValue(LowerCase(AName), mUnit) then
  begin
    case mUnit.Origin of
      TSbomUnitOrigin.Project, TSbomUnitOrigin.GroupProject: Result := TExeSizeOrigin.Project;
      TSbomUnitOrigin.Library_: Result := TExeSizeOrigin.Library_;
      TSbomUnitOrigin.Installation: Result := TExeSizeOrigin.Installation;
      TSbomUnitOrigin.Unknown: Result := TExeSizeOrigin.Unknown;
    end;
  end;
end;

function TUnitIndex.SourceOf(const AName: string): string;
var
  mUnit: TSbomUnit;
begin
  Result := '';
  if FUnits.TryGetValue(LowerCase(AName), mUnit) then
  begin
    Result := mUnit.FileName;
  end;
end;

/// <summary>Hat der Quelltext eine Zeile, die mit initialization beginnt?</summary>
function HasInitialization(const AFiles: ISbomFiles; const AFileName: string): Boolean;
var
  mFound: Boolean;
begin
  mFound := False;
  Result := (AFileName <> '') and AFiles.ReadLines(AFileName,
    function(const ALine: string): Boolean
    begin
      mFound := mFound or SameText(Trim(ALine), 'initialization');
      Result := not mFound;
    end) and mFound;
end;

/// <summary>Liest die Segmentliste aus AMapFile; False, wenn die Datei sich nicht lesen lässt.</summary>
function ReadMap(const AFiles: ISbomFiles; const AMapFile: string; AMap: TExeSizeMap): Boolean;
begin
  Result := AFiles.ReadLines(AMapFile,
    function(const ALine: string): Boolean
    begin
      AMap.Add(ALine);
      Result := True;
    end);
end;

procedure FillReport(var AEntry: TCoreExeSizeEntry; AMap: TExeSizeMap; const AIndex: TUnitIndex;
  const AFiles: ISbomFiles; AThreshold: Int64);
begin
  AEntry.Report := TExeSizeReports.Build(AMap.Units, AThreshold,
    function(const AUnitName: string): TExeSizeOrigin
    begin
      Result := AIndex.OriginOf(AUnitName);
    end,
    function(const AUnitName: string): Boolean
    begin
      Result := HasInitialization(AFiles, AIndex.SourceOf(AUnitName));
    end);
end;

function EntryOf(const ASbom: TCoreSbomEntry; AThreshold: Int64; const AHost: TCoreSbomHost): TCoreExeSizeEntry;
var
  mFiles: ISbomFiles;
  mMap: TExeSizeMap;
  mIndex: TUnitIndex;
begin
  Result := Default(TCoreExeSizeEntry);
  Result.ProjectFile := ASbom.ProjectFile;
  Result.Config := ASbom.Document.Config;
  Result.Platform := ASbom.Document.Platform;
  Result.MapFile := ASbom.Document.MapFile;
  Result.MapStale := ASbom.Document.MapState = TSbomMapState.Stale;
  Result.MapState := TExeSizeMapState.NoMap;
  Result.Report := TExeSizeReports.Build(nil, AThreshold, nil, nil);
  if (Result.MapFile = '') or (ASbom.Document.MapState = TSbomMapState.NotFound) then
  begin
    Exit;
  end;
  mFiles := AHost.Files();
  mMap := TExeSizeMap.Create;
  try
    mIndex := TUnitIndex.Create(ASbom.Document);
    try
      if not ReadMap(mFiles, Result.MapFile, mMap) then
      begin
        Result.MapState := TExeSizeMapState.Unreadable;
      end
      else if not mMap.Detailed then
      begin
        Result.MapState := TExeSizeMapState.NotDetailed;
      end
      else
      begin
        Result.MapState := TExeSizeMapState.Ok;
        FillReport(Result, mMap, mIndex, mFiles, AThreshold);
      end;
    finally
      mIndex.Free;
    end;
  finally
    mMap.Free;
  end;
end;

function UnitJson(const AUnit: TExeSizeUnit): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AUnit.Name);
  Result.AddPair('code', TJSONNumber.Create(AUnit.Code));
  Result.AddPair('data', TJSONNumber.Create(AUnit.Data));
  Result.AddPair('bss', TJSONNumber.Create(AUnit.Bss));
  Result.AddPair('tls', TJSONNumber.Create(AUnit.Tls));
  Result.AddPair('total', TJSONNumber.Create(AUnit.Total));
  Result.AddPair('origin', cOrigins[AUnit.Origin]);
  Result.AddPair('small', TJSONBool.Create(AUnit.Small));
  Result.AddPair('initOnly', TJSONBool.Create(AUnit.InitOnly));
end;

function GroupJson(const AGroup: TExeSizeGroup): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('origin', cOrigins[AGroup.Origin]);
  Result.AddPair('units', TJSONNumber.Create(AGroup.Units));
  Result.AddPair('total', TJSONNumber.Create(AGroup.Total));
end;

function EntryJson(const AEntry: TCoreExeSizeEntry): TJSONObject;
var
  mGroups, mUnits: TJSONArray;
  mGroup: TExeSizeGroup;
  mUnit: TExeSizeUnit;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AEntry.ProjectFile);
  Result.AddPair('config', AEntry.Config);
  Result.AddPair('platform', AEntry.Platform);
  Result.AddPair('state', cStates[AEntry.MapState]);
  Result.AddPair('stale', TJSONBool.Create(AEntry.MapStale));
  Result.AddPair('mapFile', AEntry.MapFile);
  Result.AddPair('total', TJSONNumber.Create(AEntry.Report.Total));
  Result.AddPair('threshold', TJSONNumber.Create(AEntry.Report.Threshold));
  mGroups := TJSONArray.Create;
  Result.AddPair('groups', mGroups);
  for mGroup in AEntry.Report.Groups do
  begin
    mGroups.AddElement(GroupJson(mGroup));
  end;
  mUnits := TJSONArray.Create;
  Result.AddPair('units', mUnits);
  for mUnit in AEntry.Report.Units do
  begin
    mUnits.AddElement(UnitJson(mUnit));
  end;
end;

{ TCoreExeSize }

class function TCoreExeSize.Run(const ARequest: TCoreExeSizeRequest; const ASettings: TServerSettings;
  const AHost: TCoreSbomHost; out AEntries: TArray<TCoreExeSizeEntry>; out AError: string): Boolean;
var
  mSbomRequest: TCoreSbomRequest;
  mSbom: TArray<TCoreSbomEntry>;
  mEntry: TCoreSbomEntry;
begin
  AEntries := nil;
  mSbomRequest := Default(TCoreSbomRequest);
  mSbomRequest.Target := ARequest.Target;
  mSbomRequest.Config := ARequest.Config;
  mSbomRequest.Platform := ARequest.Platform;
  mSbomRequest.Format := TSbomFormat.CycloneDx;
  mSbomRequest.DryRun := True;
  Result := TCoreSbom.Run(mSbomRequest, ASettings, AHost, mSbom, AError);
  if not Result then
  begin
    Exit;
  end;
  for mEntry in mSbom do
  begin
    AEntries := AEntries + [EntryOf(mEntry, ARequest.Threshold, AHost)];
  end;
end;

class function TCoreExeSize.ToJson(const AEntries: TArray<TCoreExeSizeEntry>): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mEntry: TCoreExeSizeEntry;
begin
  mRoot := TJSONObject.Create;
  try
    mList := TJSONArray.Create;
    mRoot.AddPair('entries', mList);
    for mEntry in AEntries do
    begin
      mList.AddElement(EntryJson(mEntry));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

end.
