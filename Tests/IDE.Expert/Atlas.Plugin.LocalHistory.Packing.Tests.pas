unit Atlas.Plugin.LocalHistory.Packing.Tests;

// Inhalte des lokalen Verlaufs packen, entpacken und prüfen (#4005).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasLocalHistoryPackingTests = class
  private
    /// <summary>Packt ABytes, entpackt sie und prüft, dass dasselbe herauskommt.</summary>
    procedure CheckRoundTrip(const ABytes: TBytes);
  public
    [Test]
    procedure RoundTripKeepsEveryByte;
    [Test]
    procedure EmptyContentSurvives;
    [Test]
    procedure SourceTextShrinks;
    /// <summary>Der Hash ist SHA-256, damit sich Inhalte auch mit fremden Werkzeugen prüfen lassen.</summary>
    [Test]
    procedure HashIsSha256InLowerCase;
    [Test]
    procedure DamagedContentIsRejected;
    [Test]
    procedure ContentOfAnotherHashIsRejected;
  end;

implementation

uses
  Atlas.Plugin.LocalHistory.Packing;

const
  /// <summary>SHA-256 des leeren Inhalts und von „abc“ (FIPS 180-2).</summary>
  cHashOfNothing = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
  cHashOfAbc = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

{ TAtlasLocalHistoryPackingTests }

procedure TAtlasLocalHistoryPackingTests.CheckRoundTrip(const ABytes: TBytes);
var
  mBytes: TBytes;
begin
  Assert.IsTrue(TAtlasLocalHistoryPacking.TryUnpack(TAtlasLocalHistoryPacking.Pack(ABytes),
    TAtlasLocalHistoryPacking.HashOf(ABytes), mBytes));
  Assert.AreEqual(Integer(Length(ABytes)), Integer(Length(mBytes)));
  Assert.IsTrue((Length(ABytes) = 0) or CompareMem(@ABytes[0], @mBytes[0], Length(ABytes)));
end;

procedure TAtlasLocalHistoryPackingTests.RoundTripKeepsEveryByte;
const
  cLength = 200000;
var
  mBytes: TBytes;
  mIndex: Integer;
begin
  SetLength(mBytes, cLength);
  for mIndex := 0 to High(mBytes) do
  begin
    mBytes[mIndex] := Byte((mIndex * 7) xor (mIndex shr 8));
  end;
  CheckRoundTrip(mBytes);
  CheckRoundTrip(TEncoding.UTF8.GetBytes('unit Straße;' + #13#10 + 'end.'));
end;

procedure TAtlasLocalHistoryPackingTests.EmptyContentSurvives;
begin
  CheckRoundTrip(nil);
end;

procedure TAtlasLocalHistoryPackingTests.SourceTextShrinks;
var
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes(StringOfChar(Char('a'), 5000) + StringOfChar(Char('b'), 5000));
  Assert.IsTrue(Length(TAtlasLocalHistoryPacking.Pack(mBytes)) < Length(mBytes) div 10);
end;

procedure TAtlasLocalHistoryPackingTests.HashIsSha256InLowerCase;
begin
  Assert.AreEqual(cHashOfNothing, TAtlasLocalHistoryPacking.HashOf(nil));
  Assert.AreEqual(cHashOfAbc, TAtlasLocalHistoryPacking.HashOf(TEncoding.UTF8.GetBytes('abc')));
end;

procedure TAtlasLocalHistoryPackingTests.DamagedContentIsRejected;
var
  mPacked, mBytes: TBytes;
  mHash: string;
begin
  mBytes := TEncoding.UTF8.GetBytes('begin end.');
  mHash := TAtlasLocalHistoryPacking.HashOf(mBytes);
  mPacked := TAtlasLocalHistoryPacking.Pack(mBytes);
  Assert.IsFalse(TAtlasLocalHistoryPacking.TryUnpack(nil, mHash, mBytes), 'leer');
  Assert.IsFalse(TAtlasLocalHistoryPacking.TryUnpack(Copy(mPacked, 0, 4), mHash, mBytes), 'nur der Kopf');
  Assert.IsFalse(TAtlasLocalHistoryPacking.TryUnpack(Copy(mPacked, 0, Length(mPacked) - 6), mHash, mBytes),
    'abgeschnitten');
  mPacked[4] := mPacked[4] xor $FF;
  Assert.IsFalse(TAtlasLocalHistoryPacking.TryUnpack(mPacked, mHash, mBytes), 'verändert');
  Assert.IsTrue(mBytes = nil);
end;

procedure TAtlasLocalHistoryPackingTests.ContentOfAnotherHashIsRejected;
var
  mBytes: TBytes;
begin
  Assert.IsFalse(TAtlasLocalHistoryPacking.TryUnpack(
    TAtlasLocalHistoryPacking.Pack(TEncoding.UTF8.GetBytes('abd')), cHashOfAbc, mBytes));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryPackingTests);

end.
