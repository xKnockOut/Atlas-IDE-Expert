unit Atlas.IDE.Rules.RulePreview.Internals.Run.Tests;

// Tests für den Probelauf einer Regel im Regel-Editor (#2602): Argumente für den Server, Zusammenrechnen der
// Scheiben, Abbrechen, Fehler (keine Antwort, unlesbar, kein Fortschritt), ohne Projekt, Sprung zu einer Stelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulePreviewRunTests = class
  public
    [Test]
    procedure ArgumentsNameRuleFileEntryAndSlice;
    [Test]
    procedure EntryWithoutQuotesBecomesText;
    [Test]
    procedure EmptyEntryRemovesTheRule;
    [Test]
    procedure BaselineArgumentsHaveNoSlice;
    [Test]
    procedure StartAsksFirstSlice;
    [Test]
    procedure SlicesAreSummedAndSamplesCapped;
    [Test]
    procedure ProgressIsVisibleWhileRunning;
    [Test]
    procedure CancelStopsAfterCurrentSlice;
    [Test]
    procedure CancelledRunIgnoresLateAnswer;
    [Test]
    procedure NoServerFails;
    [Test]
    procedure EmptyAnswerFails;
    [Test]
    procedure UnreadableAnswerFails;
    [Test]
    procedure NoProgressFails;
    [Test]
    procedure WithoutProjectNothingIsAsked;
    [Test]
    procedure StartIsOnlyEffectiveOnce;
    [Test]
    procedure OpenForwardsTheSample;
    [Test]
    procedure RuleIsKept;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RulePreview.Internals.Texts,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Internals.Run;

type
  /// <summary>Hält die Anfragen, die der Lauf stellt, und die Antworten, die der Test noch liefert.</summary>
  TAskLog = class
  public
    Commands: TList<string>;
    Arguments: TList<string>;
    Pending: TList<TProc<string>>;
    Accepts: Boolean;
    constructor Create;
    destructor Destroy; override;
    function Ask: TAtlasRulePreviewAsk;
    /// <summary>Älteste offene Anfrage beantworten.</summary>
    procedure Answer(const AText: string);
  end;

constructor TAskLog.Create;
begin
  inherited Create;
  Commands := TList<string>.Create;
  Arguments := TList<string>.Create;
  Pending := TList<TProc<string>>.Create;
  Accepts := True;
end;

destructor TAskLog.Destroy;
begin
  Pending.Free;
  Arguments.Free;
  Commands.Free;
  inherited Destroy;
end;

function TAskLog.Ask: TAtlasRulePreviewAsk;
var
  mLog: TAskLog;
begin
  mLog := Self;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := mLog.Accepts;
      if Result then
      begin
        mLog.Commands.Add(ACommand);
        mLog.Arguments.Add(AArgumentsJson);
        mLog.Pending.Add(ADone);
      end;
    end;
end;

procedure TAskLog.Answer(const AText: string);
var
  mDone: TProc<string>;
begin
  mDone := Pending[0];
  Pending.Delete(0);
  mDone(AText);
end;

function NewRun(ALog: TAskLog; const AFile: string = 'C:\P\P.dproj'): IAtlasRulePreviewRun;
begin
  Result := TAtlasRulePreviewRun.Create('metric-method-length', AFile, '{"severity":"warning","max":30}',
    ALog.Ask(), nil);
end;

/// <summary>Antwort einer Scheibe wie im Server (Lsp.Adapters.RulePreview).</summary>
function Slice(AFrom, ANext, ATotal, AChecked, ABeforeFindings, ABeforeFiles, AAfterFindings, AAfterFiles,
  AFixable, AInTests, AInBaseline: Integer; const ASamples: string): string;
begin
  Result := Format('{"rule": "metric-method-length", "total": %d, "from": %d, "next": %d, "done": %s, ' +
    '"checked": %d, "skipped": 0, "before": {"findings": %d, "files": %d}, "after": {"findings": %d, "files": %d}, ' +
    '"fixable": %d, "inTests": %d, "inBaseline": %d, "samples": [%s]}',
    [ATotal, AFrom, ANext, LowerCase(BoolToStr(ANext >= ATotal, True)), AChecked, ABeforeFindings, ABeforeFiles,
    AAfterFindings, AAfterFiles, AFixable, AInTests, AInBaseline, ASamples]);
end;

function Sample(const AFileName: string; ALine: Integer): string;
begin
  Result := Format('{"file": "%s", "line": %d, "character": 4, "endLine": %d, "endCharacter": 9, ' +
    '"message": "zu lang"}', [AFileName, ALine, ALine]);
end;

procedure TAtlasRulePreviewRunTests.ArgumentsNameRuleFileEntryAndSlice;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
  mEntry: TJSONObject;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasRulePreviewRun.ArgumentsJson('metric-method-length',
    'C:\P\P.dproj', '{"severity":"warning","max":30}', 40, 2500));
  try
    Assert.IsTrue(mValue is TJSONArray);
    mObject := TJSONObject(TJSONArray(mValue).Items[0]);
    Assert.AreEqual('metric-method-length', mObject.GetValue<string>('rule', ''));
    Assert.AreEqual('C:\P\P.dproj', mObject.GetValue<string>('file', ''));
    Assert.AreEqual(40, mObject.GetValue<Integer>('from', -1));
    Assert.AreEqual(2500, mObject.GetValue<Integer>('budgetMs', -1));
    Assert.IsTrue(mObject.TryGetValue<TJSONObject>('entry', mEntry), 'Eintrag als Objekt, nicht als Text');
    Assert.AreEqual('warning', mEntry.GetValue<string>('severity', ''));
    Assert.AreEqual(30, mEntry.GetValue<Integer>('max', 0));
  finally
    mValue.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.EntryWithoutQuotesBecomesText;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasRulePreviewRun.ArgumentsJson('r', 'P.dproj', 'warning', 0, 100));
  try
    Assert.AreEqual('warning', TJSONObject(TJSONArray(mValue).Items[0]).GetValue<string>('entry', ''));
  finally
    mValue.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.EmptyEntryRemovesTheRule;
var
  mValue: TJSONValue;
  mEntry: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasRulePreviewRun.ArgumentsJson('r', 'P.dproj', '', 0, 100));
  try
    mEntry := TJSONObject(TJSONArray(mValue).Items[0]).GetValue('entry');
    Assert.IsTrue((mEntry <> nil) and (mEntry is TJSONNull), 'null: Der Server nimmt den Eintrag heraus');
  finally
    mValue.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.BaselineArgumentsHaveNoSlice;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasRulePreviewRun.BaselineArgumentsJson('r', 'P.dproj', '"warning"'));
  try
    mObject := TJSONObject(TJSONArray(mValue).Items[0]);
    Assert.AreEqual('r', mObject.GetValue<string>('rule', ''));
    Assert.AreEqual('warning', mObject.GetValue<string>('entry', ''));
    Assert.IsNull(mObject.GetValue('from'));
    Assert.IsNull(mObject.GetValue('budgetMs'));
  finally
    mValue.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.StartAsksFirstSlice;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Waiting), Ord(mRun.Outcome.State));
    mRun.Start;
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Running), Ord(mRun.Outcome.State));
    Assert.AreEqual(1, Integer(mLog.Commands.Count));
    Assert.AreEqual(TAtlasRulePreviewRun.cCommand, mLog.Commands[0]);
    Assert.AreEqual(TAtlasRulePreviewRun.ArgumentsJson('metric-method-length', 'C:\P\P.dproj',
      '{"severity":"warning","max":30}', 0, TAtlasRulePreviewRun.cBudgetMs), mLog.Arguments[0]);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.SlicesAreSummedAndSamplesCapped;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
  mOutcome: TAtlasRulePreviewResult;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    mLog.Answer(Slice(0, 2, 5, 2, 3, 1, 4, 2, 1, 0, 1, Sample('A.pas', 1) + ',' + Sample('B.pas', 2)));
    // Die zweite Scheibe beginnt bei der nächsten Datei des Servers.
    Assert.AreEqual(2, Integer(mLog.Commands.Count));
    Assert.AreEqual(TAtlasRulePreviewRun.ArgumentsJson('metric-method-length', 'C:\P\P.dproj',
      '{"severity":"warning","max":30}', 2, TAtlasRulePreviewRun.cBudgetMs), mLog.Arguments[1]);
    mLog.Answer(Slice(2, 4, 5, 2, 2, 1, 3, 1, 2, 1, 0,
      Sample('C.pas', 3) + ',' + Sample('D.pas', 4) + ',' + Sample('E.pas', 5)));
    Assert.AreEqual(3, Integer(mLog.Commands.Count));
    mLog.Answer(Slice(4, 5, 5, 1, 0, 0, 1, 1, 0, 0, 0, Sample('F.pas', 6)));
    mOutcome := mRun.Outcome;
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Done), Ord(mOutcome.State));
    Assert.AreEqual(5, mOutcome.Total);
    Assert.AreEqual(5, mOutcome.Checked);
    Assert.AreEqual(5, mOutcome.Before.Findings);
    Assert.AreEqual(2, mOutcome.Before.Files);
    Assert.AreEqual(8, mOutcome.After.Findings);
    Assert.AreEqual(4, mOutcome.After.Files);
    Assert.AreEqual(3, mOutcome.Fixable);
    Assert.AreEqual(1, mOutcome.InTests);
    Assert.AreEqual(1, mOutcome.InBaseline);
    Assert.AreEqual(3, Integer(Length(mOutcome.Samples)), 'höchstens drei Stellen');
    Assert.AreEqual('A.pas', mOutcome.Samples[0].FileName);
    Assert.AreEqual(1, mOutcome.Samples[0].Line);
    Assert.AreEqual(4, mOutcome.Samples[0].Character);
    Assert.AreEqual('zu lang', mOutcome.Samples[0].Message);
    Assert.AreEqual('C.pas', mOutcome.Samples[2].FileName, 'die ersten Stellen bleiben, spätere kommen nicht hinzu');
    Assert.AreEqual(0, Integer(mLog.Pending.Count));
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.ProgressIsVisibleWhileRunning;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
  mChanges: Integer;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mChanges := 0;
    mRun.OnChanged :=
      procedure
      begin
        Inc(mChanges);
      end;
    mRun.Start;
    Assert.AreEqual(1, mChanges, 'Start meldet „läuft“');
    mLog.Answer(Slice(0, 2, 5, 2, 3, 1, 4, 2, 0, 0, 0, ''));
    Assert.AreEqual(2, mChanges);
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Running), Ord(mRun.Outcome.State));
    Assert.AreEqual(2, mRun.Outcome.Checked);
    Assert.AreEqual(5, mRun.Outcome.Total);
    mRun.OnChanged := nil;
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.CancelStopsAfterCurrentSlice;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    mRun.Cancel;
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Cancelled), Ord(mRun.Outcome.State));
    mLog.Answer(Slice(0, 2, 5, 2, 3, 1, 4, 2, 0, 0, 0, ''));
    Assert.AreEqual(1, Integer(mLog.Commands.Count), 'keine weitere Scheibe nach dem Abbruch');
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Cancelled), Ord(mRun.Outcome.State));
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.CancelledRunIgnoresLateAnswer;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
  mChanges: Integer;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mChanges := 0;
    mRun.Start;
    mRun.OnChanged :=
      procedure
      begin
        Inc(mChanges);
      end;
    mRun.Cancel;
    Assert.AreEqual(1, mChanges, 'der Abbruch meldet sich einmal');
    mLog.Answer(Slice(0, 5, 5, 5, 3, 1, 4, 2, 0, 0, 0, ''));
    Assert.AreEqual(1, mChanges, 'die späte Antwort ändert nichts mehr');
    Assert.AreEqual(0, mRun.Outcome.Checked);
    mRun.OnChanged := nil;
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.NoServerFails;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mLog.Accepts := False;
    mRun := NewRun(mLog);
    mRun.Start;
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Failed), Ord(mRun.Outcome.State));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer), mRun.Outcome.Error);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.EmptyAnswerFails;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    mLog.Answer('');
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Failed), Ord(mRun.Outcome.State));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer), mRun.Outcome.Error);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.UnreadableAnswerFails;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    mLog.Answer('{"total": 3}');
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Failed), Ord(mRun.Outcome.State));
    Assert.AreEqual(TAtlasRulesPreviewStrings.Text(TAtlasRulesPreviewTextId.AnswerUnreadable), mRun.Outcome.Error);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.NoProgressFails;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    // next = from und nicht fertig: Ohne diese Prüfung fragte das Plugin ewig dieselbe Scheibe.
    mLog.Answer('{"total": 5, "from": 0, "next": 0, "done": false, "checked": 0, "before": {"findings": 0, ' +
      '"files": 0}, "after": {"findings": 0, "files": 0}}');
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Failed), Ord(mRun.Outcome.State));
    Assert.AreEqual(TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.NoProgress, [0]), mRun.Outcome.Error);
    Assert.AreEqual(1, Integer(mLog.Commands.Count));
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.WithoutProjectNothingIsAsked;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog, '');
    mRun.Start;
    Assert.AreEqual(Ord(TAtlasRulePreviewState.NoProject), Ord(mRun.Outcome.State));
    Assert.AreEqual(0, Integer(mLog.Commands.Count));
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.StartIsOnlyEffectiveOnce;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    mRun.Start;
    mRun.Start;
    Assert.AreEqual(1, Integer(mLog.Commands.Count));
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.OpenForwardsTheSample;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
  mOpened: TAtlasRulePreviewSample;
  mSample: TAtlasRulePreviewSample;
begin
  mLog := TAskLog.Create;
  try
    mOpened := Default(TAtlasRulePreviewSample);
    mRun := TAtlasRulePreviewRun.Create('r', 'P.dproj', '', mLog.Ask(),
      procedure(const ASample: TAtlasRulePreviewSample)
      begin
        mOpened := ASample;
      end);
    mSample := Default(TAtlasRulePreviewSample);
    mSample.FileName := 'A.pas';
    mSample.Line := 7;
    mRun.Open(mSample);
    Assert.AreEqual('A.pas', mOpened.FileName);
    Assert.AreEqual(7, mOpened.Line);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

procedure TAtlasRulePreviewRunTests.RuleIsKept;
var
  mLog: TAskLog;
  mRun: IAtlasRulePreviewRun;
begin
  mLog := TAskLog.Create;
  try
    mRun := NewRun(mLog);
    Assert.AreEqual('metric-method-length', mRun.Rule);
  finally
    mRun := nil;
    mLog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulePreviewRunTests);

end.
