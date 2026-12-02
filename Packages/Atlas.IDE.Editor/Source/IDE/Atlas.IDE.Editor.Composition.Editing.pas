unit Atlas.IDE.Editor.Composition.Editing;

// Bearbeitungshilfen im Editor: Änderungsmarken (#507), Zeilen verschieben (#634), Blockkommentar (#703),
// Anweisung vervollständigen (#697), Kommentar und Muster fortsetzen (#696, #671), Einrückung beim Tippen (#1827),
// gelernte Vorschläge (#1890),
// mehrere Einfügemarken (#589), Bezeichner mitziehen (#658), Markierung umschließen (#672), Einfügen mit uses
// (#515), Umschließung entfernen (#657), Ausdruckstyp (#689) und Methodenrümpfe in Deklarationsreihenfolge (#660),
// dazu die Tasten und Menüeinträge der Editorbefehle (Composition.EditorCommands, #2935).
// Teil „Commands“.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Bearbeitungshilfen in Startreihenfolge anmelden; Tasten und Menü über AScope.</summary>
procedure InstallEditing(const AScope: IAtlasModuleScope);
/// <summary>Bearbeitungshilfen in umgekehrter Reihenfolge abmelden.</summary>
procedure UninstallEditing;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.EditorSettings.Reader,
  Atlas.IDE.Editor.LineMove.Hosting.Editor,
  Atlas.IDE.Editor.Typing.Hosting.BlockComment,
  Atlas.IDE.Editor.Typing.Providers.BlockComment,
  Atlas.IDE.Editor.Typing.Hosting.NewLine,
  Atlas.IDE.Editor.Typing.Providers.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.StatementCompletion,
  Atlas.IDE.Editor.Typing.Providers.StatementCompletion,
  Atlas.IDE.Editor.Typing.Hosting.CommentContinuation,
  Atlas.IDE.Editor.Typing.Providers.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.SmartIndent,
  Atlas.IDE.Editor.Typing.Providers.SmartIndent,
  Atlas.IDE.Editor.Typing.Hosting.PatternContinuation,
  Atlas.IDE.Editor.Typing.Providers.PatternContinuation,
  Atlas.IDE.Editor.Typing.Contract.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.GhostProviders,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Providers.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Providers.Learned,
  Atlas.IDE.Editor.Typing.Adapters.LearnedGhost,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Core.GhostSuggestions,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor,
  Atlas.IDE.Editor.LinkedEditing.Providers.Rules,
  Atlas.IDE.Editor.MultiCursor.Hosting.Wrap,
  Atlas.IDE.Editor.MultiCursor.Providers.Rules,
  Atlas.IDE.Editor.Typing.Hosting.SmartPaste,
  Atlas.IDE.Editor.Typing.Providers.SmartPaste,
  Atlas.IDE.Editor.Unwrap.Hosting.Command,
  Atlas.IDE.Editor.Unwrap.Providers.Answer,
  Atlas.IDE.Editor.ExpressionType.Hosting.Command,
  Atlas.IDE.Editor.ExpressionType.Providers.Answer,
  Atlas.IDE.Editor.Refactoring.MethodPlacementAction,
  Atlas.IDE.Editor.Folds.Composition,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.LineMove.Contract,
  Atlas.IDE.Editor.LineMove.Composition,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Composition,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.LinkedEditing.Composition,
  Atlas.IDE.Editor.Unwrap.Contract,
  Atlas.IDE.Editor.Unwrap.Composition,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Composition,
  Atlas.IDE.Editor.Typing.Contract.Actions,
  Atlas.IDE.Editor.Typing.Composition,
  Atlas.IDE.Editor.Commands.BlockFolds,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.CodeInsight.Sources,
  Atlas.IDE.Editor.Commands.Editor,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Editor.Composition.EditorAdapters,
  Atlas.IDE.Editor.Composition.EditorCommands,
  Atlas.ToolsApi.Windows.Messages;

/// <summary>Vervollständigung offen?</summary>
function CompletionVisible: Boolean;
begin
  Result := TAtlasCodeInsightSources.CompletionVisible;
end;

/// <summary>Vervollständigung oder Platzhalter offen?</summary>
function CompletionBusy: Boolean;
begin
  Result := TAtlasCodeInsightSources.CompletionVisible or TAtlasCodeInsightSources.PlaceholdersActive;
end;

/// <summary>Mehrere Einfügemarken (#589, experimentell): nie bei offener Vervollständigung, im Platzhalter-Modus
/// oder während Bezeichner mitgezogen werden (#658).</summary>
function MultiCursorBusy: Boolean;
begin
  Result := CompletionBusy or TAtlasIdeLinkedEditing.Active;
end;

/// <summary>Bezeichner live mitziehen (#658, experimentell): ebenso nie neben Vervollständigung, Platzhaltern und
/// mehreren Einfügemarken.</summary>
function LinkedEditingBusy: Boolean;
begin
  Result := CompletionBusy or TAtlasIdeMultiCursor.Active;
end;

/// <summary>Umschließen (#672) und Einfügen mit uses (#515): nie neben Vervollständigung, Platzhaltern, mehreren
/// Einfügemarken und dem Mitziehen von Bezeichnern.</summary>
function TypingBusy: Boolean;
begin
  Result := CompletionBusy or TAtlasIdeMultiCursor.Active or TAtlasIdeLinkedEditing.Active;
end;

procedure MultiCursorStatus(const AText, AHint: string);
begin
  TAtlasIdeHost.SetStatusField('multiCursor', AText, AHint, nil);
end;

procedure LinkedEditingStatus(const AText, AHint: string);
begin
  TAtlasIdeHost.SetStatusField('linkedEditing', AText, AHint, nil);
end;

procedure GhostStatus(const AText, AHint: string; const AOnClick: TProc<TPoint>);
begin
  TAtlasIdeHost.SetStatusField('ghostSuggestion', AText, AHint, AOnClick);
end;

/// <summary>Zugang zu den Anbietern des Schattentexts aus der Liste von Base; die Hosting-Units leeren ihn beim
/// Abmelden.</summary>
function GhostProviders: TAtlasGhostProviderAccess;
begin
  Result.Add :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Add(AProvider);
    end;
  Result.Remove :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Remove(AProvider);
    end;
  Result.Find :=
    function(AProvider: Pointer): IAtlasGhostProvider
    begin
      Result := TAtlasGhostProviders.Find(AProvider);
    end;
  Result.Watch :=
    procedure(const ARemoving: TAtlasGhostRemoving)
    begin
      TAtlasGhostProviders.Watch(ARemoving);
    end;
  Result.List :=
    function: TArray<IAtlasGhostProvider>
    begin
      Result := TAtlasGhostProviders.List;
    end;
  Result.AnyEnabled :=
    function: Boolean
    begin
      Result := TAtlasGhostProviders.AnyEnabled;
    end;
end;

/// <summary>Anbieter der gelernten Vorschläge (#1890) mit Sitzung und Lernzählern aus dem Editorteil.</summary>
function LearnedGhostProvider: IAtlasGhostProvider;
var
  mHost: TAtlasLearnedGhostHost;
begin
  mHost.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  mHost.Session :=
    function: TLspSession
    begin
      Result := TAtlasIdeLearnedSuggestions.Session;
    end;
  mHost.AdjustOf :=
    function(AFromUsage: Boolean; out AAdjust: TArray<TAtlasLearnedAdjust>): Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.AdjustOf(AFromUsage, AAdjust);
    end;
  mHost.Accepted :=
    procedure(const AId: string)
    begin
      TAtlasIdeLearnedSuggestions.Accepted(AId);
    end;
  mHost.Rejected :=
    procedure(const AId: string)
    begin
      TAtlasIdeLearnedSuggestions.Rejected(AId);
    end;
  Result := TAtlasLearnedGhostProvider.Create(mHost);
end;

function UnopenedPolicy: TAtlasUnopenedPolicy;
begin
  Result := TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits);
end;

/// <summary>Änderungsmarken (#507), Zeilen verschieben (#634), Blockkommentar (#703), Anweisung (#697), Kommentar
/// (#696) fortsetzen, Einrückung beim Tippen (#1827), Muster (#671) fortsetzen.</summary>
procedure InstallLineHelpers;
begin
  // Änderungsmarken und Zeilenhistorie (#507) installiert das Modul Versionsverwaltung (#1905).
  // Zeilen verschieben und duplizieren (#634): Meldung ohne Nachbarmethode.
  TAtlasIdeLineMove.Install(Warnings());
  // Blockkommentar umschalten (#703): Meldung beim Ablehnen.
  TAtlasIdeBlockComment.Install(Warnings(), TAtlasBlockCommentRules.New);
  // Neue Zeile ober- oder unterhalb (#700).
  TAtlasIdeNewLine.Install(TAtlasNewLineRules.New);
  // Anweisung vervollständigen (#697): Rumpf und case-Zweige vom Server.
  TAtlasIdeStatementCompletion.Install(TAtlasIdeHost.ActiveSession, Warnings(), TAtlasStatementCompletionRules.New);
  // Kommentar beim Enter fortsetzen (#696): beobachtet Enter, ohne die Taste zu binden.
  TAtlasIdeCommentContinuation.Install(TAtlasCommentContinuationRules.New);
  // Einrückung beim Tippen (#1827): nach dem Kommentar, übernimmt die Zeile nie; nie neben Vervollständigung,
  // Platzhaltern, mehreren Einfügemarken und dem Mitziehen von Bezeichnern.
  TAtlasIdeSmartIndent.Install(TAtlasIdeHost.RunningSession, TypingBusy, TAtlasSmartIndentRules.New);
  // Muster fortsetzen (#671): nach dem Kommentar, nie bei offener Vervollständigung.
  TAtlasIdePatternContinuation.Install(TAtlasIdeHost.RunningSession, CompletionVisible,
    TAtlasPatternContinuationRules.New);
  // Gelernte Vorschläge (#1890): nach dem Muster, nur wenn es nichts vorschlägt; nie neben Vervollständigung,
  // Platzhaltern, mehreren Einfügemarken und dem Mitziehen von Bezeichnern.
  TAtlasIdeLearnedSuggestions.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), LearnedGhostProvider,
    GhostProviders, TAtlasLearnedRules.New);
  TAtlasIdeGhostSuggestions.Install(TypingBusy, GhostStatus, GhostProviders, TAtlasGhostRules.New);
end;

/// <summary>Parameter-Hint an der Einfügemarke über die eigene Taste (#1007); startet den Server bei Bedarf,
/// ohne Quelle oder Server nichts.</summary>
procedure OpenSignature;
var
  mSource: IAtlasEditorSignature;
begin
  mSource := TAtlasCodeInsightSources.Signature;
  if (mSource = nil) or TAtlasGuard.Disabled(TAtlasFeature.Signature) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Signature,
    procedure
    begin
      if TAtlasIdeHost.ActiveSession <> nil then
      begin
        mSource.Open;
      end;
    end);
end;

procedure InstallEditing(const AScope: IAtlasModuleScope);
begin
  TAtlasIdeEditorCommands.OnSignatureHelp := OpenSignature;
  InstallLineHelpers;
  TAtlasIdeMultiCursor.Install(MultiCursorBusy, MultiCursorStatus, TAtlasMultiCursorRules.New);
  TAtlasIdeLinkedEditing.Install(LinkedEditingBusy, TAtlasIdeHost.RunningSession, LinkedEditingStatus,
    TAtlasLinkedEditingRules.New);
  TAtlasIdeWrapSelection.Install(TypingBusy, TAtlasMultiCursorRules.New);
  // Einfügen mit uses-Ergänzung (#515, experimentell): Ergebnis nur in der Meldungsansicht.
  TAtlasIdeSmartPaste.Install(TypingBusy, TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(),
    TAtlasSmartPasteRules.New);
  // Umschließung entfernen (#657): Liste und Vorschau; Ergebnis in der Meldungsansicht.
  TAtlasIdeUnwrap.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), TAtlasUnwrapAnswers.New);
  // Typ des markierten Ausdrucks (#689): Tooltip und Hervorhebung; Fehler in der Meldungsansicht.
  TAtlasIdeExpressionType.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(),
    TAtlasExpressionTypeAnswers.New);
  // Methodenrümpfe in Deklarationsreihenfolge (#660): neue Rümpfe an ihre Stelle, Befehl mit Vorschau.
  TAtlasIdeMethodPlacement.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), UnopenedPolicy);
  // Regionen beim Öffnen auf- oder zuklappen (#1814).
  TAtlasFoldsComposition.Install;
  // Große Blöcke einklappen (#2795).
  TAtlasIdeBlockFolds.Install;
  // Befehle der Features für Tasten, Menü und Editor-Ereignisse; die Tasten lesen sie erst beim Drücken.
  TAtlasEditorFeatureActions.LineMove := TAtlasLineMoveComposition.Actions;
  TAtlasEditorFeatureActions.MultiCursor := TAtlasMultiCursorComposition.Actions;
  TAtlasEditorFeatureActions.LinkedEditing := TAtlasLinkedEditingComposition.Actions;
  TAtlasEditorFeatureActions.Unwrap := TAtlasUnwrapComposition.Actions;
  TAtlasEditorFeatureActions.ExpressionType := TAtlasExpressionTypeComposition.Actions;
  TAtlasEditorFeatureActions.Typing := TAtlasTypingComposition.Actions;
  // Tasten und Einträge im Hauptmenü der Editorbefehle (#2935).
  ProvideEditorCommands(AScope);
end;

procedure UninstallEditing;
begin
  RevokeEditorCommands;
  TAtlasEditorFeatureActions.Typing := Default(TAtlasTypingActions);
  TAtlasEditorFeatureActions.ExpressionType := Default(TAtlasExpressionTypeActions);
  TAtlasEditorFeatureActions.Unwrap := Default(TAtlasUnwrapActions);
  TAtlasEditorFeatureActions.LinkedEditing := Default(TAtlasLinkedEditingActions);
  TAtlasEditorFeatureActions.MultiCursor := Default(TAtlasMultiCursorActions);
  TAtlasEditorFeatureActions.LineMove := Default(TAtlasLineMoveActions);
  TAtlasIdeLineMove.Uninstall;
  TAtlasIdeBlockComment.Uninstall;
  TAtlasIdeNewLine.Uninstall;
  TAtlasIdeUnwrap.Uninstall;
  TAtlasIdeExpressionType.Uninstall;
  TAtlasIdeMethodPlacement.Uninstall;
  TAtlasIdeBlockFolds.Uninstall;
  TAtlasFoldsComposition.Uninstall;
  TAtlasIdeSmartPaste.Uninstall;
  TAtlasIdeWrapSelection.Uninstall;
  TAtlasIdeLinkedEditing.Uninstall;
  TAtlasIdeMultiCursor.Uninstall;
  TAtlasIdeGhostSuggestions.Uninstall;
  TAtlasIdeLearnedSuggestions.Uninstall;
  TAtlasIdePatternContinuation.Uninstall;
  TAtlasIdeSmartIndent.Uninstall;
  TAtlasIdeCommentContinuation.Uninstall;
  TAtlasIdeStatementCompletion.Uninstall;
end;

end.
