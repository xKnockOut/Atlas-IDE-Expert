/// <summary>Das Fenster „Atlas-KI-Protokoll“ als Eintrag „Assistent“ der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Assistants, Teil der Komposition: das Fenster „Atlas-KI-Protokoll“ als Eintrag „Assistent“ der
/// Aktivitätsleisten (#3055), rechts. Atlas.IDE.Assistants.Shell.Composition meldet ihn über den Scope des Moduls
/// an.</remarks>
unit Atlas.IDE.Assistants.Shell.Activity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Eintrag „Assistent“ über AScope anmelden; AShowLog zeigt das Protokoll (meldet ohne Protokoll, dass es
/// aus ist).</summary>
procedure ProvideAssistantActivity(const AScope: IAtlasModuleScope; const AShowLog: TProc);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Assistants.Access.Hosting.LogWindow,
  Atlas.IDE.Assistants.Shell.Texts;

procedure ProvideAssistantActivity(const AScope: IAtlasModuleScope; const AShowLog: TProc);
const
  cId = 'atlas.assistant';
  /// <summary>Codepunkt „Roboter“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E99A;
  /// <summary>Rechte Leiste unter „Issues“.</summary>
  cOrder = 40;
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.ActivityAssistant), cGlyph,
    TAtlasActivitySide.Right, cOrder);
  mParts.IsShown := TAtlasIdeAssistantsLogWindow.Visible;
  mParts.Show := AShowLog;
  mParts.Hide := TAtlasIdeAssistantsLogWindow.Hide;
  mParts.DockTo := TAtlasIdeAssistantsLogWindow.DockTo;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
