unit Atlas.Text.SelfTest.ResultFile.Tests;

// Tests für die Ablage des letzten Selbsttests (#3638): Hin- und Rückweg, fehlende Angaben, kaputte und neuere
// Dateien, Zählung, Dateiname und Ordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSelfTestFileTests = class
  public
    /// <summary>Alles, was geschrieben wird, kommt beim Lesen wieder heraus.</summary>
    [Test]
    procedure RoundTripKeepsEverything;
    /// <summary>Ohne Fehlschlag, Schritt, Datei und Auszug stehen diese Angaben nicht in der Datei.</summary>
    [Test]
    procedure OptionalFieldsStayAway;
    [Test]
    procedure RejectsBrokenAndNewerFiles;
    /// <summary>Ein unbekanntes Ergebnis zählt als nicht gelaufen.</summary>
    [Test]
    procedure UnknownOutcomeCountsAsNotRun;
    [Test]
    procedure CountsOutcomesAndFindsIds;
    /// <summary>Dateinamen sortieren nach der Zeit; der Ordner liegt unter dem Basisordner.</summary>
    [Test]
    procedure FileNameSortsByTimeAndFolderBelowBase;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.SelfTest.ResultFile;

function Item(const AId, AOutcome: string; AMs: Int64): TSelfTestCase;
begin
  Result := Default(TSelfTestCase);
  Result.Id := AId;
  Result.Title := 'Title ' + AId;
  Result.Area := 'Hover';
  Result.Outcome := AOutcome;
  Result.DurationMs := AMs;
end;

function Sample: TSelfTestFile;
var
  mFailed: TSelfTestCase;
begin
  Result := Default(TSelfTestFile);
  Result.SetId := 'smoke';
  Result.SetTitle := 'Smoke tests';
  Result.AtlasVersion := '2.5.0';
  Result.StartedAtUtc := EncodeDateTime(2026, 12, 8, 15, 41, 20, 0);
  Result.FinishedAtUtc := EncodeDateTime(2026, 12, 8, 15, 42, 5, 0);
  Result.DurationMs := 45000;
  mFailed := Item('RT4.2', TSelfTestFiles.cOutcomeFailed, 5012);
  mFailed.FileName := 'C:\P\Tests\Ide\Scenarios\smoke.json';
  mFailed.Line := 41;
  mFailed.StepNumber := 3;
  mFailed.StepCount := 3;
  mFailed.StepText := 'WaitFor hover.text';
  mFailed.Failure.Kind := 'mismatch';
  mFailed.Failure.Probe := 'hover.text';
  mFailed.Failure.Compare := 'contains';
  mFailed.Failure.Expected := 'TWarenkorb';
  mFailed.Failure.Actual := 'TObject';
  mFailed.Failure.ElapsedMs := 5012;
  mFailed.Failure.MaxMs := 5000;
  mFailed.Failure.Message := 'Der Prüfpunkt lieferte einen anderen Wert.';
  mFailed.Failure.StepNumber := 3;
  mFailed.Log := TArray<string>.Create('line one', 'Exception: boom');
  Result.Cases := TArray<TSelfTestCase>.Create(Item('RT4.1', TSelfTestFiles.cOutcomePassed, 312), mFailed,
    Item('RT9.1', TSelfTestFiles.cOutcomeManual, 0));
end;

procedure TSelfTestFileTests.RoundTripKeepsEverything;
var
  mFile: TSelfTestFile;
  mCase: TSelfTestCase;
begin
  Assert.IsTrue(TSelfTestFiles.Parse(TSelfTestFiles.ToJson(Sample), mFile));
  Assert.AreEqual('smoke', mFile.SetId);
  Assert.AreEqual('Smoke tests', mFile.SetTitle);
  Assert.AreEqual('2.5.0', mFile.AtlasVersion);
  Assert.AreEqual(Int64(45000), mFile.DurationMs);
  Assert.AreEqual(EncodeDateTime(2026, 12, 8, 15, 42, 5, 0), mFile.FinishedAtUtc);
  Assert.AreEqual(3, Integer(Length(mFile.Cases)));
  mCase := mFile.Cases[1];
  Assert.AreEqual('RT4.2', mCase.Id);
  Assert.AreEqual('Title RT4.2', mCase.Title);
  Assert.AreEqual('Hover', mCase.Area);
  Assert.AreEqual('failed', mCase.Outcome);
  Assert.AreEqual(Int64(5012), mCase.DurationMs);
  Assert.AreEqual(41, mCase.Line);
  Assert.AreEqual(3, mCase.StepNumber);
  Assert.AreEqual(3, mCase.StepCount);
  Assert.AreEqual('WaitFor hover.text', mCase.StepText);
  Assert.AreEqual('mismatch', mCase.Failure.Kind);
  Assert.AreEqual('hover.text', mCase.Failure.Probe);
  Assert.AreEqual('TWarenkorb', mCase.Failure.Expected);
  Assert.AreEqual('TObject', mCase.Failure.Actual);
  Assert.AreEqual(5012, mCase.Failure.ElapsedMs);
  Assert.AreEqual(5000, mCase.Failure.MaxMs);
  Assert.AreEqual(3, mCase.Failure.StepNumber);
  Assert.AreEqual(2, Integer(Length(mCase.Log)));
  Assert.AreEqual('Exception: boom', mCase.Log[1]);
end;

procedure TSelfTestFileTests.OptionalFieldsStayAway;
var
  mJson: string;
  mFile: TSelfTestFile;
begin
  mFile := Sample;
  mFile.Cases := TArray<TSelfTestCase>.Create(Item('A1', TSelfTestFiles.cOutcomePassed, 7));
  mJson := TSelfTestFiles.ToJson(mFile);
  Assert.IsFalse(mJson.Contains('"failure"'));
  Assert.IsFalse(mJson.Contains('"step"'));
  Assert.IsFalse(mJson.Contains('"log"'));
  Assert.IsFalse(mJson.Contains('"file"'));
  Assert.IsFalse(mJson.Contains('"line"'));
  Assert.IsTrue(mJson.Contains('"format":1'));
  Assert.IsTrue(mJson.Contains('"summary"'));
end;

procedure TSelfTestFileTests.RejectsBrokenAndNewerFiles;
var
  mFile: TSelfTestFile;
begin
  Assert.IsFalse(TSelfTestFiles.Parse('', mFile));
  Assert.IsFalse(TSelfTestFiles.Parse('not json', mFile));
  Assert.IsFalse(TSelfTestFiles.Parse('{"format":1}', mFile), 'ohne Satz');
  Assert.IsFalse(TSelfTestFiles.Parse('{"format":99,"set":"x","scenarios":[]}', mFile), 'neueres Format');
  Assert.IsTrue(TSelfTestFiles.Parse('{"format":1,"set":"x"}', mFile), 'ohne Szenarien');
  Assert.AreEqual(0, mFile.Total);
end;

procedure TSelfTestFileTests.UnknownOutcomeCountsAsNotRun;
var
  mFile: TSelfTestFile;
begin
  Assert.IsTrue(TSelfTestFiles.Parse('{"format":1,"set":"x","scenarios":[{"id":"A","outcome":"weird"},{"id":"B"}]}',
    mFile));
  Assert.AreEqual('notRun', mFile.Cases[0].Outcome);
  Assert.AreEqual('notRun', mFile.Cases[1].Outcome);
  Assert.IsFalse(TSelfTestFiles.IsOutcome('weird'));
  Assert.IsTrue(TSelfTestFiles.IsOutcome('manual'));
end;

procedure TSelfTestFileTests.CountsOutcomesAndFindsIds;
var
  mFile: TSelfTestFile;
begin
  mFile := Sample;
  Assert.AreEqual(3, mFile.Total);
  Assert.AreEqual(1, mFile.Count('passed'));
  Assert.AreEqual(1, mFile.Count('failed'));
  Assert.AreEqual(1, mFile.Count('manual'));
  Assert.AreEqual(1, mFile.Failed);
  mFile.Cases[0].Outcome := TSelfTestFiles.cOutcomeInvalid;
  Assert.AreEqual(2, mFile.Failed, 'ungültig zählt als Fehlschlag');
  Assert.IsTrue(mFile.Cases[0].IsFailure);
  Assert.AreEqual(1, mFile.IndexOf('rt4.2'), 'Groß- und Kleinschreibung egal');
  Assert.AreEqual(-1, mFile.IndexOf('nope'));
end;

procedure TSelfTestFileTests.FileNameSortsByTimeAndFolderBelowBase;
var
  mEarly, mLate: string;
begin
  mEarly := TSelfTestFiles.FileName(EncodeDateTime(2026, 12, 8, 9, 5, 7, 0));
  mLate := TSelfTestFiles.FileName(EncodeDateTime(2026, 12, 8, 15, 42, 5, 0));
  Assert.AreEqual('20261208-090507.json', mEarly);
  Assert.IsTrue(CompareStr(mEarly, mLate) < 0);
  Assert.AreEqual('C:\Atlas' + PathDelim + 'selftest', TSelfTestFiles.Folder('C:\Atlas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TSelfTestFileTests);

end.
