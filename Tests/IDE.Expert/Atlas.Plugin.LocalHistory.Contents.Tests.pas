unit Atlas.Plugin.LocalHistory.Contents.Tests;

// Inhalte des lokalen Verlaufs auf der Platte (#4005): ablegen, lesen, beschädigte ersetzen und aufräumen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.LocalHistory.Contents;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasLocalHistoryContentsTests = class
  private
    FFolder: string;
    FContents: TAtlasLocalHistoryContents;
    /// <summary>Legt AText ab und liefert den Hash.</summary>
    function Put(const AText: string): string;
    /// <summary>Text zu AHash; '?' ohne Inhalt.</summary>
    function Get(const AHash: string): string;
    /// <summary>Dateien der Ablage.</summary>
    function Files: TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StoredContentComesBack;
    [Test]
    procedure SizeIsThatOfTheFile;
    [Test]
    procedure SameContentIsStoredOnce;
    [Test]
    procedure DamagedContentIsNotReadable;
    [Test]
    procedure DamagedContentIsReplaced;
    [Test]
    procedure RemoveDeletesOnlyTheNamed;
    /// <summary>Ein Hash aus einem von Hand geänderten Index ist nie ein Pfad.</summary>
    [Test]
    procedure StrangeHashTouchesNoFile;
    [Test]
    procedure RemoveUnknownKeepsKnown;
    [Test]
    procedure RemoveUnknownWithoutFolderDoesNothing;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.LocalHistory.Packing;

{ TAtlasLocalHistoryContentsTests }

procedure TAtlasLocalHistoryContentsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-verlauf-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FContents := TAtlasLocalHistoryContents.Create(TPath.Combine(FFolder, 'contents'));
end;

procedure TAtlasLocalHistoryContentsTests.TearDown;
begin
  FreeAndNil(FContents);
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasLocalHistoryContentsTests.Put(const AText: string): string;
var
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes(AText);
  Result := TAtlasLocalHistoryPacking.HashOf(mBytes);
  FContents.Put(Result, mBytes);
end;

function TAtlasLocalHistoryContentsTests.Get(const AHash: string): string;
var
  mBytes: TBytes;
begin
  Result := '?';
  if FContents.TryGet(AHash, mBytes) then
  begin
    Result := TEncoding.UTF8.GetString(mBytes);
  end;
end;

function TAtlasLocalHistoryContentsTests.Files: TArray<string>;
begin
  Result := TDirectory.GetFiles(FFolder, '*', TSearchOption.soAllDirectories);
end;

procedure TAtlasLocalHistoryContentsTests.StoredContentComesBack;
begin
  Assert.AreEqual('procedure Grüße;', Get(Put('procedure Grüße;')));
  Assert.AreEqual('', Get(Put('')), 'leere Datei');
  Assert.AreEqual('?', Get(TAtlasLocalHistoryPacking.HashOf(TEncoding.UTF8.GetBytes('nie abgelegt'))));
end;

procedure TAtlasLocalHistoryContentsTests.SizeIsThatOfTheFile;
var
  mBytes: TBytes;
  mSize: Int64;
begin
  mBytes := TEncoding.UTF8.GetBytes(StringOfChar('x', 5000));
  mSize := FContents.Put(TAtlasLocalHistoryPacking.HashOf(mBytes), mBytes);
  Assert.IsTrue(mSize = TFile.GetSize(Files[0]));
  Assert.IsTrue(mSize < 500, 'gepackt');
  Assert.IsTrue(mSize = FContents.Put(TAtlasLocalHistoryPacking.HashOf(mBytes), mBytes), 'zweites Mal');
end;

procedure TAtlasLocalHistoryContentsTests.SameContentIsStoredOnce;
begin
  Put('eins');
  Put('zwei');
  Put('eins');
  Assert.AreEqual(2, Integer(Length(Files)));
end;

procedure TAtlasLocalHistoryContentsTests.DamagedContentIsNotReadable;
var
  mHash: string;
begin
  mHash := Put('eins');
  TFile.WriteAllBytes(Files[0], TBytes.Create(1, 2, 3));
  Assert.AreEqual('?', Get(mHash));
end;

procedure TAtlasLocalHistoryContentsTests.DamagedContentIsReplaced;
var
  mHash: string;
begin
  mHash := Put('eins');
  TFile.WriteAllBytes(Files[0], TBytes.Create(1, 2, 3));
  Put('eins');
  Assert.AreEqual('eins', Get(mHash));
end;

procedure TAtlasLocalHistoryContentsTests.RemoveDeletesOnlyTheNamed;
var
  mFirst, mSecond: string;
begin
  mFirst := Put('eins');
  mSecond := Put('zwei');
  FContents.Remove(TArray<string>.Create(mFirst, TAtlasLocalHistoryPacking.HashOf(nil)));
  Assert.AreEqual('?', Get(mFirst));
  Assert.AreEqual('zwei', Get(mSecond));
end;

procedure TAtlasLocalHistoryContentsTests.StrangeHashTouchesNoFile;
var
  mOutside: string;
begin
  Put('eins');
  mOutside := TPath.Combine(FFolder, 'fremd.txt');
  TFile.WriteAllText(mOutside, 'fremd');
  Assert.AreEqual('?', Get('../../fremd.txt'));
  FContents.Remove(TArray<string>.Create('', '../../fremd.txt', '..\..\fremd.txt', mOutside));
  Assert.IsTrue(TFile.Exists(mOutside));
end;

procedure TAtlasLocalHistoryContentsTests.RemoveUnknownKeepsKnown;
var
  mKnown: TDictionary<string, Int64>;
  mFirst, mSecond: string;
begin
  mFirst := Put('eins');
  mSecond := Put('zwei');
  TFile.WriteAllText(ExtractFilePath(Files[0]) + 'rest.tmp', 'Rest eines Abbruchs');
  mKnown := TDictionary<string, Int64>.Create;
  try
    mKnown.Add(mSecond, 1);
    FContents.RemoveUnknown(mKnown);
  finally
    mKnown.Free;
  end;
  Assert.AreEqual('?', Get(mFirst));
  Assert.AreEqual('zwei', Get(mSecond));
  Assert.AreEqual(1, Integer(Length(Files)));
end;

procedure TAtlasLocalHistoryContentsTests.RemoveUnknownWithoutFolderDoesNothing;
var
  mKnown: TDictionary<string, Int64>;
begin
  mKnown := TDictionary<string, Int64>.Create;
  try
    FContents.RemoveUnknown(mKnown);
  finally
    mKnown.Free;
  end;
  Assert.IsFalse(TDirectory.Exists(FFolder));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryContentsTests);

end.
