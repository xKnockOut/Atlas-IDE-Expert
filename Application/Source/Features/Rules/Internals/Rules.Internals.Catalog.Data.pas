/// <summary>Eingebetteter Regelkatalog: Grundkatalog und Übersetzungen als JSON.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog*.json.
/// Nicht von Hand ändern. Je Sprache eine Unit Rules.Internals.Catalog.Data.* (etwa Rules.Internals.Catalog.Data.De),
/// die Regeln je Gruppe in deren Teil-Units.
/// </remarks>
unit Rules.Internals.Catalog.Data;

interface

/// <summary>Englischer Grundkatalog als JSON.</summary>
function RuleCatalogBaseJson: string;
/// <summary>Übersetzung als JSON, '' für unbekannte Sprachen.</summary>
function RuleCatalogOverlayJson(const ALanguage: string): string;

implementation

uses
  System.SysUtils,
  Rules.Internals.Catalog.Data.En,
  Rules.Internals.Catalog.Data.De;

function RuleCatalogBaseJson: string;
begin
  Result := RuleCatalogEnJson;
end;

function RuleCatalogOverlayJson(const ALanguage: string): string;
begin
  if SameText(ALanguage, 'de') then
  begin
    Exit(RuleCatalogDeJson);
  end;
  Result := '';
end;

end.
