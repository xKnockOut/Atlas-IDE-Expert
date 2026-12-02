unit Atlas.IDE.Editor.Toolbar.Hosting.Customizer;

// Dialog „Leiste anpassen“ der Atlas-Editorleiste (TAtlasIdeEditorToolbar) als IAtlasToolbarCustomizer für die
// Optionsseite (#1101, #2935). TAtlasToolbarComposition.NewCustomizer reicht ihn der Composition des
// Moduls, die ihn mit den Editorleisten an- und abmeldet. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.EditorToolbar;

type
  TAtlasToolbarCustomizerAdapter = class(TInterfacedObject, IAtlasToolbarCustomizer)
  public
    function Customize(var ALayout: TAtlasToolbarLayout): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Hosting.Customize,
  Atlas.IDE.Editor.Toolbar.Hosting.Service;

function TAtlasToolbarCustomizerAdapter.Customize(var ALayout: TAtlasToolbarLayout): Boolean;
var
  mConfig: TAtlasToolbarConfig;
begin
  mConfig.Items := TAtlasToolbarItems.Parse(ALayout.Items);
  mConfig.Labels := ALayout.Labels;
  mConfig.Position := ALayout.Position;
  Result := TAtlasToolbarCustomizeDialog.Execute(TAtlasIdeEditorToolbar.CommandInfos, mConfig);
  if Result then
  begin
    ALayout.Items := TAtlasToolbarItems.Format(mConfig.Items);
    ALayout.Labels := mConfig.Labels;
    ALayout.Position := mConfig.Position;
  end;
end;

end.
