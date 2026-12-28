unit Atlas.Plugin.Build.Steps.Tests;

// Tests für die Schritte eines Builds (#2302): Aufbau, Abbruchstelle, Beachtung, Summe und die Meldung an den Server.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasBuildStepsTests = class
  public
    /// <summary>Make setzt Dauer auf "vom Dienst zu messen"; At, WithDetail und Took hängen an, ohne das Original zu
    /// ändern.</summary>
    [Test]
    procedure MakeAndAttach;
    /// <summary>Erster abbrechender Schritt; ohne Abbruch -1.</summary>
    [Test]
    procedure FindsCancellingStep;
    /// <summary>Befund und Abbruch verlangen den Ablauf auch bei build.summary aus, Bestanden und Nichtgelaufen
    /// nicht.</summary>
    [Test]
    procedure AttentionOnlyForFindingAndCancel;
    /// <summary>Nur gemessene Dauern zählen.</summary>
    [Test]
    procedure TotalCountsMeasuredOnly;
    /// <summary>Das Feld steps der Meldung an den Server; optionale Felder nur mit Wert.</summary>
    [Test]
    procedure JsonForServer;
    /// <summary>Settled: Lief der Teilnehmer, behält ein gemeldetes Ergebnis und bekommt die gemessene Dauer;
    /// bricht er ab, ist es Cancelled; lief er nicht, Skipped ohne Dauer. Eine eigene Dauer bleibt.</summary>
    [Test]
    procedure SettledFollowsRunAndCancel;
    /// <summary>Der Ablaufspeicher: Schritte vor dem Compile warten je Projekt (Großschreibung egal) und werden
    /// mit dem Compile zum Ablauf; Add hängt an den letzten Ablauf.</summary>
    [Test]
    procedure RunLogFinishesPendingSteps;
    /// <summary>Nach einem Abbruch erscheint der Compile als nicht gelaufen; das Wartende ist weg.</summary>
    [Test]
    procedure RunLogCancelledSkipsCompile;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Build.Steps;

procedure TAtlasBuildStepsTests.MakeAndAttach;
var
  mBase, mStep: TAtlasBuildStep;
begin
  mBase := TAtlasBuildStep.Make('gate', 'Prüfung', TAtlasBuildStepResult.Cancelled, '1 Fehler');
  Assert.AreEqual(Int64(-1), mBase.DurationMs, 'ungemessen');
  mStep := mBase.At('C:\P\uKasse.pas', 12, 3).WithDetail('block').Took(400);
  Assert.AreEqual('block', mStep.Detail);
  Assert.AreEqual(Int64(400), mStep.DurationMs);
  Assert.AreEqual('C:\P\uKasse.pas', mStep.FileName);
  Assert.AreEqual(12, mStep.Line);
  Assert.AreEqual('', mBase.Detail, 'Original bleibt');
  Assert.AreEqual(0, mBase.Line);
end;

procedure TAtlasBuildStepsTests.FindsCancellingStep;
var
  mSteps: TAtlasBuildSteps;
begin
  Assert.AreEqual(-1, TAtlasBuildStepList.CancellingIndex(nil));
  mSteps := TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('a', 'A', TAtlasBuildStepResult.Passed, ''),
    TAtlasBuildStep.Make('b', 'B', TAtlasBuildStepResult.Cancelled, ''),
    TAtlasBuildStep.Make('c', 'C', TAtlasBuildStepResult.Skipped, ''));
  Assert.AreEqual(1, TAtlasBuildStepList.CancellingIndex(mSteps));
end;

procedure TAtlasBuildStepsTests.AttentionOnlyForFindingAndCancel;
var
  mSteps: TAtlasBuildSteps;
begin
  Assert.IsFalse(TAtlasBuildStepList.NeedsAttention(nil));
  mSteps := TAtlasBuildSteps.Create(TAtlasBuildStep.Make('a', 'A', TAtlasBuildStepResult.Passed, ''),
    TAtlasBuildStep.Make('c', 'C', TAtlasBuildStepResult.Skipped, ''));
  Assert.IsFalse(TAtlasBuildStepList.NeedsAttention(mSteps));
  mSteps := mSteps + [TAtlasBuildStep.Make('f', 'F', TAtlasBuildStepResult.Finding, '')];
  Assert.IsTrue(TAtlasBuildStepList.NeedsAttention(mSteps));
end;

procedure TAtlasBuildStepsTests.TotalCountsMeasuredOnly;
var
  mSteps: TAtlasBuildSteps;
begin
  mSteps := TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('a', 'A', TAtlasBuildStepResult.Passed, '').Took(600),
    TAtlasBuildStep.Make('b', 'B', TAtlasBuildStepResult.Passed, ''),
    TAtlasBuildStep.Make('c', 'C', TAtlasBuildStepResult.Passed, '').Took(3100));
  Assert.AreEqual(Int64(3700), TAtlasBuildStepList.TotalMs(mSteps));
end;

procedure TAtlasBuildStepsTests.JsonForServer;
var
  mSteps: TAtlasBuildSteps;
  mJson: TJSONArray;
begin
  mSteps := TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('gate', 'Prüfung vor dem Compile', TAtlasBuildStepResult.Cancelled, '1 Fehler')
      .At('C:\P\uKasse.pas', 12, 3).WithDetail('block').Took(400),
    TAtlasBuildStep.Make('compile', 'Compile', TAtlasBuildStepResult.Skipped, ''));
  mJson := TAtlasBuildStepList.ToJson(mSteps);
  try
    Assert.AreEqual('[{"id":"gate","name":"Prüfung vor dem Compile","result":"cancelled","text":"1 Fehler",' +
      '"detail":"block","durationMs":400,"file":"C:\\P\\uKasse.pas","line":12,"column":3},' +
      '{"id":"compile","name":"Compile","result":"skipped","text":""}]', mJson.ToJSON([]));
  finally
    mJson.Free;
  end;
end;

procedure TAtlasBuildStepsTests.SettledFollowsRunAndCancel;
var
  mBase, mStep: TAtlasBuildStep;
begin
  mBase := TAtlasBuildStep.Make('gate', 'Prüfung', TAtlasBuildStepResult.Finding, 'Hinweis');
  mStep := TAtlasBuildStepList.Settled(mBase, True, False, 250);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result), 'gemeldetes Ergebnis bleibt');
  Assert.AreEqual(Int64(250), mStep.DurationMs, 'gemessene Dauer');
  mStep := TAtlasBuildStepList.Settled(mBase.Took(90), True, False, 250);
  Assert.AreEqual(Int64(90), mStep.DurationMs, 'eigene Dauer bleibt');
  mStep := TAtlasBuildStepList.Settled(mBase, True, True, 250);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result), 'Abbruch');
  mStep := TAtlasBuildStepList.Settled(mBase.Took(90), False, False, 250);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mStep.Result), 'nicht gelaufen');
  Assert.AreEqual(Int64(-1), mStep.DurationMs, 'ohne Dauer');
end;

procedure TAtlasBuildStepsTests.RunLogFinishesPendingSteps;
var
  mLog: TAtlasBuildRunLog;
  mSteps: TAtlasBuildSteps;
begin
  mLog := TAtlasBuildRunLog.Create;
  try
    Assert.AreEqual(0, Integer(Length(mLog.StepsOf('C:\P\App.dproj'))), 'ohne Lauf nichts');
    mLog.Pend('C:\P\App.dproj', TAtlasBuildSteps.Create(
      TAtlasBuildStep.Make('gate', 'Prüfung', TAtlasBuildStepResult.Passed, '').Took(40)));
    Assert.AreEqual(0, Integer(Length(mLog.StepsOf('C:\P\App.dproj'))), 'Wartendes ist noch kein Ablauf');
    mSteps := mLog.Finished('c:\p\app.dproj', False, 1200);
    Assert.AreEqual(2, Integer(Length(mSteps)));
    Assert.AreEqual('compile', mSteps[1].Id);
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mSteps[1].Result), 'Fehlschlag ist Befund');
    Assert.AreEqual(Int64(1200), mSteps[1].DurationMs);
    Assert.AreEqual(2, Integer(Length(mLog.StepsOf('C:\P\APP.DPROJ'))), 'Ablauf gemerkt');
    mLog.Add('C:\P\App.dproj', TAtlasBuildStep.Make('tests', 'Tests', TAtlasBuildStepResult.Passed, '3/3'));
    Assert.AreEqual(3, Integer(Length(mLog.StepsOf('C:\P\App.dproj'))));
    mSteps := mLog.Finished('C:\P\App.dproj', True, 5);
    Assert.AreEqual(1, Integer(Length(mSteps)), 'neuer Lauf ersetzt den Ablauf; nichts wartete');
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mSteps[0].Result));
  finally
    mLog.Free;
  end;
end;

procedure TAtlasBuildStepsTests.RunLogCancelledSkipsCompile;
var
  mLog: TAtlasBuildRunLog;
  mSteps: TAtlasBuildSteps;
begin
  mLog := TAtlasBuildRunLog.Create;
  try
    mLog.Pend('C:\P\App.dproj', TAtlasBuildSteps.Create(
      TAtlasBuildStep.Make('gate', 'Prüfung', TAtlasBuildStepResult.Passed, '')));
    mSteps := mLog.Cancelled('C:\P\App.dproj', TAtlasBuildSteps.Create(
      TAtlasBuildStep.Make('gate', 'Prüfung', TAtlasBuildStepResult.Cancelled, '1 Fehler')));
    Assert.AreEqual(2, Integer(Length(mSteps)));
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[1].Result), 'Compile nicht gelaufen');
    Assert.AreEqual(2, Integer(Length(mLog.StepsOf('C:\P\App.dproj'))), 'Ablauf gemerkt');
    mSteps := mLog.Finished('C:\P\App.dproj', True, 7);
    Assert.AreEqual(1, Integer(Length(mSteps)), 'Wartendes ist mit dem Abbruch weg');
  finally
    mLog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildStepsTests);

end.
