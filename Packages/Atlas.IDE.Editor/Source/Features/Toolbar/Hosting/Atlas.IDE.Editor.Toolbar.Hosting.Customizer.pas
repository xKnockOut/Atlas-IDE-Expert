/// <summary>Dialog „Leiste anpassen“ für den Reiter „Editor“: arbeitet auf den Werten der Optionsseite.</summary>
/// <remarks>
/// Dialog „Leiste anpassen“ der Atlas-Editorleiste (TAtlasIdeEditorToolbar) für den Reiter „Editor“ des Moduls
/// (#1101): arbeitet auf den Werten der Optionsseite, übernommen wird erst mit OK der Optionen. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.Customizer;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasToolbarCustomizer = class
  public
    /// <summary>Dialog auf ALayout; True und ALayout geändert, wenn er mit OK geschlossen wurde.</summary>
    class function Customize(var ALayout: TAtlasToolbarArrangement): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Hosting.Customize,
  Atlas.IDE.Editor.Toolbar.Hosting.Service;

class function TAtlasToolbarCustomizer.Customize(var ALayout: TAtlasToolbarArrangement): Boolean;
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
