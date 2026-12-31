unit Atlas.IDE.Build.ChangeCost.Providers.Tracking.Tests;

// Tests des Verfolgers der Kosten einer Änderung (#2636): Baseline beim ersten Sehen, offene Dateien bis zum
// nächsten Build, Anfrage mit Baselines und Messungen, Antwort mit Schätzung, Hinweis nur bei geändertem
// interface, Aufräumen nach dem Build und Speichern der Messungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ChangeCost.Contract,
  Atlas.IDE.Build.ChangeCost.Providers.Tracking;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasChangeCostTrackerTests = class
  private
    FTracker: TAtlasChangeCostTracker;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstSightBecomesBaseline;
    [Test]
    procedure RequestListsSavedAndOpenFilesOnce;
    [Test]
    procedure InterfaceChangeShowsHintWithCount;
    [Test]
    procedure ImplementationChangeShowsNothing;
    [Test]
    procedure OpenFilesStayUntilTheNextBuild;
    [Test]
    procedure BuildFinishedClearsAndRenewsBaselines;
    [Test]
    procedure EstimateSecondsAndLevel;
    [Test]
    procedure PendingGraphShowsPendingHint;
    [Test]
    procedure MeasuresAreRequestedAndCapped;
    [Test]
    procedure MeasuresRoundTripAndIgnoreGarbage;
    [Test]
    procedure BuildWithoutMeasureAddsNone;
    [Test]
    procedure UnreadableAnswerIsRejected;
    [Test]
    procedure FilesWithoutSignatureAreIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON;

const
  cFile = 'C:\P\Atlas.Base.pas';
  cOther = 'C:\P\Atlas.Other.pas';

function Answer(const AFile, ASignature, AKind: string; AUnits: Integer; const AEstimate: string): string;
begin
  Result := '{"files":[{"file":"' + StringReplace(AFile, '\', '\\', [rfReplaceAll]) + '","signature":"' + ASignature +
    '","kind":"' + AKind + '"}],"interfaceFiles":' + IntToStr(Ord(AKind = 'interface')) + ',"recompileCount":' +
    IntToStr(AUnits) + ',"units":["A","B"],"estimate":' + AEstimate + ',"graph":"current","generation":1}';
end;

procedure TAtlasChangeCostTrackerTests.Setup;
begin
  FTracker := TAtlasChangeCostTracker.Create;
end;

procedure TAtlasChangeCostTrackerTests.TearDown;
begin
  FTracker.Free;
  FTracker := nil;
end;

procedure TAtlasChangeCostTrackerTests.FirstSightBecomesBaseline;
begin
  Assert.AreEqual('', FTracker.BaselineOf(cFile));
  Assert.IsTrue(FTracker.Apply(Answer(cFile, 'aaa.0.bbb', 'unknown', 0, '{"known":false}')));
  Assert.AreEqual('aaa.0.bbb', FTracker.BaselineOf(cFile));
  Assert.AreEqual('aaa.0.bbb', FTracker.BaselineOf(LowerCase(cFile)), 'ohne Groß-/Kleinschreibung');
  Assert.IsFalse(FTracker.Hint.Visible);
  // Ein späterer Stand ersetzt die Baseline nicht.
  Assert.IsTrue(FTracker.Apply(Answer(cFile, 'ccc.0.ddd', 'interface', 3, '{"known":false}')));
  Assert.AreEqual('aaa.0.bbb', FTracker.BaselineOf(cFile));
end;

procedure TAtlasChangeCostTrackerTests.RequestListsSavedAndOpenFilesOnce;
var
  mRoot: TJSONObject;
  mFiles: TJSONArray;
begin
  FTracker.Apply(Answer(cOther, 'x.0.y', 'interface', 1, '{"known":false}'));
  mRoot := TJSONObject.ParseJSONValue(FTracker.Request(cFile)) as TJSONObject;
  try
    mFiles := mRoot.GetValue('files') as TJSONArray;
    Assert.AreEqual(2, Integer(mFiles.Count), 'gespeicherte Datei und die offene');
    Assert.AreEqual(cFile, (mFiles.Items[0] as TJSONObject).GetValue('uri').Value);
    Assert.AreEqual('', (mFiles.Items[0] as TJSONObject).GetValue('baseline').Value, 'noch nie gesehen');
    Assert.AreEqual('x.0.y', (mFiles.Items[1] as TJSONObject).GetValue('baseline').Value);
    Assert.AreEqual(cOther, (mFiles.Items[1] as TJSONObject).GetValue('uri').Value, 'Name wie gemeldet');
  finally
    mRoot.Free;
  end;
  mRoot := TJSONObject.ParseJSONValue(FTracker.Request(cOther)) as TJSONObject;
  try
    Assert.AreEqual(1, (mRoot.GetValue('files') as TJSONArray).Count, 'dieselbe Datei nur einmal');
    Assert.AreEqual(10, (mRoot.GetValue('limit') as TJSONNumber).AsInt);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasChangeCostTrackerTests.InterfaceChangeShowsHintWithCount;
var
  mHint: TAtlasChangeHint;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 412, '{"known":false}'));
  mHint := FTracker.Hint;
  Assert.IsTrue(mHint.Visible);
  Assert.AreEqual(412, mHint.Units);
  Assert.AreEqual(1, mHint.Files);
  Assert.AreEqual('Atlas.Base', mHint.FirstUnit);
  Assert.AreEqual('A,B', string.Join(',', mHint.Names));
  Assert.IsFalse(mHint.EstimateKnown);
end;

procedure TAtlasChangeCostTrackerTests.ImplementationChangeShowsNothing;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'a.0.c', 'implementation', 0, '{"known":false}'));
  Assert.IsFalse(FTracker.Hint.Visible);
end;

procedure TAtlasChangeCostTrackerTests.OpenFilesStayUntilTheNextBuild;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 5, '{"known":false}'));
  // Eine andere Datei wird gespeichert, ohne dass sich ihr interface ändert: die erste bleibt offen.
  FTracker.Apply(Answer(cOther, 'x.0.y', 'unchanged', 5, '{"known":false}'));
  Assert.IsTrue(FTracker.Hint.Visible);
  // Ändert sich die Datei zurück auf die Baseline, ist sie nicht mehr offen.
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unchanged', 0, '{"known":false}'));
  Assert.IsFalse(FTracker.Hint.Visible);
end;

procedure TAtlasChangeCostTrackerTests.BuildFinishedClearsAndRenewsBaselines;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 5, '{"known":false}'));
  FTracker.BuildFinished(70000, 412);
  Assert.IsFalse(FTracker.Hint.Visible, 'Hinweis verschwindet nach dem Build');
  Assert.AreEqual('c.0.b', FTracker.BaselineOf(cFile), 'der übersetzte Stand ist die neue Baseline');
  Assert.AreEqual(1, FTracker.MeasureCount);
  Assert.IsTrue(FTracker.Apply(Answer(cFile, 'c.0.b', 'unchanged', 0, '{"known":false}')));
  Assert.IsFalse(FTracker.Hint.Visible);
end;

procedure TAtlasChangeCostTrackerTests.EstimateSecondsAndLevel;
var
  mHint: TAtlasChangeHint;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 412,
    '{"known":true,"reliable":true,"level":"high","samples":4,"basis":"units","milliseconds":70400}'));
  mHint := FTracker.Hint;
  Assert.IsTrue(mHint.EstimateKnown);
  Assert.IsTrue(mHint.EstimateReliable);
  Assert.AreEqual(70, mHint.Seconds);
  Assert.AreEqual('high', mHint.Level);
  Assert.AreEqual(4, mHint.Samples);
  Assert.AreEqual('units', mHint.Basis);
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 412,
    '{"known":true,"reliable":false,"level":"medium","samples":3,"basis":"units"}'));
  mHint := FTracker.Hint;
  Assert.IsTrue(mHint.EstimateKnown);
  Assert.IsFalse(mHint.EstimateReliable, 'große Streuung: nur die Stufe');
  Assert.AreEqual('medium', mHint.Level);
end;

procedure TAtlasChangeCostTrackerTests.PendingGraphShowsPendingHint;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply('{"files":[{"file":"C:\\P\\Atlas.Base.pas","signature":"c.0.b","kind":"interface"}],' +
    '"interfaceFiles":1,"pending":true,"graph":"pending","generation":-1}');
  Assert.IsTrue(FTracker.Hint.Visible);
  Assert.IsTrue(FTracker.Hint.Pending);
  Assert.AreEqual(0, FTracker.Hint.Units);
end;

procedure TAtlasChangeCostTrackerTests.MeasuresAreRequestedAndCapped;
var
  mIndex: Integer;
  mRoot, mFirst: TJSONObject;
  mMeasures: TJSONArray;
begin
  for mIndex := 1 to 25 do
  begin
    FTracker.BuildFinished(1000 + mIndex, 10);
  end;
  Assert.AreEqual(TAtlasChangeCostTracker.cMaxMeasures, FTracker.MeasureCount);
  mRoot := TJSONObject.ParseJSONValue(FTracker.Request(cFile)) as TJSONObject;
  try
    mMeasures := mRoot.GetValue<TJSONArray>('measures');
    Assert.AreEqual(TAtlasChangeCostTracker.cMaxMeasures, Integer(mMeasures.Count));
    mFirst := mMeasures.Items[0] as TJSONObject;
    Assert.AreEqual(1006, mFirst.GetValue<Integer>('durationMs'), 'die ältesten fielen weg');
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasChangeCostTrackerTests.MeasuresRoundTripAndIgnoreGarbage;
var
  mOther: TAtlasChangeCostTracker;
begin
  FTracker.BuildFinished(2000, 20);
  FTracker.BuildFinished(3000, 30);
  mOther := TAtlasChangeCostTracker.Create;
  try
    mOther.LoadMeasures(FTracker.MeasuresJson);
    Assert.AreEqual(2, mOther.MeasureCount);
    Assert.AreEqual(FTracker.MeasuresJson, mOther.MeasuresJson);
    mOther.LoadMeasures('kein json');
    Assert.AreEqual(0, mOther.MeasureCount);
    mOther.LoadMeasures('[{"durationMs":0,"units":4},{"units":3},5,{"durationMs":100,"units":2}]');
    Assert.AreEqual(1, mOther.MeasureCount, 'nur der gültige Eintrag');
    mOther.LoadMeasures('{"durationMs":100}');
    Assert.AreEqual(0, mOther.MeasureCount);
  finally
    mOther.Free;
  end;
end;

procedure TAtlasChangeCostTrackerTests.BuildWithoutMeasureAddsNone;
begin
  FTracker.BuildFinished(0, 10);
  FTracker.BuildFinished(1000, 0);
  FTracker.BuildFinished(-5, 3);
  Assert.AreEqual(0, FTracker.MeasureCount);
end;

procedure TAtlasChangeCostTrackerTests.UnreadableAnswerIsRejected;
begin
  Assert.IsFalse(FTracker.Apply(''));
  Assert.IsFalse(FTracker.Apply('kein json'));
  Assert.IsFalse(FTracker.Apply('[1,2]'));
  Assert.IsFalse(FTracker.Apply('{"graph":"current"}'), 'ohne files');
end;

procedure TAtlasChangeCostTrackerTests.FilesWithoutSignatureAreIgnored;
begin
  FTracker.Apply(Answer(cFile, 'a.0.b', 'unknown', 0, '{"known":false}'));
  FTracker.Apply(Answer(cFile, 'c.0.b', 'interface', 3, '{"known":false}'));
  Assert.IsTrue(FTracker.Hint.Visible);
  // Programm oder Package: Der Server liefert keinen Fingerabdruck; die Datei fällt aus der Liste.
  FTracker.Apply(Answer(cFile, '', 'unknown', 0, '{"known":false}'));
  Assert.IsFalse(FTracker.Hint.Visible);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangeCostTrackerTests);

end.
