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
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.LineMove.Composition,
  Atlas.IDE.Editor.Typing.Composition,
  Atlas.IDE.Editor.MultiCursor.Composition,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor,
  Atlas.IDE.Editor.LinkedEditing.Composition,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor,
  Atlas.IDE.Editor.Unwrap.Composition,
  Atlas.IDE.Editor.ExpressionType.Composition,
  Atlas.IDE.Editor.Refactoring.MethodPlacementAction,
  Atlas.IDE.Editor.Folds.Composition,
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

function UnopenedPolicy: TAtlasUnopenedPolicy;
begin
  Result := TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits);
end;

/// <summary>Was das Feature der Tipphilfen aus dem Modul braucht.</summary>
function TypingHost: TAtlasTypingHost;
begin
  Result.Warning := Warnings();
  Result.Busy := TypingBusy;
  Result.CompletionVisible := CompletionVisible;
  Result.GhostStatus := GhostStatus;
  Result.Preview := PatternPreview;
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
  TAtlasLineMoveComposition.Install(Warnings());
  // Tipphilfen: nie neben Vervollständigung, Platzhaltern, mehreren Einfügemarken und dem Mitziehen von Bezeichnern.
  TAtlasTypingComposition.Install(TypingHost);
  TAtlasMultiCursorComposition.Install(MultiCursorBusy, MultiCursorStatus);
  TAtlasLinkedEditingComposition.Install(LinkedEditingBusy, LinkedEditingStatus);
  TAtlasMultiCursorComposition.InstallWrap(TypingBusy);
  TAtlasUnwrapComposition.Install;
  TAtlasExpressionTypeComposition.Install;
  // Methodenrümpfe in Deklarationsreihenfolge (#660): neue Rümpfe an ihre Stelle, Befehl mit Vorschau.
  TAtlasIdeMethodPlacement.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), UnopenedPolicy);
  // Regionen beim Öffnen auf- oder zuklappen (#1814).
  TAtlasFoldsComposition.Install;
  // Große Blöcke einklappen (#2795).
  TAtlasIdeBlockFolds.Install;
  // Tasten und Einträge im Hauptmenü der Editorbefehle (#2935).
  ProvideEditorCommands(AScope);
end;

procedure UninstallEditing;
begin
  RevokeEditorCommands;
  TAtlasIdeBlockFolds.Uninstall;
  TAtlasFoldsComposition.Uninstall;
  TAtlasIdeMethodPlacement.Uninstall;
  TAtlasExpressionTypeComposition.Uninstall;
  TAtlasUnwrapComposition.Uninstall;
  TAtlasMultiCursorComposition.UninstallWrap;
  TAtlasLinkedEditingComposition.Uninstall;
  TAtlasMultiCursorComposition.Uninstall;
  TAtlasTypingComposition.Uninstall;
  TAtlasLineMoveComposition.Uninstall;
end;

end.
