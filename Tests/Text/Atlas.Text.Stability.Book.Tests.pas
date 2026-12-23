unit Atlas.Text.Stability.Book.Tests;

// Tests für Atlas.Text.Stability.Book (#4016): eine Zeile JSON je Ereignis, beschädigte Zeilen überspringen,
// Aufbewahrung, Anhängen und Aufräumen der Datei, keine Projekt- und Unitnamen im Buch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  TStabilityBookTests = class
  private
    FFolder: string;
    function FileName: string;
    /// <summary>Ein Ereignis, dahinter der abgerissene Rest ATorn, dann noch ein Ereignis: Beide müssen lesbar
    /// bleiben, der Rest zählt als eine beschädigte Zeile.</summary>
    procedure CheckAppendAfter(const ATorn: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LineKeepsAllFields;
    [Test]
    procedure EachKindHasItsName;
    [Test]
    procedure ParseSkipsBrokenLines;
    [Test]
    procedure RecentDropsOldAndBrokenLines;
    [Test]
    procedure LineLeavesOutMarkedNames;
    [Test]
    procedure CompilerEventKeepsOnlyCodes;
    [Test]
    procedure CompilerCodeWithoutCodeIsEmpty;
    [Test]
    procedure CompilerCodeLeavesOutUnitNames;
    [Test]
    procedure CompilerCodeEndsAtPunctuation;
    [Test]
    procedure AppendWritesOneLinePerEvent;
    [Test]
    procedure AppendAfterTornLineStartsNewLine;
    [Test]
    procedure AppendAfterNullBytesStartsNewLine;
    [Test]
    procedure AppendKeepsUmlauts;
    [Test]
    procedure CompactRemovesOldEventsOnce;
    /// <summary>Aufräumen schreibt gültige Zeilen unverändert zurück: Aus „F2084 URW1147“ darf nicht „F2084“ werden.
    /// </summary>
    [Test]
    procedure CompactKeepsBothCompilerCodes;
    /// <summary>PeekText liest mit, während ein anderer die Datei offen hält.</summary>
    [Test]
    procedure PeekDoesNotWaitForOthers;
    [Test]
    procedure LoadOfMissingFileIsEmpty;
    /// <summary>Ein abgerissenes Zeichen (ungültiges UTF-8) kostet nur seine Zeile: Delphis TEncoding.UTF8 wirft dabei
    /// für den ganzen Text.</summary>
    [Test]
    procedure InvalidBytesCostOnlyTheirLine;
    [Test]
    procedure ReadTextOfMissingFileIsEmptyWithoutError;
    [Test]
    procedure ClearEmptiesTheBookAndKeepsItUsable;
    [Test]
    procedure ClearOfMissingFileCreatesNothing;
    [Test]
    procedure DefaultFileLiesInTheLocalAtlasFolder;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Text.LogMarks,
  Atlas.Text.Stability.Contract,
  Atlas.Text.Stability.Book,
  Atlas.Tests.TempFolder;

const
  cNow = 46000.5;

function HangEvent(ATimeUtc: TDateTime): TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.TimeUtc := ATimeUtc;
  Result.Kind := TStabilityKind.Hang;
  Result.AtlasVersion := '2.5.0-rc.3';
  Result.DelphiVersion := 'Delphi 12';
  Result.Feature := 'Atlas-Struktur';
  Result.DurationMs := 2100;
  Result.ThresholdMs := 1000;
end;

function CompilerEvent(const ADetail: string): TStabilityEvent;
begin
  Result := HangEvent(cNow);
  Result.Kind := TStabilityKind.CompilerInternal;
  Result.Feature := '';
  Result.DurationMs := 0;
  Result.ThresholdMs := 0;
  Result.Detail := ADetail;
  Result.AddressSpaceMb := 3600;
end;

{ TStabilityBookTests }

procedure TStabilityBookTests.ClearEmptiesTheBookAndKeepsItUsable;
var
  mError: string;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 1), mError), mError);
  Assert.IsTrue(TStabilityBook.Clear(FileName, mError), mError);
  Assert.AreEqual(0, Integer(Length(TStabilityBook.Load(FileName).Events)));
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow), mError), mError);
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
end;

procedure TStabilityBookTests.ClearOfMissingFileCreatesNothing;
var
  mError: string;
begin
  Assert.IsTrue(TStabilityBook.Clear(FileName, mError), 'noch kein Buch ist kein Fehler');
  Assert.AreEqual('', mError);
  Assert.IsFalse(FileExists(FileName));
end;

procedure TStabilityBookTests.InvalidBytesCostOnlyTheirLine;
const
  // Erstes Byte von „ä“ ohne das zweite.
  cTornChar: array[0..0] of Byte = ($C3);
var
  mStream: TFileStream;
  mError: string;
  mRead: TStabilityRead;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 100), mError), mError);
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow), mError), mError);
  mStream := TFileStream.Create(FileName, fmOpenReadWrite);
  try
    // In die Version der ersten Zeile: Das JSON bliebe mit einem Ersatzzeichen gültig.
    mStream.Position := Pos('2.5.0', TStabilityBook.LineOf(HangEvent(cNow - 100))) - 1;
    mStream.WriteBuffer(cTornChar[0], 1);
  finally
    mStream.Free;
  end;
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual(1, mRead.Skipped);
  Assert.IsTrue(TStabilityBook.Compact(FileName, cNow, 90), 'Aufräumen entfernt die beschädigte Zeile');
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual(0, mRead.Skipped);
end;

procedure TStabilityBookTests.ReadTextOfMissingFileIsEmptyWithoutError;
var
  mText, mError: string;
begin
  mText := 'alt';
  Assert.IsTrue(TStabilityBook.ReadText(FileName, mText, mError), 'noch kein Buch ist kein Fehler');
  Assert.AreEqual('', mText);
  Assert.AreEqual('', mError);
end;

procedure TStabilityBookTests.DefaultFileLiesInTheLocalAtlasFolder;
begin
  Assert.AreEqual(TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'stability.jsonl'), TStabilityBook.DefaultFile);
end;

procedure TStabilityBookTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Stability-' + IntToStr(Random(MaxInt)));
end;

procedure TStabilityBookTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TStabilityBookTests.FileName: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Atlas'), TStabilityBook.cFileName);
end;

procedure TStabilityBookTests.CheckAppendAfter(const ATorn: string);
var
  mError: string;
  mRead: TStabilityRead;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 1), mError), mError);
  TFile.AppendAllText(FileName, ATorn, TEncoding.ASCII);
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow), mError), mError);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(2, Integer(Length(mRead.Events)));
  Assert.AreEqual(1, mRead.Skipped);
end;

procedure TStabilityBookTests.LineKeepsAllFields;
var
  mEvent, mRead: TStabilityEvent;
begin
  mEvent := HangEvent(EncodeDate(2026, 12, 15) + EncodeTime(16, 42, 7, 0));
  mEvent.Detail := 'Aufklappen';
  mEvent.Count := 2;
  mEvent.AddressSpaceMb := 1234;
  Assert.IsTrue(TStabilityBook.TryParseLine(TStabilityBook.LineOf(mEvent), mRead));
  Assert.AreEqual(mEvent.TimeUtc, mRead.TimeUtc, 1 / (24 * 3600));
  Assert.IsTrue(mRead.Kind = TStabilityKind.Hang);
  Assert.AreEqual('2.5.0-rc.3', mRead.AtlasVersion);
  Assert.AreEqual('Delphi 12', mRead.DelphiVersion);
  Assert.AreEqual('Atlas-Struktur', mRead.Feature);
  Assert.AreEqual('Aufklappen', mRead.Detail);
  Assert.AreEqual(Int64(2100), mRead.DurationMs);
  Assert.AreEqual(1000, mRead.ThresholdMs);
  Assert.AreEqual(2, mRead.Count);
  Assert.AreEqual(1234, mRead.AddressSpaceMb);
end;

procedure TStabilityBookTests.EachKindHasItsName;
const
  cNames: array[TStabilityKind] of string = ('"crash"', '"hang"', '"trip"', '"serverCrash"', '"compilerInternal"',
    '"brake"');
var
  mKind: TStabilityKind;
  mEvent, mRead: TStabilityEvent;
  mLine: string;
begin
  for mKind := Low(TStabilityKind) to High(TStabilityKind) do
  begin
    mEvent := HangEvent(cNow);
    mEvent.Kind := mKind;
    mLine := TStabilityBook.LineOf(mEvent);
    Assert.IsTrue(mLine.Contains(cNames[mKind]), mLine);
    Assert.IsFalse(mLine.Contains(#10), mLine);
    Assert.IsTrue(TStabilityBook.TryParseLine(mLine, mRead), mLine);
    Assert.IsTrue(mRead.Kind = mKind, mLine);
  end;
end;

procedure TStabilityBookTests.ParseSkipsBrokenLines;
var
  mRead: TStabilityRead;
  mGood: string;
begin
  mGood := TStabilityBook.LineOf(HangEvent(cNow));
  mRead := TStabilityBook.Parse(mGood + #10 + '{kaputt' + #13#10 + #10 +
    '{"kind":"unknown","t":"2026-12-15T10:00:00Z"}' + #10 + '{"kind":"hang"}' + #10 + '[1,2]' + #10 + mGood + #10 +
    Copy(mGood, 1, 20));
  Assert.AreEqual(2, Integer(Length(mRead.Events)));
  Assert.AreEqual(5, mRead.Skipped);
end;

procedure TStabilityBookTests.RecentDropsOldAndBrokenLines;
var
  mText: string;
  mRead: TStabilityRead;
begin
  mText := TStabilityBook.LineOf(HangEvent(cNow - 100)) + #10 + '{kaputt' + #10 +
    TStabilityBook.LineOf(HangEvent(cNow - 10)) + #10 + TStabilityBook.LineOf(HangEvent(cNow - 89.5)) + #10;
  mRead := TStabilityBook.Parse(TStabilityBook.Recent(mText, cNow, 90));
  Assert.AreEqual(2, Integer(Length(mRead.Events)));
  Assert.AreEqual(0, mRead.Skipped);
  Assert.AreEqual(cNow - 10, mRead.Events[0].TimeUtc, 1 / (24 * 3600));
  Assert.AreEqual('', TStabilityBook.Recent('', cNow, 90));
end;

procedure TStabilityBookTests.LineLeavesOutMarkedNames;
var
  mEvent, mRead: TStabilityEvent;
  mLine: string;
begin
  mEvent := HangEvent(cNow);
  mEvent.Feature := 'Atlas-Struktur ' + TLogMarks.Name('Kasse.Main');
  mEvent.Detail := 'Exception in ' + TLogMarks.Path('C:\Projekte\Kasse\Kasse.dpr');
  mEvent.Kind := TStabilityKind.Trip;
  mLine := TStabilityBook.LineOf(mEvent);
  Assert.IsFalse(mLine.Contains('Kasse'), mLine);
  Assert.IsTrue(TStabilityBook.TryParseLine(mLine, mRead));
  Assert.AreEqual('Atlas-Struktur', mRead.Feature);
  Assert.AreEqual('Exception in', mRead.Detail);
end;

procedure TStabilityBookTests.CompilerEventKeepsOnlyCodes;
var
  mLine: string;
  mRead: TStabilityEvent;
begin
  mLine := TStabilityBook.LineOf(CompilerEvent('[dcc32 Fatal Error] Kasse.Main.pas(12): F2084 Internal Error: ' +
    'URW1147'));
  Assert.IsFalse(mLine.Contains('Kasse'), mLine);
  Assert.IsTrue(TStabilityBook.TryParseLine(mLine, mRead));
  Assert.AreEqual('F2084 URW1147', mRead.Detail);
  Assert.AreEqual(3600, mRead.AddressSpaceMb);
end;

procedure TStabilityBookTests.CompilerCodeWithoutCodeIsEmpty;
begin
  Assert.AreEqual('', TStabilityBook.CompilerCode('Fehler in Unit Kasse2084.Main'));
  Assert.AreEqual('F2084', TStabilityBook.CompilerCode('F2084 Internal Error'));
  Assert.AreEqual('F2084 C1234', TStabilityBook.CompilerCode('F2084 Internal Error: C1234 in X.pas'));
end;

procedure TStabilityBookTests.CompilerCodeLeavesOutUnitNames;
begin
  Assert.AreEqual('F2084 URW1147', TStabilityBook.CompilerCode(
    '[dcc32 Fatal Error] U1234.pas(12): F2084 Internal Error: URW1147'));
  Assert.AreEqual('F2084 C1234', TStabilityBook.CompilerCode('F2084 Internal Error: C1234 in unit FRM0815'));
  Assert.AreEqual('F2084', TStabilityBook.CompilerCode('C:\Kasse\U1234.pas(7): F2084 Interner Fehler in U1234'));
  Assert.AreEqual('F2084 S8016', TStabilityBook.CompilerCode('[dcc64 Fatal Error] FRM0815(3): F2084 Error:S8016'));
end;

procedure TStabilityBookTests.CompilerCodeEndsAtPunctuation;
begin
  Assert.AreEqual('F2084 URW1147', TStabilityBook.CompilerCode('error F2084: F2084 Internal Error: URW1147.'));
  Assert.AreEqual('F2084 L1496', TStabilityBook.CompilerCode('F2084: Interner Fehler: L1496, Zeile 3'));
end;

procedure TStabilityBookTests.AppendWritesOneLinePerEvent;
var
  mError, mText: string;
  mRead: TStabilityRead;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 1), mError), mError);
  Assert.IsTrue(TStabilityBook.Append(FileName, CompilerEvent('F2084'), mError), mError);
  mText := TFile.ReadAllText(FileName, TEncoding.UTF8);
  Assert.AreEqual(2, Integer(Length(mText.Trim.Split([#10]))), mText);
  Assert.IsTrue(mText.EndsWith(#10), mText);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(2, Integer(Length(mRead.Events)));
  Assert.IsTrue(mRead.Events[1].Kind = TStabilityKind.CompilerInternal);
end;

procedure TStabilityBookTests.AppendAfterTornLineStartsNewLine;
begin
  CheckAppendAfter('{"t":"2026-12-1');
end;

procedure TStabilityBookTests.AppendAfterNullBytesStartsNewLine;
begin
  CheckAppendAfter('{"t":"2026-12-1' + #0#0#0);
end;

procedure TStabilityBookTests.AppendKeepsUmlauts;
var
  mEvent: TStabilityEvent;
  mError: string;
begin
  mEvent := HangEvent(cNow);
  mEvent.Feature := 'Atlas-Prüfung';
  mEvent.Detail := 'Größe ändern';
  Assert.IsTrue(TStabilityBook.Append(FileName, mEvent, mError), mError);
  mEvent := TStabilityBook.Load(FileName).Events[0];
  Assert.AreEqual('Atlas-Prüfung', mEvent.Feature);
  Assert.AreEqual('Größe ändern', mEvent.Detail);
end;

procedure TStabilityBookTests.CompactRemovesOldEventsOnce;
var
  mError: string;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 120), mError), mError);
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 3), mError), mError);
  Assert.IsTrue(TStabilityBook.Compact(FileName, cNow, 90));
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
  Assert.IsFalse(TStabilityBook.Compact(FileName, cNow, 90));
  Assert.IsFalse(TStabilityBook.Compact(FileName + '.fehlt', cNow, 90));
end;

procedure TStabilityBookTests.PeekDoesNotWaitForOthers;
var
  mError, mText: string;
  mViewer: TFileStream;
begin
  Assert.IsTrue(TStabilityBook.PeekText(FileName, mText, mError), 'noch kein Buch');
  Assert.AreEqual('', mText);
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow), mError), mError);
  mViewer := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Assert.IsTrue(TStabilityBook.PeekText(FileName, mText, mError), mError);
  finally
    mViewer.Free;
  end;
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Parse(mText).Events)));
end;

procedure TStabilityBookTests.CompactKeepsBothCompilerCodes;
var
  mError: string;
begin
  Assert.IsTrue(TStabilityBook.Append(FileName, HangEvent(cNow - 120), mError), mError);
  Assert.IsTrue(TStabilityBook.Append(FileName, CompilerEvent('F2084: Interner Fehler: URW1147'), mError), mError);
  Assert.IsTrue(TStabilityBook.Compact(FileName, cNow, 90));
  Assert.IsFalse(TStabilityBook.Compact(FileName, cNow, 90));
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
  Assert.AreEqual('F2084 URW1147', TStabilityBook.Load(FileName).Events[0].Detail);
end;

procedure TStabilityBookTests.LoadOfMissingFileIsEmpty;
var
  mRead: TStabilityRead;
begin
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(0, Integer(Length(mRead.Events)));
  Assert.AreEqual(0, mRead.Skipped);
end;

initialization
  TDUnitX.RegisterTestFixture(TStabilityBookTests);

end.
