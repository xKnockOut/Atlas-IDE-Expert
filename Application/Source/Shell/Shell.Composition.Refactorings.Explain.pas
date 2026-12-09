unit Shell.Composition.Refactorings.Explain;

// Internals-Rolle Shell: „Erklären an der Stelle“ (#2618): meldet den Befehl atlas.server.explainCompilerMessage an
// (Lsp.CompilerExplain). Quelltext, sichere Korrekturen, Regelkatalog und Fallenkatalog des Projekts kommen aus den
// Diensten des Hosts; die Auswertung macht dieselbe Funktion wie das MCP-Werkzeug explain_compiler_message
// (TCompilerExplainer).

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Lsp.Commands,
  Lsp.CompilerExplain,
  Shell.Composition.Refactorings.Services;

type
  TShellExplainRefactorings = class(TShellRefactoringPart)
  private
    /// <summary>Der Befehl; lebt so lange wie der Teil.</summary>
    FCommand: TLspCompilerExplain;
  public
    destructor Destroy; override;
    procedure Register(ACommands: TLspCommands); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Mcp.CompilerMessageTools,
  Shell.Composition.Mcp;

{ TShellExplainRefactorings }

destructor TShellExplainRefactorings.Destroy;
begin
  FreeAndNil(FCommand);
  inherited;
end;

procedure TShellExplainRefactorings.Register(ACommands: TLspCommands);
var
  mServices: TLspCompilerExplainServices;
  mCommand: TLspCompilerExplain;
begin
  mServices := Default(TLspCompilerExplainServices);
  mServices.ReadText := Reader;
  mServices.Fixes := TMcpCompilerMessageTools.FixesPort(TMcpComposition.CompilerFixes);
  mServices.Rules := TMcpCompilerMessageTools.RulesPort(TMcpComposition.RuleDocs);
  mServices.TrapsFor := TrapCatalogProvider;
  mServices.DelphiVersionFor :=
    function(const AFileName: string): string
    begin
      Result := DelphiVersion(TDocumentUris.FromPath(AFileName));
    end;
  FreeAndNil(FCommand);
  FCommand := TLspCompilerExplain.Create(mServices);
  mCommand := FCommand;
  ACommands.Register(TLspCompilerExplain.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mCommand.Execute(AArguments);
    end);
end;

function TShellExplainRefactorings.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := nil;
end;

end.
