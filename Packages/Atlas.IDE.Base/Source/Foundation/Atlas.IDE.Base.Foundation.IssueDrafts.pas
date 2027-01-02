/// <summary>Vertrag zwischen Modulen: Fehler-Issue aus einer Exception, einem Absturz- oder einem
/// Leckbericht.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#2643, Modulregeln 6 und 9): Der Debugger kennt den Fehler (Exception-Halt, Absturz- oder
/// Leckbericht), der Tracker den Weg zum Issue. Der Tracker stellt über seinen Scope IAtlasIssueDrafts bereit und
/// öffnet den Dialog „Issue anlegen“ vorbelegt; wer einen Eintrag „Issue anlegen …“ zeigt, tut das nur, solange ein
/// Anbieter angemeldet ist (Änderungsmeldung der Registry). Fehlt der Anbieter, gibt es den Eintrag nicht. Nur
/// Interfaces, kein Code; die Records stehen in Atlas.Plugin.IssueDrafts.Contract. Alle Aufrufe im Hauptthread der
/// IDE.</remarks>
unit Atlas.IDE.Base.Foundation.IssueDrafts;

interface

uses
  Atlas.Plugin.IssueDrafts.Contract;

type
  /// <summary>Stellt der Tracker bereit: Fehler-Issue vorbelegen.</summary>
  IAtlasIssueDrafts = interface
    ['{3D1C7F58-92AE-4B06-8E47-C5A0B1F6D239}']
    /// <summary>Bietet der Tracker das Anlegen gerade an (issues.create und issues.create.fromCrash)?</summary>
    function Enabled: Boolean;
    /// <summary>Dialog „Issue anlegen“ mit einem Entwurf zu ASource öffnen; angelegt wird nur mit „Anlegen“, die
    /// Suche nach ähnlichen Issues sendet vorher Begriffe an den Tracker. Ohne Enabled wirkungslos.</summary>
    procedure OpenBugDraft(const ASource: TAtlasIssueDraftSource);
  end;

implementation

end.
