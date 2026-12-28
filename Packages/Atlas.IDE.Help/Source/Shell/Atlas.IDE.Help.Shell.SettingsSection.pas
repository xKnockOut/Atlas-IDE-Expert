/// <summary>Abschnitt „Allgemein“ des Moduls Hilfe im Optionsdialog.</summary>
/// <remarks>
/// Abschnitt „Allgemein“ des Moduls Hilfe im Optionsdialog (#1886): Modulschalter help.enabled und Quelle
/// der Hilfe (help.source: GitHub-Doku zur installierten Version oder installierte HTML-Seiten), dazu das Fenster
/// „Atlas-Doku“ (#2430: help.docBrowser, help.docBrowser.linkWithEditor, help.docBrowser.visibility).</remarks>
unit Atlas.IDE.Help.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasHelpSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.help';
    cAreaId = 'Allgemein'; // german-ok Seite (x-page)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Help.Shell.Settings,
  Atlas.IDE.Help.Topics.Texts,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts;

function DocText(AId: TAtlasDocBrowserTextId): string;
begin
  Result := TAtlasDocBrowserStrings.Text(AId);
end;

{ TAtlasHelpSettingsSection }

procedure TAtlasHelpSettingsSection.BuildRows;
begin
  ModuleSwitch('help.enabled');
  Choice('help.source', TAtlasHelpStrings.Text(TAtlasHelpTextId.SettingsHelpSource),
    [TAtlasHelpStrings.Text(TAtlasHelpTextId.SettingsHelpOnline),
    TAtlasHelpStrings.Text(TAtlasHelpTextId.SettingsHelpLocal)],
    [TAtlasHelpShellSettings.cHelpSourceOnline, TAtlasHelpShellSettings.cHelpSourceLocal]);
  // Fenster „Atlas-Doku“ (#2430); Reihenfolge wie die Werte von help.docBrowser.visibility.
  Switch('help.docBrowser', DocText(TAtlasDocBrowserTextId.SettingsDocBrowser));
  Switch('help.docBrowser.linkWithEditor', DocText(TAtlasDocBrowserTextId.SettingsLinkWithEditor));
  Choice('help.docBrowser.visibility', DocText(TAtlasDocBrowserTextId.SettingsVisibility),
    [DocText(TAtlasDocBrowserTextId.VisibilityPublished), DocText(TAtlasDocBrowserTextId.VisibilityPublic),
    DocText(TAtlasDocBrowserTextId.VisibilityProtected), DocText(TAtlasDocBrowserTextId.VisibilityAll)],
    ['published', 'public', 'protected', 'all']);
end;

function TAtlasHelpSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasHelpSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
