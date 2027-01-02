unit Core.Linter.Corpus.Run.Tests;

// Tests der Ergebnisse eines Korpuslaufs (#3857): Ablage als JSON und Vergleich je Regel mit dem Vorlauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCorpusRunTests = class
  public
    /// <summary>Json und Parse geben Projekte, Zeiten, Fehler und Befunde zurück; Format 1.</summary>
    [Test]
    procedure JsonRoundTripKeepsRun;
    /// <summary>Leerer Text, kein Objekt oder anderes Format: False.</summary>
    [Test]
    procedure ParseRejectsOtherInput;
    /// <summary>Die Ablage enthält nur Datei, Zeile und Regel, keine Meldungstexte.</summary>
    [Test]
    procedure JsonHoldsNoMessages;
    /// <summary>Je Regel jetzt, vorher und Veränderung; neue und weggefallene Regeln werden genannt.</summary>
    [Test]
    procedure CompareCountsPerRule;
    /// <summary>Ohne Vorlauf: keine neuen oder weggefallenen Regeln, vorher 0.</summary>
    [Test]
    procedure CompareWithoutPrevious;
    /// <summary>Projekte, die in einem der Läufe fehlen oder scheiterten, ändern nichts an Veränderung, neuen und
    /// weggefallenen Regeln und werden einmal genannt; ihre Treffer jetzt zählen mit.</summary>
    [Test]
    procedure CompareUsesSharedProjects;
    /// <summary>Ein Projekt, das nur in einem der Läufe einen Symbolindex hatte, zählt nicht und ist genannt: Sonst
    /// erschienen alle Regeln, die ihn brauchen, als neu bzw. weggefallen (#4354).</summary>
    [Test]
    procedure CompareSkipsProjectsWithChangedIndex;
    /// <summary>Statt eines gescheiterten Projekts steht der letzte gute Stand mit dem Datum seines Laufs in der
    /// Ablage, auch über mehrere Läufe; der nächste Vergleich nennt es.</summary>
    [Test]
    procedure KeepFailedKeepsLastGoodState;
    /// <summary>Alle Befunde aller Projekte; Summe der Units.</summary>
    [Test]
    procedure FindingsAndUnitsOverAllProjects;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Core.Linter.Corpus.List,
  Core.Linter.Corpus.List.TestSupport,
  Core.Linter.Corpus.Run;

function Project(const AName: string; AUnits: Integer; const AFindings: TArray<TCorpusFinding>): TCorpusProjectRun;
begin
  Result := Default(TCorpusProjectRun);
  Result.Name := AName;
  Result.Units := AUnits;
  Result.Milliseconds := 1500;
  Result.Findings := AFindings;
end;

function SampleRun: TCorpusRun;
begin
  Result := Default(TCorpusRun);
  Result.Date := 46000.5;
  Result.Parallel := 2;
  Result.Milliseconds := 4000;
  Result.Projects := [Project('jvcl', 10, [CorpusFinding('jvcl', 'run/JvA.pas', 'unused-variable', 3),
    CorpusFinding('jvcl', 'run/JvB.pas', 'unused-variable', 8),
    CorpusFinding('jvcl', 'run/JvB.pas', 'empty-except', 9)]),
    Project('Indy', 4, [CorpusFinding('Indy', 'Lib/IdTCP.pas', 'unused-variable', 12)])];
end;

/// <summary>SampleRun, in dem Indy scheiterte.</summary>
function FailedRun: TCorpusRun;
begin
  Result := SampleRun;
  Result.Date := 46001.5;
  Result.Projects[1].Error := 'git clone: 128';
  Result.Projects[1].Findings := nil;
end;

{ TCorpusRunTests }

procedure TCorpusRunTests.JsonRoundTripKeepsRun;
var
  mJson: string;
  mRun, mStored: TCorpusRun;
begin
  mStored := SampleRun;
  mStored.Projects[1].Error := 'git clone: 128';
  mStored.Projects[0].KeptFrom := 45999.5;
  mStored.Projects[0].WithoutIndex := True;
  mJson := TCorpusRuns.Json(mStored);
  Assert.AreEqual(1, TJsonRead.FormatOf(mJson));
  Assert.IsTrue(TCorpusRuns.Parse(mJson, mRun));
  Assert.AreEqual(2, mRun.Parallel);
  Assert.AreEqual(Int64(4000), mRun.Milliseconds);
  Assert.AreEqual(Double(46000.5), Double(mRun.Date), 1 / SecsPerDay);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mRun.Projects)));
  Assert.AreEqual('Indy', mRun.Projects[1].Name);
  Assert.AreEqual(4, mRun.Projects[1].Units);
  Assert.AreEqual(Int64(1500), mRun.Projects[1].Milliseconds);
  Assert.AreEqual('git clone: 128', mRun.Projects[1].Error);
  Assert.AreEqual(Double(45999.5), Double(mRun.Projects[0].KeptFrom), 1 / SecsPerDay);
  Assert.AreEqual(Double(0), Double(mRun.Projects[1].KeptFrom), 'aus diesem Lauf');
  Assert.IsTrue(mRun.Projects[0].WithoutIndex);
  Assert.IsFalse(mRun.Projects[1].WithoutIndex);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mRun.Projects[0].Findings)));
  Assert.AreEqual('jvcl', mRun.Projects[0].Findings[2].Project);
  Assert.AreEqual('run/JvB.pas', mRun.Projects[0].Findings[2].FileName);
  Assert.AreEqual(9, mRun.Projects[0].Findings[2].Line);
  Assert.AreEqual('empty-except', mRun.Projects[0].Findings[2].RuleId);
end;

procedure TCorpusRunTests.ParseRejectsOtherInput;
var
  mRun: TCorpusRun;
begin
  Assert.IsFalse(TCorpusRuns.Parse('', mRun));
  Assert.IsFalse(TCorpusRuns.Parse('[1]', mRun));
  Assert.IsFalse(TCorpusRuns.Parse('{"format": 2, "projects": []}', mRun));
end;

procedure TCorpusRunTests.JsonHoldsNoMessages;
var
  mJson: string;
begin
  mJson := TCorpusRuns.Json(SampleRun);
  Assert.IsFalse(mJson.Contains('message'), mJson);
  Assert.IsTrue(mJson.Contains('"rule"'), mJson);
end;

procedure TCorpusRunTests.CompareCountsPerRule;
var
  mPrevious, mNow: TCorpusRun;
  mComparison: TCorpusComparison;
begin
  mPrevious := SampleRun;
  mPrevious.Projects[0].Findings := [CorpusFinding('jvcl', 'a.pas', 'unused-variable', 1),
    CorpusFinding('jvcl', 'a.pas', 'old-rule', 2)];
  mNow := SampleRun;
  mComparison := TCorpusRuns.Compare(mNow, mPrevious, True);
  Assert.IsTrue(mComparison.HasPrevious);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mComparison.Rules)));
  Assert.AreEqual('unused-variable', mComparison.Rules[0].RuleId, 'meiste Treffer zuerst');
  Assert.AreEqual(3, mComparison.Rules[0].Current);
  Assert.AreEqual(2, mComparison.Rules[0].Before);
  Assert.AreEqual(1, mComparison.Rules[0].Delta);
  Assert.AreEqual('empty-except', mComparison.Rules[1].RuleId);
  Assert.AreEqual('old-rule', mComparison.Rules[2].RuleId);
  Assert.AreEqual(-1, mComparison.Rules[2].Delta);
  Assert.AreEqual('empty-except', string.Join(',', mComparison.NewRules));
  Assert.AreEqual('old-rule', string.Join(',', mComparison.DroppedRules));
end;

procedure TCorpusRunTests.CompareWithoutPrevious;
var
  mComparison: TCorpusComparison;
begin
  mComparison := TCorpusRuns.Compare(SampleRun, Default(TCorpusRun), False);
  Assert.IsFalse(mComparison.HasPrevious);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mComparison.Rules)));
  Assert.AreEqual(0, mComparison.Rules[0].Before);
  Assert.AreEqual(NativeInt(0), NativeInt(Length(mComparison.NewRules)));
  Assert.AreEqual(NativeInt(0), NativeInt(Length(mComparison.DroppedRules)));
end;

procedure TCorpusRunTests.CompareUsesSharedProjects;
var
  mPrevious, mNow: TCorpusRun;
  mComparison: TCorpusComparison;
begin
  mPrevious := SampleRun;
  mPrevious.Projects := mPrevious.Projects + [Project('weg', 1, [CorpusFinding('weg', 'a.pas', 'old-rule', 1)])];
  mNow := FailedRun;
  mNow.Projects := mNow.Projects + [Project('neu', 1, [CorpusFinding('neu', 'a.pas', 'new-rule', 1),
    CorpusFinding('neu', 'a.pas', 'unused-variable', 2)])];
  mComparison := TCorpusRuns.Compare(mNow, mPrevious, True);
  Assert.AreEqual('Indy,neu,weg', string.Join(',', mComparison.SkippedProjects));
  Assert.AreEqual('', string.Join(',', mComparison.NewRules));
  Assert.AreEqual('', string.Join(',', mComparison.DroppedRules));
  Assert.AreEqual(3, Integer(Length(mComparison.Rules)), 'ohne old-rule');
  Assert.AreEqual('unused-variable', mComparison.Rules[0].RuleId);
  Assert.AreEqual(3, mComparison.Rules[0].Current);
  Assert.AreEqual(2, mComparison.Rules[0].Before);
  Assert.AreEqual(0, mComparison.Rules[0].Delta);
end;

procedure TCorpusRunTests.CompareSkipsProjectsWithChangedIndex;
var
  mPrevious, mNow: TCorpusRun;
  mComparison: TCorpusComparison;
begin
  mPrevious := SampleRun;
  mPrevious.Projects[1].WithoutIndex := True;
  mNow := SampleRun;
  mNow.Projects[1].Findings := mNow.Projects[1].Findings + [CorpusFinding('Indy', 'a.pas', 'index-rule', 1)];
  mComparison := TCorpusRuns.Compare(mNow, mPrevious, True);
  Assert.AreEqual('Indy', string.Join(',', mComparison.IndexChangedProjects));
  Assert.AreEqual('', string.Join(',', mComparison.SkippedProjects));
  Assert.AreEqual('', string.Join(',', mComparison.NewRules));
  mComparison := TCorpusRuns.Compare(mPrevious, mNow, True);
  Assert.AreEqual('Indy', string.Join(',', mComparison.IndexChangedProjects), 'Index weggefallen');
  Assert.AreEqual('', string.Join(',', mComparison.DroppedRules));
  mNow.Projects[1].WithoutIndex := True;
  mComparison := TCorpusRuns.Compare(mNow, mPrevious, True);
  Assert.AreEqual('', string.Join(',', mComparison.IndexChangedProjects), 'beide ohne');
  Assert.AreEqual('index-rule', string.Join(',', mComparison.NewRules));
end;

procedure TCorpusRunTests.KeepFailedKeepsLastGoodState;
var
  mStored: TCorpusRun;
  mComparison: TCorpusComparison;
begin
  Assert.AreEqual('git clone: 128', TCorpusRuns.KeepFailed(FailedRun, Default(TCorpusRun)).Projects[1].Error);
  mStored := TCorpusRuns.KeepFailed(FailedRun, SampleRun);
  mStored := TCorpusRuns.KeepFailed(FailedRun, mStored);
  Assert.AreEqual('', mStored.Projects[1].Error);
  Assert.AreEqual(1, Integer(Length(mStored.Projects[1].Findings)));
  Assert.AreEqual(Double(46000.5), Double(mStored.Projects[1].KeptFrom), 'Datum des guten Laufs');
  Assert.AreEqual(Double(0), Double(mStored.Projects[0].KeptFrom));
  mComparison := TCorpusRuns.Compare(SampleRun, mStored, True);
  Assert.AreEqual('', string.Join(',', mComparison.SkippedProjects));
  Assert.AreEqual('Indy (2025-12-09)', string.Join(',', mComparison.OlderProjects));
  Assert.AreEqual(0, mComparison.Rules[0].Delta);
end;

procedure TCorpusRunTests.FindingsAndUnitsOverAllProjects;
begin
  Assert.AreEqual(NativeInt(4), NativeInt(Length(TCorpusRuns.Findings(SampleRun))));
  Assert.AreEqual(14, TCorpusRuns.Units(SampleRun));
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusRunTests);

end.
