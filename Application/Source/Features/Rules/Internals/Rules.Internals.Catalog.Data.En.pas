/// <summary>Regelkatalog aus regelkatalog.json als JSON, zusammengesetzt aus den Teil-Units.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern. Die Regeln stehen in den Teil-Units Rules.Internals.Catalog.Data.En.*: eine je Gruppe, compiler nach Stufe
/// geteilt; aus find-bugs stehen die Regeln zu Besitz und Freigabe im Teil Ownership.
/// </remarks>
unit Rules.Internals.Catalog.Data.En;

interface

/// <summary>Der Katalog aus regelkatalog.json als JSON, Regeln nach Gruppen geordnet.</summary>
function RuleCatalogEnJson: string;

implementation

uses
  System.SysUtils,
  Rules.Internals.Catalog.Data.En.FindBugs,
  Rules.Internals.Catalog.Data.En.Ownership,
  Rules.Internals.Catalog.Data.En.Exceptions,
  Rules.Internals.Catalog.Data.En.Threads,
  Rules.Internals.Catalog.Data.En.Database,
  Rules.Internals.Catalog.Data.En.CompilerSyntax,
  Rules.Internals.Catalog.Data.En.CompilerNames,
  Rules.Internals.Catalog.Data.En.CompilerTypes,
  Rules.Internals.Catalog.Data.En.Robustness,
  Rules.Internals.Catalog.Data.En.Migration,
  Rules.Internals.Catalog.Data.En.Performance,
  Rules.Internals.Catalog.Data.En.Security,
  Rules.Internals.Catalog.Data.En.Components,
  Rules.Internals.Catalog.Data.En.Forms,
  Rules.Internals.Catalog.Data.En.Architecture,
  Rules.Internals.Catalog.Data.En.Style,
  Rules.Internals.Catalog.Data.En.Packages,
  Rules.Internals.Catalog.Data.En.Internal;

/// <summary>Zeilen mit #10 verbunden, auch nach der letzten.</summary>
function Joined(const ALines: array of string): string;
begin
  Result := string.Join(#10, ALines) + #10;
end;

function RuleCatalogEnJson: string;
begin
  Result := '{' + #10 + '  "rules": [' + #10 +
    Joined(cCatalogLinesEnFindBugs) + ',' + #10 +
    Joined(cCatalogLinesEnOwnership) + ',' + #10 +
    Joined(cCatalogLinesEnExceptions) + ',' + #10 +
    Joined(cCatalogLinesEnThreads) + ',' + #10 +
    Joined(cCatalogLinesEnDatabase) + ',' + #10 +
    Joined(cCatalogLinesEnCompilerSyntax) + ',' + #10 +
    Joined(cCatalogLinesEnCompilerNames) + ',' + #10 +
    Joined(cCatalogLinesEnCompilerTypes) + ',' + #10 +
    Joined(cCatalogLinesEnRobustness) + ',' + #10 +
    Joined(cCatalogLinesEnMigration) + ',' + #10 +
    Joined(cCatalogLinesEnPerformance) + ',' + #10 +
    Joined(cCatalogLinesEnSecurity) + ',' + #10 +
    Joined(cCatalogLinesEnComponents) + ',' + #10 +
    Joined(cCatalogLinesEnForms) + ',' + #10 +
    Joined(cCatalogLinesEnArchitecture) + ',' + #10 +
    Joined(cCatalogLinesEnStyle) + ',' + #10 +
    Joined(cCatalogLinesEnPackages) + ',' + #10 +
    Joined(cCatalogLinesEnInternal) +
    '  ]' + #10 + '}' + #10;
end;

end.
