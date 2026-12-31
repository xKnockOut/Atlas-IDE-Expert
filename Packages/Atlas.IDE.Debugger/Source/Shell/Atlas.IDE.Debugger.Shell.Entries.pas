/// <summary>Modul Debugger, gemeinsame Bausteine der Komposition: Menüeinträge und Bedingungen der Teile.</summary>
/// <remarks>
/// Was mehrere Teile der Komposition brauchen (Atlas.IDE.Debugger.Shell.Breakpoints, .CallStack, .Commands,
/// .Composition, .Profiler, .Run, .Session und .Values): Einträge im Menü und im Kontextmenü des Editors, die Bedingung
/// „läuft eine Debug-Sitzung“ und die Stufe des abgesicherten Starts, ab der ein Teil läuft.</remarks>
unit Atlas.IDE.Debugger.Shell.Entries;

interface

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Startet ein Teil bei ALevel? Im minimalen Start nicht.</summary>
function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
/// <summary>Eintrag für ACommandId an der Stelle APlace, ohne Bedingung.</summary>
function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
/// <summary>Läuft eine Debug-Sitzung?</summary>
function WhileDebugging(const AContext: TAtlasMenuContext): Boolean;
/// <summary>Eintrag im Untermenü „Debuggen“ von Atlas im Kontextmenü des Editors; AWhen nil = immer.</summary>
function ContextEntry(const ACommandId: string; const AWhen: TAtlasMenuWhen): TAtlasMenuEntry;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts;

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

function WhileDebugging(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.Debugging;
end;

function ContextEntry(const ACommandId: string; const AWhen: TAtlasMenuWhen): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.EditorContext);
  Result.Section := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEditorMenuGroup);
  Result.Group := 'debug';
  Result.When := AWhen;
end;

end.
