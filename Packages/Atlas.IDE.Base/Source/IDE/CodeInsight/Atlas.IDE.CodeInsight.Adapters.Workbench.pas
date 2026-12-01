unit Atlas.IDE.CodeInsight.Adapters.Workbench;

// Befehle von Base für die Editor-Funktionen (#2929): IAtlasUndoCommands über TAtlasIdeUndo,
// IAtlasResultsCommands über TAtlasIdeResults und TAtlasIdeImpact, IAtlasProblemsCommands über TAtlasIdeProblems.
// So rufen Editormenü, Tasten und Hover diese Abläufe, ohne ihre Units einzubinden. Erzeugt nur die Kompositionswurzel
// (Atlas.IDE.CodeInsight.Composition.BaseContracts).

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems;

type
  TAtlasIdeUndoCommands = class(TInterfacedObject, IAtlasUndoCommands)
  public
    procedure UndoLast;
    procedure RedoLast;
  end;

  TAtlasIdeResultsCommands = class(TInterfacedObject, IAtlasResultsCommands)
  public
    procedure FindReferences;
    procedure FindImplementations;
    function CallDiagramAllowed: Boolean;
    procedure ShowCallDiagram;
    function ImpactAllowed: Boolean;
    procedure ShowImpact;
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
  end;

  TAtlasIdeProblemsCommands = class(TInterfacedObject, IAtlasProblemsCommands)
  public
    procedure ShowWindow;
    function StepWindow(AForward: Boolean): Boolean;
    procedure CheckFileNow;
  end;

implementation

uses
  Atlas.IDE.Undo.Changes,
  Atlas.IDE.Results.Commands,
  Atlas.IDE.Results.Impact,
  Atlas.IDE.Problems.Service;

{ TAtlasIdeUndoCommands }

procedure TAtlasIdeUndoCommands.UndoLast;
begin
  TAtlasIdeUndo.UndoLast;
end;

procedure TAtlasIdeUndoCommands.RedoLast;
begin
  TAtlasIdeUndo.RedoLast;
end;

{ TAtlasIdeResultsCommands }

procedure TAtlasIdeResultsCommands.FindReferences;
begin
  TAtlasIdeResults.FindReferences;
end;

procedure TAtlasIdeResultsCommands.FindImplementations;
begin
  TAtlasIdeResults.FindImplementations;
end;

function TAtlasIdeResultsCommands.CallDiagramAllowed: Boolean;
begin
  Result := TAtlasIdeResults.CallDiagramAllowed;
end;

procedure TAtlasIdeResultsCommands.ShowCallDiagram;
begin
  TAtlasIdeResults.ShowCallDiagram;
end;

function TAtlasIdeResultsCommands.ImpactAllowed: Boolean;
begin
  Result := TAtlasIdeImpact.Enabled;
end;

procedure TAtlasIdeResultsCommands.ShowImpact;
begin
  TAtlasIdeImpact.ShowAtCursor;
end;

procedure TAtlasIdeResultsCommands.ShowReferences(const AFileName: string; ALine, ACharacter: Integer;
  const AName: string; const ADone: TProc<Integer>);
begin
  TAtlasIdeResults.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
end;

{ TAtlasIdeProblemsCommands }

procedure TAtlasIdeProblemsCommands.ShowWindow;
begin
  TAtlasIdeProblems.ShowWindow;
end;

function TAtlasIdeProblemsCommands.StepWindow(AForward: Boolean): Boolean;
begin
  Result := TAtlasIdeProblems.StepWindow(AForward);
end;

procedure TAtlasIdeProblemsCommands.CheckFileNow;
begin
  TAtlasIdeProblems.CheckFileNow;
end;

end.
