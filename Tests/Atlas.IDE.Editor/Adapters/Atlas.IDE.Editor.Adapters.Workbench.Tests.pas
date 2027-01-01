unit Atlas.IDE.Editor.Adapters.Workbench.Tests;

// Befehle von Base für die Editor-Funktionen: Ohne Quelle tun sie nichts und Abfragen liefern False; mit Quelle
// gehen Aufrufe und Argumente unverändert an die Quelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasWorkbenchAccessTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourcesNothingHappens;
    [Test]
    procedure UndoCommandsGoToSource;
    [Test]
    procedure ResultsCommandsGoToSource;
    [Test]
    procedure ProblemsCommandsGoToSource;
    [Test]
    procedure WithoutStoreNoProblems;
    [Test]
    procedure ProblemStoreGoesToSource;
    [Test]
    procedure WithoutNavigationNoJumps;
    [Test]
    procedure NavigationGoesToSource;
    [Test]
    procedure WithoutLookupNoDebugValues;
    [Test]
    procedure DebugValuesComeFromLookup;
    /// <summary>Läuft das Programm (Quelle da, aber nicht angehalten), gilt der Debugger nicht als angehalten.
    /// </summary>
    [Test]
    procedure RunningProgramIsNotStopped;
    [Test]
    procedure WithoutWindowsNothingHappens;
    [Test]
    procedure WindowsAndChangesGoToSource;
    [Test]
    procedure WithoutMenuStateAllShown;
    [Test]
    procedure MenuStateGoesToSource;
    [Test]
    procedure ResultsProxyForwardsEverything;
    [Test]
    procedure ProblemsProxyForwardsEverything;
    [Test]
    procedure DebugValuesProxyAsksTheLookupAnew;
    [Test]
    procedure LineChangesProxyFollowsTheSource;
    /// <summary>Der Stellvertreter für die Lage des Kontextmenüs reicht alles weiter; ohne Quelle gilt alles als
    /// gezeigt.</summary>
    [Test]
    procedure MenuStateProxyForwardsEverything;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Editor.Adapters.Workbench;

type
  /// <summary>Schreibt jeden Aufruf als Zeile mit.</summary>
  TFakeWorkbench = class(TInterfacedObject, IAtlasUndoCommands, IAtlasResultsCommands, IAtlasProblemsCommands,
    IAtlasProblemStore)
  public
    Calls: string;
    procedure UndoLast;
    procedure RedoLast;
    procedure FindReferences;
    procedure FindImplementations;
    function CallDiagramAllowed: Boolean;
    procedure ShowCallDiagram;
    function ImpactAllowed: Boolean;
    procedure ShowImpact;
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
    procedure ShowWindow;
    function StepWindow(AForward: Boolean): Boolean;
    procedure CheckFileNow;
    function Available: Boolean;
    function Version: Integer;
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    function Stamp(const AFileName: string): Integer;
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

  /// <summary>Sprünge und Debugwerte: schreibt jeden Aufruf als Zeile mit.</summary>
  TFakeNavigation = class(TInterfacedObject, IAtlasNavigationCommands, IAtlasDebugValueLookup,
    IAtlasDebugValueSource, IAtlasDebugValueDetails)
  public
    Calls: string;
    /// <summary>True: das Programm läuft (Stopped liefert False).</summary>
    Running: Boolean;
    procedure GoBack;
    procedure GoForward;
    procedure GoLastEdit;
    function CanGoBack: Boolean;
    function CanGoForward: Boolean;
    function TryExitPointJump(ABackward: Boolean): Boolean;
    function Source: IAtlasDebugValueSource;
    function Details(out ADetails: IAtlasDebugValueDetails): Boolean;
    function Stopped: Boolean;
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    procedure Cancel;
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    procedure Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
    procedure Row(const AValue: TAtlasDebugValue; ARow: Integer);
    function SideEffectsAllowed: Boolean;
  end;

  /// <summary>Navigationsfenster und Änderungsmarken: schreibt jeden Aufruf als Zeile mit.</summary>
  TFakeWindows = class(TInterfacedObject, IAtlasNavigationWindows, IAtlasLineChangesLookup, IAtlasLineChanges)
  public
    Calls: string;
    procedure ShowQuickOpen;
    procedure PeekDefinition;
    procedure PeekReferences;
    procedure ShowNotifications;
    procedure FocusBreadcrumbs;
    procedure AppendSectionLine;
    procedure ToggleCounterpart;
    function Current: IAtlasLineChanges;
    function Enabled: Boolean;
    procedure GoToChange(AForward: Boolean);
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    procedure RefreshBlameTip;
    procedure HideBlameTip;
    procedure BlameHooksChanged;
  end;

  /// <summary>Lage des Kontextmenüs: schreibt jeden Aufruf als Zeile mit.</summary>
  TFakeMenuState = class(TInterfacedObject, IAtlasEditorMenuState)
  public
    Calls: string;
    procedure Refresh;
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    function GroupShown(const AKey: string): Boolean;
    function ProblemCount: Integer;
    procedure CommandInvoked(const AId: string);
    procedure ShowGenerate;
  end;

/// <summary>Ein Befund mit der Meldung „AFileName AMessage“.</summary>
function ProblemIn(const AFileName, AMessage: string): TArray<TAtlasProblem>;
var
  mProblem: TAtlasProblem;
begin
  mProblem := Default(TAtlasProblem);
  mProblem.Message := AFileName + ' ' + AMessage;
  Result := nil;
  SetLength(Result, 1);
  Result[0] := mProblem;
end;

/// <summary>Ein Bereich von AFirst bis ALast.</summary>
function SpanOf(AFirst, ALast: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := TAtlasColumnSpan.Create(AFirst, ALast);
end;

{ TFakeWorkbench }

procedure TFakeWorkbench.UndoLast;
begin
  Calls := Calls + 'undo;';
end;

procedure TFakeWorkbench.RedoLast;
begin
  Calls := Calls + 'redo;';
end;

procedure TFakeWorkbench.FindReferences;
begin
  Calls := Calls + 'refs;';
end;

procedure TFakeWorkbench.FindImplementations;
begin
  Calls := Calls + 'impls;';
end;

function TFakeWorkbench.CallDiagramAllowed: Boolean;
begin
  Result := True;
end;

procedure TFakeWorkbench.ShowCallDiagram;
begin
  Calls := Calls + 'diagram;';
end;

function TFakeWorkbench.ImpactAllowed: Boolean;
begin
  Result := True;
end;

procedure TFakeWorkbench.ShowImpact;
begin
  Calls := Calls + 'impact;';
end;

procedure TFakeWorkbench.ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
  const ADone: TProc<Integer>);
begin
  Calls := Calls + Format('show %s %d %d %s;', [AFileName, ALine, ACharacter, AName]);
  if Assigned(ADone) then
  begin
    ADone(3);
  end;
end;

procedure TFakeWorkbench.ShowWindow;
begin
  Calls := Calls + 'window;';
end;

function TFakeWorkbench.StepWindow(AForward: Boolean): Boolean;
begin
  Calls := Calls + Format('step %s;', [BoolToStr(AForward, True)]);
  Result := AForward;
end;

procedure TFakeWorkbench.CheckFileNow;
begin
  Calls := Calls + 'check;';
end;

function TFakeWorkbench.Available: Boolean;
begin
  Result := True;
end;

function TFakeWorkbench.Version: Integer;
begin
  Result := 7;
end;

function TFakeWorkbench.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := ProblemIn(AFileName, 'all');
end;

function TFakeWorkbench.Stamp(const AFileName: string): Integer;
begin
  Result := Length(AFileName);
end;

function TFakeWorkbench.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := Format('%s:%d', [AFileName, ALine]);
  Result := True;
end;

function TFakeWorkbench.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := ProblemIn(AFileName, 'inactive');
end;

function TFakeWorkbench.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := ProblemIn(AFileName, 'uses');
end;

function TFakeWorkbench.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := SpanOf(ALine, ATabWidth);
end;

function TFakeWorkbench.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := SpanOf(ALine + 1, ATabWidth);
end;

function TFakeWorkbench.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := SpanOf(ALine + 2, ATabWidth);
end;

{ TFakeNavigation }

procedure TFakeNavigation.GoBack;
begin
  Calls := Calls + 'back;';
end;

procedure TFakeNavigation.GoForward;
begin
  Calls := Calls + 'forward;';
end;

procedure TFakeNavigation.GoLastEdit;
begin
  Calls := Calls + 'last;';
end;

function TFakeNavigation.CanGoBack: Boolean;
begin
  Result := True;
end;

function TFakeNavigation.CanGoForward: Boolean;
begin
  Result := False;
end;

function TFakeNavigation.TryExitPointJump(ABackward: Boolean): Boolean;
begin
  Calls := Calls + Format('exit %s;', [BoolToStr(ABackward, True)]);
  Result := ABackward;
end;

function TFakeNavigation.Source: IAtlasDebugValueSource;
begin
  Calls := Calls + 'source;';
  Result := Self;
end;

function TFakeNavigation.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  Calls := Calls + 'details;';
  ADetails := Self;
  Result := True;
end;

function TFakeNavigation.Stopped: Boolean;
begin
  Result := not Running;
end;

function TFakeNavigation.Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
  const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := Default(TAtlasDebugValue);
end;

function TFakeNavigation.EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
begin
  Result := Default(TAtlasDebugValue);
end;

procedure TFakeNavigation.Cancel;
begin
  Calls := Calls + 'cancel;';
end;

function TFakeNavigation.Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent):
  TAtlasDebugValue;
begin
  Result := AValue;
end;

procedure TFakeNavigation.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  Calls := Calls + 'fix;';
end;

function TFakeNavigation.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := nil;
end;

procedure TFakeNavigation.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
begin
  Calls := Calls + 'act;';
end;

function TFakeNavigation.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
end;

procedure TFakeNavigation.Row(const AValue: TAtlasDebugValue; ARow: Integer);
begin
  Calls := Calls + 'row;';
end;

function TFakeNavigation.SideEffectsAllowed: Boolean;
begin
  Result := True;
end;

{ TFakeWindows }

procedure TFakeWindows.ShowQuickOpen;
begin
  Calls := Calls + 'quick;';
end;

procedure TFakeWindows.PeekDefinition;
begin
  Calls := Calls + 'definition;';
end;

procedure TFakeWindows.PeekReferences;
begin
  Calls := Calls + 'references;';
end;

procedure TFakeWindows.ShowNotifications;
begin
  Calls := Calls + 'notifications;';
end;

procedure TFakeWindows.FocusBreadcrumbs;
begin
  Calls := Calls + 'breadcrumbs;';
end;

procedure TFakeWindows.AppendSectionLine;
begin
  Calls := Calls + 'section;';
end;

procedure TFakeWindows.ToggleCounterpart;
begin
  Calls := Calls + 'counterpart;';
end;

function TFakeWindows.Current: IAtlasLineChanges;
begin
  Result := Self;
end;

function TFakeWindows.Enabled: Boolean;
begin
  Result := True;
end;

procedure TFakeWindows.GoToChange(AForward: Boolean);
begin
  Calls := Calls + Format('change %s;', [BoolToStr(AForward, True)]);
end;

function TFakeWindows.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  Calls := Calls + Format('snapshot %s;', [AFileName]);
  AChanges := nil;
  ALineCount := 5;
  Result := True;
end;

function TFakeWindows.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  ACommit := Default(TAtlasBlameCommit);
  Result := False;
end;

procedure TFakeWindows.RefreshBlameTip;
begin
  Calls := Calls + 'refresh;';
end;

procedure TFakeWindows.HideBlameTip;
begin
  Calls := Calls + 'hide;';
end;

procedure TFakeWindows.BlameHooksChanged;
begin
  Calls := Calls + 'hooks;';
end;

{ TFakeMenuState }

procedure TFakeMenuState.Refresh;
begin
  Calls := Calls + 'refresh;';
end;

function TFakeMenuState.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Calls := Calls + 'applies;';
  Result := False;
end;

function TFakeMenuState.GroupShown(const AKey: string): Boolean;
begin
  Result := AKey = 'debug';
end;

function TFakeMenuState.ProblemCount: Integer;
begin
  Result := 4;
end;

procedure TFakeMenuState.CommandInvoked(const AId: string);
begin
  Calls := Calls + 'invoked ' + AId + ';';
end;

procedure TFakeMenuState.ShowGenerate;
begin
  Calls := Calls + 'generate;';
end;

{ TAtlasWorkbenchAccessTests }

procedure TAtlasWorkbenchAccessTests.TearDown;
begin
  TAtlasUndoCommands.Use(nil);
  TAtlasResultsCommands.Use(nil);
  TAtlasProblemsCommands.Use(nil);
  TAtlasEditorProblems.Use(nil);
  TAtlasNavigationCommands.Use(nil);
  TAtlasDebugValues.Use(nil);
  TAtlasNavigationWindows.Use(nil);
  TAtlasEditorLineChanges.Use(nil);
  TAtlasEditorMenuState.Use(nil);
end;

procedure TAtlasWorkbenchAccessTests.WithoutSourcesNothingHappens;
begin
  TAtlasUndoCommands.UndoLast;
  TAtlasUndoCommands.RedoLast;
  TAtlasResultsCommands.FindReferences;
  TAtlasResultsCommands.FindImplementations;
  TAtlasResultsCommands.ShowCallDiagram;
  TAtlasResultsCommands.ShowImpact;
  TAtlasResultsCommands.ShowReferences('a.pas', 1, 2, 'Name', nil);
  TAtlasProblemsCommands.ShowWindow;
  TAtlasProblemsCommands.CheckFileNow;
  Assert.IsFalse(TAtlasResultsCommands.CallDiagramAllowed);
  Assert.IsFalse(TAtlasResultsCommands.ImpactAllowed);
  Assert.IsFalse(TAtlasProblemsCommands.StepWindow(True));
end;

procedure TAtlasWorkbenchAccessTests.UndoCommandsGoToSource;
var
  mFake: TFakeWorkbench;
  mSource: IAtlasUndoCommands;
begin
  mFake := TFakeWorkbench.Create;
  mSource := mFake;
  TAtlasUndoCommands.Use(mSource);
  TAtlasUndoCommands.UndoLast;
  TAtlasUndoCommands.RedoLast;
  Assert.AreEqual('undo;redo;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.ResultsCommandsGoToSource;
var
  mFake: TFakeWorkbench;
  mSource: IAtlasResultsCommands;
  mCount: Integer;
begin
  mFake := TFakeWorkbench.Create;
  mSource := mFake;
  TAtlasResultsCommands.Use(mSource);
  mCount := 0;
  TAtlasResultsCommands.FindReferences;
  TAtlasResultsCommands.FindImplementations;
  TAtlasResultsCommands.ShowCallDiagram;
  TAtlasResultsCommands.ShowImpact;
  TAtlasResultsCommands.ShowReferences('a.pas', 1, 2, 'Name',
    procedure(ACount: Integer)
    begin
      mCount := ACount;
    end);
  Assert.AreEqual('refs;impls;diagram;impact;show a.pas 1 2 Name;', mFake.Calls);
  Assert.AreEqual(3, mCount);
  Assert.IsTrue(TAtlasResultsCommands.CallDiagramAllowed);
  Assert.IsTrue(TAtlasResultsCommands.ImpactAllowed);
end;

procedure TAtlasWorkbenchAccessTests.ProblemsCommandsGoToSource;
var
  mFake: TFakeWorkbench;
  mSource: IAtlasProblemsCommands;
begin
  mFake := TFakeWorkbench.Create;
  mSource := mFake;
  TAtlasProblemsCommands.Use(mSource);
  TAtlasProblemsCommands.ShowWindow;
  TAtlasProblemsCommands.CheckFileNow;
  Assert.IsTrue(TAtlasProblemsCommands.StepWindow(True));
  Assert.IsFalse(TAtlasProblemsCommands.StepWindow(False));
  Assert.AreEqual('window;check;step True;step False;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.WithoutStoreNoProblems;
var
  mText: string;
begin
  Assert.IsFalse(TAtlasEditorProblems.Available);
  Assert.AreEqual(-1, TAtlasEditorProblems.Version);
  Assert.AreEqual(0, TAtlasEditorProblems.Stamp('a.pas'));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.ForFile('a.pas'))));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.Inactive('a.pas'))));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.UnusedUses('a.pas'))));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.InactiveSpans('a.pas', 1, 4))));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.UsesSpans('a.pas', 1, 4))));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorProblems.MovableSpans('a.pas', 1, 4))));
  mText := 'x';
  Assert.IsFalse(TAtlasEditorProblems.LineText('a.pas', 1, mText));
  Assert.AreEqual('', mText);
end;

procedure TAtlasWorkbenchAccessTests.ProblemStoreGoesToSource;
var
  mSource: IAtlasProblemStore;
  mText: string;
  mSpans: TArray<TAtlasColumnSpan>;
begin
  mSource := TFakeWorkbench.Create;
  TAtlasEditorProblems.Use(mSource);
  Assert.IsTrue(TAtlasEditorProblems.Available);
  Assert.AreEqual(7, TAtlasEditorProblems.Version);
  Assert.AreEqual(5, TAtlasEditorProblems.Stamp('a.pas'));
  Assert.AreEqual('a.pas all', TAtlasEditorProblems.ForFile('a.pas')[0].Message);
  Assert.AreEqual('a.pas inactive', TAtlasEditorProblems.Inactive('a.pas')[0].Message);
  Assert.AreEqual('a.pas uses', TAtlasEditorProblems.UnusedUses('a.pas')[0].Message);
  Assert.IsTrue(TAtlasEditorProblems.LineText('a.pas', 3, mText));
  Assert.AreEqual('a.pas:3', mText);
  mSpans := TAtlasEditorProblems.InactiveSpans('a.pas', 1, 4);
  Assert.AreEqual(1, mSpans[0].First);
  mSpans := TAtlasEditorProblems.UsesSpans('a.pas', 1, 4);
  Assert.AreEqual(2, mSpans[0].First);
  mSpans := TAtlasEditorProblems.MovableSpans('a.pas', 1, 4);
  Assert.AreEqual(3, mSpans[0].First);
  Assert.AreEqual(4, mSpans[0].Last);
end;

procedure TAtlasWorkbenchAccessTests.WithoutNavigationNoJumps;
begin
  TAtlasNavigationCommands.GoBack;
  TAtlasNavigationCommands.GoForward;
  TAtlasNavigationCommands.GoLastEdit;
  Assert.IsFalse(TAtlasNavigationCommands.CanGoBack);
  Assert.IsFalse(TAtlasNavigationCommands.CanGoForward);
  Assert.IsFalse(TAtlasNavigationCommands.TryExitPointJump(True));
end;

procedure TAtlasWorkbenchAccessTests.NavigationGoesToSource;
var
  mFake: TFakeNavigation;
  mSource: IAtlasNavigationCommands;
begin
  mFake := TFakeNavigation.Create;
  mSource := mFake;
  TAtlasNavigationCommands.Use(mSource);
  TAtlasNavigationCommands.GoBack;
  TAtlasNavigationCommands.GoForward;
  TAtlasNavigationCommands.GoLastEdit;
  Assert.IsTrue(TAtlasNavigationCommands.CanGoBack);
  Assert.IsFalse(TAtlasNavigationCommands.CanGoForward);
  Assert.IsTrue(TAtlasNavigationCommands.TryExitPointJump(True));
  Assert.IsFalse(TAtlasNavigationCommands.TryExitPointJump(False));
  Assert.AreEqual('back;forward;last;exit True;exit False;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.WithoutLookupNoDebugValues;
var
  mDetails: IAtlasDebugValueDetails;
begin
  Assert.IsNull(TAtlasDebugValues.Current);
  Assert.IsFalse(TAtlasDebugValues.Stopped);
  Assert.IsFalse(TAtlasDebugValues.Details(mDetails));
  Assert.IsNull(mDetails);
end;

procedure TAtlasWorkbenchAccessTests.DebugValuesComeFromLookup;
var
  mFake: TFakeNavigation;
  mLookup: IAtlasDebugValueLookup;
  mDetails: IAtlasDebugValueDetails;
begin
  mFake := TFakeNavigation.Create;
  mLookup := mFake;
  TAtlasDebugValues.Use(mLookup);
  Assert.IsNotNull(TAtlasDebugValues.Current);
  Assert.IsTrue(TAtlasDebugValues.Stopped);
  Assert.IsTrue(TAtlasDebugValues.Details(mDetails));
  Assert.IsTrue(mDetails.SideEffectsAllowed);
  mDetails := nil;
  // Jeder Aufruf fragt die Quelle neu, die Fassade hält nichts davon fest.
  Assert.AreEqual('source;source;details;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.RunningProgramIsNotStopped;
var
  mFake: TFakeNavigation;
  mLookup: IAtlasDebugValueLookup;
begin
  mFake := TFakeNavigation.Create;
  mFake.Running := True;
  mLookup := mFake;
  TAtlasDebugValues.Use(mLookup);
  Assert.IsNotNull(TAtlasDebugValues.Current, 'Quelle da');
  Assert.IsFalse(TAtlasDebugValues.Stopped, 'Programm läuft');
  mFake.Running := False;
  Assert.IsTrue(TAtlasDebugValues.Stopped, 'angehalten');
end;

procedure TAtlasWorkbenchAccessTests.WithoutWindowsNothingHappens;
var
  mChanges: TAtlasLineChangeList;
  mLines: Integer;
begin
  TAtlasNavigationWindows.ShowQuickOpen;
  TAtlasNavigationWindows.PeekDefinition;
  TAtlasNavigationWindows.PeekReferences;
  TAtlasNavigationWindows.ShowNotifications;
  TAtlasNavigationWindows.FocusBreadcrumbs;
  TAtlasNavigationWindows.AppendSectionLine;
  TAtlasNavigationWindows.ToggleCounterpart;
  TAtlasEditorLineChanges.GoToChange(True);
  Assert.IsFalse(TAtlasEditorLineChanges.Enabled);
  mLines := 5;
  Assert.IsFalse(TAtlasEditorLineChanges.Snapshot('a.pas', mChanges, mLines));
  Assert.AreEqual(0, mLines);
  Assert.AreEqual(0, Integer(Length(mChanges)));
end;

procedure TAtlasWorkbenchAccessTests.WindowsAndChangesGoToSource;
var
  mFake: TFakeWindows;
  mWindows: IAtlasNavigationWindows;
  mLookup: IAtlasLineChangesLookup;
  mChanges: TAtlasLineChangeList;
  mLines: Integer;
begin
  mFake := TFakeWindows.Create;
  mWindows := mFake;
  mLookup := mFake;
  TAtlasNavigationWindows.Use(mWindows);
  TAtlasEditorLineChanges.Use(mLookup);
  TAtlasNavigationWindows.ShowQuickOpen;
  TAtlasNavigationWindows.PeekDefinition;
  TAtlasNavigationWindows.PeekReferences;
  TAtlasNavigationWindows.ShowNotifications;
  TAtlasNavigationWindows.FocusBreadcrumbs;
  TAtlasNavigationWindows.AppendSectionLine;
  TAtlasNavigationWindows.ToggleCounterpart;
  TAtlasEditorLineChanges.GoToChange(False);
  Assert.IsTrue(TAtlasEditorLineChanges.Enabled);
  Assert.IsTrue(TAtlasEditorLineChanges.Snapshot('a.pas', mChanges, mLines));
  Assert.AreEqual(5, mLines);
  Assert.AreEqual('quick;definition;references;notifications;breadcrumbs;section;counterpart;change False;' +
    'snapshot a.pas;',
    mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.WithoutMenuStateAllShown;
begin
  TAtlasEditorMenuState.Refresh;
  TAtlasEditorMenuState.CommandInvoked('Atlas.X');
  TAtlasEditorMenuState.ShowGenerate;
  Assert.IsTrue(TAtlasEditorMenuState.Applies(nil));
  Assert.IsTrue(TAtlasEditorMenuState.GroupShown('debug'));
  Assert.AreEqual(0, TAtlasEditorMenuState.ProblemCount);
end;

procedure TAtlasWorkbenchAccessTests.MenuStateGoesToSource;
var
  mFake: TFakeMenuState;
  mSource: IAtlasEditorMenuState;
begin
  mFake := TFakeMenuState.Create;
  mSource := mFake;
  TAtlasEditorMenuState.Use(mSource);
  TAtlasEditorMenuState.Refresh;
  TAtlasEditorMenuState.CommandInvoked('Atlas.X');
  TAtlasEditorMenuState.ShowGenerate;
  Assert.IsFalse(TAtlasEditorMenuState.Applies(nil));
  Assert.IsTrue(TAtlasEditorMenuState.GroupShown('debug'));
  Assert.IsFalse(TAtlasEditorMenuState.GroupShown('tools'));
  Assert.AreEqual(4, TAtlasEditorMenuState.ProblemCount);
  Assert.AreEqual('refresh;invoked Atlas.X;generate;applies;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.MenuStateProxyForwardsEverything;
var
  mFake: TFakeMenuState;
  mSource: IAtlasEditorMenuState;
  mProxy: IAtlasEditorMenuState;
begin
  mProxy := TAtlasEditorMenuState.Proxy;
  Assert.IsTrue(mProxy.Applies(nil));
  Assert.IsTrue(mProxy.GroupShown('tools'));
  mFake := TFakeMenuState.Create;
  mSource := mFake;
  TAtlasEditorMenuState.Use(mSource);
  mProxy.Refresh;
  mProxy.CommandInvoked('Atlas.X');
  mProxy.ShowGenerate;
  Assert.IsFalse(mProxy.Applies(nil));
  Assert.IsFalse(mProxy.GroupShown('tools'));
  Assert.AreEqual(4, mProxy.ProblemCount);
  Assert.AreEqual('refresh;invoked Atlas.X;generate;applies;', mFake.Calls);
end;

procedure TAtlasWorkbenchAccessTests.ResultsProxyForwardsEverything;
var
  mFake: TFakeWorkbench;
  mSource: IAtlasResultsCommands;
  mProxy: IAtlasResultsCommands;
  mCount: Integer;
begin
  mFake := TFakeWorkbench.Create;
  mSource := mFake;
  TAtlasResultsCommands.Use(mSource);
  mProxy := TAtlasResultsCommands.Proxy;
  mCount := 0;
  mProxy.FindReferences;
  mProxy.FindImplementations;
  mProxy.ShowCallDiagram;
  mProxy.ShowImpact;
  mProxy.ShowReferences('a.pas', 1, 2, 'Name',
    procedure(ACount: Integer)
    begin
      mCount := ACount;
    end);
  Assert.AreEqual('refs;impls;diagram;impact;show a.pas 1 2 Name;', mFake.Calls);
  Assert.AreEqual(3, mCount);
  Assert.IsTrue(mProxy.CallDiagramAllowed);
  Assert.IsTrue(mProxy.ImpactAllowed);
  TAtlasResultsCommands.Use(nil);
  Assert.IsFalse(mProxy.CallDiagramAllowed);
  Assert.IsFalse(mProxy.ImpactAllowed);
end;

procedure TAtlasWorkbenchAccessTests.ProblemsProxyForwardsEverything;
var
  mSource: IAtlasProblemStore;
  mProxy: IAtlasProblemStore;
  mText: string;
begin
  mSource := TFakeWorkbench.Create;
  TAtlasEditorProblems.Use(mSource);
  mProxy := TAtlasEditorProblems.Proxy;
  Assert.IsTrue(mProxy.Available);
  Assert.AreEqual(7, mProxy.Version);
  Assert.AreEqual(5, mProxy.Stamp('a.pas'));
  Assert.AreEqual('a.pas all', mProxy.ForFile('a.pas')[0].Message);
  Assert.AreEqual('a.pas inactive', mProxy.Inactive('a.pas')[0].Message);
  Assert.AreEqual('a.pas uses', mProxy.UnusedUses('a.pas')[0].Message);
  Assert.IsTrue(mProxy.LineText('a.pas', 3, mText));
  Assert.AreEqual('a.pas:3', mText);
  Assert.AreEqual(1, mProxy.InactiveSpans('a.pas', 1, 4)[0].First);
  Assert.AreEqual(2, mProxy.UsesSpans('a.pas', 1, 4)[0].First);
  Assert.AreEqual(3, mProxy.MovableSpans('a.pas', 1, 4)[0].First);
  TAtlasEditorProblems.Use(nil);
  Assert.IsFalse(mProxy.Available);
end;

procedure TAtlasWorkbenchAccessTests.DebugValuesProxyAsksTheLookupAnew;
var
  mFake: TFakeNavigation;
  mLookup: IAtlasDebugValueLookup;
  mProxy: IAtlasDebugValueLookup;
  mDetails: IAtlasDebugValueDetails;
begin
  mFake := TFakeNavigation.Create;
  mLookup := mFake;
  TAtlasDebugValues.Use(mLookup);
  mProxy := TAtlasDebugValues.Proxy;
  Assert.IsNotNull(mProxy.Source);
  Assert.IsTrue(mProxy.Details(mDetails));
  Assert.IsTrue(mDetails.SideEffectsAllowed);
  mDetails := nil;
  TAtlasDebugValues.Use(nil);
  Assert.IsNull(mProxy.Source);
  Assert.IsFalse(mProxy.Details(mDetails));
end;

procedure TAtlasWorkbenchAccessTests.LineChangesProxyFollowsTheSource;
var
  mSource: IAtlasLineChangesLookup;
  mProxy: IAtlasLineChangesLookup;
begin
  mProxy := TAtlasEditorLineChanges.Proxy;
  Assert.IsNull(mProxy.Current);
  mSource := TFakeWindows.Create;
  TAtlasEditorLineChanges.Use(mSource);
  Assert.IsNotNull(mProxy.Current);
  Assert.IsTrue(mProxy.Current.Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWorkbenchAccessTests);

end.
