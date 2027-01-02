/// <summary>Laufzeitdateien eines Programms (#573, #3613): DLLs und Laufzeit-Packages, die es neben seiner exe
/// braucht.</summary>
/// <remarks>
/// Laufzeitdateien eines Programms (#573, #3613): Welche DLLs und Laufzeit-Packages braucht es neben seiner exe?
///
///   - DLLs, die der Quelltext zur Laufzeit lädt (external mit festem Namen, LoadLibrary mit Literal),
///   - alle weiteren DLLs im Ausgabeordner neben der exe (ohne Systemdateien von Windows),
///   - Laufzeit-Packages (.bpl), mit denen das Programm gelinkt ist, in ihrer Fassung der Installation
///     (vcl → vcl290.bpl).
///
/// Zu jeder gefundenen Datei gehören Version und Hersteller aus der Versionsressource und der SHA-256 des Inhalts.
/// Eine Datei, die gebraucht wird, aber fehlt, steht mit leerem Fundort im Ergebnis, damit der Aufrufer sie
/// melden kann.</remarks>
unit Atlas.Common.RuntimeFiles.Finder;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TRuntimeFileFinder = class
  public
    /// <summary>AExeFolder: Ordner mit der exe (Ausgabeordner), '' ohne. ADeclared: Ergebnis von
    /// TLibraryDeclarations.Scan über alle Quelltexte. APackages: Namen der Laufzeit-Packages ohne Endung.
    /// APackageFolders: weitere Ordner für Packages nach dem Ausgabeordner (Installation, bin und bin64).
    /// APackageSuffix: Versionsendung der Packages des verwendeten Delphi (290); liegen mehrere Fassungen da, gilt
    /// diese, ohne Angabe die erste. Ergebnis nach Art und Namen sortiert.</summary>
    class function Find(const AFiles: IRuntimeFileSystem; const AExeFolder: string;
      const ADeclared: TArray<TDeclaredLibrary>; const APackages, APackageFolders: TArray<string>;
      const APackageSuffix: string = ''): TArray<TRuntimeFile>; static;
    /// <summary>Setzt Fundort, Version, Hersteller und SHA-256 von AFileName in AFile (#573: Dateien, die der
    /// Suchpfad statt des Ausgabeordners liefert).</summary>
    class procedure Describe(const AFiles: IRuntimeFileSystem; const AFileName: string; var AFile: TRuntimeFile);
      static;
    /// <summary>Datei des Packages APackage in AFolder: der Name selbst (MyPackage.bpl) oder mit Ziffern vor ".bpl"
    /// (vcl290.bpl), der erste nach Namen; '' ohne.</summary>
    class function PackageFile(const AFiles: IRuntimeFileSystem; const AFolder, APackage: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.PeVersion,
  Atlas.Common.RuntimeFiles.Internals.SystemFiles;

const
  cNextToExe = 'next to the exe';
  cPackageReason = 'runtime package';
  cBplMask = '.bpl';

/// <summary>Dateiname eines Pfads mit \ oder / (unabhängig vom Betriebssystem).</summary>
function NameOf(const APath: string): string;
begin
  Result := Copy(APath, LastDelimiter('\/', APath) + 1, MaxInt);
end;

procedure DescribeFile(const AFiles: IRuntimeFileSystem; const AFileName: string; var AFile: TRuntimeFile);
var
  mBytes: TBytes;
  mVersion: TRuntimeVersion;
begin
  AFile.FileName := AFileName;
  AFile.Sha256 := AFiles.Sha256(AFileName);
  if AFiles.ReadBytes(AFileName, mBytes) then
  begin
    mVersion := TPeVersionReader.Read(mBytes);
    if mVersion.Valid then
    begin
      AFile.Version := mVersion.FileVersion;
      AFile.Supplier := mVersion.CompanyName;
      AFile.ProductName := mVersion.ProductName;
    end;
  end;
end;

/// <summary>Besteht ARest nur aus Ziffern (die Versionsnummer im Namen eines Packages: 290)?</summary>
function IsNumeric(const ARest: string): Boolean;
var
  mChar: Char;
begin
  Result := True;
  for mChar in ARest do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9']);
  end;
end;

/// <summary>Erste Datei des Packages APackage in AFolder; mit ASuffix nur ohne Ziffern oder mit genau diesen; ''
/// ohne.</summary>
function PackageIn(const AFiles: IRuntimeFileSystem; const AFolder, APackage: string;
  const ASuffix: string = ''): string;
var
  mFile, mRest: string;
begin
  Result := '';
  for mFile in AFiles.ListFiles(AFolder, APackage + '*' + cBplMask) do
  begin
    mRest := ChangeFileExt(NameOf(mFile), '');
    mRest := Copy(mRest, Length(APackage) + 1, MaxInt);
    if IsNumeric(mRest) and ((ASuffix = '') or (mRest = '') or (mRest = ASuffix)) then
    begin
      Exit(mFile);
    end;
  end;
end;

/// <summary>Datei des Packages APackage aus dem ersten passenden Ordner; '' ohne. Zuerst zählt die Fassung mit
/// ASuffix in allen Ordnern, dann irgendeine.</summary>
function FindPackage(const AFiles: IRuntimeFileSystem; const AFolders: TArray<string>;
  const APackage, ASuffix: string): string;
var
  mFolder, mSuffix: string;
begin
  Result := '';
  for mSuffix in TArray<string>.Create(ASuffix, '') do
  begin
    for mFolder in AFolders do
    begin
      if Result = '' then
      begin
        Result := PackageIn(AFiles, mFolder, APackage, mSuffix);
      end;
    end;
  end;
end;

procedure AddLibraries(const AFiles: IRuntimeFileSystem; const AExeFolder: string;
  const ADeclared: TArray<TDeclaredLibrary>; AResult: TList<TRuntimeFile>; ASeen: TDictionary<string, Boolean>);
var
  mDeclared: TDeclaredLibrary;
  mFile: TRuntimeFile;
  mPath: string;
begin
  for mDeclared in ADeclared do
  begin
    if ASeen.ContainsKey(LowerCase(mDeclared.Name)) then
    begin
      Continue;
    end;
    ASeen.Add(LowerCase(mDeclared.Name), True);
    mFile := Default(TRuntimeFile);
    mFile.Name := mDeclared.Name;
    mFile.Kind := TRuntimeFileKind.Library_;
    mFile.Reason := Format('%s (%s)', [mDeclared.UnitName, mDeclared.Declaration]);
    mFile.LoadedBy := mDeclared.UnitName;
    mPath := '';
    if AExeFolder <> '' then
    begin
      mPath := TProjectPaths.Combine(AExeFolder, mDeclared.Name);
    end;
    if (mPath <> '') and AFiles.FileExists(mPath) then
    begin
      DescribeFile(AFiles, mPath, mFile);
    end;
    AResult.Add(mFile);
  end;
  if AExeFolder = '' then
  begin
    Exit;
  end;
  for mPath in AFiles.ListFiles(AExeFolder, '*.dll') do
  begin
    if TSystemFiles.IsSystemFile(mPath) or ASeen.ContainsKey(LowerCase(NameOf(mPath))) then
    begin
      Continue;
    end;
    mFile := Default(TRuntimeFile);
    mFile.Name := NameOf(mPath);
    ASeen.Add(LowerCase(mFile.Name), True);
    mFile.Kind := TRuntimeFileKind.Library_;
    mFile.Reason := cNextToExe;
    DescribeFile(AFiles, mPath, mFile);
    AResult.Add(mFile);
  end;
end;

procedure AddPackages(const AFiles: IRuntimeFileSystem; const AExeFolder: string;
  const APackages, APackageFolders: TArray<string>; const ASuffix: string; AResult: TList<TRuntimeFile>);
var
  mPackage, mPath: string;
  mFolders: TArray<string>;
  mFile: TRuntimeFile;
  mSeen: TDictionary<string, Boolean>;
begin
  mFolders := APackageFolders;
  if AExeFolder <> '' then
  begin
    mFolders := TArray<string>.Create(AExeFolder) + APackageFolders;
  end;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mPackage in APackages do
    begin
      if (Trim(mPackage) = '') or (Pos('$(', mPackage) > 0) or mSeen.ContainsKey(LowerCase(mPackage)) then
      begin
        Continue;
      end;
      mSeen.Add(LowerCase(mPackage), True);
      mFile := Default(TRuntimeFile);
      mFile.Name := mPackage + cBplMask;
      mFile.Kind := TRuntimeFileKind.Package;
      mFile.Reason := cPackageReason;
      mPath := FindPackage(AFiles, mFolders, mPackage, ASuffix);
      if mPath <> '' then
      begin
        mFile.Name := NameOf(mPath);
        DescribeFile(AFiles, mPath, mFile);
      end;
      AResult.Add(mFile);
    end;
  finally
    mSeen.Free;
  end;
end;

{ TRuntimeFileFinder }

class procedure TRuntimeFileFinder.Describe(const AFiles: IRuntimeFileSystem; const AFileName: string;
  var AFile: TRuntimeFile);
begin
  DescribeFile(AFiles, AFileName, AFile);
end;

class function TRuntimeFileFinder.PackageFile(const AFiles: IRuntimeFileSystem; const AFolder, APackage: string):
  string;
begin
  Result := PackageIn(AFiles, AFolder, APackage);
end;

class function TRuntimeFileFinder.Find(const AFiles: IRuntimeFileSystem; const AExeFolder: string;
  const ADeclared: TArray<TDeclaredLibrary>; const APackages, APackageFolders: TArray<string>;
  const APackageSuffix: string): TArray<TRuntimeFile>;
var
  mResult: TList<TRuntimeFile>;
  mSeen: TDictionary<string, Boolean>;
begin
  mResult := TList<TRuntimeFile>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    AddPackages(AFiles, AExeFolder, APackages, APackageFolders, APackageSuffix, mResult);
    AddLibraries(AFiles, AExeFolder, ADeclared, mResult, mSeen);
    mResult.Sort(TComparer<TRuntimeFile>.Construct(
      function(const ALeft, ARight: TRuntimeFile): Integer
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
      end));
    Result := mResult.ToArray;
  finally
    mSeen.Free;
    mResult.Free;
  end;
end;

end.
