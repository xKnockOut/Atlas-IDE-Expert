/// <summary>„Erklären an der Stelle“: Befehl atlas.server.explainCompilerMessage mit sicheren Korrekturen.</summary>
/// <remarks>
/// Internals-Rolle Shell: „Erklären an der Stelle“ (#2618): meldet den Befehl atlas.server.explainCompilerMessage an
/// (Lsp.Adapters.CompilerExplain), dazu die sicheren Korrekturen über alle Dateien (#2631,
/// atlas.server.fixCompilerMessages,
/// Lsp.Adapters.CompilerBulkFix). Quelltext, Regelkatalog und Fallenkatalog des Projekts kommen aus den Diensten des
/// Hosts; die
/// Auswertung macht dieselbe Funktion wie das MCP-Werkzeug explain_compiler_message (TCompilerExplainer). Die
/// Korrekturen sind die des Editors (IEditingCompilerFixes) mit dem Index der Datei: E2003 kennt die Units, die den
/// Namen deklarieren, und ist nur mit genau einer Unit sicher.</remarks>
unit Shell.Composition.Refactorings.Explain;

interface

uses
  System.JSON,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CompilerExplain,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.JsonRpc.Contract.Commands,
  Shell.Composition.Refactorings.Services;

type
  TShellExplainRefactorings = class(TShellRefactoringPart)
  private
    /// <summary>Erklären und Korrekturen über Dateien; die Befehlstabelle hält sie nicht.</summary>
    FFeatures: TArray<IServerCommandFeature>;
    /// <summary>Korrekturen des Editors zu einer Meldung, mit den Units des Index der Datei (E2003).</summary>
    function IndexedFixes(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>;
    /// <summary>Dienste für die Erklärung: Leser, Korrekturen und Regeln.</summary>
    function Services: TLspCompilerExplainServices;
  public
    procedure Register(ACommands: TLspCommands); override;
  end;

implementation

uses
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.Contract,
  Editing.Composition,
  Editing.Contract.CompilerFixes,
  Shell.Composition.Rules,
  Lsp.Adapters.CompilerBulkFix;

{ TShellExplainRefactorings }

function TShellExplainRefactorings.IndexedFixes(const AText: string; const AQuery: TCompilerFixQuery):
  TArray<TCompilerSafeFix>;
var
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
  if (AQuery.FileName <> '') and UsesProvider(TDocumentUris.FromPath(AQuery.FileName), mUses) then
  begin
    mContext.Declaring := mUses.Suggesting;
    mContext.Namespaces := mUses.Namespaces;
  end;
  for mFix in TEditingComposition.CompilerFixes.FixesWith(AText, TFixMessage.Create(AQuery.Code, AQuery.Line,
    AQuery.Column, AQuery.Text), mContext) do
  begin
    mSafe.Title := mFix.Title;
    mSafe.Edits := mFix.Edits;
    mSafe.Preferred := mFix.Preferred;
    Result := Result + [mSafe];
  end;
end;

function TShellExplainRefactorings.Services: TLspCompilerExplainServices;
begin
  Result := Default(TLspCompilerExplainServices);
  Result.ReadText := Reader;
  Result.Fixes := IndexedFixes;
  Result.Rules := TShellRules.CompilerRules();
  Result.TrapsFor := TrapCatalogProvider;
  Result.DelphiVersionFor :=
    function(const AFileName: string): string
    begin
      Result := DelphiVersion(TDocumentUris.FromPath(AFileName));
    end;
end;

procedure TShellExplainRefactorings.Register(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  FFeatures := TArray<IServerCommandFeature>.Create(TLspCompilerExplain.Create(Services),
    TLspCompilerBulkFix.Create(Services));
  for mFeature in FFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

end.
