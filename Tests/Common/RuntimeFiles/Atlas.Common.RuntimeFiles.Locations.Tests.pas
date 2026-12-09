unit Atlas.Common.RuntimeFiles.Locations.Tests;

// Tests der Fundorte von Laufzeitdateien (#573): Begleitdateien bekannter Units (Tabelle, Ergänzungsdatei), Suche in
// der Reihenfolge von Windows (Programmordner, System, PATH, Installation) und der Bericht mit Fundort und Kopierbarkeit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuntimeCompanionsTests = class
  public
    [Test]
    procedure ClientDataSetNeedsMidasUnlessMidasLib;
    [Test]
    procedure MidasLibRemovesTheFile;
    [Test]
    procedure PlatformSelectsTheClientLibrary;
    [Test]
    procedure OpenSslUnitsGiveTheSameTwoFiles;
    [Test]
    procedure UnrelatedUnitsGiveNothing;
    [Test]
    procedure NamespaceMaskMatches;
    [Test]
    procedure ParsesExtensionFile;
    [Test]
    procedure RejectsBrokenExtensionFile;
    [Test]
    procedure RejectsEntryWithoutFiles;
  end;

  [TestFixture]
  TRuntimeLocatorTests = class
  public
    [Test]
    procedure ProgramFolderComesFirst;
    [Test]
    procedure SystemBeforePath;
    [Test]
    procedure OnlyInPathIsSearchPath;
    [Test]
    procedure OnlyInInstallationFolder;
    [Test]
    procedure PathFolderUnderInstallationCountsAsInstallation;
    [Test]
    procedure PackageWithVersionSuffix;
    [Test]
    procedure MissingFileIsNotFound;
    [Test]
    procedure ClassifyIgnoresCaseAndTrailingSeparator;
    [Test]
    procedure ClassifyEmptyPath;
  end;

  [TestFixture]
  TRuntimeFilesReportTests = class
  public
    [Test]
    procedure LocatesFilesWithoutFoundPath;
    [Test]
    procedure KeepsFoundPathAndClassifiesIt;
    [Test]
    procedure SkipsSystemFilesAndDuplicates;
    [Test]
    procedure SortsByKindAndName;
    [Test]
    procedure CopyOnlyFromPathAndInstallation;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Companions,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.RuntimeFiles.Locator,
  Atlas.Common.RuntimeFiles.Report,
  Atlas.Tests.PeFile,
  Atlas.Tests.SbomFiles;

const
  cProgramFolder = 'C:\App\Win32\Release';
  cSystem = 'C:\Windows\SysWOW64';
  cPathA = 'C:\Tools\Bin';
  cBds = 'C:\Delphi\Studio\37.0';
  cBdsBin = 'C:\Delphi\Studio\37.0\bin';

function Units(const AUnits: array of string): TArray<string>;
var
  mUnit: string;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    Result := Result + [mUnit];
  end;
end;

function Names(const AFiles: TArray<TRuntimeFile>): string;
var
  mFile: TRuntimeFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    Result := Result + '|' + mFile.Name;
  end;
end;

function SearchSpec: TRuntimeSearch;
begin
  Result := Default(TRuntimeSearch);
  Result.ProgramFolder := cProgramFolder;
  Result.SystemFolders := [cSystem];
  Result.PathFolders := [cPathA, cBdsBin];
  Result.InstallationRoot := cBds;
  Result.InstallationFolders := [cBdsBin];
end;

function Fake(out AFiles: IRuntimeFileSystem): TFakeSbomFiles;
begin
  Result := TFakeSbomFiles.Create;
  AFiles := Result;
end;

{ TRuntimeCompanionsTests }

procedure TRuntimeCompanionsTests.ClientDataSetNeedsMidasUnlessMidasLib;
var
  mFound: TArray<TRuntimeFile>;
begin
  mFound := TRuntimeCompanions.Find(Units(['System.SysUtils', 'Datasnap.DBClient']), 'Win32',
    TRuntimeCompanions.Builtin);
  Assert.AreEqual('|midas.dll', Names(mFound));
  Assert.AreEqual('Datasnap.DBClient (TClientDataSet without MidasLib)', mFound[0].Reason);
  Assert.IsTrue(mFound[0].Kind = TRuntimeFileKind.Library_);
  Assert.AreEqual('', mFound[0].FileName);
end;

procedure TRuntimeCompanionsTests.MidasLibRemovesTheFile;
begin
  Assert.AreEqual(0, Integer(Length(TRuntimeCompanions.Find(Units(['Datasnap.DBClient', 'MidasLib']), 'Win32',
    TRuntimeCompanions.Builtin))));
end;

procedure TRuntimeCompanionsTests.PlatformSelectsTheClientLibrary;
begin
  Assert.AreEqual('|gds32.dll', Names(TRuntimeCompanions.Find(Units(['FireDAC.Phys.IB']), 'Win32',
    TRuntimeCompanions.Builtin)));
  Assert.AreEqual('|ibclient64.dll', Names(TRuntimeCompanions.Find(Units(['FireDAC.Phys.IB']), 'Win64',
    TRuntimeCompanions.Builtin)));
  Assert.AreEqual('|libmysql.dll', Names(TRuntimeCompanions.Find(Units(['FireDAC.Phys.MySQL']), 'Win64',
    TRuntimeCompanions.Builtin)));
end;

procedure TRuntimeCompanionsTests.OpenSslUnitsGiveTheSameTwoFiles;
begin
  Assert.AreEqual('|libeay32.dll|ssleay32.dll', Names(TRuntimeCompanions.Find(
    Units(['IdSSLOpenSSL', 'IdSSLOpenSSLHeaders']), 'Win32', TRuntimeCompanions.Builtin)));
end;

procedure TRuntimeCompanionsTests.UnrelatedUnitsGiveNothing;
begin
  Assert.AreEqual(0, Integer(Length(TRuntimeCompanions.Find(Units(['System.SysUtils', 'Vcl.Forms']), 'Win32',
    TRuntimeCompanions.Builtin))));
end;

procedure TRuntimeCompanionsTests.NamespaceMaskMatches;
var
  mTable: TArray<TRuntimeCompanion>;
  mError: string;
begin
  Assert.IsTrue(TRuntimeCompanions.Parse('{"companions":[{"unit":"Acme.*","files":["scan.dll"],"reason":"scanner"}]}',
    mTable, mError), mError);
  Assert.AreEqual('|scan.dll', Names(TRuntimeCompanions.Find(Units(['acme.scanner']), 'Win32', mTable)));
  Assert.AreEqual(0, Integer(Length(TRuntimeCompanions.Find(Units(['Other.Scanner']), 'Win32', mTable))));
end;

procedure TRuntimeCompanionsTests.ParsesExtensionFile;
var
  mTable: TArray<TRuntimeCompanion>;
  mError: string;
begin
  Assert.IsTrue(TRuntimeCompanions.Parse('{"companions":[{"unit":"Acme.Scanner","files":["a.dll","b.dll"],' +
    '"unless":"Acme.Static","platform":"Win64","reason":"driver"}]}', mTable, mError), mError);
  Assert.AreEqual(1, Integer(Length(mTable)));
  Assert.AreEqual('Acme.Static', mTable[0].UnlessUnit);
  Assert.AreEqual('Win64', mTable[0].Platform);
  Assert.AreEqual(2, Integer(Length(mTable[0].Files)));
  Assert.AreEqual('|a.dll|b.dll', Names(TRuntimeCompanions.Find(Units(['Acme.Scanner']), 'Win64', mTable)));
  Assert.AreEqual(0, Integer(Length(TRuntimeCompanions.Find(Units(['Acme.Scanner']), 'Win32', mTable))));
  Assert.AreEqual(0, Integer(Length(TRuntimeCompanions.Find(Units(['Acme.Scanner', 'Acme.Static']), 'Win64', mTable))));
  mTable := nil;
end;

procedure TRuntimeCompanionsTests.RejectsBrokenExtensionFile;
var
  mTable: TArray<TRuntimeCompanion>;
  mError: string;
begin
  Assert.IsFalse(TRuntimeCompanions.Parse('{"companions": [', mTable, mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(TRuntimeCompanions.Parse('[1,2]', mTable, mError));
  Assert.AreEqual(0, Integer(Length(mTable)));
end;

procedure TRuntimeCompanionsTests.RejectsEntryWithoutFiles;
var
  mTable: TArray<TRuntimeCompanion>;
  mError: string;
begin
  Assert.IsFalse(TRuntimeCompanions.Parse('{"companions":[{"unit":"A","files":["a.dll"]},{"unit":"B"}]}', mTable,
    mError));
  Assert.Contains(mError, '2');
  Assert.AreEqual(0, Integer(Length(mTable)));
end;

{ TRuntimeLocatorTests }

procedure TRuntimeLocatorTests.ProgramFolderComesFirst;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cProgramFolder + '\x.dll', 'a');
  mFiles.AddText(cPathA + '\x.dll', 'b');
  mFiles.AddText(cSystem + '\x.dll', 'c');
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, SearchSpec, mPath) =
    TRuntimeLocation.ProgramFolder);
  Assert.AreEqual(cProgramFolder + '\x.dll', mPath);
end;

procedure TRuntimeLocatorTests.SystemBeforePath;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cPathA + '\x.dll', 'b');
  mFiles.AddText(cSystem + '\x.dll', 'c');
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, SearchSpec, mPath) =
    TRuntimeLocation.SystemFolder);
  Assert.AreEqual(cSystem + '\x.dll', mPath);
end;

procedure TRuntimeLocatorTests.OnlyInPathIsSearchPath;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cPathA + '\x.dll', 'b');
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, SearchSpec, mPath) =
    TRuntimeLocation.SearchPath);
  Assert.AreEqual(cPathA + '\x.dll', mPath);
end;

procedure TRuntimeLocatorTests.OnlyInInstallationFolder;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mSearch: TRuntimeSearch;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cBdsBin + '\x.dll', 'b');
  mSearch := SearchSpec;
  mSearch.PathFolders := nil;
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, mSearch, mPath) =
    TRuntimeLocation.Installation);
  Assert.AreEqual(cBdsBin + '\x.dll', mPath);
end;

procedure TRuntimeLocatorTests.PathFolderUnderInstallationCountsAsInstallation;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cBdsBin + '\x.dll', 'b');
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, SearchSpec, mPath) =
    TRuntimeLocation.Installation);
end;

procedure TRuntimeLocatorTests.PackageWithVersionSuffix;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddText(cBdsBin + '\vcl290.bpl', 'b');
  mFiles.AddText(cBdsBin + '\vclx290.bpl', 'b');
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'vcl.bpl', TRuntimeFileKind.Package, SearchSpec, mPath) =
    TRuntimeLocation.Installation);
  Assert.AreEqual(cBdsBin + '\vcl290.bpl', mPath);
end;

procedure TRuntimeLocatorTests.MissingFileIsNotFound;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mPath: string;
begin
  mFiles := Fake(mSystem);
  mFiles.AddFolder(cPathA);
  Assert.IsTrue(TRuntimeLocator.Locate(mSystem, 'x.dll', TRuntimeFileKind.Library_, SearchSpec, mPath) =
    TRuntimeLocation.NotFound);
  Assert.AreEqual('', mPath);
end;

procedure TRuntimeLocatorTests.ClassifyIgnoresCaseAndTrailingSeparator;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := SearchSpec;
  mSearch.ProgramFolder := 'c:\app\win32\release\';
  Assert.IsTrue(TRuntimeLocator.Classify(cProgramFolder + '\x.dll', mSearch) = TRuntimeLocation.ProgramFolder);
  Assert.IsTrue(TRuntimeLocator.Classify('C:\Elsewhere\x.dll', mSearch) = TRuntimeLocation.SearchPath);
end;

procedure TRuntimeLocatorTests.ClassifyEmptyPath;
begin
  Assert.IsTrue(TRuntimeLocator.Classify('', SearchSpec) = TRuntimeLocation.NotFound);
end;

{ TRuntimeFilesReportTests }

function Known(const AName, AReason, AFileName: string; AKind: TRuntimeFileKind): TRuntimeFile;
begin
  Result := Default(TRuntimeFile);
  Result.Name := AName;
  Result.Reason := AReason;
  Result.FileName := AFileName;
  Result.Kind := AKind;
end;

procedure TRuntimeFilesReportTests.LocatesFilesWithoutFoundPath;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mItems: TArray<TRuntimeReportItem>;
begin
  mFiles := Fake(mSystem);
  mFiles.AddBytes(cPathA + '\midas.dll', TTestPeFile.WithVersion(1, 2, 3, 4, 'Embarcadero', 'Midas', ''));
  mItems := TRuntimeReport.Build(mSystem, [Known('midas.dll', 'DBClient', '', TRuntimeFileKind.Library_)],
    SearchSpec);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.IsTrue(mItems[0].Location = TRuntimeLocation.SearchPath);
  Assert.AreEqual(cPathA + '\midas.dll', mItems[0].Info.FileName);
  Assert.AreEqual('1.2.3.4', mItems[0].Info.Version);
  Assert.AreEqual(64, Length(mItems[0].Info.Sha256));
  Assert.AreEqual('DBClient', mItems[0].Info.Reason);
  Assert.IsTrue(mItems[0].CanCopy);
end;

procedure TRuntimeFilesReportTests.KeepsFoundPathAndClassifiesIt;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mItems: TArray<TRuntimeReportItem>;
begin
  mFiles := Fake(mSystem);
  mItems := TRuntimeReport.Build(mSystem, [Known('a.dll', 'x', cProgramFolder + '\a.dll', TRuntimeFileKind.Library_),
    Known('b.dll', 'x', 'C:\Zoo\b.dll', TRuntimeFileKind.Library_)], SearchSpec);
  Assert.IsTrue(mItems[0].Location = TRuntimeLocation.ProgramFolder);
  Assert.IsFalse(mItems[0].CanCopy);
  Assert.IsTrue(mItems[1].Location = TRuntimeLocation.SearchPath);
  Assert.IsTrue(mItems[1].CanCopy);
end;

procedure TRuntimeFilesReportTests.SkipsSystemFilesAndDuplicates;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mItems: TArray<TRuntimeReportItem>;
begin
  mFiles := Fake(mSystem);
  mFiles.AddFolder(cProgramFolder);
  mItems := TRuntimeReport.Build(mSystem, [Known('kernel32.dll', 'x', '', TRuntimeFileKind.Library_),
    Known('a.dll', 'first', '', TRuntimeFileKind.Library_), Known('A.DLL', 'second', '', TRuntimeFileKind.Library_)],
    SearchSpec);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('first', mItems[0].Info.Reason);
  Assert.IsTrue(mItems[0].Location = TRuntimeLocation.NotFound);
  Assert.IsFalse(mItems[0].CanCopy);
end;

procedure TRuntimeFilesReportTests.SortsByKindAndName;
var
  mFiles: TFakeSbomFiles;
  mSystem: IRuntimeFileSystem;
  mItems: TArray<TRuntimeReportItem>;
begin
  mFiles := Fake(mSystem);
  mFiles.AddFolder(cProgramFolder);
  mItems := TRuntimeReport.Build(mSystem, [Known('z.dll', '', '', TRuntimeFileKind.Library_),
    Known('rtl.bpl', '', '', TRuntimeFileKind.Package), Known('a.dll', '', '', TRuntimeFileKind.Library_)],
    SearchSpec);
  Assert.AreEqual('rtl.bpl', mItems[0].Info.Name);
  Assert.AreEqual('a.dll', mItems[1].Info.Name);
  Assert.AreEqual('z.dll', mItems[2].Info.Name);
end;

procedure TRuntimeFilesReportTests.CopyOnlyFromPathAndInstallation;
begin
  Assert.IsFalse(TRuntimeReport.CanCopy(TRuntimeLocation.NotFound));
  Assert.IsFalse(TRuntimeReport.CanCopy(TRuntimeLocation.ProgramFolder));
  Assert.IsFalse(TRuntimeReport.CanCopy(TRuntimeLocation.SystemFolder));
  Assert.IsTrue(TRuntimeReport.CanCopy(TRuntimeLocation.SearchPath));
  Assert.IsTrue(TRuntimeReport.CanCopy(TRuntimeLocation.Installation));
end;

end.
