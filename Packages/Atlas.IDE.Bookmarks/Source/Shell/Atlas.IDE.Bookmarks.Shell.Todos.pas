/// <summary>TODO-Liste des aktiven Projekts: fragt den Server im Scope des Moduls und zeigt die Einträge im
/// Ergebnisfenster.</summary>
/// <remarks>
/// TODO-Liste des aktiven Projekts (#68), aus Atlas.IDE.Bookmarks.Shell.Composition
/// gelöst: fragt den Server über TAtlasIdeHost im Scope des Moduls (seine
/// Antwort erreicht das Modul nur, solange es angemeldet ist, Regel 3) und
/// zeigt die Einträge im Ergebnisfenster. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Todos;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Alle TODOs des aktiven Projekts.</summary>
procedure AllProjectTodos(const AScope: IAtlasModuleScope);
/// <summary>Filterdialog der TODO-Liste mit dem letzten Filter; „Anzeigen“ fragt mit dem neuen Filter.</summary>
procedure FilterProjectTodos(const AScope: IAtlasModuleScope);

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Bookmarks.Todos.Hosting.List,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Window,
  Atlas.IDE.Bookmarks.Shell.Settings,
  Atlas.IDE.Bookmarks.Todos.Hosting.Dialog,
  Atlas.IDE.Bookmarks.Shell.Texts;

const
  cTodosCommand = 'atlas.server.todos';
  cTodosTimeoutMs = 120000;

var
  /// <summary>Letzter Filter der TODO-Liste (#68) in dieser Sitzung; Vorgabe für den Filterdialog.</summary>
  GTodoFilter: TAtlasTodoFilter;
  /// <summary>Vorschläge für den Filterdialog aus der letzten Liste.</summary>
  GTodoChoices: TAtlasTodoChoices;

/// <summary>Argumente für atlas.server.todos im Modus json: [uri, "json", filter].</summary>
function TodoArguments(const AProject: string; const AFilter: TAtlasTodoFilter): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspSession.PathToUri(AProject));
    mArguments.Add('json');
    mArguments.AddElement(TJSONObject.ParseJSONValue(AFilter.ToJson));
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

/// <summary>Antwort des Servers zur TODO-Liste im Ergebnisfenster zeigen (Hauptthread).</summary>
procedure ShowTodos(const AAnswer, AName, ADescribed: string; const AFilter: TAtlasTodoFilter);
var
  mEntries: TArray<TAtlasResultEntry>;
  mChoices: TAtlasTodoChoices;
begin
  if not TAtlasTodoList.Entries(AAnswer, mEntries) then
  begin
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoListFailed));
    Exit;
  end;
  // Vorschläge nur aus der ungefilterten Liste: sonst schrumpfen sie mit jedem Filter.
  if AFilter.IsEmpty and TAtlasTodoList.Choices(AAnswer, mChoices) then
  begin
    GTodoChoices := mChoices;
  end;
  if (Length(mEntries) = 0) and (ADescribed = '') then
  begin
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.TodoListEmpty, [AName]));
  end
  else if Length(mEntries) = 0 then
  begin
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.TodoListNoMatch,
      [AName, ADescribed]));
  end
  else if ADescribed = '' then
  begin
    TAtlasIdeResultsWindow.ShowEntries(TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.TodoListTitle,
      [AName, Length(mEntries)]), mEntries);
  end
  else
  begin
    TAtlasIdeResultsWindow.ShowEntries(TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.TodoListFilteredTitle,
      [AName, ADescribed, Length(mEntries)]), mEntries);
  end;
end;

/// <summary>Rückruf der TODO-Liste; eigene Routine, damit er nur seine Werte festhält.</summary>
function TodosDone(const AName, ADescribed: string; const AFilter: TAtlasTodoFilter): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      ShowTodos(AAnswer, AName, ADescribed, AFilter);
    end;
end;

/// <summary>TODO-Liste des aktiven Projekts (#68) im Ergebnisfenster: Daten vom Server (startet ihn bei Bedarf) im
/// Hintergrund mit dem Filter AFilter (Filter des Servers), nach Unit gruppiert; Doppelklick springt zum
/// Kommentar.</summary>
procedure ProjectTodos(const AScope: IAtlasModuleScope; const AFilter: TAtlasTodoFilter);
var
  mProject: IOTAProject;
  mName, mDescribed: string;
  mFilter: TAtlasTodoFilter;
begin
  // Abgeschaltet: auch über Tastenkürzel oder „Ausprobieren“ nichts tun.
  if (AScope = nil) or not TAtlasBookmarksShellSettings.Current.TodoList then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if (mProject = nil) or (mProject.FileName = '') then
  begin
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoListNoProject));
    Exit;
  end;
  mName := ChangeFileExt(ExtractFileName(mProject.FileName), '');
  mFilter := AFilter.Trimmed;
  mDescribed := mFilter.Describe;
  if TAtlasIdeHost.ActiveSession = nil then
  begin
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoListFailed));
    Exit;
  end;
  if not TAtlasIdeHost.RunCommandAsync(AScope, TAtlasFeature.Palette, cTodosCommand,
    TodoArguments(mProject.FileName, mFilter), cTodosTimeoutMs, TodosDone(mName, mDescribed, mFilter)) then
  begin
    // Ein Befehl im Hintergrund läuft schon (etwa die Werte nach einem Build): später noch einmal.
    TAtlasIdeHost.Warning(TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoListBusy));
  end;
end;

procedure AllProjectTodos(const AScope: IAtlasModuleScope);
begin
  ProjectTodos(AScope, Default(TAtlasTodoFilter));
end;

/// <summary>Filterdialog der TODO-Liste (#68) mit dem letzten Filter; „Anzeigen“ fragt mit dem neuen Filter.</summary>
procedure FilterProjectTodos(const AScope: IAtlasModuleScope);
var
  mFilter: TAtlasTodoFilter;
begin
  if not TAtlasBookmarksShellSettings.Current.TodoList then
  begin
    Exit;
  end;
  mFilter := GTodoFilter;
  if not TAtlasTodoFilterDialog.Execute(GTodoChoices, mFilter) then
  begin
    Exit;
  end;
  GTodoFilter := mFilter;
  ProjectTodos(AScope, mFilter);
end;

end.
