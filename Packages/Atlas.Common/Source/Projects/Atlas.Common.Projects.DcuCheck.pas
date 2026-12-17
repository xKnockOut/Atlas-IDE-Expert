/// <summary>Findet veraltete und doppelte .dcu-Dateien in den Ordnern eines Projekts (#552), Ursache von F2051 und
/// F2063.</summary>
/// <remarks>
/// Veraltete und fremde .dcu-Dateien finden (#552), ohne VCL und Open Tools API. F2051 („Unit wurde mit einer anderen
/// Version kompiliert“) und rätselhafte F2063 entstehen oft durch alte oder doppelte .dcu im Suchpfad. Die Prüfung
/// betrachtet die Ordner eines Projekts in der Reihenfolge des Compilers (Ausgabeordner, Suchpfade, Bibliothekspfade)
/// und meldet je Unit:
/// - Duplicate: dieselbe Unit als .dcu in mehreren Ordnern. Behalten wird die Kopie im Ausgabeordner, sonst die im
///   Installationsordner, sonst die neueste; die übrigen sind abholbar (Removable).
/// - Stale: eine .dcu außerhalb des Ausgabeordners ist älter als die .pas derselben Unit.
/// - ForeignVersion: der Kopf der .dcu (die ersten vier Bytes) weicht vom Kopf der .dcu im Installationsordner ab,
///   also von der Delphi-Version, die dort liegt. Der Vergleich gilt nur, wenn mindestens drei .dcu im
///   Installationsordner denselben Kopf haben (sonst ist der Kopf als Kennung nicht verlässlich; ForeignChecked =
///   False).
/// Dateien unter dem Installationsordner (RAD Studio) sind nie abholbar. Dateizugriffe kommen von außen (Ordner
/// auflisten, Kopf lesen), damit die Tests ohne Platte laufen.</remarks>
unit Atlas.Common.Projects.DcuCheck;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TDcuFindingKind = (Duplicate, Stale, ForeignVersion);
  /// <summary>Woher ein Ordner kommt; Install gilt für alles unter dem Installationsordner.</summary>
  TDcuFolderRole = (Output, Search, LibraryPath, Install);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Datei eines Ordners mit ihrem Änderungsdatum.</summary>
  TDcuListing = record
    /// <summary>Name mit Endung, ohne Ordner.</summary>
    Name: string;
    Stamp: TDateTime;
  end;

  /// <summary>Die .dcu- und .pas-Dateien in AFolder (andere Dateien dürfen fehlen); leer, wenn der Ordner fehlt.
  /// </summary>
  TDcuListFolder = reference to function(const AFolder: string): TArray<TDcuListing>;

  /// <summary>Die ersten ACount Bytes der Datei; leer, wenn sie sich nicht lesen lässt.</summary>
  TDcuReadHeader = reference to function(const AFileName: string; ACount: Integer): TBytes;

  TDcuCheckInput = record
    /// <summary>DCU-Ausgabeordner des Projekts (absolut); '' ohne.</summary>
    OutputFolder: string;
    SearchFolders: TArray<string>;
    LibraryFolders: TArray<string>;
    /// <summary>Installationsordner von RAD Studio ($(BDS)); '' ohne.</summary>
    InstallFolder: string;
    /// <summary>Nur diese Units prüfen (ohne Beachtung der Groß-/Kleinschreibung); leer = alle.</summary>
    Units: TArray<string>;
  end;

  /// <summary>Eine .dcu eines Befunds.</summary>
  TDcuFile = record
    FileName: string;
    Stamp: TDateTime;
    Role: TDcuFolderRole;
    /// <summary>Darf die Aktion die Datei anbieten? Nie unter dem Installationsordner.</summary>
    Removable: Boolean;
  end;

  TDcuFinding = record
    Kind: TDcuFindingKind;
    /// <summary>Name der Unit (Schreibweise der Datei).</summary>
    UnitName: string;
    Files: TArray<TDcuFile>;
    /// <summary>Stale: die jüngere .pas und ihr Datum.</summary>
    Source: string;
    SourceStamp: TDateTime;
    /// <summary>ForeignVersion: Kopf der Datei und Kopf der Bezugsdateien als Hexadezimalzahl.</summary>
    Header: string;
    Reference: string;
  end;

  TDcuCheckResult = record
    Findings: TArray<TDcuFinding>;
    /// <summary>Zahl der geprüften Ordner (ohne Doppelte).</summary>
    Folders: Integer;
    /// <summary>Zahl der betrachteten .dcu-Dateien (auch unter dem Installationsordner).</summary>
    Files: Integer;
    /// <summary>False, wenn der Kopf nicht verlässlich vergleichbar war (kein oder uneinheitlicher Bezug).</summary>
    ForeignChecked: Boolean;
  end;

  TDcuCheck = class
  public const
    /// <summary>Länge der Kopfkennung in Bytes, die verglichen wird.</summary>
    cHeaderBytes = 4;
    /// <summary>So viele .dcu im Installationsordner müssen denselben Kopf haben, damit er als Bezug gilt.</summary>
    cReferenceFiles = 3;
    /// <summary>Eine .dcu gilt erst als älter, wenn die .pas um mehr als diese Sekunden jünger ist (FAT rundet auf
    /// zwei Sekunden).</summary>
    cToleranceSeconds = 2;
  public
    /// <summary>Prüft die Ordner aus AInput; die Befunde sind nach Unit-Name und Art geordnet.</summary>
    class function Run(const AInput: TDcuCheckInput; const AList: TDcuListFolder;
      const AReadHeader: TDcuReadHeader): TDcuCheckResult; static;
    /// <summary>Liegt AFolder im Installationsordner AInstall (oder ist er selbst)? Beide Trenner, ohne Beachtung
    /// der Groß-/Kleinschreibung; False bei leerem AInstall.</summary>
    class function IsUnder(const AInstall, AFolder: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Projects.Paths;

const
  cDcuExt = '.dcu';
  cPasExt = '.pas';
  cExtLength = 4;
  cSecondsPerDay = 86400;

type
  /// <summary>Ein Ordner der Prüfung in der Reihenfolge des Compilers.</summary>
  TScanFolder = record
    Path: string;
    Role: TDcuFolderRole;
  end;

  /// <summary>Eine Datei mit Ordner und Rolle während der Prüfung.</summary>
  TScanFile = record
    FileName: string;
    Stamp: TDateTime;
    Role: TDcuFolderRole;
    /// <summary>Stelle des Ordners in der Reihenfolge.</summary>
    Order: Integer;
  end;

  TScanFiles = TArray<TScanFile>;

function Canon(const APath: string): string;
begin
  Result := LowerCase(StringReplace(TProjectPaths.Normalize(APath), '/', '\', [rfReplaceAll]));
end;

function HexOf(const ABytes: TBytes): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in ABytes do
  begin
    Result := Result + IntToHex(mByte, 2);
  end;
end;

function SameBytes(const A, B: TBytes): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
  begin
    for mIndex := 0 to High(A) do
    begin
      Result := Result and (A[mIndex] = B[mIndex]);
    end;
  end;
end;

function Wanted(const AUnits: TArray<string>; const AName: string): Boolean;
var
  mUnit: string;
begin
  Result := Length(AUnits) = 0;
  for mUnit in AUnits do
  begin
    Result := Result or SameText(mUnit, AName);
  end;
end;

/// <summary>Ordner in der Reihenfolge des Compilers ohne Doppelte; die Rolle Install hat Vorrang.</summary>
procedure AddFolder(const AInput: TDcuCheckInput; const AFolder: string; ARole: TDcuFolderRole;
  var AFolders: TArray<TScanFolder>);
var
  mFolder: TScanFolder;
  mKey: string;
  mSeen: TScanFolder;
begin
  if Trim(AFolder) = '' then
  begin
    Exit;
  end;
  mKey := Canon(AFolder);
  for mSeen in AFolders do
  begin
    if Canon(mSeen.Path) = mKey then
    begin
      Exit;
    end;
  end;
  mFolder.Path := TProjectPaths.Normalize(AFolder);
  mFolder.Role := ARole;
  if TDcuCheck.IsUnder(AInput.InstallFolder, AFolder) then
  begin
    mFolder.Role := TDcuFolderRole.Install;
  end;
  AFolders := AFolders + [mFolder];
end;

function FoldersOf(const AInput: TDcuCheckInput): TArray<TScanFolder>;
var
  mFolder: string;
begin
  Result := nil;
  AddFolder(AInput, AInput.OutputFolder, TDcuFolderRole.Output, Result);
  for mFolder in AInput.SearchFolders do
  begin
    AddFolder(AInput, mFolder, TDcuFolderRole.Search, Result);
  end;
  for mFolder in AInput.LibraryFolders do
  begin
    AddFolder(AInput, mFolder, TDcuFolderRole.LibraryPath, Result);
  end;
end;

function FileOf(const AFolder: TScanFolder; AOrder: Integer; const AListing: TDcuListing): TScanFile;
begin
  Result.FileName := TProjectPaths.Combine(AFolder.Path, AListing.Name);
  Result.Stamp := AListing.Stamp;
  Result.Role := AFolder.Role;
  Result.Order := AOrder;
end;

function ToDcuFile(const AFile: TScanFile; ARemovable: Boolean): TDcuFile;
begin
  Result.FileName := AFile.FileName;
  Result.Stamp := AFile.Stamp;
  Result.Role := AFile.Role;
  Result.Removable := ARemovable and (AFile.Role <> TDcuFolderRole.Install);
end;

{ Duplikate }

/// <summary>Index der Kopie, die bleibt: im Ausgabeordner, sonst im Installationsordner, sonst die neueste (bei
/// gleichem Datum die erste in der Reihenfolge des Compilers).</summary>
function KeeperOf(const AFiles: TScanFiles): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to High(AFiles) do
  begin
    if AFiles[mIndex].Stamp > AFiles[Result].Stamp then
    begin
      Result := mIndex;
    end;
  end;
  for mIndex := High(AFiles) downto 0 do
  begin
    if AFiles[mIndex].Role = TDcuFolderRole.Install then
    begin
      Result := mIndex;
    end;
  end;
  for mIndex := High(AFiles) downto 0 do
  begin
    if AFiles[mIndex].Role = TDcuFolderRole.Output then
    begin
      Result := mIndex;
    end;
  end;
end;

function DuplicateOf(const AName: string; const AFiles: TScanFiles): TDcuFinding;
var
  mKeeper, mIndex: Integer;
begin
  Result := Default(TDcuFinding);
  Result.Kind := TDcuFindingKind.Duplicate;
  Result.UnitName := AName;
  mKeeper := KeeperOf(AFiles);
  for mIndex := 0 to High(AFiles) do
  begin
    Result.Files := Result.Files + [ToDcuFile(AFiles[mIndex], mIndex <> mKeeper)];
  end;
end;

{ Veraltet }

/// <summary>Die .pas zur Unit: bevorzugt im Ordner der .dcu, sonst die erste in der Reihenfolge des Compilers.
/// </summary>
function SourceFor(const ADcu: TScanFile; const ASources: TScanFiles): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ASources) do
  begin
    if ASources[mIndex].Order = ADcu.Order then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
  if Length(ASources) > 0 then
  begin
    Result := 0;
  end;
end;

function IsStale(const ADcu, ASource: TScanFile): Boolean;
begin
  Result := (ASource.Stamp - ADcu.Stamp) * cSecondsPerDay > TDcuCheck.cToleranceSeconds;
end;

{ Kopf }

/// <summary>Bezugskopf aus den .dcu der Installationsordner; False, wenn zu wenige oder uneinheitliche.</summary>
function ReferenceHeader(const AInstalled: TScanFiles; const AReadHeader: TDcuReadHeader;
  out AHeader: TBytes): Boolean;
var
  mFile: TScanFile;
  mHeader: TBytes;
  mCount: Integer;
begin
  Result := False;
  AHeader := nil;
  mCount := 0;
  for mFile in AInstalled do
  begin
    mHeader := AReadHeader(mFile.FileName, TDcuCheck.cHeaderBytes);
    if Length(mHeader) <> TDcuCheck.cHeaderBytes then
    begin
      Continue;
    end;
    if mCount = 0 then
    begin
      AHeader := mHeader;
    end
    else if not SameBytes(AHeader, mHeader) then
    begin
      Exit;
    end;
    Inc(mCount);
    if mCount = TDcuCheck.cReferenceFiles then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function ForeignOf(const AName: string; const AFile: TScanFile; const AHeader, AReference: TBytes): TDcuFinding;
begin
  Result := Default(TDcuFinding);
  Result.Kind := TDcuFindingKind.ForeignVersion;
  Result.UnitName := AName;
  Result.Files := [ToDcuFile(AFile, True)];
  Result.Header := HexOf(AHeader);
  Result.Reference := HexOf(AReference);
end;

{ Zusammenstellen }

type
  TScanTables = record
    Dcus: TDictionary<string, TScanFiles>;
    Sources: TDictionary<string, TScanFiles>;
    /// <summary>Namen in der Schreibweise der ersten Datei, nach Schlüssel.</summary>
    Names: TDictionary<string, string>;
    Installed: TScanFiles;
    FolderCount: Integer;
  end;

procedure AddTo(const ATable: TDictionary<string, TScanFiles>; const AKey: string; const AFile: TScanFile);
var
  mFiles: TScanFiles;
begin
  if not ATable.TryGetValue(AKey, mFiles) then
  begin
    mFiles := nil;
  end;
  ATable.AddOrSetValue(AKey, mFiles + [AFile]);
end;

procedure Collect(const AInput: TDcuCheckInput; const AList: TDcuListFolder; var ATables: TScanTables);
var
  mFolders: TArray<TScanFolder>;
  mIndex: Integer;
  mListing: TDcuListing;
  mFile: TScanFile;
  mExt, mName, mKey: string;
begin
  mFolders := FoldersOf(AInput);
  ATables.FolderCount := Length(mFolders);
  for mIndex := 0 to High(mFolders) do
  begin
    for mListing in AList(mFolders[mIndex].Path) do
    begin
      mExt := LowerCase(ExtractFileExt(mListing.Name));
      mName := Copy(mListing.Name, 1, Length(mListing.Name) - cExtLength);
      mKey := LowerCase(mName);
      mFile := FileOf(mFolders[mIndex], mIndex, mListing);
      if mExt = cPasExt then
      begin
        AddTo(ATables.Sources, mKey, mFile);
      end
      else if mExt = cDcuExt then
      begin
        if mFolders[mIndex].Role = TDcuFolderRole.Install then
        begin
          ATables.Installed := ATables.Installed + [mFile];
        end;
        if Wanted(AInput.Units, mName) then
        begin
          AddTo(ATables.Dcus, mKey, mFile);
          if not ATables.Names.ContainsKey(mKey) then
          begin
            ATables.Names.Add(mKey, mName);
          end;
        end;
      end;
    end;
  end;
end;

function Ordered(const AFindings: TArray<TDcuFinding>): TArray<TDcuFinding>;
var
  mList: TList<TDcuFinding>;
begin
  mList := TList<TDcuFinding>.Create;
  try
    mList.AddRange(AFindings);
    mList.Sort(TComparer<TDcuFinding>.Construct(
      function(const A, B: TDcuFinding): Integer
      begin
        Result := CompareText(A.UnitName, B.UnitName);
        if Result = 0 then
        begin
          Result := Ord(A.Kind) - Ord(B.Kind);
        end;
        if Result = 0 then
        begin
          Result := CompareStr(A.Files[0].FileName, B.Files[0].FileName);
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function HasRemovable(const AFinding: TDcuFinding): Boolean;
var
  mFile: TDcuFile;
begin
  Result := False;
  for mFile in AFinding.Files do
  begin
    Result := Result or mFile.Removable;
  end;
end;

procedure CheckUnit(const AName: string; const AFiles, ASources: TScanFiles; AForeign: Boolean;
  const AReference: TBytes; const AReadHeader: TDcuReadHeader; var AFindings: TArray<TDcuFinding>);
var
  mFile: TScanFile;
  mSource: Integer;
  mHeader: TBytes;
  mFinding: TDcuFinding;
begin
  if Length(AFiles) > 1 then
  begin
    mFinding := DuplicateOf(AName, AFiles);
    // Kopien nur im Installationsordner (z. B. Release und Debug) sind keine Fundstelle: nichts davon wird angeboten.
    if HasRemovable(mFinding) then
    begin
      AFindings := AFindings + [mFinding];
    end;
  end;
  for mFile in AFiles do
  begin
    if mFile.Role = TDcuFolderRole.Install then
    begin
      Continue;
    end;
    mSource := SourceFor(mFile, ASources);
    if (mFile.Role <> TDcuFolderRole.Output) and (mSource >= 0) and IsStale(mFile, ASources[mSource]) then
    begin
      mFinding := Default(TDcuFinding);
      mFinding.Kind := TDcuFindingKind.Stale;
      mFinding.UnitName := AName;
      mFinding.Files := [ToDcuFile(mFile, True)];
      mFinding.Source := ASources[mSource].FileName;
      mFinding.SourceStamp := ASources[mSource].Stamp;
      AFindings := AFindings + [mFinding];
    end;
    if AForeign then
    begin
      mHeader := AReadHeader(mFile.FileName, TDcuCheck.cHeaderBytes);
      if (Length(mHeader) = TDcuCheck.cHeaderBytes) and not SameBytes(mHeader, AReference) then
      begin
        AFindings := AFindings + [ForeignOf(AName, mFile, mHeader, AReference)];
      end;
    end;
  end;
end;

{ TDcuCheck }

class function TDcuCheck.Run(const AInput: TDcuCheckInput; const AList: TDcuListFolder;
  const AReadHeader: TDcuReadHeader): TDcuCheckResult;
var
  mTables: TScanTables;
  mReference: TBytes;
  mPair: TPair<string, TScanFiles>;
  mSources: TScanFiles;
  mFindings: TArray<TDcuFinding>;
  mFiles: Integer;
begin
  Result := Default(TDcuCheckResult);
  mTables := Default(TScanTables);
  mTables.Dcus := TDictionary<string, TScanFiles>.Create;
  mTables.Sources := TDictionary<string, TScanFiles>.Create;
  mTables.Names := TDictionary<string, string>.Create;
  try
    Collect(AInput, AList, mTables);
    Result.Folders := mTables.FolderCount;
    Result.ForeignChecked := ReferenceHeader(mTables.Installed, AReadHeader, mReference);
    mFindings := nil;
    mFiles := 0;
    for mPair in mTables.Dcus do
    begin
      if not mTables.Sources.TryGetValue(mPair.Key, mSources) then
      begin
        mSources := nil;
      end;
      Inc(mFiles, Length(mPair.Value));
      CheckUnit(mTables.Names[mPair.Key], mPair.Value, mSources, Result.ForeignChecked, mReference, AReadHeader,
        mFindings);
    end;
    Result.Files := mFiles;
    Result.Findings := Ordered(mFindings);
  finally
    mTables.Names.Free;
    mTables.Sources.Free;
    mTables.Dcus.Free;
  end;
end;

class function TDcuCheck.IsUnder(const AInstall, AFolder: string): Boolean;
var
  mInstall, mFolder: string;
begin
  Result := False;
  if (Trim(AInstall) = '') or (Trim(AFolder) = '') then
  begin
    Exit;
  end;
  mInstall := Canon(AInstall);
  mFolder := Canon(AFolder);
  Result := (mFolder = mInstall) or mFolder.StartsWith(mInstall + '\');
end;

end.
