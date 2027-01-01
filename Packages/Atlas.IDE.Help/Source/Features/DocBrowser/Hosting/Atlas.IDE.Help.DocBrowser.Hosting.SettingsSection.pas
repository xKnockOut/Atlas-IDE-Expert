/// <summary>Einstellungen des Fensters „Atlas-Doku“ im Optionsdialog, Seite „Allgemein“ (#2430).</summary>
/// <remarks>help.docBrowser, help.docBrowser.linkWithEditor und help.docBrowser.visibility; steht unter der Quelle der
/// Hilfe (Atlas.IDE.Help.Topics.Hosting.SettingsSection), weil die Composition beide in dieser Reihenfolge anmeldet.
/// </remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  TAtlasDocBrowserSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'Allgemein'; // german-ok Seite (x-page)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts;

function DocText(AId: TAtlasDocBrowserTextId): string;
begin
  Result := TAtlasDocBrowserStrings.Text(AId);
end;

{ TAtlasDocBrowserSettingsSection }

procedure TAtlasDocBrowserSettingsSection.BuildRows;
begin
  Switch('help.docBrowser', DocText(TAtlasDocBrowserTextId.SettingsDocBrowser));
  Switch('help.docBrowser.linkWithEditor', DocText(TAtlasDocBrowserTextId.SettingsLinkWithEditor));
  Choice('help.docBrowser.visibility', DocText(TAtlasDocBrowserTextId.SettingsVisibility),
    [DocText(TAtlasDocBrowserTextId.VisibilityPublished), DocText(TAtlasDocBrowserTextId.VisibilityPublic),
    DocText(TAtlasDocBrowserTextId.VisibilityProtected), DocText(TAtlasDocBrowserTextId.VisibilityAll)],
    [TAtlasDocBrowserSettings.cDocVisibilityPublished, TAtlasDocBrowserSettings.cDocVisibilityPublic,
    TAtlasDocBrowserSettings.cDocVisibilityProtected, TAtlasDocBrowserSettings.cDocVisibilityAll]);
end;

function TAtlasDocBrowserSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
