/// <summary>Anbieter des Abschnitts „Editor“, Anzeige, mit dem Knopf „Leiste anpassen …“.</summary>
/// <remarks>
/// Anbieter des Abschnitts „Editor“, Anzeige (#1455): Für jede Optionsseite entsteht ein TAtlasEditorViewSection,
/// dessen Knopf „Leiste anpassen …“ (#1101) den Dialog der Editorleiste öffnet. Den Dialog reicht die Composition
/// herein, damit der Abschnitt das Hosting der Leiste nicht kennt.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsProvider;

interface

uses
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasEditorViewSettings = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FCustomize: TAtlasToolbarCustomizeFunc;
  public
    /// <summary>ACustomize öffnet „Leiste anpassen …“; nil = der Knopf tut nichts.</summary>
    constructor Create(const ACustomize: TAtlasToolbarCustomizeFunc);
    /// <inheritdoc/>
    function CreateSection: IAtlasSettingsSection;
  end;

implementation

uses
  Atlas.IDE.Editor.Shell.SettingsSection.View;

{ TAtlasEditorViewSettings }

constructor TAtlasEditorViewSettings.Create(const ACustomize: TAtlasToolbarCustomizeFunc);
begin
  inherited Create;
  FCustomize := ACustomize;
end;

function TAtlasEditorViewSettings.CreateSection: IAtlasSettingsSection;
var
  mSection: TAtlasEditorViewSection;
begin
  mSection := TAtlasEditorViewSection.Create;
  Result := mSection;
  mSection.OnCustomizeToolbar := FCustomize;
end;

end.
