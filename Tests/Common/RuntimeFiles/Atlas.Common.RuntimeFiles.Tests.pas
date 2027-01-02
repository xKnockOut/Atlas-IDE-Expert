unit Atlas.Common.RuntimeFiles.Tests;

// Tests der Laufzeitdateien (#573, #3613): Systemdateien, DLL-Deklarationen im Quelltext, Versionsressource einer
// PE-Datei und das Finden der DLLs und Laufzeit-Packages neben der exe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSystemFilesTests = class
  public
    [Test]
    procedure WindowsLibrariesAreSystemFiles;
    [Test]
    procedure OtherLibrariesAreNot;
  end;

  [TestFixture]
  TLibraryDeclarationsTests = class
  public
    [Test]
    procedure ExternalWithFixedName;
    [Test]
    procedure LoadLibraryWithLiteral;
    [Test]
    procedure LoadLibraryWithCast;
    [Test]
    procedure SystemFilesAndMacrosAreSkipped;
    [Test]
    procedure ConstantsAreNotGuessed;
    [Test]
    procedure SameLibraryTwiceOnce;
    [Test]
    procedure NormalizeNameAddsExtensionAndStripsPath;
  end;

  [TestFixture]
  TPeVersionTests = class
  public
    [Test]
    procedure ReadsFixedAndTextVersion;
    [Test]
    procedure ReadsPe32Plus;
    [Test]
    procedure NoResourcesIsInvalid;
    [Test]
    procedure NoPeFileIsInvalid;
    [Test]
    procedure TruncatedFileDoesNotFail;
    [Test]
    procedure AbsurdOffsetsDoNotFail;
  end;

  [TestFixture]
  TRuntimeFileMasksTests = class
  public
    [Test]
    procedure StarAndQuestionMark;
    [Test]
    procedure IgnoresCase;
    [Test]
    procedure StarNeedsBacktracking;
    [Test]
    procedure EmptyMaskMatchesNothing;
  end;

  [TestFixture]
  TRuntimeFileFinderTests = class
  public
    [Test]
    procedure DeclaredAndNeighbouringLibraries;
    [Test]
    procedure MissingDeclaredLibraryStaysListed;
    [Test]
    procedure RuntimePackagesWithVersionSuffix;
    [Test]
    procedure WithoutExeFolderOnlyMissingFiles;
    [Test]
    procedure SortedByKindAndName;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.RuntimeFiles.Declarations,
  Atlas.Common.RuntimeFiles.Finder,
  Atlas.Common.RuntimeFiles.Masks,
  Atlas.Common.RuntimeFiles.PeVersion,
  Atlas.Common.RuntimeFiles.Internals.SystemFiles,
  Atlas.Tests.PeFile,
  Atlas.Tests.SbomFiles;

function ScanText(const ASource: string): TArray<TDeclaredLibrary>;
begin
  Result := TLibraryDeclarations.Scan(TPascalLexer.Tokenize(ASource), 'Demo.Unit1');
end;

{ TRuntimeFileMasksTests }

procedure TRuntimeFileMasksTests.StarAndQuestionMark;
begin
  Assert.IsTrue(TRuntimeFileMasks.Matches('libeay32.dll', '*.dll'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('LICENSE', 'LICENSE*'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('LICENSE.txt', 'LICENSE*'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('a.txt', '?.txt'));
  Assert.IsFalse(TRuntimeFileMasks.Matches('ab.txt', '?.txt'));
  Assert.IsFalse(TRuntimeFileMasks.Matches('libeay32.dll.bak', '*.dll'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('anything', '*'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('', '*'));
end;

procedure TRuntimeFileMasksTests.IgnoresCase;
begin
  Assert.IsTrue(TRuntimeFileMasks.Matches('LIBEAY32.DLL', '*.dll'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('license.md', 'LICENSE*'));
end;

procedure TRuntimeFileMasksTests.StarNeedsBacktracking;
begin
  // Der Stern muss mehr aufnehmen, als das erste Vorkommen des folgenden Zeichens nahelegt.
  Assert.IsTrue(TRuntimeFileMasks.Matches('a.b.c.dll', '*.dll'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('aXbXc', '*X*c'));
  Assert.IsFalse(TRuntimeFileMasks.Matches('aXbXd', '*X*c'));
  Assert.IsTrue(TRuntimeFileMasks.Matches('abc', '*a*b*c*'));
end;

procedure TRuntimeFileMasksTests.EmptyMaskMatchesNothing;
begin
  Assert.IsFalse(TRuntimeFileMasks.Matches('a', ''));
  Assert.IsFalse(TRuntimeFileMasks.Matches('', ''));
end;

{ TSystemFilesTests }

procedure TSystemFilesTests.WindowsLibrariesAreSystemFiles;
begin
  Assert.IsTrue(TSystemFiles.IsSystemFile('kernel32.dll'));
  Assert.IsTrue(TSystemFiles.IsSystemFile('KERNEL32.DLL'));
  Assert.IsTrue(TSystemFiles.IsSystemFile('user32'));
  Assert.IsTrue(TSystemFiles.IsSystemFile('C:\Windows\System32\gdi32.dll'));
  Assert.IsTrue(TSystemFiles.IsSystemFile('api-ms-win-core-path-l1-1-0.dll'));
  Assert.IsTrue(TSystemFiles.IsSystemFile('winspool.drv'));
end;

procedure TSystemFilesTests.OtherLibrariesAreNot;
begin
  Assert.IsFalse(TSystemFiles.IsSystemFile('libeay32.dll'));
  Assert.IsFalse(TSystemFiles.IsSystemFile('sqlite3.dll'));
  Assert.IsFalse(TSystemFiles.IsSystemFile('vcl290.bpl'));
end;

{ TLibraryDeclarationsTests }

procedure TLibraryDeclarationsTests.ExternalWithFixedName;
var
  mFound: TArray<TDeclaredLibrary>;
begin
  mFound := ScanText('unit Demo.Unit1;' + #10 + 'interface' + #10 +
    'function Encode(const A: PAnsiChar): Integer; stdcall; external ''codec.dll'' name ''Encode'';' + #10 +
    'implementation end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('codec.dll', mFound[0].Name);
  Assert.AreEqual('external', mFound[0].Declaration);
  Assert.AreEqual('Demo.Unit1', mFound[0].UnitName);
  Assert.AreEqual(3, mFound[0].Line);
end;

procedure TLibraryDeclarationsTests.LoadLibraryWithLiteral;
var
  mFound: TArray<TDeclaredLibrary>;
begin
  mFound := ScanText('unit Demo.Unit1; implementation' + #10 + 'procedure Open;' + #10 + 'begin' + #10 +
    '  FHandle := LoadLibrary(''libeay32.dll'');' + #10 + '  FOther := SafeLoadLibrary(''ssleay32.dll'');' + #10 +
    'end; end.');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('libeay32.dll', mFound[0].Name);
  Assert.AreEqual('LoadLibrary', mFound[0].Declaration);
  Assert.AreEqual(4, mFound[0].Line);
  Assert.AreEqual('ssleay32.dll', mFound[1].Name);
  Assert.AreEqual('SafeLoadLibrary', mFound[1].Declaration);
end;

procedure TLibraryDeclarationsTests.LoadLibraryWithCast;
var
  mFound: TArray<TDeclaredLibrary>;
begin
  mFound := ScanText('unit U; implementation begin H := LoadLibrary(PChar(''libssl'')); end; end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('libssl.dll', mFound[0].Name);
end;

procedure TLibraryDeclarationsTests.SystemFilesAndMacrosAreSkipped;
begin
  Assert.AreEqual(0, Integer(Length(ScanText('unit U; interface function F: Integer; external ''kernel32.dll'';' +
    ' implementation end.'))));
  Assert.AreEqual(0, Integer(Length(ScanText('unit U; implementation begin LoadLibrary(''%APPDATA%\x.dll''); end;' +
    ' end.'))));
  Assert.AreEqual(0, Integer(Length(ScanText('unit U; implementation begin LoadLibrary(''liblzo.so''); end; end.'))));
end;

procedure TLibraryDeclarationsTests.ConstantsAreNotGuessed;
begin
  Assert.AreEqual(0, Integer(Length(ScanText('unit U; interface const cLib = ''x.dll''; ' +
    'function F: Integer; external cLib; implementation begin LoadLibrary(cLib); end; end.'))));
end;

procedure TLibraryDeclarationsTests.SameLibraryTwiceOnce;
begin
  Assert.AreEqual(1, Integer(Length(ScanText('unit U; implementation begin LoadLibrary(''a.dll''); ' +
    'LoadLibrary(''a.dll''); end; end.'))));
end;

procedure TLibraryDeclarationsTests.NormalizeNameAddsExtensionAndStripsPath;
begin
  Assert.AreEqual('libeay32.dll', TLibraryDeclarations.NormalizeName('libeay32'));
  Assert.AreEqual('libeay32.dll', TLibraryDeclarations.NormalizeName('C:\Tools\libeay32.dll'));
  Assert.AreEqual('', TLibraryDeclarations.NormalizeName('kernel32'));
  Assert.AreEqual('', TLibraryDeclarations.NormalizeName('$(Dir)\x.dll'));
  Assert.AreEqual('', TLibraryDeclarations.NormalizeName(''));
end;

{ TPeVersionTests }

procedure TPeVersionTests.ReadsFixedAndTextVersion;
var
  mVersion: TRuntimeVersion;
begin
  mVersion := TPeVersionReader.Read(TTestPeFile.WithVersion(1, 0, 2, 21, 'The OpenSSL Project', 'OpenSSL', 'Crypto'));
  Assert.IsTrue(mVersion.Valid);
  Assert.AreEqual('1.0.2.21', mVersion.FileVersion);
  Assert.AreEqual('1.0.2.21', mVersion.ProductVersion);
  Assert.AreEqual('The OpenSSL Project', mVersion.CompanyName);
  Assert.AreEqual('OpenSSL', mVersion.ProductName);
  Assert.AreEqual('Crypto', mVersion.FileDescription);
end;

procedure TPeVersionTests.ReadsPe32Plus;
var
  mVersion: TRuntimeVersion;
begin
  mVersion := TPeVersionReader.Read(TTestPeFile.WithVersion(12, 3, 4, 5, 'Firma', 'Produkt', 'Beschreibung', True));
  Assert.IsTrue(mVersion.Valid);
  Assert.AreEqual('12.3.4.5', mVersion.FileVersion);
  Assert.AreEqual('Firma', mVersion.CompanyName);
end;

procedure TPeVersionTests.NoResourcesIsInvalid;
begin
  Assert.IsFalse(TPeVersionReader.Read(TTestPeFile.WithoutResources).Valid);
end;

procedure TPeVersionTests.NoPeFileIsInvalid;
begin
  Assert.IsFalse(TPeVersionReader.Read(nil).Valid);
  Assert.IsFalse(TPeVersionReader.Read(TEncoding.UTF8.GetBytes('Das ist keine DLL, nur Text.')).Valid);
end;

procedure TPeVersionTests.TruncatedFileDoesNotFail;
var
  mBytes: TBytes;
  mLength: Integer;
begin
  mBytes := TTestPeFile.WithVersion(1, 2, 3, 4, 'A', 'B', 'C');
  for mLength := 0 to Length(mBytes) - 1 do
  begin
    // Jede abgeschnittene Fassung liefert ein Ergebnis, nie eine Ausnahme.
    TPeVersionReader.Read(Copy(mBytes, 0, mLength));
  end;
  Assert.IsTrue(True);
end;

{ TRuntimeFileFinderTests }

procedure TRuntimeFileFinderTests.DeclaredAndNeighbouringLibraries;
var
  mFiles: TFakeSbomFiles;
  mFileSystem: IRuntimeFileSystem;
  mDeclared: TArray<TDeclaredLibrary>;
  mFound: TArray<TRuntimeFile>;
begin
  mFiles := TFakeSbomFiles.Create;
  mFileSystem := mFiles;
  mFiles.AddBytes('C:\App\Win32\Release\libeay32.dll', TTestPeFile.WithVersion(1, 0, 2, 21, 'OpenSSL', 'OpenSSL', ''));
  mFiles.AddBytes('C:\App\Win32\Release\kernel32.dll', TTestPeFile.WithVersion(10, 0, 0, 1, 'Microsoft', 'Windows', ''));
  mFiles.AddBytes('C:\App\Win32\Release\helper.dll', TEncoding.UTF8.GetBytes('kein PE'));
  SetLength(mDeclared, 1);
  mDeclared[0].Name := 'libeay32.dll';
  mDeclared[0].UnitName := 'IdSSLOpenSSLHeaders';
  mDeclared[0].Declaration := 'LoadLibrary';
  mFound := TRuntimeFileFinder.Find(mFileSystem, 'C:\App\Win32\Release', mDeclared, nil, nil);
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('helper.dll', mFound[0].Name);
  Assert.AreEqual('next to the exe', mFound[0].Reason);
  Assert.AreEqual('', mFound[0].Version);
  Assert.AreNotEqual('', mFound[0].Sha256);
  Assert.AreEqual('libeay32.dll', mFound[1].Name);
  Assert.AreEqual('IdSSLOpenSSLHeaders (LoadLibrary)', mFound[1].Reason);
  Assert.AreEqual('1.0.2.21', mFound[1].Version);
  Assert.AreEqual('OpenSSL', mFound[1].Supplier);
  Assert.AreEqual(64, Integer(Length(mFound[1].Sha256)));
end;

procedure TRuntimeFileFinderTests.MissingDeclaredLibraryStaysListed;
var
  mFiles: TFakeSbomFiles;
  mFileSystem: IRuntimeFileSystem;
  mDeclared: TArray<TDeclaredLibrary>;
  mFound: TArray<TRuntimeFile>;
begin
  mFiles := TFakeSbomFiles.Create;
  mFileSystem := mFiles;
  mFiles.AddFolder('C:\App\Win32\Release');
  SetLength(mDeclared, 1);
  mDeclared[0].Name := 'codec.dll';
  mDeclared[0].UnitName := 'Codec';
  mDeclared[0].Declaration := 'external';
  mFound := TRuntimeFileFinder.Find(mFileSystem, 'C:\App\Win32\Release', mDeclared, nil, nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('codec.dll', mFound[0].Name);
  Assert.AreEqual('', mFound[0].FileName);
  Assert.AreEqual('', mFound[0].Sha256);
end;

procedure TRuntimeFileFinderTests.RuntimePackagesWithVersionSuffix;
var
  mFiles: TFakeSbomFiles;
  mFileSystem: IRuntimeFileSystem;
  mFound: TArray<TRuntimeFile>;
begin
  mFiles := TFakeSbomFiles.Create;
  mFileSystem := mFiles;
  mFiles.AddBytes('C:\Delphi\bin\vcl290.bpl', TTestPeFile.WithVersion(29, 0, 0, 1, 'Embarcadero', 'VCL', ''));
  mFiles.AddBytes('C:\Delphi\bin\vclx290.bpl', TTestPeFile.WithVersion(29, 0, 0, 1, 'Embarcadero', 'VCLX', ''));
  mFiles.AddBytes('C:\App\Win32\Release\MyPack.bpl', TTestPeFile.WithVersion(1, 1, 0, 0, 'Wir', 'MyPack', ''));
  mFound := TRuntimeFileFinder.Find(mFileSystem, 'C:\App\Win32\Release', nil, TArray<string>.Create('vcl', 'MyPack', 'rtl'),
    TArray<string>.Create('C:\Delphi\bin'));
  Assert.AreEqual(3, Integer(Length(mFound)));
  Assert.AreEqual('MyPack.bpl', mFound[0].Name);
  Assert.AreEqual('1.1.0.0', mFound[0].Version);
  Assert.AreEqual('rtl.bpl', mFound[1].Name);
  Assert.AreEqual('', mFound[1].FileName);
  // vcl liefert vcl290.bpl, nicht vclx290.bpl.
  Assert.AreEqual('vcl290.bpl', mFound[2].Name);
  Assert.AreEqual('runtime package', mFound[2].Reason);
  Assert.AreEqual('Embarcadero', mFound[2].Supplier);
end;

procedure TRuntimeFileFinderTests.WithoutExeFolderOnlyMissingFiles;
var
  mFiles: TFakeSbomFiles;
  mFileSystem: IRuntimeFileSystem;
  mDeclared: TArray<TDeclaredLibrary>;
  mFound: TArray<TRuntimeFile>;
begin
  mFiles := TFakeSbomFiles.Create;
  mFileSystem := mFiles;
  SetLength(mDeclared, 1);
  mDeclared[0].Name := 'a.dll';
  mFound := TRuntimeFileFinder.Find(mFileSystem, '', mDeclared, nil, nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('', mFound[0].FileName);
end;

procedure TRuntimeFileFinderTests.SortedByKindAndName;
var
  mFiles: TFakeSbomFiles;
  mFileSystem: IRuntimeFileSystem;
  mFound: TArray<TRuntimeFile>;
begin
  mFiles := TFakeSbomFiles.Create;
  mFileSystem := mFiles;
  mFiles.AddBytes('C:\Out\b.dll', TTestPeFile.WithVersion(1, 0, 0, 0, '', '', ''));
  mFiles.AddBytes('C:\Out\A.dll', TTestPeFile.WithVersion(1, 0, 0, 0, '', '', ''));
  mFiles.AddBytes('C:\Out\z.bpl', TTestPeFile.WithVersion(1, 0, 0, 0, '', '', ''));
  mFound := TRuntimeFileFinder.Find(mFileSystem, 'C:\Out', nil, TArray<string>.Create('z'), nil);
  Assert.AreEqual(3, Integer(Length(mFound)));
  Assert.AreEqual('z.bpl', mFound[0].Name);
  Assert.AreEqual('A.dll', mFound[1].Name);
  Assert.AreEqual('b.dll', mFound[2].Name);
end;

procedure TPeVersionTests.AbsurdOffsetsDoNotFail;
var
  mBytes: TBytes;
  mField, mLow: Integer;
begin
  // e_lfanew ($3C) und jedes 32-Bit-Feld dahinter nahe am größten Integer: ein Ergebnis, nie eine Ausnahme.
  mField := $3C;
  mBytes := TTestPeFile.WithVersion(1, 2, 3, 4, 'A', 'B', 'C');
  while mField <= Length(mBytes) - 4 do
  begin
    for mLow in TArray<Integer>.Create($FF, $FE, $FC, $F0) do
    begin
      mBytes := TTestPeFile.WithVersion(1, 2, 3, 4, 'A', 'B', 'C');
      mBytes[mField] := mLow;
      mBytes[mField + 1] := $FF;
      mBytes[mField + 2] := $FF;
      mBytes[mField + 3] := $7F;
      if (mField = $3C) and TPeVersionReader.Read(mBytes).Valid then
      begin
        Assert.Fail('Ohne PE-Kopf keine Version');
      end;
      TPeVersionReader.Read(mBytes);
    end;
    Inc(mField, 2);
  end;
  Assert.IsTrue(mField > $3C);
end;

end.
