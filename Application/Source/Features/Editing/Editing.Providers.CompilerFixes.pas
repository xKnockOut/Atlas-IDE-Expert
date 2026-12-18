/// <summary>Umsetzung von IEditingCompilerFixes über TCompilerFixes.Fixes.</summary>
/// <remarks>
/// IEditingCompilerFixes über TCompilerFixes.Fixes.</remarks>
unit Editing.Providers.CompilerFixes;

interface

uses
  Editing.Contract.CompilerFixes,
  Editing.CompilerFixes;

type
  TEditingCompilerFixesProvider = class(TInterfacedObject, IEditingCompilerFixes)
  public
    /// <inheritdoc/>
    function Fixes(const AText: string; const AMessage: TFixMessage): TArray<TCompilerFix>;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

{ TEditingCompilerFixesProvider }

function TEditingCompilerFixesProvider.Fixes(const AText: string; const AMessage: TFixMessage): TArray<TCompilerFix>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TCompilerFixes.Fixes(AText, mTree, AMessage, Default(TCompilerFixContext));
  finally
    mTree.Free;
  end;
end;

end.
