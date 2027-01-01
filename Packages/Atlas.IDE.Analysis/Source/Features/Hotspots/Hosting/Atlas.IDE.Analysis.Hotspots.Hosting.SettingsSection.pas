/// <summary>Hotspots (#1354) auf der Seite „Allgemein“ im Optionsdialog, Unterpunkt „Hotspots“ (x-node).</summary>
unit Atlas.IDE.Analysis.Hotspots.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Hotspots (#1354) auf der Seite „Allgemein“ im Optionsdialog, Unterpunkt „Hotspots“ (x-node).</summary>
  TAtlasHotspotsSettingsSection = class(TAtlasOptionsSection)
  public const
    /// <summary>Seite im Optionsdialog.</summary>
    cAreaId = 'Allgemein'; // german-ok Seite (x-page)
  protected
    /// <inheritdoc/>
    procedure BuildRows; override;
  public
    /// <inheritdoc/>
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts;

{ TAtlasHotspotsSettingsSection }

procedure TAtlasHotspotsSettingsSection.BuildRows;
begin
  Switch('hotspots.enabled', TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.SettingsHotspots));
  Number('hotspots.months', TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.SettingsHotspotsMonths));
  Number('hotspots.coupling.minCommits',
    TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.SettingsHotspotsMinCommits));
end;

function TAtlasHotspotsSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
