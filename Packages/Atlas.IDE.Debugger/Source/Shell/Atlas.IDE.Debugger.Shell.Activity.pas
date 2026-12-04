unit Atlas.IDE.Debugger.Shell.Activity;

// Modul Debugger, Teil der Komposition: das Fenster „Variablen“ (#853) als Eintrag „Ausführen und Debuggen“ der
// Aktivitätsleisten (#3055). Atlas.IDE.Debugger.Shell.Composition meldet ihn über den Scope des Moduls an.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Fenster „Variablen“ als Eintrag „Ausführen und Debuggen“ der Aktivitätsleisten über AScope anmelden.
/// </summary>
procedure ProvideVariablesActivity(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow;

procedure ProvideVariablesActivity(const AScope: IAtlasModuleScope);
const
  cId = 'atlas.debug';
  /// <summary>Codepunkt „Käfer“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $EBE8;
  /// <summary>Linke Leiste vor Tests und „Atlas-Prüfung“.</summary>
  cOrder = 50;
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ActivityDebug), cGlyph, TAtlasActivitySide.Left, cOrder);
  mParts.IsShown := TAtlasIdeDebugVariablesWindow.Visible;
  mParts.Show := TAtlasIdeDebugVariables.ShowWindow;
  mParts.Hide := TAtlasIdeDebugVariablesWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugVariablesWindow.DockTo;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
