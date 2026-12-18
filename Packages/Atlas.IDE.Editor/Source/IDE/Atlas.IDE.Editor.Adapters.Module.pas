/// <summary>Modulklasse des Editors: erfüllt IAtlasModule und startet bzw. stoppt die Editor-Funktionen.</summary>
/// <remarks>
/// Modulklasse des Editors (#2929): erfüllt IAtlasModule. Die Beiträge (Vervollständigung, Parameter-Hints, Hover,
/// Editorleiste, Bearbeitungshilfen, Zeichnungen, Tasten und Menüs) stellt die Composition
/// (Atlas.IDE.Editor.Shell.Composition) über den Scope des Moduls bereit; ihre Teile startet Base über seine
/// Feature-Tabelle nach Stufe und Einstellung. Das Modul hat keinen Modulschalter: Die Editor-Funktionen liefen vor
/// dem Umzug immer mit und haben jede ihre eigene Einstellung.</remarks>
unit Atlas.IDE.Editor.Adapters.Module;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasEditorModule = class(TInterfacedObject, IAtlasModule)
  public const
    cModuleId = 'atlas.editor';
  private
    FActive: Boolean;
  public
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasEditorModule }

function TAtlasEditorModule.Info: TAtlasModuleInfo;
begin
  // Auf jeder Stufe: Welche Teile im abgesicherten Start laufen, entscheidet jedes Teil selbst.
  Result := TAtlasModuleHost.Info(cModuleId, 'Editor', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Minimal, '');
end;

procedure TAtlasEditorModule.Start;
begin
  FActive := True;
end;

procedure TAtlasEditorModule.Stop;
begin
  FActive := False;
end;

function TAtlasEditorModule.IsActive: Boolean;
begin
  Result := FActive;
end;

end.
