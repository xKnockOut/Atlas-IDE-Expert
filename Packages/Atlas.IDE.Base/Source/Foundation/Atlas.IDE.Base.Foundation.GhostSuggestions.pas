/// <summary>Vertrag für Anbieter von Schattentext-Vorschlägen nach Enter.</summary>
/// <remarks>
/// Vertrag für Anbieter von Schattentext-Vorschlägen nach Enter (#1890): Base
/// zeigt den Vorschlag (eine Zeile grauer Text an der Schreibmarke, Tab, Strg+→,
/// Esc, Feld im Statusfeld) in Atlas.IDE.Editor.Typing.Hosting.Ghost; woher er
/// kommt, entscheidet der Anbieter. Erster Anbieter sind die gelernten
/// Vorschläge aus dem Projekt; ein späterer (etwa ein KI-Anbieter) meldet sich
/// bei TAtlasGhostProviders (Atlas.IDE.Base.Core.GhostSuggestions) mit Add an
/// und beim Stoppen mit Remove ab.
/// - Nach der Tipp-Pause fragt Base die Anbieter in der Reihenfolge der
///   Anmeldung: Prepare im Hauptthread (Puffer an den Server o. Ä.), dann die
///   gelieferte Arbeit im Hintergrund; der erste Vorschlag gewinnt.
/// - Accepted und Rejected kommen im Hauptthread, wenn der Block ganz
///   geschrieben bzw. mit Esc verworfen ist.
/// - Remove ist das Ende des Anbieters (Regel 3, #1922): Base verwirft seinen
///   sichtbaren Vorschlag und wartet, bis keine seiner Arbeiten mehr läuft;
///   danach hält Base keinen Verweis mehr auf ihn oder seine Arbeit. Ein Anbieter
///   aus einem Modul bricht vorher seine eigenen Anfragen ab.
/// Nur Interfaces und Records; außer der Arbeit alles im Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.GhostSuggestions;

interface

uses
  System.SysUtils;

type
  /// <summary>Stelle, an der nach Enter gefragt wird.</summary>
  TAtlasGhostContext = record
    FileName: string;
    /// <summary>Die neue, leere Zeile (0-basiert).</summary>
    Line: Integer;
    /// <summary>Ganzer Puffer, auch ungespeichert.</summary>
    Text: string;
    TabSize: Integer;
    InsertSpaces: Boolean;
  end;

  /// <summary>Beleg eines Vorschlags (Sprungziel aus dem Statusfeld).</summary>
  TAtlasGhostLocation = record
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
  end;

  /// <summary>Vorschlag für die leere Zeile des Kontexts.</summary>
  TAtlasGhostProposal = record
    /// <summary>Kennung beim Anbieter (für Accepted und Rejected).</summary>
    Id: string;
    /// <summary>Zeilen, die die leere Zeile ersetzen, samt Einrückung.</summary>
    Lines: TArray<string>;
    /// <summary>Schreibmarke nach dem ganzen Block (0-basiert, im Puffer danach).</summary>
    CursorLine: Integer;
    CursorCharacter: Integer;
    /// <summary>Feld im Statusfeld und sein Hinweis.</summary>
    StatusText: string;
    Hint: string;
    Locations: TArray<TAtlasGhostLocation>;
  end;

  /// <summary>Läuft im Hintergrund; False = kein Vorschlag.</summary>
  TAtlasGhostWork = reference to function(out AProposal: TAtlasGhostProposal): Boolean;

  IAtlasGhostProvider = interface
    ['{3333E76C-EC11-48A8-9EBE-E117F8F3B0A3}']
    /// <summary>Eingeschaltet (Einstellung des Anbieters)?</summary>
    function Enabled: Boolean;
    /// <summary>Bereitet die Anfrage für AContext vor; nil = kein Vorschlag.</summary>
    function Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
    /// <summary>Der Benutzer hat den Vorschlag AProposal übernommen.</summary>
    procedure Accepted(const AProposal: TAtlasGhostProposal);
    /// <summary>Der Benutzer hat den Vorschlag AProposal verworfen.</summary>
    procedure Rejected(const AProposal: TAtlasGhostProposal);
  end;

  /// <summary>Base räumt beim Abmelden von AProvider auf (Anzeige, laufende Arbeit).</summary>
  TAtlasGhostRemoving = reference to procedure(const AProvider: IAtlasGhostProvider);

implementation

end.
