unit Atlas.IDE.Rules.RuleFromExample.Hosting.Summary.Tests;

// Tests für den Text des Dialogs „Regel aus Beispiel“ (#2609): Zeilen je Stand des Probelaufs des Entwurfs, die Texte
// in beiden Sprachen, Beschriftung einer Stelle, der Hinweis bei Überladungen und wohin der Eintrag geht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleDraftSummaryTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunningShowsProgress;
    [Test]
    procedure RunningWithoutTotalShowsStart;
    [Test]
    procedure DoneShowsFindingsAndFiles;
    [Test]
    procedure DoneWithoutFindingsSaysNone;
    [Test]
    procedure BaselineLineNamesNewlyReported;
    [Test]
    procedure NoProjectGivesHint;
    [Test]
    procedure FailedGivesReason;
    [Test]
    procedure CancelledGivesNothing;
    [Test]
    procedure SampleCaptionHasFileLineAndMessage;
    [Test]
    procedure MarkedLineNamesTheUnit;
    [Test]
    procedure MarkedLineSkipsUnitThatIsTheName;
    [Test]
    procedure OverloadsNoteOnlyForSeveralOverloads;
    [Test]
    procedure TargetNoteNamesProjectOrGlobalFile;
    [Test]
    procedure KindsAndSeveritiesMapBothWays;
    [Test]
    procedure UnknownKindAndSeverityGetDefaults;
    [Test]
    procedure EnglishTextsExist;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Summary;

function Done(AFindings, AFiles, AInBaseline: Integer): TAtlasRuleDraftHits;
begin
  Result := Default(TAtlasRuleDraftHits);
  Result.State := TAtlasRuleDraftState.Done;
  Result.Total := 40;
  Result.Checked := 40;
  Result.Findings := AFindings;
  Result.Files := AFiles;
  Result.InBaseline := AInBaseline;
end;

procedure TAtlasRuleDraftSummaryTests.Setup;
begin
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasRuleDraftSummaryTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasRuleDraftSummaryTests.RunningShowsProgress;
var
  mHits: TAtlasRuleDraftHits;
  mLines: TArray<string>;
begin
  mHits := Default(TAtlasRuleDraftHits);
  mHits.State := TAtlasRuleDraftState.Running;
  mHits.Total := 40;
  mHits.Checked := 12;
  mLines := TAtlasRuleDraftSummary.HitLines(mHits);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Atlas zählt die Treffer … (12 von 40 Dateien)', mLines[0]);
end;

procedure TAtlasRuleDraftSummaryTests.RunningWithoutTotalShowsStart;
var
  mHits: TAtlasRuleDraftHits;
begin
  mHits := Default(TAtlasRuleDraftHits);
  mHits.State := TAtlasRuleDraftState.Waiting;
  Assert.AreEqual('Atlas zählt die Treffer …', TAtlasRuleDraftSummary.HitLines(mHits)[0]);
end;

procedure TAtlasRuleDraftSummaryTests.DoneShowsFindingsAndFiles;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasRuleDraftSummary.HitLines(Done(3, 2, 0));
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Treffer jetzt: 3 in 2 Dateien', mLines[0]);
end;

procedure TAtlasRuleDraftSummaryTests.DoneWithoutFindingsSaysNone;
begin
  Assert.AreEqual('Treffer jetzt: keine', TAtlasRuleDraftSummary.HitLines(Done(0, 0, 0))[0]);
end;

procedure TAtlasRuleDraftSummaryTests.BaselineLineNamesNewlyReported;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasRuleDraftSummary.HitLines(Done(10, 4, 3));
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('Davon in der Baseline: 3 (die Prüfung meldet sie nicht, neu gemeldet werden 7).', mLines[1]);
end;

procedure TAtlasRuleDraftSummaryTests.NoProjectGivesHint;
var
  mHits: TAtlasRuleDraftHits;
begin
  mHits := Default(TAtlasRuleDraftHits);
  mHits.State := TAtlasRuleDraftState.NoProject;
  Assert.IsTrue(TAtlasRuleDraftSummary.HitLines(mHits)[0].Contains('kein Projekt'));
  Assert.IsTrue(TAtlasRuleDraftSummary.HitLines(mHits)[0].Contains('Eintragen geht trotzdem'));
end;

procedure TAtlasRuleDraftSummaryTests.FailedGivesReason;
var
  mHits: TAtlasRuleDraftHits;
begin
  mHits := Default(TAtlasRuleDraftHits);
  mHits.State := TAtlasRuleDraftState.Failed;
  mHits.Error := 'keine Antwort';
  Assert.AreEqual('Atlas kann die Treffer nicht zählen: keine Antwort', TAtlasRuleDraftSummary.HitLines(mHits)[0]);
end;

procedure TAtlasRuleDraftSummaryTests.CancelledGivesNothing;
var
  mHits: TAtlasRuleDraftHits;
begin
  mHits := Default(TAtlasRuleDraftHits);
  mHits.State := TAtlasRuleDraftState.Cancelled;
  Assert.AreEqual(0, Integer(Length(TAtlasRuleDraftSummary.HitLines(mHits))));
end;

procedure TAtlasRuleDraftSummaryTests.SampleCaptionHasFileLineAndMessage;
var
  mSample: TAtlasRuleDraftSample;
begin
  mSample := Default(TAtlasRuleDraftSample);
  mSample.FileName := 'C:\Demo\Demo.UI.Kunden.pas';
  mSample.Line := 211;
  mSample.Message := 'TThread.Queue(nil, …) ist verboten';
  Assert.AreEqual('Demo.UI.Kunden.pas (212): TThread.Queue(nil, …) ist verboten',
    TAtlasRuleDraftSummary.SampleCaption(mSample), 'Die Zeile zählt ab 1');
end;

procedure TAtlasRuleDraftSummaryTests.MarkedLineNamesTheUnit;
var
  mExample: TAtlasRuleExample;
begin
  mExample := Default(TAtlasRuleExample);
  mExample.Kind := TAtlasRuleExampleKind.Symbol;
  mExample.Written := 'TThread.Queue';
  mExample.DeclaringUnit := 'System.Classes';
  Assert.AreEqual('Markiert: TThread.Queue (System.Classes)', TAtlasRuleDraftSummary.MarkedLine(mExample));
  mExample.DeclaringUnit := '';
  Assert.AreEqual('Markiert: TThread.Queue', TAtlasRuleDraftSummary.MarkedLine(mExample));
end;

procedure TAtlasRuleDraftSummaryTests.MarkedLineSkipsUnitThatIsTheName;
var
  mExample: TAtlasRuleExample;
begin
  mExample := Default(TAtlasRuleExample);
  mExample.Kind := TAtlasRuleExampleKind.UsedUnit;
  mExample.Written := 'Vcl.Dialogs';
  mExample.DeclaringUnit := 'Vcl.Dialogs';
  Assert.AreEqual('Markiert: Vcl.Dialogs', TAtlasRuleDraftSummary.MarkedLine(mExample));
end;

procedure TAtlasRuleDraftSummaryTests.OverloadsNoteOnlyForSeveralOverloads;
var
  mExample: TAtlasRuleExample;
begin
  mExample := Default(TAtlasRuleExample);
  mExample.Kind := TAtlasRuleExampleKind.Symbol;
  mExample.Written := 'TThread.Queue';
  mExample.Overloads := 1;
  Assert.AreEqual('', TAtlasRuleDraftSummary.OverloadsNote(mExample), 'eine Überladung: kein Hinweis');
  mExample.Overloads := 4;
  Assert.AreEqual('„TThread.Queue“ hat 4 Überladungen; die Regel trifft alle, nicht nur die markierte.',
    TAtlasRuleDraftSummary.OverloadsNote(mExample));
  mExample.Kind := TAtlasRuleExampleKind.UsedUnit;
  Assert.AreEqual('', TAtlasRuleDraftSummary.OverloadsNote(mExample), 'Eine Unit hat keine Überladungen');
end;

procedure TAtlasRuleDraftSummaryTests.TargetNoteNamesProjectOrGlobalFile;
var
  mTarget: TAtlasRuleDraftTarget;
begin
  mTarget := Default(TAtlasRuleDraftTarget);
  mTarget.FileName := 'C:\Demo\atlas.json';
  Assert.AreEqual('Der Eintrag geht in atlas.json.', TAtlasRuleDraftSummary.TargetNote(mTarget));
  mTarget.FileName := 'C:\Users\x\settings.json';
  mTarget.IsGlobal := True;
  Assert.AreEqual('Es ist kein Projekt geöffnet: Der Eintrag geht in die globale Datei settings.json und gilt für ' +
    'alle Projekte.', TAtlasRuleDraftSummary.TargetNote(mTarget));
end;

procedure TAtlasRuleDraftSummaryTests.KindsAndSeveritiesMapBothWays;
var
  mIndex: Integer;
begin
  for mIndex := Low(TAtlasRuleDraftSummary.cKinds) to High(TAtlasRuleDraftSummary.cKinds) do
  begin
    Assert.AreEqual(mIndex, TAtlasRuleDraftSummary.KindIndex(TAtlasRuleDraftSummary.cKinds[mIndex]));
    Assert.AreNotEqual('', TAtlasRuleDraftSummary.KindCaption(mIndex));
  end;
  for mIndex := Low(TAtlasRuleDraftSummary.cSeverities) to High(TAtlasRuleDraftSummary.cSeverities) do
  begin
    Assert.AreEqual(mIndex, TAtlasRuleDraftSummary.SeverityIndex(TAtlasRuleDraftSummary.cSeverities[mIndex]));
    Assert.AreNotEqual('', TAtlasRuleDraftSummary.SeverityCaption(mIndex));
  end;
  Assert.AreEqual('jede Art', TAtlasRuleDraftSummary.KindCaption(0));
  Assert.AreEqual('Fehler', TAtlasRuleDraftSummary.SeverityCaption(0));
end;

procedure TAtlasRuleDraftSummaryTests.UnknownKindAndSeverityGetDefaults;
begin
  Assert.AreEqual(0, TAtlasRuleDraftSummary.KindIndex('gibt-es-nicht'), 'jede Art');
  Assert.AreEqual(1, TAtlasRuleDraftSummary.SeverityIndex('gibt-es-nicht'), 'Warnung');
  Assert.AreEqual(1, TAtlasRuleDraftSummary.SeverityIndex(''), 'Warnung');
end;

procedure TAtlasRuleDraftSummaryTests.EnglishTextsExist;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Findings now: none', TAtlasRuleDraftSummary.HitLines(Done(0, 0, 0))[0]);
  Assert.AreEqual('Findings now: 3 in 2 files', TAtlasRuleDraftSummary.HitLines(Done(3, 2, 0))[0]);
  Assert.AreEqual('any kind', TAtlasRuleDraftSummary.KindCaption(0));
  Assert.AreEqual('Error', TAtlasRuleDraftSummary.SeverityCaption(0));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleDraftSummaryTests);

end.
