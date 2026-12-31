/// <summary>Bearbeitungshilfen im Editor als Teil der Feature-Tabelle: Änderungsmarken, Zeilen verschieben, Tipphilfen
/// und mehr.</summary>
/// <remarks>
/// Bearbeitungshilfen im Editor: Änderungsmarken (#507), Zeilen verschieben (#634), Blockkommentar (#703),
/// Anweisung vervollständigen (#697), Kommentar und Muster fortsetzen (#696, #671), Einrückung beim Tippen (#1827),
/// gelernte Vorschläge (#1890),
/// mehrere Einfügemarken (#589, für andere Module auch #2284), Bezeichner mitziehen (#658), Markierung umschließen
/// (#672), Einfügen mit uses
/// (#515), Umschließung entfernen (#657), Ausdruckstyp (#689) und Methodenrümpfe in Deklarationsreihenfolge (#660),
/// Mausrad im Editor und Strg+Z nur für Textänderungen (#3412),
/// dazu die Tasten und Menüeinträge der Editorbefehle (Composition.EditorCommands, #2935).
/// Teil „Commands“.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Editing;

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
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.LineMove.Composition,
  Atlas.IDE.Editor.Shell.Composition.WheelUndo,
  Atlas.IDE.Editor.Typing.Composition,
  Atlas.IDE.Editor.Typing.Hosting.GhostProviders,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Core.GhostSuggestions,
  Atlas.IDE.Editor.MultiCursor.Composition,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor,
  Atlas.IDE.Editor.LinkedEditing.Composition,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor,
  Atlas.IDE.Editor.Unwrap.Composition,
  Atlas.IDE.Editor.ExpressionType.Composition,
  Atlas.IDE.Editor.Refactoring.Providers.MethodPlacement,
  Atlas.IDE.Editor.Folds.Composition,
  Atlas.IDE.Editor.Shell.Commands.BlockFolds,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Adapters.CodeEdits,
  Atlas.IDE.Editor.Adapters.EditSurface,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Editor.Shell.Composition.EditorAdapters,
  Atlas.IDE.Editor.Shell.Composition.EditorCommands,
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

procedure GhostStatus(const AText, AHint: string; const AOnClick: TProc<TPoint>);
begin
  TAtlasIdeHost.SetStatusField('ghostSuggestion', AText, AHint, AOnClick);
end;

function UnopenedPolicy: TAtlasUnopenedPolicy;
begin
  Result := TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits);
end;

/// <summary>Was das Feature der Tipphilfen aus dem Modul braucht.</summary>
function TypingHost: TAtlasTypingHost;
begin
  Result.Session := TAtlasIdeHost.RunningSession;
  Result.ActiveSession := TAtlasIdeHost.ActiveSession;
  Result.Message := TAtlasIdeMessages.Sink();
  Result.GhostProviders := GhostProviders;
  Result.Warning := TAtlasIdeHost.Warnings();
  Result.Busy := TypingBusy;
  Result.CompletionVisible := CompletionVisible;
  Result.GhostStatus := GhostStatus;
  Result.Preview := PatternPreview;
  Result.CodeEdits := TAtlasCodeEdits.Proxy;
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
  // Änderungsmarken und Zeilenhistorie (#507) installiert das Modul Versionsverwaltung (#1905).
  // Zeilen verschieben und duplizieren (#634): Meldung ohne Nachbarmethode.
  TAtlasLineMoveComposition.Install(TAtlasIdeHost.Warnings());
  TAtlasEditorFeatureActions.LineMove := TAtlasLineMoveComposition.Actions;
  // Tipphilfen: nie neben Vervollständigung, Platzhaltern, mehreren Einfügemarken und dem Mitziehen von Bezeichnern.
  TAtlasTypingComposition.Install(TypingHost);
  TAtlasEditorFeatureActions.Typing := TAtlasTypingComposition.Actions;
  TAtlasMultiCursorComposition.Install(MultiCursorBusy, MultiCursorStatus, TAtlasIdeEditSurface.Wrap);
  TAtlasEditorFeatureActions.MultiCursor := TAtlasMultiCursorComposition.Actions;
  TAtlasMultiCursorComposition.ProvideMultiCarets(AScope);
  TAtlasLinkedEditingComposition.Install(LinkedEditingBusy, TAtlasIdeHost.RunningSession, LinkedEditingStatus,
    TAtlasIdeEditSurface.Wrap);
  TAtlasEditorFeatureActions.LinkedEditing := TAtlasLinkedEditingComposition.Actions;
  TAtlasMultiCursorComposition.InstallWrap(TypingBusy);
  TAtlasUnwrapComposition.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), TAtlasCodeEdits.Proxy);
  TAtlasEditorFeatureActions.Unwrap := TAtlasUnwrapComposition.Actions;
  TAtlasExpressionTypeComposition.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink());
  TAtlasEditorFeatureActions.ExpressionType := TAtlasExpressionTypeComposition.Actions;
  // Methodenrümpfe in Deklarationsreihenfolge (#660): neue Rümpfe an ihre Stelle, Befehl mit Vorschau.
  if TAtlasEditorFeatureActions.MethodPlacement = nil then
  begin
    TAtlasEditorFeatureActions.MethodPlacement := TAtlasMethodPlacementProvider.Create(TAtlasIdeHost.RunningSession,
      TAtlasIdeMessages.Sink(), UnopenedPolicy);
  end;
  // Regionen beim Öffnen auf- oder zuklappen (#1814).
  TAtlasFoldsComposition.Install;
  TAtlasEditorFeatureActions.Folds := TAtlasFoldsComposition.Actions;
  // Große Blöcke einklappen (#2795).
  TAtlasIdeBlockFolds.Install;
  // Mausrad im Editor und Strg+Z nur für Textänderungen (#3412); Strg+Z bleibt der IDE neben Vervollständigung,
  // Platzhaltern, mehreren Einfügemarken und dem Mitziehen von Bezeichnern.
  InstallWheelUndo(TypingBusy);
  // Tasten und Einträge im Hauptmenü der Editorbefehle (#2935).
  ProvideEditorCommands(AScope);
end;

procedure UninstallEditing;
begin
  RevokeEditorCommands;
  TAtlasEditorFeatureActions.ClearEditing;
  UninstallWheelUndo;
  TAtlasIdeBlockFolds.Uninstall;
  TAtlasFoldsComposition.Uninstall;
  TAtlasEditorFeatureActions.MethodPlacement := nil;
  TAtlasExpressionTypeComposition.Uninstall;
  TAtlasUnwrapComposition.Uninstall;
  TAtlasMultiCursorComposition.UninstallWrap;
  TAtlasLinkedEditingComposition.Uninstall;
  TAtlasMultiCursorComposition.RevokeMultiCarets;
  TAtlasMultiCursorComposition.Uninstall;
  TAtlasTypingComposition.Uninstall;
  TAtlasLineMoveComposition.Uninstall;
end;

end.
