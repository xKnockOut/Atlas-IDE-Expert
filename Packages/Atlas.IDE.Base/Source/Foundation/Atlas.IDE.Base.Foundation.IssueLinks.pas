/// <summary>Vertrag zwischen Modulen: Adresse eines Issues im Tracker des aktuellen Projekts.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#1123, Modulregeln 6 und 9): Links "issue:312" in Begründungen der Doku. Der Tracker
/// stellt über seinen Scope IAtlasIssueLinks bereit; Hover, Vervollständigung und Hilfe fragen über
/// Atlas.IDE.Base.Core.IssueLinks. Fehlt der Tracker, bleiben die Links Text. Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.IssueLinks;

interface

type
  /// <summary>Stellt der Tracker bereit: Adressen von Issues.</summary>
  IAtlasIssueLinks = interface
    ['{5B0C1E7D-93A4-4C62-8F1B-2E6D7A40C9B5}']
    /// <summary>Adresse des Issues AKey ("312") im Tracker des aktuellen Projekts; '' ohne Tracker. Ohne Netz.
    /// </summary>
    function Url(const AKey: string): string;
  end;

implementation

end.
