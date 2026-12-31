/// <summary>Abschnitt „Editor“, Anzeige, mit dem Knopf „Leiste anpassen …“ für jede Optionsseite.</summary>
/// <remarks>
/// Abschnitt „Editor“, Anzeige (#1455): Für jede Optionsseite entsteht ein TAtlasEditorViewSection, dessen Knopf
/// „Leiste anpassen …“ (#1101) den Dialog der Editorleiste öffnet. Den Dialog reicht die Composition herein, damit der
/// Abschnitt das Hosting der Leiste nicht kennt; sie meldet das Ergebnis über TAtlasSettingsSectionSource an.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsProvider;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasEditorViewSettings = class
  public
    /// <summary>Legt je Aufruf einen neuen Abschnitt an; ACustomize öffnet „Leiste anpassen …“, nil = der Knopf tut
    /// nichts.</summary>
    class function Sections(const ACustomize: TAtlasToolbarCustomizeFunc): TFunc<IAtlasSettingsSection>; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Shell.SettingsSection.View;

{ TAtlasEditorViewSettings }

class function TAtlasEditorViewSettings.Sections(const ACustomize: TAtlasToolbarCustomizeFunc):
  TFunc<IAtlasSettingsSection>;
var
  mCustomize: TAtlasToolbarCustomizeFunc;
begin
  mCustomize := ACustomize;
  Result :=
    function: IAtlasSettingsSection
    var
      mSection: TAtlasEditorViewSection;
    begin
      mSection := TAtlasEditorViewSection.Create;
      Result := mSection;
      mSection.OnCustomizeToolbar := mCustomize;
    end;
end;

end.
