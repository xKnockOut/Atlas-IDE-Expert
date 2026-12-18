unit Core.IndexResolutionStatus.Tests;

// Tests der Auflösungsgüte für den Status des Servers (#3958): Zählung im Hintergrund, älterer Stand während einer
// neuen Zählung, keine Zählung während eines Indexaufbaus und Pause zwischen zwei Zählungen.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.IndexResolutionStatus;

type
  [TestFixture]
  TCoreIndexResolutionStatusTests = class
  private
    FIndex: ISymbolIndex;
    FStatus: TCoreIndexResolutionStatus;
    FTexts: TDictionary<string, string>;
    /// <summary>Unit AName mit der Routine ARoutine (Kopf und Rumpf) in Index und Texte.</summary>
    procedure AddUnit(const AName, ARoutine: string);
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function Filled: TServerStatus;
    function NewStatus(APauseMs: Integer): TCoreIndexResolutionStatus;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der erste Abruf startet die Zählung und weiß noch nichts; danach stehen die Zahlen im Status.
    /// </summary>
    [Test]
    procedure FirstFillCountsInTheBackground;
    /// <summary>Nach einer Änderung am Index kommt der alte Stand als älter, bis die neue Zählung fertig ist.
    /// </summary>
    [Test]
    procedure NewGenerationShowsOlderStateUntilCounted;
    [Test]
    procedure NoCountWhileTheIndexBuilds;
    /// <summary>Innerhalb der Pause nach einer Zählung startet keine neue; der alte Stand bleibt sichtbar.</summary>
    [Test]
    procedure PauseDelaysTheNextCount;
    [Test]
    procedure WithoutIndexNothingIsKnown;
    /// <summary>Scheitert die Zählung, bleibt der Status ohne Auflösung, ohne Ausnahme; danach wird neu gezählt.
    /// </summary>
    [Test]
    procedure FailedCountLeavesStatusIntact;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Gaps;

const
  cFolder = 'C:\R\';
  /// <summary>Nur eindeutige Verwendungen (Lauf).</summary>
  cSure = 'procedure Lauf;'#10'begin'#10'  Lauf;'#10'end;';
  /// <summary>Variant, V und Machwas; Machwas am Variant ist nicht aufgelöst.</summary>
  cVariant = 'procedure Lauf(V: Variant);'#10'begin'#10'  V.Machwas;'#10'end;';

procedure TCoreIndexResolutionStatusTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FStatus := NewStatus(0);
end;

procedure TCoreIndexResolutionStatusTests.TearDown;
begin
  FreeAndNil(FStatus);
  FreeAndNil(FTexts);
  FIndex := nil;
end;

function TCoreIndexResolutionStatusTests.NewStatus(APauseMs: Integer): TCoreIndexResolutionStatus;
begin
  Result := TCoreIndexResolutionStatus.Create(ReadText, APauseMs);
end;

procedure TCoreIndexResolutionStatusTests.AddUnit(const AName, ARoutine: string);
var
  mText: string;
begin
  mText := 'unit ' + AName + ';'#10'interface'#10'implementation'#10 + ARoutine + #10'end.';
  FTexts.AddOrSetValue(cFolder + AName + '.pas', mText);
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, cFolder + AName + '.pas', nil));
end;

function TCoreIndexResolutionStatusTests.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FTexts.TryGetValue(AFileName, AText);
end;

function TCoreIndexResolutionStatusTests.Filled: TServerStatus;
begin
  Result := Default(TServerStatus);
  FStatus.Fill(FIndex, nil, Result);
end;

procedure TCoreIndexResolutionStatusTests.FirstFillCountsInTheBackground;
var
  mStatus: TServerStatus;
begin
  AddUnit('A1', cSure);
  AddUnit('B1', cVariant);
  Assert.IsFalse(Filled.IndexResolutionKnown, 'erste Zählung läuft noch');
  FStatus.WaitIdle;
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexResolutionKnown);
  Assert.IsFalse(mStatus.IndexResolution.Stale);
  Assert.IsTrue(mStatus.IndexResolution.Usages >= 3, 'Lauf, V, Machwas');
  Assert.IsTrue(mStatus.IndexResolution.Unresolved >= 1, 'Machwas am Variant');
  Assert.AreEqual(mStatus.IndexResolution.Usages, mStatus.IndexResolution.Sure + mStatus.IndexResolution.Uncertain +
    mStatus.IndexResolution.Unresolved);
  Assert.AreEqual(1, FStatus.Counts);
end;

procedure TCoreIndexResolutionStatusTests.NewGenerationShowsOlderStateUntilCounted;
var
  mStatus: TServerStatus;
  mFirst: Integer;
begin
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  mFirst := Filled.IndexResolution.Usages;
  Assert.IsTrue(mFirst > 0);
  AddUnit('B1', cVariant);
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexResolutionKnown);
  Assert.IsTrue(mStatus.IndexResolution.Stale);
  Assert.AreEqual(mFirst, mStatus.IndexResolution.Usages, 'alter Stand');
  FStatus.WaitIdle;
  mStatus := Filled;
  Assert.IsFalse(mStatus.IndexResolution.Stale);
  Assert.IsTrue(mStatus.IndexResolution.Usages > mFirst, 'neuer Stand mit B1');
end;

procedure TCoreIndexResolutionStatusTests.NoCountWhileTheIndexBuilds;
var
  mGaps: IIndexGaps;
begin
  AddUnit('A1', cSure);
  Assert.IsTrue(Supports(FIndex, IIndexGaps, mGaps));
  mGaps.BeginBuild;
  try
    Assert.IsFalse(Filled.IndexResolutionKnown);
    FStatus.WaitIdle;
    Assert.AreEqual(0, FStatus.Counts, 'kein Lauf während des Aufbaus');
  finally
    mGaps.EndBuild;
  end;
  Filled;
  FStatus.WaitIdle;
  Assert.IsTrue(Filled.IndexResolutionKnown);
end;

procedure TCoreIndexResolutionStatusTests.PauseDelaysTheNextCount;
const
  cLongPauseMs = 3600000;
var
  mStatus: TServerStatus;
  mFirst: Integer;
begin
  FreeAndNil(FStatus);
  FStatus := NewStatus(cLongPauseMs);
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  mFirst := Filled.IndexResolution.Usages;
  AddUnit('B1', cVariant);
  mStatus := Filled;
  FStatus.WaitIdle;
  Assert.AreEqual(1, FStatus.Counts, 'keine zweite Zählung in der Pause');
  Assert.IsTrue(mStatus.IndexResolution.Stale);
  Assert.AreEqual(mFirst, Filled.IndexResolution.Usages);
end;

procedure TCoreIndexResolutionStatusTests.WithoutIndexNothingIsKnown;
var
  mStatus: TServerStatus;
begin
  mStatus := Default(TServerStatus);
  FStatus.Fill(nil, nil, mStatus);
  Assert.IsFalse(mStatus.IndexResolutionKnown);
  Assert.AreEqual(0, FStatus.Counts);
end;

procedure TCoreIndexResolutionStatusTests.FailedCountLeavesStatusIntact;
var
  mFail: Boolean;
begin
  FreeAndNil(FStatus);
  mFail := True;
  FStatus := TCoreIndexResolutionStatus.Create(
    function(const AFileName: string; out AText: string): Boolean
    begin
      if mFail then
      begin
        raise EInOutError.Create('nicht lesbar');
      end;
      Result := ReadText(AFileName, AText);
    end, 0);
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  Assert.IsFalse(Filled.IndexResolutionKnown, 'Fehler kommt nicht als Ausnahme');
  mFail := False;
  Filled;
  FStatus.WaitIdle;
  Assert.IsTrue(Filled.IndexResolutionKnown);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreIndexResolutionStatusTests);

end.
