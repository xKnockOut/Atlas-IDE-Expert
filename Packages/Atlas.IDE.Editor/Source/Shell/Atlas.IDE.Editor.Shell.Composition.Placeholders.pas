/// <summary>Platzhalter-Modus der Vervollständigung für eingesetzten Text anderer Features.</summary>
/// <remarks>Schnellbefehle (#88) und „Überladung anlegen“ (#674) kennen die Vervollständigung nicht; die Shell
/// verbindet sie.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Placeholders;

interface

uses
  Atlas.Plugin.Completion.Contract;

/// <summary>Platzhalter-Modus in der Datei AFileName: Tab springt durch die Stellen, wie bei Code-Vorlagen.</summary>
procedure StartSnippetPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
/// <summary>Wie StartSnippetPlaceholders, aber nur, wenn die aktive Ansicht die Datei AFileName zeigt.</summary>
procedure StartPlaceholdersInView(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);

implementation

uses
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Session.Sources;

procedure StartSnippetPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mEditing: IAtlasSnippetEditing;
begin
  mEditing := TAtlasCodeInsightSources.SnippetEditing;
  if mEditing <> nil then
  begin
    mEditing.StartPlaceholders(AFileName, ABefore, AOffset, AExpansion);
  end;
end;

procedure StartPlaceholdersInView(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if TAtlasEditorBuffer.Shows(mView, AFileName) then
  begin
    StartSnippetPlaceholders(mView.Buffer.FileName, ABefore, AOffset, AExpansion);
  end;
end;

end.
