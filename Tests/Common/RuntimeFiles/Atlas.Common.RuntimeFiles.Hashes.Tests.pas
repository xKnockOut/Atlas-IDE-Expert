unit Atlas.Common.RuntimeFiles.Hashes.Tests;

// Tests des Hashs einer Datei (#573, #4005): bekannte Werte, leere Datei, mehr als ein Leseblock, fehlende Datei.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuntimeHashesTests = class
  private
    FFolder: string;
    /// <summary>SHA-256 einer Datei mit den Bytes ABytes.</summary>
    function HashOf(const ABytes: TBytes): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KnownContent;
    [Test]
    procedure EmptyFile;
    /// <summary>Gelesen wird in Blöcken von 64 KB: knapp darunter, genau und darüber.</summary>
    [Test]
    [TestCase('Below', '65535')]
    [TestCase('Exactly', '65536')]
    [TestCase('Above', '65537')]
    [TestCase('ThreeBlocks', '150000')]
    procedure SeveralBlocks(ASize: Integer);
    [Test]
    procedure MissingFile;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Hashes,
  Atlas.Common.RuntimeFiles.Hashes,
  Atlas.Tests.TempFolder;

procedure TRuntimeHashesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuntimeHashes' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
end;

procedure TRuntimeHashesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TRuntimeHashesTests.HashOf(const ABytes: TBytes): string;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'Datei.bin');
  TFile.WriteAllBytes(mFile, ABytes);
  Result := TRuntimeHashes.Sha256OfFile(mFile);
end;

procedure TRuntimeHashesTests.KnownContent;
begin
  Assert.AreEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    HashOf(TBytes.Create(Ord('a'), Ord('b'), Ord('c'))));
end;

procedure TRuntimeHashesTests.EmptyFile;
begin
  Assert.AreEqual('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', HashOf(nil));
end;

procedure TRuntimeHashesTests.SeveralBlocks(ASize: Integer);
var
  mBytes: TBytes;
  I: Integer;
begin
  SetLength(mBytes, ASize);
  for I := 0 to High(mBytes) do
  begin
    mBytes[I] := Byte(I mod 251);
  end;
  Assert.AreEqual(TTextHashes.Sha256(mBytes), HashOf(mBytes));
end;

procedure TRuntimeHashesTests.MissingFile;
begin
  Assert.AreEqual('', TRuntimeHashes.Sha256OfFile(TPath.Combine(FFolder, 'Fehlt.bin')));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuntimeHashesTests);

end.
