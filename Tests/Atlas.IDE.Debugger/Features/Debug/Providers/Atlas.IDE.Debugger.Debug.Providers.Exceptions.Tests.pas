unit Atlas.IDE.Debugger.Debug.Providers.Exceptions.Tests;

// Tests der Composition für Exceptions (#3990): Regeln, Ignorierliste, Verlauf, Erfassung und Leiste, die das Hosting
// bekommt, rufen die passende Funktion der Internals.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersExceptionsTests = class
  private
    FFolder: string;
    FException: TAtlasDebugException;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Muster, Reihenfolge, Treffer und Projektregeln rechnen wie TAtlasExceptionRules.</summary>
    [Test]
    procedure RulesFollowInternals;
    /// <summary>Einzelne Regel (Meldung, Schlüssel, Treffer) wie die Internals.</summary>
    [Test]
    procedure RuleFollowsInternals;
    /// <summary>Ignorierliste: Laden, Speichern, Klassen, Orte und Meldungsregeln wie TAtlasDebugIgnoreList.</summary>
    [Test]
    procedure IgnoreListFollowsInternals;
    /// <summary>Verlauf und Text einer Exception (Schlüssel, Ort, Thread, Kopie, Filter) wie die Internals.</summary>
    [Test]
    procedure ExceptionTextFollowsInternals;
    /// <summary>Dialog der IDE erkennen und schließen wie TAtlasDebugExceptionDialog und der Ablauf dazu.</summary>
    [Test]
    procedure DialogFollowsInternals;
    /// <summary>Erfassung beim Halt (Klasse, Rahmen, Fortsetzen, Zustand) wie TAtlasDebugCapture.</summary>
    [Test]
    procedure CaptureFollowsInternals;
    /// <summary>Leiste: Modus, Fortsetzen, Info, Warten, Tasten und bekannte Fehler wie die Internals.</summary>
    [Test]
    procedure BarFollowsInternals;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Internals.IgnoreList,
  Atlas.IDE.Debugger.Debug.Internals.Exceptions,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionCapture,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialogFlow,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBanner,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBarFlow,
  Atlas.IDE.Debugger.Debug.Internals.KnownErrors,
  Atlas.IDE.Debugger.Debug.Providers.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Providers.Exceptions,
  Atlas.IDE.Debugger.Debug.Providers.ExceptionBar;

procedure TAtlasDebugProvidersExceptionsTests.Setup;
begin
  FFolder := '';
  FException := TAtlasDebugException.Create(EncodeDate(2026, 5, 4), 'EConvertError', '''x'' ist kein Integer', 7,
    'Worker');
  FException.FileName := 'C:\P\Kunden.pas';
  FException.Line := 41;
  FException.Routine := 'TImport.Lies';
  FException.Frames := [TAtlasDebugFrame.Create('System.SysUtils.StrToInt', '', 0),
    TAtlasDebugFrame.Create('Kunden.TImport.Lies', 'C:\P\Kunden.pas', 41)];
  FException.Frames[1].Own := True;
end;

procedure TAtlasDebugProvidersExceptionsTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FException := Default(TAtlasDebugException);
end;

procedure TAtlasDebugProvidersExceptionsTests.RulesFollowInternals;
var
  mLogic: IAtlasDebugExceptionRulesLogic;
  mRules, mProject: TAtlasExceptionRuleList;
  mError: string;
  mFacts: TAtlasExceptionFacts;
begin
  mLogic := TAtlasDebugExceptionRulesLogic.Create;
  Assert.AreEqual(TAtlasExceptionRules.SuggestPattern('Datei C:\a.txt fehlt'),
    mLogic.SuggestPattern('Datei C:\a.txt fehlt'));
  Assert.IsTrue(mLogic.ValidPattern('ab.*', True, mError));
  Assert.IsFalse(mLogic.ValidPattern('(', True, mError));
  Assert.AreNotEqual('', mError);
  mRules := [TAtlasExceptionRule.Create('EConvertError', 'kein', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Continue), TAtlasExceptionRule.Create('EAbort', '', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Log)];
  Assert.IsTrue(mLogic.MoveRule(mRules, 1, -1));
  Assert.AreEqual('EAbort', mRules[0].ExceptionClass);
  Assert.IsFalse(mLogic.MoveRule(mRules, 0, -1));
  mProject := [TAtlasExceptionRule.Create('EInOutError', '', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Stop)];
  Assert.AreEqual(Integer(Length(TAtlasExceptionRules.Combined(mRules, mProject))),
    Integer(Length(mLogic.Combined(mRules, mProject))));
  mFacts := TAtlasExceptionFacts.Create('EConvertError', '''x'' ist kein Integer', 'TImport.Lies');
  Assert.AreEqual(1, mLogic.FirstMatch(mRules, mFacts, [TAtlasExceptionRuleKind.Message,
    TAtlasExceptionRuleKind.Place]));
  Assert.IsTrue(mLogic.Kinds(True, False) = TAtlasExceptionRules.Kinds(True, False));
  Assert.IsTrue(mLogic.Kinds(False, True) = TAtlasExceptionRules.Kinds(False, True));
  Assert.AreEqual(TAtlasExceptionRules.NeedsAncestors(mRules, 'EMeins', [TAtlasExceptionRuleKind.Message]),
    mLogic.NeedsAncestors(mRules, 'EMeins', [TAtlasExceptionRuleKind.Message]));
  Assert.AreEqual(TAtlasExceptionRules.OwnRoutine(FException.Frames), mLogic.OwnRoutine(FException.Frames));
  Assert.AreEqual(TAtlasExceptionRules.OwnUnit(FException.Frames), mLogic.OwnUnit(FException.Frames));
  Assert.IsTrue(mLogic.SameRules(mRules, Copy(mRules)));
  Assert.IsFalse(mLogic.SameRules(mRules, mProject));
  Assert.AreEqual(TAtlasExceptionRules.WithProjectRules('{}', '{}', mProject),
    mLogic.WithProjectRules('{}', '{}', mProject));
  Assert.AreEqual(0, Integer(Length(mLogic.ParseRules(nil))));
end;

procedure TAtlasDebugProvidersExceptionsTests.RuleFollowsInternals;
var
  mLogic: IAtlasDebugExceptionRulesLogic;
  mRules: TAtlasExceptionRuleList;
  mRule: TAtlasExceptionRule;
begin
  mLogic := TAtlasDebugExceptionRulesLogic.Create;
  mRule := TAtlasExceptionRule.Create('EConvertError', 'kein', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Continue);
  mRules := nil;
  Assert.IsTrue(mLogic.PutRule(mRules, mRule));
  Assert.AreEqual(1, Integer(Length(mRules)));
  Assert.IsTrue(mLogic.RuleHasMessage(mRule));
  Assert.IsFalse(mLogic.RuleHasMessage(TAtlasExceptionRule.Create('EAbort', '', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Log)));
  Assert.AreEqual(mRule.Key, mLogic.RuleKey(mRule));
  Assert.IsTrue(mLogic.RuleMatches(mRule, TAtlasExceptionFacts.Create('EConvertError', 'kein Wert', '')));
  Assert.IsFalse(mLogic.RuleMatches(mRule, TAtlasExceptionFacts.Create('EConvertError', 'leer', '')));
end;

procedure TAtlasDebugProvidersExceptionsTests.IgnoreListFollowsInternals;
var
  mLogic: IAtlasDebugExceptionRulesLogic;
  mList: TAtlasDebugIgnoreList;
begin
  mLogic := TAtlasDebugExceptionRulesLogic.Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCompositionIgnore' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  mList := mLogic.LoadIgnoreList(FFolder);
  Assert.IsTrue(mLogic.AddIgnoredClass(mList, 'EAbort'));
  Assert.IsFalse(mLogic.AddIgnoredClass(mList, 'EAbort'));
  Assert.IsTrue(mLogic.IgnoresClass(mList, 'EAbort'));
  Assert.IsTrue(mLogic.AddIgnoredLocation(mList, 'App', 'EConvertError', 'C:\P\Kunden.pas', 41));
  Assert.IsTrue(mLogic.IgnoresLocation(mList, 'App', 'EConvertError', 'C:\P\Kunden.pas', 41));
  Assert.IsFalse(mLogic.IgnoresLocation(mList, 'App', 'EConvertError', 'C:\P\Kunden.pas', 42));
  Assert.IsTrue(mList.AddRule(TAtlasExceptionRule.Create('EConvertError', 'kein', TAtlasMessageMatch.Matches,
    TAtlasExceptionAction.Continue)));
  Assert.IsTrue(mLogic.HasMessageRules(mList, 'EConvertError'));
  Assert.IsTrue(mLogic.SaveIgnoreList(FFolder, mList));
  mList := mLogic.LoadIgnoreList(FFolder);
  Assert.IsTrue(mLogic.IgnoresClass(mList, 'EAbort'));
  Assert.AreEqual(1, mLogic.RemoveMessageRules(mList, 'EConvertError'));
  Assert.IsFalse(mLogic.HasMessageRules(mList, 'EConvertError'));
  Assert.IsTrue(mLogic.RemoveIgnoredClass(mList, 'EAbort'));
  Assert.IsFalse(mLogic.RemoveIgnoredClass(mList, 'EAbort'));
end;

procedure TAtlasDebugProvidersExceptionsTests.ExceptionTextFollowsInternals;
var
  mLogic: IAtlasDebugExceptionsLogic;
  mHistory: IAtlasDebugExceptionHistory;
  mClass, mMessage: string;
begin
  mLogic := TAtlasDebugExceptionsLogic.Create;
  mHistory := mLogic.NewHistory();
  Assert.AreEqual(0, mHistory.Add(FException));
  Assert.AreEqual(1, mHistory.Count);
  Assert.AreEqual(FException.Key, mLogic.ExceptionKey(FException));
  Assert.AreEqual(FException.LocationText, mLogic.ExceptionLocation(FException));
  Assert.AreEqual(FException.ThreadText('Haupt'), mLogic.ExceptionThread(FException, 'Haupt'));
  Assert.AreEqual(FException.CopyText, mLogic.ExceptionCopyText(FException));
  Assert.IsTrue(mLogic.ExceptionMatches(FException, 'EConvertError', ['kein']));
  Assert.IsFalse(mLogic.ExceptionMatches(FException, 'EAbort', nil));
  Assert.AreEqual(Integer(Length(TAtlasDebugException.FilterWords('kein Integer'))),
    Integer(Length(mLogic.FilterWords('kein Integer'))));
  Assert.IsTrue(mLogic.ParseStatus('Project App.exe raised exception class EConvertError with message ' +
    '''kein Wert''.', mClass, mMessage));
  Assert.AreEqual('EConvertError', mClass);
  Assert.IsFalse(mLogic.ParseStatus('Prozess beendet', mClass, mMessage));
end;

procedure TAtlasDebugProvidersExceptionsTests.DialogFollowsInternals;
var
  mLogic: IAtlasDebugExceptionsLogic;
  mExpected, mActual: TAtlasDebugDialogScan;
  mTexts, mButtons: TArray<string>;
begin
  mLogic := TAtlasDebugExceptionsLogic.Create;
  mTexts := ['Im Projekt App.exe ist eine Exception der Klasse EConvertError mit der Meldung ''kein Wert'' ' +
    'aufgetreten.'];
  mButtons := ['&Anhalten', '&Fortsetzen', 'Hilfe'];
  mExpected := TAtlasDebugExceptionDialog.Recognize(mTexts, mButtons);
  mActual := mLogic.RecognizeDialog(mTexts, mButtons);
  Assert.AreEqual(mExpected.ExceptionClass, mActual.ExceptionClass);
  Assert.AreEqual(mExpected.BreakIndex, mActual.BreakIndex);
  Assert.AreEqual(mExpected.ContinueIndex, mActual.ContinueIndex);
  Assert.AreEqual(TAtlasExceptionDialogFlow.ScansOpen(True, False, True, True),
    mLogic.ScansOpen(True, False, True, True));
  Assert.AreEqual(TAtlasExceptionDialogFlow.ScansOpen(False, False, True, True),
    mLogic.ScansOpen(False, False, True, True));
  Assert.AreEqual(TAtlasExceptionDialogFlow.ScansHidden(False, False, True), mLogic.ScansHidden(False, False, True));
  Assert.AreEqual(TAtlasExceptionDialogFlow.ScansHidden(True, False, True), mLogic.ScansHidden(True, False, True));
  Assert.AreEqual(TAtlasExceptionDialogFlow.MayHide(True, False), mLogic.MayHide(True, False));
  Assert.AreEqual(TAtlasExceptionDialogFlow.MayHide(False, True), mLogic.MayHide(False, True));
  Assert.IsTrue(mLogic.TimedOut(False, 5000, 1000, 2000));
  Assert.IsFalse(mLogic.TimedOut(False, 2000, 1000, 2000));
  Assert.IsFalse(mLogic.TimedOut(True, 5000, 1000, 2000));
  Assert.IsTrue(mLogic.CanClick(True, 1, 3));
  Assert.IsFalse(mLogic.CanClick(True, 3, 3));
  Assert.IsFalse(mLogic.CanClick(False, 1, 3));
end;

procedure TAtlasDebugProvidersExceptionsTests.CaptureFollowsInternals;
var
  mLogic: IAtlasDebugExceptionsLogic;
  mExpected, mActual: TAtlasDebugException;
  mState: TAtlasDebugCaptureState;
begin
  mLogic := TAtlasDebugExceptionsLogic.Create;
  Assert.AreEqual('EAbort', mLogic.ClassOrFallback('EAbort', False, 'Fehler', 'unbekannt'));
  Assert.AreEqual(TAtlasDebugCapture.ClassOrFallback('', True, 'Fehler', 'unbekannt'),
    mLogic.ClassOrFallback('', True, 'Fehler', 'unbekannt'));
  Assert.AreNotEqual(mLogic.ClassOrFallback('', True, 'Fehler', 'unbekannt'),
    mLogic.ClassOrFallback('', False, 'Fehler', 'unbekannt'));
  mExpected := TAtlasDebugException.Create(0, 'EAbort', '', 1, '');
  mActual := mExpected;
  TAtlasDebugCapture.ApplyFrames(mExpected, FException.Frames, True);
  mLogic.ApplyFrames(mActual, FException.Frames, True);
  Assert.AreEqual(mExpected.FileName, mActual.FileName);
  Assert.AreEqual(mExpected.Line, mActual.Line);
  Assert.AreEqual(41, mActual.Line);
  Assert.IsTrue(mLogic.ResumeOf(TAtlasDebugAutoContinue.ByClass, True) =
    TAtlasDebugCapture.Resume(TAtlasDebugAutoContinue.ByClass, True));
  Assert.IsTrue(mLogic.ResumeOf(TAtlasDebugAutoContinue.None, True) = TAtlasDebugCaptureResume.None);
  Assert.AreEqual(TAtlasDebugCapture.CanIgnoreLocation('App', 'C:\P\Kunden.pas', 41),
    mLogic.CanIgnoreLocation('App', 'C:\P\Kunden.pas', 41));
  Assert.IsFalse(mLogic.CanIgnoreLocation('', 'C:\P\Kunden.pas', 41));
  mLogic.ResetCapture(mState);
  Assert.IsFalse(mLogic.TakeCapture(mState));
  mLogic.OpenCapture(mState);
  Assert.IsTrue(mState.HasPending);
  mLogic.ForceCapture(mState);
  Assert.IsTrue(mLogic.TakeCapture(mState));
  mLogic.ResetCapture(mState);
  Assert.IsTrue(mLogic.RetryCaptureStack(mState, 2));
  Assert.AreEqual(1, mState.Retries);
end;

procedure TAtlasDebugProvidersExceptionsTests.BarFollowsInternals;
var
  mLogic: IAtlasDebugExceptionBarLogic;
  mResult: TAtlasKnownErrorsResult;
  mAction: TAtlasKnownErrorAction;
  mQuiet, mExpectedQuiet: Integer;
begin
  mLogic := TAtlasDebugExceptionBarLogic.Create;
  mResult := Default(TAtlasKnownErrorsResult);
  mResult.State := TAtlasKnownErrorsState.Done;
  mResult.CanComment := True;
  Assert.IsTrue(mLogic.KnownFromResult(mResult).CanComment);
  Assert.AreEqual(TAtlasDebugBannerRules.KnownIdeVersion(36), mLogic.KnownIdeVersion(36));
  Assert.IsFalse(mLogic.KnownIdeVersion(1));
  Assert.IsTrue(mLogic.BannerMode(False, True, False, Default(TAtlasDebugDialogScan)) =
    TAtlasDebugBannerMode.Off);
  Assert.IsTrue(mLogic.BannerMode(True, True, True, Default(TAtlasDebugDialogScan)) =
    TAtlasDebugBannerRules.Mode(True, True, True, Default(TAtlasDebugDialogScan)));
  Assert.IsTrue(mLogic.AutoContinue(True, False, False) = TAtlasDebugAutoContinue.ByClass);
  Assert.IsTrue(mLogic.AutoContinue(False, False, False) = TAtlasDebugAutoContinue.None);
  Assert.IsTrue(mLogic.WithRule(TAtlasDebugAutoContinue.None, True, TAtlasExceptionAction.Continue) =
    TAtlasDebugBannerRules.WithRule(TAtlasDebugAutoContinue.None, True, TAtlasExceptionAction.Continue));
  Assert.AreEqual(TAtlasDebugBannerRules.Info(FException, True, 'App', 'Haupt', False).ThreadText,
    mLogic.BannerInfo(FException, True, 'App', 'Haupt', False).ThreadText);
  Assert.AreEqual('EConvertError', mLogic.BannerInfo(FException, True, 'App', 'Haupt', False).ExceptionClass);
  mQuiet := 0;
  mExpectedQuiet := 0;
  Assert.IsTrue(mLogic.WaitStep(True, 10, 1000, False, mQuiet) =
    TAtlasExceptionBarFlow.WaitStep(True, 10, 1000, False, mExpectedQuiet));
  Assert.AreEqual(mExpectedQuiet, mQuiet);
  Assert.IsTrue(mLogic.WaitStep(False, 10, 1000, False, mQuiet) = TAtlasBarWait.Drop);
  Assert.IsTrue(mLogic.BarKeyOf(0) = TAtlasBarKey.None);
  Assert.IsTrue(mLogic.BarKeyOf(120) = TAtlasBarKey.Continue);
  Assert.IsTrue(mLogic.BarKeyOf(27) = TAtlasBarKey.BreakHere);
  Assert.IsTrue(mLogic.Covers(True, 4, False, 0, 4));
  Assert.IsFalse(mLogic.Covers(False, 4, False, 0, 4));
  Assert.AreEqual(TAtlasExceptionBarFlow.CanIgnoreLocation(True, 'App', True),
    mLogic.BarCanIgnoreLocation(True, 'App', True));
  Assert.IsFalse(mLogic.BarCanIgnoreLocation(True, '', True));
  Assert.AreEqual('EConvertError', mLogic.KnownReportOf(FException, 'App').ExceptionClass);
  Assert.AreEqual('App', mLogic.KnownReportOf(FException, 'App').Project);
  Assert.IsTrue(mLogic.KnownActionOf(TAtlasDebugBarAction.KnownComment, mAction));
  Assert.IsTrue(mAction = TAtlasKnownErrorAction.Comment);
  Assert.IsFalse(mLogic.KnownActionOf(TAtlasDebugBarAction.Copy, mAction));
  Assert.AreEqual(TAtlasDebugKnownErrors.KeyOf(TAtlasDebugBarAction.KnownNew, mLogic.KnownFromResult(mResult)),
    mLogic.KnownKeyOf(TAtlasDebugBarAction.KnownNew, mLogic.KnownFromResult(mResult)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersExceptionsTests);

end.
