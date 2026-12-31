/// <summary>„Erklären an der Stelle“: Befehl atlas.server.explainCompilerMessage mit sicheren Korrekturen.</summary>
/// <remarks>
/// Internals-Rolle Shell: „Erklären an der Stelle“ (#2618): meldet den Befehl atlas.server.explainCompilerMessage an
/// (Lsp.CompilerExplain), dazu die sicheren Korrekturen über alle Dateien (#2631, atlas.server.fixCompilerMessages,
/// Lsp.CompilerBulkFix). Quelltext, Regelkatalog und Fallenkatalog des Projekts kommen aus den Diensten des Hosts; die
/// Auswertung macht dieselbe Funktion wie das MCP-Werkzeug explain_compiler_message (TCompilerExplainer). Die
/// Korrekturen sind die des Editors (Editing.CompilerFixes) mit dem Index der Datei: E2003 kennt die Units, die den
/// Namen deklarieren, und ist nur mit genau einer Unit sicher.</remarks>
unit Shell.Composition.Refactorings.Explain;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Lsp.Adapters.Commands,
  Lsp.CompilerExplain,
  Lsp.CompilerBulkFix,
  Atlas.Common.Compiler.Explain,
  Shell.Composition.Refactorings.Services;

type
  TShellExplainRefactorings = class(TShellRefactoringPart)
  private
    /// <summary>Der Befehl; lebt so lange wie der Teil.</summary>
    FCommand: TLspCompilerExplain;
    /// <summary>Der Befehl für die Korrekturen über Dateien.</summary>
    FBulk: TLspCompilerBulkFix;
    /// <summary>Korrekturen des Editors zu einer Meldung, mit den Units des Index der Datei (E2003).</summary>
    function IndexedFixes(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>;
    /// <summary>Dienste für die Erklärung: Leser, Korrekturen und Regeln.</summary>
    function Services: TLspCompilerExplainServices;
  public
    destructor Destroy; override;
    procedure Register(ACommands: TLspCommands); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Contract,
  Editing.CompilerFixes,
  Mcp.CompilerMessageTools,
  Shell.Composition.Mcp;

{ TShellExplainRefactorings }

destructor TShellExplainRefactorings.Destroy;
begin
  FreeAndNil(FBulk);
  FreeAndNil(FCommand);
  inherited;
end;

function TShellExplainRefactorings.IndexedFixes(const AText: string; const AQuery: TCompilerFixQuery):
  TArray<TCompilerSafeFix>;
var
  mTree: TSyntaxTree;
  mContext: TCompilerFixContext;
  mUses: TUsesContext;
  mFix: TCompilerFix;
  mSafe: TCompilerSafeFix;
  mReason: string;
begin
  Result := nil;
  // Die Meldung gilt der Fassung, die der Compiler zuletzt sah; der Baum kennt vom Konflikt nur die eigene.
  if TConflictGuard.Blocks(AText, mReason) then
  begin
    Exit;
  end;
  mContext := Default(TCompilerFixContext);
  if (AQuery.FileName <> '') and UsesContext(TDocumentUris.FromPath(AQuery.FileName), mUses) then
  begin
    mContext.Declaring := mUses.Suggesting;
    mContext.Namespaces := mUses.Namespaces;
  end;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    for mFix in TCompilerFixes.Fixes(AText, mTree, TFixMessage.Create(AQuery.Code, AQuery.Line, AQuery.Column,
      AQuery.Text), mContext) do
    begin
      mSafe.Title := mFix.Title;
      mSafe.Edits := mFix.Edits;
      mSafe.Preferred := mFix.Preferred;
      Result := Result + [mSafe];
    end;
  finally
    mTree.Free;
  end;
end;

function TShellExplainRefactorings.Services: TLspCompilerExplainServices;
begin
  Result := Default(TLspCompilerExplainServices);
  Result.ReadText := Reader;
  Result.Fixes := IndexedFixes;
  Result.Rules := TMcpCompilerMessageTools.RulesPort(TMcpComposition.RuleDocs);
  Result.TrapsFor := TrapCatalogProvider;
  Result.DelphiVersionFor :=
    function(const AFileName: string): string
    begin
      Result := DelphiVersion(TDocumentUris.FromPath(AFileName));
    end;
end;

procedure TShellExplainRefactorings.Register(ACommands: TLspCommands);
var
  mCommand: TLspCompilerExplain;
  mBulk: TLspCompilerBulkFix;
begin
  FreeAndNil(FBulk);
  FreeAndNil(FCommand);
  FCommand := TLspCompilerExplain.Create(Services);
  FBulk := TLspCompilerBulkFix.Create(Services);
  mCommand := FCommand;
  mBulk := FBulk;
  ACommands.Register(TLspCompilerExplain.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mCommand.Execute(AArguments);
    end);
  ACommands.Register(TLspCompilerBulkFix.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mBulk.Execute(AArguments);
    end);
end;

function TShellExplainRefactorings.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := nil;
end;

end.
