unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps.Tests;

// Tests für die Schritte der Prüfung und des Release-Wächters und die Zeilen der Zusammenfassung (#2302), ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildPipelineStepsTests = class
  public
    [TearDown]
    procedure BackToGerman;
    /// <summary>Prüfung: Ergebnis, Text und Fundstelle je Ausgang; ohne Lauf „keine geänderten Units“.</summary>
    [Test]
    procedure GateStepByOutcome;
    /// <summary>Fehlende Begleitänderungen stehen hinter dem Text und machen aus „bestanden“ einen Befund (#3921).
    /// </summary>
    [Test]
    procedure GateStepNamesCoChange;
    /// <summary>Wurden Begleitänderungen nicht geprüft (keine Antwort, keine Arbeitskopie, keine Zeit), sagt es der
    /// Schritt; ein Befund wird daraus nicht (#3921).</summary>
    [Test]
    procedure GateStepNamesSkippedCoChange;
    /// <summary>Prüfung nicht gelaufen: nur Name und Stufe; die Herkunft der Stufe steht im Zusatz.</summary>
    [Test]
    procedure GateStepSkippedAndLevel;
    /// <summary>Release-Wächter: Ergebnis und Text je Ausgang, Fundstelle im Projektquelltext.</summary>
    [Test]
    procedure ReleaseStepByOutcome;
    /// <summary>SDK und Bereitstellung: Name mit Plattform, Ergebnis und Text je Ausgang, Fundstelle der Datei.</summary>
    [Test]
    procedure DeliveryStepsByOutcome;
    /// <summary>Compile und anonyme Schritte bekommen ihren Namen in der Sprache der Oberfläche.</summary>
    [Test]
    procedure NamesCompileAndOthers;
    /// <summary>Zeilen: Zeichen, Name, Text, Dauer; nicht gelaufene Schritte in einer Zeile.</summary>
    [Test]
    procedure LinesLookLikeTheMockup;
    /// <summary>Kopfzeile des eingeklappten Ablaufs.</summary>
    [Test]
    procedure RunHeadlineCountsStepsAndTime;
    /// <summary>Dauer mit einer Nachkommastelle, Komma oder Punkt, gerundet.</summary>
    [Test]
    procedure SecondsRoundToTenths;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps;

function Level(AGate: TAtlasBuildGate): TAtlasGateLevel;
begin
  Result := TAtlasGateBranches.Resolve(nil, '', AGate);
end;

procedure TAtlasBuildPipelineStepsTests.BackToGerman;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

function Finding(const AFile: string; ALine, AColumn: Integer): TAtlasGateFinding;
begin
  Result := Default(TAtlasGateFinding);
  Result.FileName := AFile;
  Result.Problem := Default(TAtlasProblem);
  Result.Problem.StartLine := ALine;
  Result.Problem.StartCharacter := AColumn;
end;

procedure TAtlasBuildPipelineStepsTests.GateStepByOutcome;
var
  mInfo: TAtlasGateRunInfo;
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasGateRunInfo);
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('gate', mStep.Id);
  Assert.AreEqual('Prüfung vor dem Compile', mStep.Name);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('keine geänderten Units', mStep.Text);
  Assert.AreEqual('block', mStep.Detail);
  mInfo.Ran := True;
  mInfo.CheckedUnits := 3;
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('3 Units ohne Befund', mStep.Text);
  mInfo.Outcome := TAtlasGateOutcome.Blocked;
  mInfo.Findings := [Finding('C:\P\uKasse.pas', 11, 2)];
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('1 Fehler in uKasse.pas', mStep.Text);
  Assert.AreEqual('C:\P\uKasse.pas', mStep.FileName);
  Assert.AreEqual(12, mStep.Line, '1-basiert');
  Assert.AreEqual(3, mStep.Column);
  mInfo.Outcome := TAtlasGateOutcome.Reported;
  mInfo.Findings := [Finding('C:\P\a.pas', 0, 0), Finding('C:\P\a.pas', 5, 0), Finding('C:\P\b.pas', 1, 0)];
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Warn), True);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result), 'warn bricht nicht ab');
  Assert.AreEqual('3 Fehler in 2 Units', mStep.Text);
  mInfo.Outcome := TAtlasGateOutcome.Overridden;
  Assert.AreEqual('bewusst übergangen', TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True).Text);
  mInfo.Outcome := TAtlasGateOutcome.TimedOut;
  mInfo.Findings := nil;
  Assert.AreEqual('Zeitlimit überschritten',
    TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True).Text);
  TAtlasStrings.Language := TAtlasLanguage.English;
  mInfo.Outcome := TAtlasGateOutcome.Passed;
  Assert.AreEqual('Check before compile',
    TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True).Name);
end;

procedure TAtlasBuildPipelineStepsTests.GateStepNamesCoChange;
var
  mInfo: TAtlasGateRunInfo;
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasGateRunInfo);
  mInfo.CoChange.Open := 1;
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('keine geänderten Units, 1 Begleitänderung fehlt', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result));
  mInfo.Ran := True;
  mInfo.CheckedUnits := 3;
  mInfo.CoChange.Open := 2;
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('3 Units ohne Befund, 2 Begleitänderungen fehlen', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result));
  mInfo.Outcome := TAtlasGateOutcome.Blocked;
  mInfo.Findings := [Finding('C:\P\uKasse.pas', 11, 2)];
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('1 Fehler in uKasse.pas, 2 Begleitänderungen fehlen', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result), 'Abbruch bleibt Abbruch');
  TAtlasStrings.Language := TAtlasLanguage.English;
  mInfo := Default(TAtlasGateRunInfo);
  mInfo.CoChange.Open := 1;
  Assert.AreEqual('no changed units, 1 accompanying change missing',
    TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True).Text);
end;

procedure TAtlasBuildPipelineStepsTests.GateStepNamesSkippedCoChange;
var
  mInfo: TAtlasGateRunInfo;
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasGateRunInfo);
  mInfo.CoChange.Skipped := True;
  mStep := TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('keine geänderten Units, Begleitänderungen nicht geprüft', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  TAtlasStrings.Language := TAtlasLanguage.English;
  mInfo.Ran := True;
  mInfo.CheckedUnits := 3;
  Assert.EndsWith(', accompanying changes not checked',
    TAtlasBuildPipelineSteps.Gate(mInfo, Level(TAtlasBuildGate.Block), True).Text);
end;

procedure TAtlasBuildPipelineStepsTests.GateStepSkippedAndLevel;
var
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mStep := TAtlasBuildPipelineSteps.Gate(Default(TAtlasGateRunInfo), Level(TAtlasBuildGate.Block), False);
  Assert.AreEqual('Prüfung vor dem Compile', mStep.Name);
  Assert.AreEqual('', mStep.Text);
  mStep := TAtlasBuildPipelineSteps.Gate(Default(TAtlasGateRunInfo), Level(TAtlasBuildGate.Warn), True);
  Assert.AreEqual('warn', mStep.Detail, 'ohne Zuordnung nur die Stufe');
  mStep := TAtlasBuildPipelineSteps.Gate(Default(TAtlasGateRunInfo), TAtlasGateBranches.Resolve(
    TAtlasGateBranches.Parse('main=block'), 'main', TAtlasBuildGate.Warn), True);
  Assert.AreEqual('block, main', mStep.Detail, 'mit Zuordnung auch der Branch');
end;

procedure TAtlasBuildPipelineStepsTests.ReleaseStepByOutcome;
var
  mInfo: TAtlasReleaseRunInfo;
  mStep: TAtlasBuildStep;
  mFinding: TAtlasReleaseFinding;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasReleaseRunInfo);
  mStep := TAtlasBuildPipelineSteps.Release(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual('releaseGuard', mStep.Id);
  Assert.AreEqual('Release-Wächter', mStep.Name);
  Assert.AreEqual('ohne Befund', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  mFinding := Default(TAtlasReleaseFinding);
  mFinding.FileName := 'C:\P\Kasse.dpr';
  mFinding.Line := 7;
  mInfo.Findings := [mFinding, mFinding];
  mInfo.Outcome := TAtlasReleaseOutcome.Blocked;
  mStep := TAtlasBuildPipelineSteps.Release(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('2 Befund(e)', mStep.Text);
  Assert.AreEqual('C:\P\Kasse.dpr', mStep.FileName);
  Assert.AreEqual(7, mStep.Line);
  mInfo.Outcome := TAtlasReleaseOutcome.Reported;
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding),
    Ord(TAtlasBuildPipelineSteps.Release(mInfo, Level(TAtlasBuildGate.Warn), True).Result));
end;

procedure TAtlasBuildPipelineStepsTests.DeliveryStepsByOutcome;
var
  mInfo: TAtlasDeliveryRunInfo;
  mFinding: TAtlasDeliveryFinding;
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mInfo := Default(TAtlasDeliveryRunInfo);
  mInfo.Part := TAtlasDeliveryPart.Sdk;
  mInfo.Platform := 'Android64';
  mStep := TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Warn), True);
  Assert.AreEqual('sdk', mStep.Id);
  Assert.AreEqual('SDK Android64', mStep.Name);
  Assert.AreEqual('SDK vorhanden', mStep.Text);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('warn', mStep.Detail);
  mInfo.Part := TAtlasDeliveryPart.Files;
  mStep := TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Warn), True);
  Assert.AreEqual('deployment', mStep.Id);
  Assert.AreEqual('Bereitstellung Android64', mStep.Name);
  Assert.AreEqual('alle Dateien vorhanden', mStep.Text);
  mFinding := Default(TAtlasDeliveryFinding);
  mFinding.FileName := 'C:\P\Db.pas';
  mFinding.Line := 12;
  mInfo.Findings := [mFinding];
  mInfo.Outcome := TAtlasDeliveryOutcome.Blocked;
  mStep := TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Block), True);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('1 Befund(e)', mStep.Text);
  Assert.AreEqual('C:\P\Db.pas', mStep.FileName);
  Assert.AreEqual(12, mStep.Line);
  mInfo.Outcome := TAtlasDeliveryOutcome.Reported;
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding),
    Ord(TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Warn), True).Result));
  mInfo.Outcome := TAtlasDeliveryOutcome.Overridden;
  Assert.AreEqual('bewusst übergangen', TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Block),
    True).Text);
  mStep := TAtlasBuildPipelineSteps.Delivery(mInfo, Level(TAtlasBuildGate.Block), False);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mStep.Result));
  Assert.AreEqual('', mStep.Text);
  Assert.AreEqual('Bereitstellung Android64', mStep.Name);
end;

procedure TAtlasBuildPipelineStepsTests.NamesCompileAndOthers;
var
  mProject: TAtlasCompileProject;
  mSteps: TAtlasBuildSteps;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mProject := Default(TAtlasCompileProject);
  mProject.Kind := TAtlasCompileKind.Make;
  mProject.Platform := 'Win64';
  mProject.Configuration := 'Debug';
  mSteps := TAtlasBuildPipelineSteps.Localized(TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('other', '', TAtlasBuildStepResult.Cancelled, 'Grund'),
    TAtlasBuildStep.Make('compile', 'Compile', TAtlasBuildStepResult.Passed, '')), mProject);
  Assert.AreEqual('Anderer Teilnehmer', mSteps[0].Name);
  Assert.AreEqual('Compile (Make, Win64, Debug)', mSteps[1].Name);
  mSteps := TAtlasBuildPipelineSteps.Localized(TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('compile', 'Compile', TAtlasBuildStepResult.Finding, '')), mProject);
  Assert.AreEqual('Compile (Make, Win64, Debug): fehlgeschlagen', mSteps[0].Name);
  TAtlasStrings.Language := TAtlasLanguage.English;
  mSteps := TAtlasBuildPipelineSteps.Localized(TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('compile', 'Compile', TAtlasBuildStepResult.Finding, '')), mProject);
  Assert.AreEqual('Compile (Make, Win64, Debug): failed', mSteps[0].Name);
end;

procedure TAtlasBuildPipelineStepsTests.LinesLookLikeTheMockup;
var
  mRows: TAtlasStepRows;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mRows := TAtlasStepOverview.Rows(TAtlasBuildSteps.Create(
    TAtlasBuildStep.Make('runningProgram', 'Laufendes Programm', TAtlasBuildStepResult.Passed, 'Kasse.exe beendet')
      .Took(600),
    TAtlasBuildStep.Make('gate', 'Prüfung vor dem Compile', TAtlasBuildStepResult.Cancelled, '1 Fehler').Took(400),
    TAtlasBuildStep.Make('guard', 'Release-Wächter', TAtlasBuildStepResult.Skipped, ''),
    TAtlasBuildStep.Make('compile', 'Compile', TAtlasBuildStepResult.Skipped, '')));
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual('✓ Laufendes Programm: Kasse.exe beendet  0,6 s', TAtlasBuildPipelineSteps.LineText(mRows[0]));
  Assert.AreEqual('✗ Prüfung vor dem Compile: 1 Fehler  0,4 s', TAtlasBuildPipelineSteps.LineText(mRows[1]));
  Assert.AreEqual('· Release-Wächter, Compile: nicht gelaufen', TAtlasBuildPipelineSteps.LineText(mRows[2]));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('· Release-Wächter, Compile: not run', TAtlasBuildPipelineSteps.LineText(mRows[2]));
  Assert.AreEqual('✓ Laufendes Programm: Kasse.exe beendet  0.6 s', TAtlasBuildPipelineSteps.LineText(mRows[0]));
end;

procedure TAtlasBuildPipelineStepsTests.SecondsRoundToTenths;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('0,6 s', TAtlasBuildPipelineSteps.Seconds(600));
  Assert.AreEqual('41,2 s', TAtlasBuildPipelineSteps.Seconds(41200));
  Assert.AreEqual('3,2 s', TAtlasBuildPipelineSteps.Seconds(3150), 'aufgerundet');
  Assert.AreEqual('0,0 s', TAtlasBuildPipelineSteps.Seconds(40));
  Assert.AreEqual('125,0 s', TAtlasBuildPipelineSteps.Seconds(125000));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('3.1 s', TAtlasBuildPipelineSteps.Seconds(3140));
end;

procedure TAtlasBuildPipelineStepsTests.RunHeadlineCountsStepsAndTime;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Ablauf: 6 Schritte, 47,8 s', TAtlasBuildPipelineSteps.RunHeadline(6, 47800));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildPipelineStepsTests);

end.
