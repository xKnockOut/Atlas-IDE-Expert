/// <summary>Regelkatalog aus regelkatalog.de.json als JSON, zusammengesetzt aus den Teil-Units.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern. Die Regeln stehen in den Teil-Units Rules.Internals.Catalog.Data.De.*: eine je Gruppe, compiler nach Stufe
/// geteilt; aus find-bugs stehen die Regeln zu Besitz und Freigabe im Teil Ownership.
/// </remarks>
unit Rules.Internals.Catalog.Data.De;

interface

/// <summary>Der Katalog aus regelkatalog.de.json als JSON, Regeln nach Gruppen geordnet.</summary>
function RuleCatalogDeJson: string;

implementation

uses
  System.SysUtils,
  Rules.Internals.Catalog.Data.De.FindBugs,
  Rules.Internals.Catalog.Data.De.Ownership,
  Rules.Internals.Catalog.Data.De.Exceptions,
  Rules.Internals.Catalog.Data.De.Threads,
  Rules.Internals.Catalog.Data.De.Database,
  Rules.Internals.Catalog.Data.De.CompilerSyntax,
  Rules.Internals.Catalog.Data.De.CompilerNames,
  Rules.Internals.Catalog.Data.De.CompilerTypes,
  Rules.Internals.Catalog.Data.De.Robustness,
  Rules.Internals.Catalog.Data.De.Migration,
  Rules.Internals.Catalog.Data.De.Performance,
  Rules.Internals.Catalog.Data.De.Security,
  Rules.Internals.Catalog.Data.De.Components,
  Rules.Internals.Catalog.Data.De.Forms,
  Rules.Internals.Catalog.Data.De.Architecture,
  Rules.Internals.Catalog.Data.De.Style,
  Rules.Internals.Catalog.Data.De.Packages,
  Rules.Internals.Catalog.Data.De.Internal;

/// <summary>Zeilen mit #10 verbunden, auch nach der letzten.</summary>
function Joined(const ALines: array of string): string;
begin
  Result := string.Join(#10, ALines) + #10;
end;

function RuleCatalogDeJson: string;
begin
  Result := '{' + #10 + '  "rules": [' + #10 +
    Joined(cCatalogLinesDeFindBugs) + ',' + #10 +
    Joined(cCatalogLinesDeOwnership) + ',' + #10 +
    Joined(cCatalogLinesDeExceptions) + ',' + #10 +
    Joined(cCatalogLinesDeThreads) + ',' + #10 +
    Joined(cCatalogLinesDeDatabase) + ',' + #10 +
    Joined(cCatalogLinesDeCompilerSyntax) + ',' + #10 +
    Joined(cCatalogLinesDeCompilerNames) + ',' + #10 +
    Joined(cCatalogLinesDeCompilerTypes) + ',' + #10 +
    Joined(cCatalogLinesDeRobustness) + ',' + #10 +
    Joined(cCatalogLinesDeMigration) + ',' + #10 +
    Joined(cCatalogLinesDePerformance) + ',' + #10 +
    Joined(cCatalogLinesDeSecurity) + ',' + #10 +
    Joined(cCatalogLinesDeComponents) + ',' + #10 +
    Joined(cCatalogLinesDeForms) + ',' + #10 +
    Joined(cCatalogLinesDeArchitecture) + ',' + #10 +
    Joined(cCatalogLinesDeStyle) + ',' + #10 +
    Joined(cCatalogLinesDePackages) + ',' + #10 +
    Joined(cCatalogLinesDeInternal) +
    '  ]' + #10 + '}' + #10;
end;

end.
