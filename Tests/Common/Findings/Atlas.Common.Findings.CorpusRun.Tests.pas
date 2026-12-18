unit Atlas.Common.Findings.CorpusRun.Tests;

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
    /// <summary>Alle Befunde aller Projekte; Summe der Units.</summary>
    [Test]
    procedure FindingsAndUnitsOverAllProjects;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Common.Findings.Corpus,
  Atlas.Common.Findings.CorpusRun;

function Finding(const AProject, AFile, ARule: string; ALine: Integer): TCorpusFinding;
begin
  Result.Project := AProject;
  Result.FileName := AFile;
  Result.RuleId := ARule;
  Result.Line := ALine;
end;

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
  Result.Projects := [Project('jvcl', 10, [Finding('jvcl', 'run/JvA.pas', 'unused-variable', 3),
    Finding('jvcl', 'run/JvB.pas', 'unused-variable', 8), Finding('jvcl', 'run/JvB.pas', 'empty-except', 9)]),
    Project('Indy', 4, [Finding('Indy', 'Lib/IdTCP.pas', 'unused-variable', 12)])];
  Result.Projects[1].Error := 'git clone: 128';
end;

{ TCorpusRunTests }

procedure TCorpusRunTests.JsonRoundTripKeepsRun;
var
  mJson: string;
  mRun: TCorpusRun;
begin
  mJson := TCorpusRuns.Json(SampleRun);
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
  mPrevious.Projects[0].Findings := [Finding('jvcl', 'a.pas', 'unused-variable', 1),
    Finding('jvcl', 'a.pas', 'old-rule', 2)];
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

procedure TCorpusRunTests.FindingsAndUnitsOverAllProjects;
begin
  Assert.AreEqual(NativeInt(4), NativeInt(Length(TCorpusRuns.Findings(SampleRun))));
  Assert.AreEqual(14, TCorpusRuns.Units(SampleRun));
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusRunTests);

end.
