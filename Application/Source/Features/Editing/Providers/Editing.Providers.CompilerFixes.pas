/// <summary>Umsetzung von IEditingCompilerFixes über TCompilerFixes.Fixes.</summary>
unit Editing.Providers.CompilerFixes;

interface

uses
  Editing.Contract.CompilerFixes;

type
  TEditingCompilerFixesProvider = class(TInterfacedObject, IEditingCompilerFixes)
  public
    /// <inheritdoc/>
    function Fixes(const AText: string; const AMessage: TFixMessage): TArray<TCompilerFix>;
    /// <inheritdoc/>
    function FixesWith(const AText: string; const AMessage: TFixMessage;
      const AContext: TCompilerFixContext): TArray<TCompilerFix>;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Editing.Internals.CompilerFixes;

{ TEditingCompilerFixesProvider }

function TEditingCompilerFixesProvider.Fixes(const AText: string; const AMessage: TFixMessage): TArray<TCompilerFix>;
begin
  Result := FixesWith(AText, AMessage, Default(TCompilerFixContext));
end;

function TEditingCompilerFixesProvider.FixesWith(const AText: string; const AMessage: TFixMessage;
  const AContext: TCompilerFixContext): TArray<TCompilerFix>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TCompilerFixes.Fixes(AText, mTree, AMessage, AContext);
  finally
    mTree.Free;
  end;
end;

end.
