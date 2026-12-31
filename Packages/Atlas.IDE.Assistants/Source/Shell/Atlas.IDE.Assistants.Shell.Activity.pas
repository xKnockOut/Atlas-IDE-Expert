/// <summary>Das Fenster „Atlas-KI-Protokoll“ als Eintrag „Assistent“ der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Assistants, Teil der Komposition: das Fenster „Atlas-KI-Protokoll“ als Eintrag „Assistent“ der
/// Aktivitätsleisten (#3055), rechts. Atlas.IDE.Assistants.Shell.Composition meldet ihn über den Scope des Moduls
/// an.</remarks>
unit Atlas.IDE.Assistants.Shell.Activity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.ActivityItem;

/// <summary>Eintrag „Assistent“ über AScope anmelden; AShowLog zeigt das Protokoll (meldet ohne Protokoll, dass es
/// aus ist), AWindow: Zustand, Ausblenden und Andocken des Fensters.</summary>
procedure ProvideAssistantActivity(const AScope: IAtlasModuleScope; const AShowLog: TProc;
  const AWindow: TAtlasActivityItemParts);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Assistants.Shell.Texts;

procedure ProvideAssistantActivity(const AScope: IAtlasModuleScope; const AShowLog: TProc;
  const AWindow: TAtlasActivityItemParts);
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
  mParts := AWindow;
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.ActivityAssistant), cGlyph,
    TAtlasActivitySide.Right, cOrder);
  mParts.Show := AShowLog;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
