unit Atlas.IDE.CodeInsight.Adapters.BaseServices;

// Dienste des CodeInsight-Managers für die Editor-Funktionen (#2935): Probleme an einer Stelle (IAtlasProblemsAt,
// Atlas.IDE.Base.Foundation.Problems) und der Sprung zur Definition (IAtlasDefinitionJump,
// Atlas.IDE.Base.Foundation.CodeInsight). Composition.HostAdapters legt sie an und meldet sie in der Registry an;
// der Manager nimmt die Anmeldungen vor seinem Abbau zurück.

interface

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Adapters.Session.Editors;

type
  /// <summary>Probleme des Controllers über AProblemsAt.</summary>
  TAtlasProblemsAtAdapter = class(TInterfacedObject, IAtlasProblemsAt)
  private
    FProblemsAt: TAtlasProblemsAtFunc;
  public
    constructor Create(const AProblemsAt: TAtlasProblemsAtFunc);
    function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
  end;

  /// <summary>Sprung zur Definition über AJump.</summary>
  TAtlasDefinitionJumpAdapter = class(TInterfacedObject, IAtlasDefinitionJump)
  private
    FJump: TAtlasDefinitionJumpProc;
  public
    constructor Create(const AJump: TAtlasDefinitionJumpProc);
    procedure JumpToDefinition(const AFileName: string; ALine, ACharacter: Integer);
  end;

implementation

{ TAtlasProblemsAtAdapter }

constructor TAtlasProblemsAtAdapter.Create(const AProblemsAt: TAtlasProblemsAtFunc);
begin
  inherited Create;
  FProblemsAt := AProblemsAt;
end;

function TAtlasProblemsAtAdapter.ProblemsAt(const AFileName: string; ALine, ACharacter: Integer):
  TArray<TAtlasProblem>;
begin
  Result := FProblemsAt(AFileName, ALine, ACharacter);
end;

{ TAtlasDefinitionJumpAdapter }

constructor TAtlasDefinitionJumpAdapter.Create(const AJump: TAtlasDefinitionJumpProc);
begin
  inherited Create;
  FJump := AJump;
end;

procedure TAtlasDefinitionJumpAdapter.JumpToDefinition(const AFileName: string; ALine, ACharacter: Integer);
begin
  FJump(AFileName, ALine, ACharacter);
end;

end.
