unit Atlas.IDE.Workbench.Access.Tests;

// Befehle von Base für die Editor-Funktionen: Ohne Quelle tun sie nichts und Abfragen liefern False; mit Quelle
// gehen Aufrufe und Argumente unverändert an die Quelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Workbench.Access;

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

{ TAtlasWorkbenchAccessTests }

procedure TAtlasWorkbenchAccessTests.TearDown;
begin
  TAtlasUndoCommands.Use(nil);
  TAtlasResultsCommands.Use(nil);
  TAtlasProblemsCommands.Use(nil);
  TAtlasEditorProblems.Use(nil);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasWorkbenchAccessTests);

end.
