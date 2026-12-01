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
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Workbench.Access;

type
  /// <summary>Schreibt jeden Aufruf als Zeile mit.</summary>
  TFakeWorkbench = class(TInterfacedObject, IAtlasUndoCommands, IAtlasResultsCommands, IAtlasProblemsCommands)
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

{ TAtlasWorkbenchAccessTests }

procedure TAtlasWorkbenchAccessTests.TearDown;
begin
  TAtlasUndoCommands.Use(nil);
  TAtlasResultsCommands.Use(nil);
  TAtlasProblemsCommands.Use(nil);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasWorkbenchAccessTests);

end.
