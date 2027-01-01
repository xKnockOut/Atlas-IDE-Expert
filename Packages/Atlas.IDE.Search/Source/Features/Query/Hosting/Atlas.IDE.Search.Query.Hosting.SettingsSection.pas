/// <summary>Abschnitt „Code-Abfragen“ (#1351) des Moduls Suche auf der Seite „Allgemein“ im Optionsdialog.</summary>
/// <remarks>Ein Schalter für Fenster, Befehl und Menüeintrag.</remarks>
unit Atlas.IDE.Search.Query.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt „Code-Abfragen“ (#1351) des Moduls Suche auf der Seite „Allgemein“ im Optionsdialog.</summary>
  TAtlasQuerySettingsSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Search.Query.Hosting.Texts;

{ TAtlasQuerySettingsSection }

procedure TAtlasQuerySettingsSection.BuildRows;
begin
  // Fenster „Atlas-Abfrage“, Befehl und Menüeintrag; Unterpunkt über x-node.
  Switch('query.enabled', TAtlasQueryStrings.Text(TAtlasQueryTextId.SettingsQuery));
end;

function TAtlasQuerySettingsSection.AreaId: string;
begin
  Result := 'Allgemein';
end;

end.
