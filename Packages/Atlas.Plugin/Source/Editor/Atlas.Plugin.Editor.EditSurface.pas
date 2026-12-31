/// <summary>Alias der Textersetzungen (TAtlasTextEdit, TAtlasTextEdits) und Dateiname eines
/// Editorpuffers.</summary>
/// <remarks>
/// Für Bearbeitungssitzungen, die Tasten abfangen und den Puffer selbst umschreiben (Bezeichner live
/// mitziehen, mehrere Einfügemarken). Den Editorpuffer selbst beschreibt der Vertrag IAtlasEditSurface in
/// Atlas.Plugin.Editor.Contract; die IDE setzt ihn über IOTAEditView um
/// (Atlas.ToolsApi.Editor.Internals.EditSurface), die Tests über einen Text mit
/// Rückgängig-Stapel (Atlas.Tests.EditSurfaceFake).
/// Zeilen und Zeichen sind 0-basiert, Zeichen in UTF-16-Einheiten wie im LSP.
/// Nur im Hauptthread.
/// </remarks>
unit Atlas.Plugin.Editor.EditSurface;

interface

uses
  Atlas.Plugin.Editor.Contract;

type
  TAtlasTextEdit = Atlas.Plugin.Editor.Contract.TAtlasTextEdit;
  TAtlasTextEdits = Atlas.Plugin.Editor.Contract.TAtlasTextEdits;

  TAtlasEditSurfaces = record
  public
    /// <summary>Datei von ASurface; '' ohne Puffer.</summary>
    class function FileNameOf(const ASurface: IAtlasEditSurface): string; static;
  end;

implementation

{ TAtlasEditSurfaces }

class function TAtlasEditSurfaces.FileNameOf(const ASurface: IAtlasEditSurface): string;
begin
  Result := '';
  if ASurface <> nil then
  begin
    Result := ASurface.FileName;
  end;
end;

end.
