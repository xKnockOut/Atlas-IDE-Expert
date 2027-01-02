/// <summary>Bildet die Komponenten der Stückliste (#3613) aus den Units der Hülle und den Laufzeitdateien:
/// Installation, Bibliothek, Projektgruppe, Datei.</summary>
/// <remarks>
/// Komponenten der Stückliste (#3613) aus den Units der Hülle und den Laufzeitdateien:
///
///   Installation   je Bibliotheksgruppe eine Komponente (Delphi RTL, VCL, FMX, FireDAC, Indy …), Lieferant
///                  Embarcadero, Version der Installation, Lizenz "Embarcadero EULA" (nur als Name); mitgelieferte
///                  Fremdbibliotheken (DUnitX, Indy, Skia4Delphi …) mit eigenem Lieferanten und eigener Lizenz (#3894)
///   Bibliothek     je Bibliothekswurzel eine Komponente (der oberste Ordner der Bibliothek)
///   Projektgruppe  je Package der Projektgruppe eine Komponente mit seiner Versionsinformation
///   Laufzeitdateien  Laufzeit-Packages und DLLs mit Dateiversion und SHA-256
///
/// Das eigene Projekt ist keine Komponente, sondern das Programm (metadata.component). Units, die der Linker laut
/// Map-Datei nicht eingebunden hat, zählen nicht. Die Reihenfolge ist fest: Installation, Bibliotheken,
/// Projektgruppe, Laufzeit-Packages, DLLs, je nach Namen sortiert.</remarks>
unit Atlas.Common.Sbom.Internals.Components;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.Sbom.Contract;

type
  TSbomComponents = class
  public const
    cSupplierInstallation = 'Embarcadero';
    cLicenseInstallation = 'Embarcadero EULA';
  public
    /// <summary>Version eines Projekts aus seinen Versionsinformationen (FileVersion aus VerInfo_Keys, sonst
    /// Major.Minor.Release.Build); '' ohne Versionsinformationen.</summary>
    class function VersionOf(const AProject: TProjectInfo): string; static;
    /// <summary>Kennung (bom-ref) aus Art und Name: kleingeschrieben, Sonderzeichen zu Bindestrichen.</summary>
    class function RefOf(const APrefix, AName: string): string; static;
    /// <summary>Name des letzten Ordners eines Pfads (C:\Komponenten\Spring4D → Spring4D).</summary>
    class function FolderName(const AFolder: string): string; static;
    /// <summary>Verwendungszweck der Komponente in den Wörtern, die CycloneDX (type) und SPDX (primaryPurpose)
    /// teilen: application, framework, file oder library.</summary>
    class function PurposeOf(AKind: TSbomComponentKind): string; static;
    /// <summary>Komponenten nach Fundort der Units in AUnits. ARequires sind die requires des Projekts: Packages
    /// der Projektgruppe und der Installation daraus kommen auch ohne Units dazu.</summary>
    class function FromUnits(const AUnits: TArray<TSbomUnit>; const AInputs: TSbomInputs;
      const ARequires: TArray<string>): TArray<TSbomComponent>; static;
    /// <summary>Komponenten der Laufzeitdateien AFiles (Laufzeit-Packages vor DLLs).</summary>
    class function FromRuntimeFiles(const AFiles: TArray<TRuntimeFile>): TArray<TSbomComponent>; static;
    /// <summary>Kennungen der Komponenten aus AComponents, die die Package-Namen ARequires meinen (Package der
    /// Projektgruppe nach Namen, Package der Installation nach seiner Gruppe); sortiert, ohne Doppelte.</summary>
    class function DependsOn(const ARequires: TArray<string>; const AComponents: TArray<TSbomComponent>):
      TArray<string>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Sbom.Internals.Bundled,
  Atlas.Common.Sbom.Internals.Details,
  Atlas.Common.Sbom.Internals.Groups;

const
  cVersionKeysName = 'VerInfo_Keys';

function IsOn(const AValue: string; ADefault: Boolean): Boolean;
var
  mValue: string;
begin
  mValue := LowerCase(Trim(AValue));
  Result := ADefault;
  if (mValue = 'true') or (mValue = '1') or (mValue = '2') then
  begin
    Result := True;
  end
  else if (mValue = 'false') or (mValue = '0') then
  begin
    Result := False;
  end;
end;

function KeyValue(const AKeys, AName: string): string;
var
  mPart: string;
  mEqual: Integer;
begin
  Result := '';
  for mPart in AKeys.Split([';']) do
  begin
    mEqual := Pos('=', mPart);
    if (mEqual > 0) and SameText(Trim(Copy(mPart, 1, mEqual - 1)), AName) then
    begin
      Exit(Trim(Copy(mPart, mEqual + 1, MaxInt)));
    end;
  end;
end;

function Part(const AProject: TProjectInfo; const AName, ADefault: string): string;
begin
  Result := Trim(TProjectPaths.PropertyOf(AProject, AName));
  if Result = '' then
  begin
    Result := ADefault;
  end;
end;

function FileNameOf(const AName: string): string;
var
  mIndex: Integer;
begin
  mIndex := LastDelimiter('\/', AName);
  Result := Copy(AName, mIndex + 1, MaxInt);
end;

function NewComponent(AKind: TSbomComponentKind; const AName: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := AKind;
  Result.Name := AName;
end;

procedure AddNote(var AComponent: TSbomComponent; const ANote: string);
begin
  AComponent.Notes := AComponent.Notes + [ANote];
end;

function InstallationComponent(const AGroup: string; const AInputs: TSbomInputs): TSbomComponent;
var
  mBundled: TSbomBundledLibrary;
begin
  Result := NewComponent(TSbomComponentKind.Installation, AGroup);
  Result.Group := AGroup;
  Result.Version := AInputs.BdsVersion;
  Result.Supplier := TSbomComponents.cSupplierInstallation;
  Result.LicenseName := TSbomComponents.cLicenseInstallation;
  if TSbomBundled.Find(AGroup, mBundled) then
  begin
    Result.Supplier := mBundled.Supplier;
    Result.LicenseId := mBundled.License;
    Result.LicenseName := '';
  end;
  if Result.Version = '' then
  begin
    AddNote(Result, TSbomNotes.cVersionUnknown);
  end;
end;

function LibraryComponent(const ARoot: string): TSbomComponent;
begin
  Result := NewComponent(TSbomComponentKind.Library_, TSbomComponents.FolderName(ARoot));
  Result.Folder := ARoot;
  AddNote(Result, TSbomNotes.cVersionUnknown);
  AddNote(Result, TSbomNotes.cLicenseUnknown);
end;

function GroupComponent(const AName: string; const AInputs: TSbomInputs): TSbomComponent;
var
  mProject: TProjectInfo;
begin
  Result := NewComponent(TSbomComponentKind.GroupPackage, AName);
  for mProject in AInputs.GroupProjects do
  begin
    if SameText(TProjectPaths.BaseName(mProject.FileName), AName) then
    begin
      Result.Version := TSbomComponents.VersionOf(mProject);
    end;
  end;
  if Result.Version = '' then
  begin
    AddNote(Result, TSbomNotes.cVersionUnknown);
  end;
  AddNote(Result, TSbomNotes.cLicenseUnknown);
end;

procedure SortComponents(var AComponents: TArray<TSbomComponent>);
begin
  TArray.Sort<TSbomComponent>(AComponents, TComparer<TSbomComponent>.Construct(
    function(const ALeft, ARight: TSbomComponent): Integer
    begin
      Result := Ord(ALeft.Kind) - Ord(ARight.Kind);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Folder, ARight.Folder);
      end;
    end));
end;

/// <summary>Macht die Kennungen eindeutig: gleiche Namen bekommen -2, -3 …, übersprungen wird, was schon ein anderer
/// Name ergibt („Foo 2“).</summary>
procedure AssignRefs(var AComponents: TArray<TSbomComponent>);
var
  mUsed: TDictionary<string, Boolean>;
  mIndex, mCount: Integer;
  mPrefix, mBase, mRef: string;
begin
  mUsed := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(AComponents) do
    begin
      case AComponents[mIndex].Kind of
        TSbomComponentKind.Installation: mPrefix := 'install';
        TSbomComponentKind.Library_: mPrefix := 'lib';
        TSbomComponentKind.GroupPackage: mPrefix := 'package';
        TSbomComponentKind.RuntimePackage: mPrefix := 'bpl';
      else
        mPrefix := 'file';
      end;
      mBase := TSbomComponents.RefOf(mPrefix, AComponents[mIndex].Name);
      mRef := mBase;
      mCount := 1;
      while mUsed.ContainsKey(mRef) do
      begin
        Inc(mCount);
        mRef := mBase + '-' + IntToStr(mCount);
      end;
      mUsed.Add(mRef, True);
      AComponents[mIndex].Ref := mRef;
    end;
  finally
    mUsed.Free;
  end;
end;

{ TSbomComponents }

class function TSbomComponents.VersionOf(const AProject: TProjectInfo): string;
begin
  Result := '';
  if not IsOn(TProjectPaths.PropertyOf(AProject, 'VerInfo_IncludeVerInfo'), False) then
  begin
    Exit;
  end;
  Result := KeyValue(TProjectPaths.PropertyOf(AProject, cVersionKeysName), 'FileVersion');
  // $(…) setzt erst MSBuild ein; dann gelten die Einzelwerte.
  if (Result = '') or (Pos('$(', Result) > 0) then
  begin
    Result := Part(AProject, 'VerInfo_MajorVer', '1') + '.' + Part(AProject, 'VerInfo_MinorVer', '0') + '.' +
      Part(AProject, 'VerInfo_Release', '0') + '.' + Part(AProject, 'VerInfo_Build', '0');
  end;
end;

class function TSbomComponents.RefOf(const APrefix, AName: string): string;
var
  mChar: Char;
  mLast: Char;
begin
  Result := APrefix + '-';
  mLast := '-';
  for mChar in LowerCase(AName) do
  begin
    if CharInSet(mChar, ['a'..'z', '0'..'9']) then
    begin
      Result := Result + mChar;
      mLast := mChar;
    end
    else if mLast <> '-' then
    begin
      Result := Result + '-';
      mLast := '-';
    end;
  end;
  Result := Result.TrimRight(['-']);
end;

class function TSbomComponents.PurposeOf(AKind: TSbomComponentKind): string;
begin
  case AKind of
    TSbomComponentKind.Application: Result := 'application';
    TSbomComponentKind.Installation: Result := 'framework';
    TSbomComponentKind.RuntimePackage, TSbomComponentKind.RuntimeLibrary: Result := 'file';
  else
    Result := 'library';
  end;
end;

class function TSbomComponents.FolderName(const AFolder: string): string;
var
  mFolder: string;
begin
  mFolder := TProjectPaths.Normalize(AFolder);
  while (mFolder <> '') and CharInSet(mFolder[Length(mFolder)], ['\', '/']) do
  begin
    Delete(mFolder, Length(mFolder), 1);
  end;
  Result := FileNameOf(mFolder);
  if Result = '' then
  begin
    Result := mFolder;
  end;
end;

/// <summary>Die Komponente zu AKind und AName: Installation, Bibliothek oder Package der Projektgruppe.</summary>
function ComponentOfKind(AKind: TSbomComponentKind; const AName: string; const AInputs: TSbomInputs): TSbomComponent;
begin
  if AKind = TSbomComponentKind.Installation then
  begin
    Result := InstallationComponent(AName, AInputs);
  end
  else if AKind = TSbomComponentKind.Library_ then
  begin
    Result := LibraryComponent(AName);
  end
  else
  begin
    Result := GroupComponent(AName, AInputs);
  end;
end;

class function TSbomComponents.FromUnits(const AUnits: TArray<TSbomUnit>; const AInputs: TSbomInputs;
  const ARequires: TArray<string>): TArray<TSbomComponent>;
var
  mList: TList<TSbomComponent>;
  mIndex: TDictionary<string, Integer>;
  mUnit: TSbomUnit;
  mRequired: string;
  mComponent: TSbomComponent;

  procedure Count(const AKey: string; AKind: TSbomComponentKind; const AName: string; ACounted: Integer);
  var
    mPosition: Integer;
  begin
    if not mIndex.TryGetValue(AKey, mPosition) then
    begin
      mPosition := mList.Count;
      mIndex.Add(AKey, mPosition);
      mList.Add(ComponentOfKind(AKind, AName, AInputs));
    end;
    mComponent := mList[mPosition];
    Inc(mComponent.UnitCount, ACounted);
    mList[mPosition] := mComponent;
  end;

  procedure CountUnit(const AUnit: TSbomUnit);
  var
    mKey: string;
  begin
    if AUnit.Link = TSbomUnitLink.NotLinked then
    begin
      Exit;
    end;
    if AUnit.Origin = TSbomUnitOrigin.Installation then
    begin
      Count('i|' + LowerCase(AUnit.Group), TSbomComponentKind.Installation, AUnit.Group, 1);
    end
    else if AUnit.Origin = TSbomUnitOrigin.Library_ then
    begin
      mKey := AUnit.Root;
      if mKey = '' then
      begin
        mKey := TProjectPaths.DirectoryOf(AUnit.FileName);
      end;
      Count('l|' + TProjectPaths.KeyOf(mKey), TSbomComponentKind.Library_, mKey, 1);
    end
    else if AUnit.Origin = TSbomUnitOrigin.GroupProject then
    begin
      Count('g|' + LowerCase(AUnit.GroupProject), TSbomComponentKind.GroupPackage, AUnit.GroupProject, 1);
    end;
  end;

  procedure CountRequired(const ARequired: string);
  var
    mProject: TProjectInfo;
    mName, mGroup: string;
  begin
    for mProject in AInputs.GroupProjects do
    begin
      mName := TProjectPaths.BaseName(mProject.FileName);
      if SameText(mName, ARequired) then
      begin
        Count('g|' + LowerCase(ARequired), TSbomComponentKind.GroupPackage, mName, 0);
      end;
    end;
    mGroup := TSbomGroups.OfPackage(ARequired);
    if mGroup <> '' then
    begin
      Count('i|' + LowerCase(mGroup), TSbomComponentKind.Installation, mGroup, 0);
    end;
  end;

begin
  mList := TList<TSbomComponent>.Create;
  mIndex := TDictionary<string, Integer>.Create;
  try
    // System ist in jedem Programm gelinkt: Die RTL gehört immer dazu.
    Count('i|' + LowerCase(TSbomGroups.cRuntime), TSbomComponentKind.Installation, TSbomGroups.cRuntime, 0);
    for mUnit in AUnits do
    begin
      CountUnit(mUnit);
    end;
    for mRequired in ARequires do
    begin
      CountRequired(mRequired);
    end;
    Result := mList.ToArray;
  finally
    mIndex.Free;
    mList.Free;
  end;
  // Angaben vor dem Sortieren: Ein Eintrag aus atlas.json kann den Namen ändern.
  TSbomDetails.Apply(Result, AInputs);
  SortComponents(Result);
  AssignRefs(Result);
end;

class function TSbomComponents.FromRuntimeFiles(const AFiles: TArray<TRuntimeFile>): TArray<TSbomComponent>;
var
  mFile: TRuntimeFile;
  mComponent: TSbomComponent;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if mFile.Kind = TRuntimeFileKind.Package then
    begin
      mComponent := NewComponent(TSbomComponentKind.RuntimePackage, mFile.Name);
    end
    else
    begin
      mComponent := NewComponent(TSbomComponentKind.RuntimeLibrary, mFile.Name);
    end;
    mComponent.Version := mFile.Version;
    mComponent.Supplier := mFile.Supplier;
    mComponent.FileName := mFile.FileName;
    mComponent.Sha256 := mFile.Sha256;
    mComponent.Reason := mFile.Reason;
    mComponent.LoadedBy := mFile.LoadedBy;
    if mFile.FileName = '' then
    begin
      AddNote(mComponent, TSbomNotes.cFileNotFound);
    end
    else if mFile.Version = '' then
    begin
      AddNote(mComponent, TSbomNotes.cVersionUnknown);
    end;
    AddNote(mComponent, TSbomNotes.cLicenseUnknown);
    Result := Result + [mComponent];
  end;
  AssignRefs(Result);
end;

class function TSbomComponents.DependsOn(const ARequires: TArray<string>;
  const AComponents: TArray<TSbomComponent>): TArray<string>;
var
  mRequired, mGroup: string;
  mComponent: TSbomComponent;
  mRefs: TDictionary<string, Boolean>;
begin
  mRefs := TDictionary<string, Boolean>.Create;
  try
    for mRequired in ARequires do
    begin
      mGroup := TSbomGroups.OfPackage(mRequired);
      for mComponent in AComponents do
      begin
        if ((mComponent.Kind = TSbomComponentKind.GroupPackage) and SameText(mComponent.Name, mRequired)) or
          ((mComponent.Kind = TSbomComponentKind.Installation) and (mGroup <> '') and
          SameText(mComponent.Group, mGroup)) then
        begin
          mRefs.AddOrSetValue(mComponent.Ref, True);
        end;
      end;
    end;
    Result := mRefs.Keys.ToArray;
    TArray.Sort<string>(Result);
  finally
    mRefs.Free;
  end;
end;

end.
