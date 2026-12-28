/// <summary>Laufzeitdateien eines Projekts für den Serverbefehl atlas.server.runtimeFiles.</summary>
/// <remarks>
/// Host-Rolle Core: Laufzeitdateien eines Projekts (#573) für das Plugin (Serverbefehl atlas.server.runtimeFiles).
/// Bildet die Stückliste des Projekts im Speicher (TCoreSbom mit DryRun: uses-Hülle, DLL-Deklarationen,
/// Laufzeit-Packages), ergänzt die Begleitdateien bekannter Units (Tabelle und atlas-runtimefiles.json) und sucht
/// jede Datei wie Windows auf diesem Rechner (Programmordner, System, PATH, Delphi-Installation). Der Host liefert
/// den Dateizugriff und die Suchordner (System, PATH); Core erzeugt sie nicht selbst (docs/Architektur.md,
/// „Importregeln“).</remarks>
unit Core.RuntimeFiles;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.RuntimeFiles.Contract,
  Core.Sbom;

type
  TCoreRuntimeFilesHost = record
    Sbom: TCoreSbomHost;
    /// <summary>Systemordner und PATH für die Plattform (Win32, Win64) des Programms; nil = keine.</summary>
    Search: TFunc<string, TRuntimeSearch>;
  end;

  TCoreRuntimeFilesRequest = record
    /// <summary>.dproj, .groupproj oder Ordner wie bei der Stückliste.</summary>
    Target: string;
    /// <summary>Konfiguration; '' = Release.</summary>
    Config: string;
    /// <summary>Plattform; '' = Win32.</summary>
    Platform: string;
  end;

  TCoreRuntimeFilesEntry = record
    ProjectFile: string;
    Config: string;
    Platform: string;
    /// <summary>Ordner der exe (Ausgabeordner).</summary>
    ExeFolder: string;
    Items: TArray<TRuntimeReportItem>;
    /// <summary>Meldung zu einer unlesbaren Ergänzungsdatei atlas-runtimefiles.json; '' ohne.</summary>
    TableError: string;
  end;

  TCoreRuntimeFiles = class
  public
    /// <summary>Laufzeitdateien je Projekt; False mit Grund in AError wie bei TCoreSbom.Run.</summary>
    class function Run(const ARequest: TCoreRuntimeFilesRequest; const ASettings: TServerSettings;
      const AHost: TCoreRuntimeFilesHost; out AEntries: TArray<TCoreRuntimeFilesEntry>; out AError: string): Boolean;
      static;
    /// <summary>Antwort des Serverbefehls: {"entries": [{project, config, platform, exeFolder, tableError, files:
    /// [{name, kind, reason, file, location, version, supplier, sha256, canCopy}]}]}.</summary>
    class function ToJson(const AEntries: TArray<TCoreRuntimeFilesEntry>): string; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.Companions,
  Atlas.Common.RuntimeFiles.Report,
  Atlas.Common.Sbom.Contract;

const
  cWin64 = 'Win64';

/// <summary>Laufzeit-Packages und -Bibliotheken der Stückliste als Laufzeitdateien.</summary>
function FilesOf(const ADocument: TSbomDocument): TArray<TRuntimeFile>;
var
  mComponent: TSbomComponent;
  mFile: TRuntimeFile;
begin
  Result := nil;
  for mComponent in ADocument.Components do
  begin
    if not (mComponent.Kind in [TSbomComponentKind.RuntimePackage, TSbomComponentKind.RuntimeLibrary]) then
    begin
      Continue;
    end;
    mFile := Default(TRuntimeFile);
    mFile.Name := mComponent.Name;
    mFile.Kind := TRuntimeFileKind.Library_;
    if mComponent.Kind = TSbomComponentKind.RuntimePackage then
    begin
      mFile.Kind := TRuntimeFileKind.Package;
    end;
    mFile.Reason := mComponent.Reason;
    mFile.FileName := mComponent.FileName;
    mFile.Version := mComponent.Version;
    mFile.Supplier := mComponent.Supplier;
    mFile.Sha256 := mComponent.Sha256;
    Result := Result + [mFile];
  end;
end;

function UnitNamesOf(const ADocument: TSbomDocument): TArray<string>;
var
  mUnit: TSbomUnit;
begin
  Result := nil;
  for mUnit in ADocument.Units do
  begin
    Result := Result + [mUnit.Name];
  end;
end;

/// <summary>Tabelle der Begleitdateien: die Ergänzungsdatei des Projekts, dann die mitgelieferte; AError nennt eine
/// unlesbare Ergänzungsdatei (dann gilt nur die mitgelieferte).</summary>
function CompanionTable(const AFiles: ISbomFiles; const AProjectFile: string; out AError: string):
  TArray<TRuntimeCompanion>;
var
  mText: string;
  mOwn: TArray<TRuntimeCompanion>;
begin
  AError := '';
  Result := TRuntimeCompanions.Builtin;
  if AFiles.ReadText(TProjectPaths.Combine(TProjectPaths.DirectoryOf(AProjectFile),
    TRuntimeCompanions.cExtensionFile), mText) then
  begin
    if TRuntimeCompanions.Parse(mText, mOwn, AError) then
    begin
      Result := mOwn + Result;
    end;
  end;
end;

/// <summary>Suchordner: die des Hosts (System, PATH) mit Programmordner und Ordnern der Installation.</summary>
function SearchOf(const AHost: TCoreRuntimeFilesHost; const AEntry: TCoreRuntimeFilesEntry;
  const ABdsRoot: string): TRuntimeSearch;
begin
  Result := Default(TRuntimeSearch);
  if Assigned(AHost.Search) then
  begin
    Result := AHost.Search(AEntry.Platform);
  end;
  Result.ProgramFolder := AEntry.ExeFolder;
  Result.InstallationRoot := ABdsRoot;
  if ABdsRoot <> '' then
  begin
    if SameText(AEntry.Platform, cWin64) then
    begin
      Result.InstallationFolders := [TProjectPaths.Combine(ABdsRoot, 'bin64')];
    end
    else
    begin
      Result.InstallationFolders := [TProjectPaths.Combine(ABdsRoot, 'bin')];
    end;
  end;
end;

function EntryOf(const ASbom: TCoreSbomEntry; const AHost: TCoreRuntimeFilesHost): TCoreRuntimeFilesEntry;
var
  mFiles: ISbomFiles;
  mKnown: TArray<TRuntimeFile>;
begin
  Result := Default(TCoreRuntimeFilesEntry);
  Result.ProjectFile := ASbom.ProjectFile;
  Result.Config := ASbom.Document.Config;
  Result.Platform := ASbom.Document.Platform;
  Result.ExeFolder := TProjectPaths.DirectoryOf(ASbom.FileName);
  mFiles := AHost.Sbom.Files();
  mKnown := FilesOf(ASbom.Document) + TRuntimeCompanions.Find(UnitNamesOf(ASbom.Document), Result.Platform,
    CompanionTable(mFiles, ASbom.ProjectFile, Result.TableError));
  Result.Items := TRuntimeReport.Build(mFiles, mKnown, SearchOf(AHost, Result, ASbom.BdsRoot));
end;

const
  cLocations: array[TRuntimeLocation] of string = ('notFound', 'programFolder', 'systemFolder', 'searchPath',
    'installation');

function ItemJson(const AItem: TRuntimeReportItem): TJSONObject;
var
  mKind: string;
begin
  mKind := 'library';
  if AItem.Info.Kind = TRuntimeFileKind.Package then
  begin
    mKind := 'package';
  end;
  Result := TJSONObject.Create;
  Result.AddPair('name', AItem.Info.Name);
  Result.AddPair('kind', mKind);
  Result.AddPair('reason', AItem.Info.Reason);
  Result.AddPair('file', AItem.Info.FileName);
  Result.AddPair('location', cLocations[AItem.Location]);
  Result.AddPair('version', AItem.Info.Version);
  Result.AddPair('supplier', AItem.Info.Supplier);
  Result.AddPair('sha256', AItem.Info.Sha256);
  Result.AddPair('canCopy', TJSONBool.Create(AItem.CanCopy));
end;

function EntryJson(const AEntry: TCoreRuntimeFilesEntry): TJSONObject;
var
  mFiles: TJSONArray;
  mItem: TRuntimeReportItem;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AEntry.ProjectFile);
  Result.AddPair('config', AEntry.Config);
  Result.AddPair('platform', AEntry.Platform);
  Result.AddPair('exeFolder', AEntry.ExeFolder);
  Result.AddPair('tableError', AEntry.TableError);
  mFiles := TJSONArray.Create;
  Result.AddPair('files', mFiles);
  for mItem in AEntry.Items do
  begin
    mFiles.AddElement(ItemJson(mItem));
  end;
end;

{ TCoreRuntimeFiles }

class function TCoreRuntimeFiles.Run(const ARequest: TCoreRuntimeFilesRequest; const ASettings: TServerSettings;
  const AHost: TCoreRuntimeFilesHost; out AEntries: TArray<TCoreRuntimeFilesEntry>; out AError: string): Boolean;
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
  Result := TCoreSbom.Run(mSbomRequest, ASettings, AHost.Sbom, mSbom, AError);
  if not Result then
  begin
    Exit;
  end;
  for mEntry in mSbom do
  begin
    AEntries := AEntries + [EntryOf(mEntry, AHost)];
  end;
end;

class function TCoreRuntimeFiles.ToJson(const AEntries: TArray<TCoreRuntimeFilesEntry>): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mEntry: TCoreRuntimeFilesEntry;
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
