/// <summary>Der Editorpuffer für Bearbeitungssitzungen, die Tasten abfangen und den Puffer selbst
/// umschreiben.</summary>
/// <remarks>
/// Der Editorpuffer, wie ihn eine Bearbeitungssitzung braucht, die Tasten
/// abfängt und den Puffer selbst umschreibt (Bezeichner live mitziehen,
/// mehrere Einfügemarken): Datei, Text, Cursor und Markierung, Schreiben als
/// ein Rückgängig-Schritt, Rückgängig und Wiederholen. Der Vertrag (IAtlasEditSurface) steht in
/// Atlas.Plugin.Editor.Contract; die IDE setzt ihn über IOTAEditView um
/// (Atlas.IDE.Base.Adapters.EditSurface), die Tests über einen Text mit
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
