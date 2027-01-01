/// <summary>Einstellungen zu Zugriff und Protokoll auf der Seite „KI-Assistenten“ im Optionsdialog.</summary>
/// <remarks>
/// Abschnitt des Features Access auf der eigenen Seite „KI-Assistenten“ (#1888, #1906) mit dem Modulschalter
/// assistants.enabled, Schreiben in offene Dateien (assistants.edit), Builds für KI-Assistenten (compiler.mcpBuild; der
/// Schlüssel bleibt, gebaut wird über das Modul Build-Pipeline), Debuggen durch KI-Assistenten (debug.mcp mit Rechten
/// und Leiste, #1874; ausgeführt im Modul Debugger), IDE-Zustand für get_ide_context (assistants.context, #2050),
/// Hinweis auf veraltete Anweisungsdateien (assistants.instructionsHint, #2615), verbundener IDE für
/// Kommandozeilen-Assistenten (assistants.link mit Auswahl, Vergleich und Taste, #2377), Rückfragen und KI-Protokoll.
/// Darunter stehen die Zeilen der KI-Anbieter (Atlas.IDE.Assistants.Ai.Hosting.SettingsSection).</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  TAtlasAssistantsAccessSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'KI-Assistenten'; // german-ok Seite (x-page)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Hosting.Texts;

/// <summary>Text des Features.</summary>
function T(AId: TAtlasAssistantsViewTextId): string;
begin
  Result := TAtlasAssistantsViewStrings.Text(AId);
end;

{ TAtlasAssistantsAccessSection }

procedure TAtlasAssistantsAccessSection.BuildRows;
begin
  ModuleSwitch('assistants.enabled');
  // Änderungen an offenen Dateien (#397) und Builds über diese IDE (#261, build_project).
  Switch('assistants.edit', T(TAtlasAssistantsViewTextId.SettingsEdit));
  // Änderungen an ungespeicherten Dateien zurückhalten statt ablehnen (#2605).
  Switch('assistants.editHoldModified', T(TAtlasAssistantsViewTextId.SettingsEditHold));
  Switch('assistants.editMarks', T(TAtlasAssistantsViewTextId.SettingsEditMarks));
  Switch('compiler.mcpBuild', T(TAtlasAssistantsViewTextId.SettingsMcpBuild));
  // Debuggen durch KI-Assistenten (#1874): Rechte und Leiste.
  Switch('debug.mcp', T(TAtlasAssistantsViewTextId.SettingsDebugMcp));
  Switch('debug.mcp.sideEffects', T(TAtlasAssistantsViewTextId.SettingsDebugSideEffects));
  Switch('debug.mcp.modify', T(TAtlasAssistantsViewTextId.SettingsDebugModify));
  Switch('debug.mcp.attach', T(TAtlasAssistantsViewTextId.SettingsDebugAttach));
  Switch('debug.mcp.banner', T(TAtlasAssistantsViewTextId.SettingsDebugBanner));
  // Anzeige „KI-Assistent aktiv“ mit Pause (#1906).
  Switch('assistants.banner', T(TAtlasAssistantsViewTextId.SettingsBanner));
  // IDE-Zustand (#2050): wo der Entwickler gerade ist, samt Auswahl bis zur Grenze.
  Switch('assistants.context', T(TAtlasAssistantsViewTextId.SettingsContext));
  Switch('assistants.context.selection', T(TAtlasAssistantsViewTextId.SettingsContextSelection));
  Number('assistants.context.selectionMax',
    T(TAtlasAssistantsViewTextId.SettingsContextSelectionMax));
  // Hinweis auf veraltete Anweisungsdateien für KI-Assistenten (#2615).
  Switch('assistants.instructionsHint', T(TAtlasAssistantsViewTextId.SettingsInstructionsHint));
  // Verbundene IDE für Kommandozeilen-Assistenten (#2377).
  Switch('assistants.link', T(TAtlasAssistantsViewTextId.SettingsLink));
  Switch('assistants.link.shareSelection', T(TAtlasAssistantsViewTextId.SettingsLinkShareSelection));
  Switch('assistants.link.diffPreview', T(TAtlasAssistantsViewTextId.SettingsLinkDiffPreview));
  Key('assistants.link.mentionKey', T(TAtlasAssistantsViewTextId.SettingsLinkMentionKey));
  // Rückfragen in der IDE (#2620) und KI-Protokoll (#2049).
  Switch('assistants.questionsInIde', T(TAtlasAssistantsViewTextId.SettingsQuestions));
  Switch('assistants.log', T(TAtlasAssistantsViewTextId.SettingsLog));
  Number('assistants.log.max', T(TAtlasAssistantsViewTextId.SettingsLogMax));
end;

function TAtlasAssistantsAccessSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
