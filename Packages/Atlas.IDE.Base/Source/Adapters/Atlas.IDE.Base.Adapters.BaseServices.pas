/// <summary>Dienste des CodeInsight-Managers für die Editor-Funktionen: Probleme an einer Stelle und Sprung zur
/// Definition.</summary>
/// <remarks>
/// Dienste des CodeInsight-Managers für die Editor-Funktionen (#2935): Probleme an einer Stelle (IAtlasProblemsAt,
/// Atlas.IDE.Base.Foundation.Problems) und der Sprung zur Definition (IAtlasDefinitionJump,
/// Atlas.IDE.Base.Foundation.CodeInsight). Atlas.IDE.Base.Shell.Composition.EditorServices legt sie an und
/// meldet sie in der Registry an; der Manager nimmt die Anmeldungen vor seinem Abbau zurück.</remarks>
unit Atlas.IDE.Base.Adapters.BaseServices;

interface

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Problems;

type
  /// <summary>Probleme in AFileName an ALine/ACharacter (0-basiert).</summary>
  TAtlasProblemsAtFunc = reference to function(const AFileName: string; ALine, ACharacter: Integer):
    TArray<TAtlasProblem>;
  /// <summary>Zur Definition des Bezeichners in AFileName an ALine/ACharacter (0-basiert) springen.</summary>
  TAtlasDefinitionJumpProc = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  /// <summary>Probleme des Controllers über AProblemsAt.</summary>
  TAtlasProblemsAtAdapter = class(TInterfacedObject, IAtlasProblemsAt)
  private
    FProblemsAt: TAtlasProblemsAtFunc;
  public
    /// <summary>Adapter, der AProblemsAt aufruft.</summary>
    constructor Create(const AProblemsAt: TAtlasProblemsAtFunc);
    /// <inheritdoc/>
    function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
  end;

  /// <summary>Sprung zur Definition über AJump.</summary>
  TAtlasDefinitionJumpAdapter = class(TInterfacedObject, IAtlasDefinitionJump)
  private
    FJump: TAtlasDefinitionJumpProc;
  public
    /// <summary>Adapter, der AJump aufruft.</summary>
    constructor Create(const AJump: TAtlasDefinitionJumpProc);
    /// <inheritdoc/>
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
