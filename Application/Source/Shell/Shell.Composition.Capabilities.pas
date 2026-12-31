/// <summary>Capabilities, die der Server auf initialize meldet, und die Befehle für workspace/executeCommand.</summary>
/// <remarks>
/// Capabilities, die der Server auf initialize meldet: Anbieter je Feature und die Befehle für
/// workspace/executeCommand. Pull-Diagnosen trägt die Teilwurzel Diagnosen je nach Client nach (#82).</remarks>
unit Shell.Composition.Capabilities;

interface

uses
  System.JSON;

type
  /// <summary>Baut die Capabilities für initialize.</summary>
  TShellCapabilities = class
  public
    /// <summary>Neue Capabilities; der Aufrufer gibt sie frei.</summary>
    class function Build: TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Lsp.Adapters.TextDocumentSync,
  Editing.Adapters.Formatting,
  Lsp.Adapters.Rename,
  Lsp.Adapters.Completion,
  Lsp.Adapters.SignatureHelp,
  Lsp.Adapters.CodeLens,
  Lsp.Adapters.SemanticTokens,
  Lsp.Adapters.CodeActions,
  Editing.Adapters.DocumentLinks,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Adapters.Processes,
  Lsp.Adapters.PullDiagnostics,
  Editing.Adapters.EditorCommands,
  Lsp.Providers.Baseline,
  Lsp.Adapters.ProjectOptions,
  Lsp.Adapters.ProjectChanges,
  Lsp.Adapters.GroupOrder,
  Lsp.Adapters.DcuCheck,
  Lsp.Adapters.UnitSummary,
  Lsp.Adapters.ProjectOptionSearch,
  Lsp.Adapters.UnitSources,
  Lsp.Adapters.MentionNames,
  Lsp.Adapters.ConditionalOverview,
  Editing.Adapters.ObsoleteBranches,
  Lsp.Adapters.WorkspaceFolders,
  Lsp.Adapters.EditorCommands,
  Atlas.Common.Diagnostics.BugReport,
  Atlas.Common.Diagnostics.ServerPackage,
  Core.CrashCases,
  Shell.Composition.ServerCommands;

{ TShellCapabilities }

/// <summary>Befehle rund um das Projekt (Optionen, Suchpfade, Symbole, Zweige) in ACommands.</summary>
procedure AddProjectCommands(ACommands: TJSONArray);
begin
  ACommands.Add(TLspProjectOptions.cCommand);
  ACommands.Add(TLspProjectChanges.cCommand);
  ACommands.Add(TLspGroupOrder.cCommand);
  ACommands.Add(TLspDcuCheck.cCommand);
  ACommands.Add(TLspUnitSummary.cCommand);
  ACommands.Add(TLspProjectOptionSearch.cCommand);
  ACommands.Add(TLspUnitSources.cCommand);
  ACommands.Add(TLspMentionNames.cCommand);
  ACommands.Add(TLspConditionalOverview.cCommand);
  ACommands.Add(TObsoleteBranchesProtocol.cCommand);
end;

class function TShellCapabilities.Build: TJSONObject;
var
  mCommands: TJSONArray;
begin
  // Die Features tragen ihre Capabilities hier ein, sobald sie umgesetzt sind.
  Result := TJSONObject.Create;
  Result.AddPair('textDocumentSync', TLspTextDocumentSync.Capability);
  Result.AddPair('documentSymbolProvider', TJSONBool.Create(True));
  Result.AddPair('foldingRangeProvider', TJSONBool.Create(True));
  Result.AddPair('linkedEditingRangeProvider', TJSONBool.Create(True));
  Result.AddPair('documentFormattingProvider', TJSONBool.Create(True));
  // Nur für den Schnellbefehl /uses (#254); Blockabschluss (#179) übernimmt die IDE.
  Result.AddPair('documentOnTypeFormattingProvider', TFormattingProtocol.OnTypeCapability);
  Result.AddPair('documentRangeFormattingProvider', TJSONBool.Create(True));
  Result.AddPair('selectionRangeProvider', TJSONBool.Create(True));
  Result.AddPair('definitionProvider', TJSONBool.Create(True));
  Result.AddPair('declarationProvider', TJSONBool.Create(True));
  Result.AddPair('typeDefinitionProvider', TJSONBool.Create(True));
  Result.AddPair('hoverProvider', TJSONBool.Create(True));
  Result.AddPair('workspaceSymbolProvider', TJSONBool.Create(True));
  Result.AddPair('documentHighlightProvider', TJSONBool.Create(True));
  Result.AddPair('referencesProvider', TJSONBool.Create(True));
  Result.AddPair('renameProvider', TLspRename.Capability);
  Result.AddPair('completionProvider', TLspCompletion.Capability);
  Result.AddPair('signatureHelpProvider', TLspSignatureHelp.Capability);
  Result.AddPair('typeHierarchyProvider', TJSONBool.Create(True));
  Result.AddPair('callHierarchyProvider', TJSONBool.Create(True));
  Result.AddPair('implementationProvider', TJSONBool.Create(True));
  Result.AddPair('inlayHintProvider', TJSONBool.Create(True));
  Result.AddPair('inlineValueProvider', TJSONBool.Create(True));
  Result.AddPair('codeLensProvider', TLspCodeLens.Capability);
  Result.AddPair('semanticTokensProvider', TLspSemanticTokens.Capability);
  Result.AddPair('codeActionProvider', TLspCodeActions.Capability);
  Result.AddPair('documentLinkProvider', TDocumentLinksProtocol.Capability);
  Result.AddPair('colorProvider', TJSONBool.Create(True));
  mCommands := TJSONArray.Create;
  mCommands.Add(cStatusCommand);
  mCommands.Add(TCoreCrashCases.cRetryCommand);
  mCommands.Add(cProcessesCommand);
  mCommands.Add(TShellServerCommands.cCompileCommand);
  mCommands.Add(TShellServerCommands.cSelectBuildCommand);
  mCommands.Add(TShellServerCommands.cSelectProjectCommand);
  mCommands.Add(TShellServerCommands.cRebuildIndexCommand);
  AddProjectCommands(mCommands);
  mCommands.Add(cClearIndexCommand);
  mCommands.Add(TLspPullDiagnostics.cRecheckCommand);
  mCommands.Add(TBugReport.cCommand);
  mCommands.Add(TServerPackage.cCommand);
  mCommands.Add(TEditingTextCommands.cQualifiedNameCommand);
  mCommands.Add(TLspEditorCommands.cEnumValueCommand);
  mCommands.Add(TLspEditorCommands.cPlainTextCommand);
  mCommands.Add(TLspEditorCommands.cToLiteralCommand);
  // Editor-Befehl (#97): Clients wie VS Code bieten ihn damit an.
  mCommands.Add(TLspBaseline.cCommand);
  Result.AddPair('executeCommandProvider', TJSONObject.Create(TJSONPair.Create('commands', mCommands)));
  Result.AddPair('workspace', TLspWorkspaceFolders.Capability);
end;

end.
