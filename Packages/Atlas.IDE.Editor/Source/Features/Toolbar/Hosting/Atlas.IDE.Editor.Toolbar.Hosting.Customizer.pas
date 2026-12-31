/// <summary>Dialog „Leiste anpassen“ auf einer Belegung in der Form der Einstellungen (#1101).</summary>
/// <remarks>
/// Für den Befehl der Leiste und den Reiter „Editor“ der Optionen: Dort arbeitet er auf den Werten der Seite,
/// übernommen wird erst mit OK der Optionen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.Customizer;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasToolbarCustomizer = class
  public
    /// <summary>Dialog mit den Befehlen ACommands auf ALayout; True und ALayout geändert, wenn er mit OK geschlossen
    /// wurde.</summary>
    class function Customize(const ACommands: TArray<TAtlasToolbarCommandInfo>;
      var ALayout: TAtlasToolbarArrangement): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Hosting.Customize;

class function TAtlasToolbarCustomizer.Customize(const ACommands: TArray<TAtlasToolbarCommandInfo>;
  var ALayout: TAtlasToolbarArrangement): Boolean;
var
  mConfig: TAtlasToolbarConfig;
begin
  mConfig.Items := TAtlasToolbarItems.Parse(ALayout.Items);
  mConfig.Labels := ALayout.Labels;
  mConfig.Position := ALayout.Position;
  Result := TAtlasToolbarCustomizeDialog.Execute(ACommands, mConfig);
  if Result then
  begin
    ALayout.Items := TAtlasToolbarItems.Format(mConfig.Items);
    ALayout.Labels := mConfig.Labels;
    ALayout.Position := mConfig.Position;
  end;
end;

end.
