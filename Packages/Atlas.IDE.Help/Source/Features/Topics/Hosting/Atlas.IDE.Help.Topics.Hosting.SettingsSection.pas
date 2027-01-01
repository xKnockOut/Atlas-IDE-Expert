/// <summary>Abschnitt „Allgemein“ des Moduls Hilfe im Optionsdialog (#1886).</summary>
/// <remarks>Modulschalter help.enabled und Quelle der Hilfe (help.source: GitHub-Doku zur installierten Version oder
/// installierte HTML-Seiten). Die Einstellungen des Fensters „Atlas-Doku“ baut darunter
/// Atlas.IDE.Help.DocBrowser.Hosting.SettingsSection.</remarks>
unit Atlas.IDE.Help.Topics.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  TAtlasHelpSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'Allgemein'; // german-ok Seite (x-page)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Help.Topics.Hosting.Settings,
  Atlas.IDE.Help.Topics.Hosting.Texts;

{ TAtlasHelpSettingsSection }

procedure TAtlasHelpSettingsSection.BuildRows;
begin
  ModuleSwitch('help.enabled');
  Choice('help.source', TAtlasHelpSourceStrings.Text(TAtlasHelpSourceTextId.Source),
    [TAtlasHelpSourceStrings.Text(TAtlasHelpSourceTextId.Online),
    TAtlasHelpSourceStrings.Text(TAtlasHelpSourceTextId.Local)],
    [TAtlasHelpSettings.cHelpSourceOnline, TAtlasHelpSettings.cHelpSourceLocal]);
end;

function TAtlasHelpSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
