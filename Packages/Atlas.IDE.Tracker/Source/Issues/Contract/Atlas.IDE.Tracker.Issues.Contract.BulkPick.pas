/// <summary>Vertrag der Auswahl in „Meine Issues“ für einen Befehl auf mehrere Issues (#3804).</summary>
/// <remarks>
/// Die Kachel merkt sich, was ausgewählt ist; zu welchem Tracker eine Zeile
/// gehört, alle Treffer der Abfrage und den Dialog liefert die Quelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.BulkPick;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

const
  /// <summary>So viele Treffer holt „Alle Treffer“ höchstens; mehr liefert GitHub nicht auf einmal.</summary>
  cAtlasPickMaxHits = 100;

type
  /// <summary>Eine gezeigte Zeile, wie die Auswahl sie sieht.</summary>
  TAtlasPickRow = record
    /// <summary>Zeilen mit gleichem Wert nimmt der Tracker in einem Befehl; '' = hier geht kein Befehl.</summary>
    Place: string;
    /// <summary>Projekt der Zeile, wie es IAtlasIssuesBulk erwartet.</summary>
    Project: string;
    /// <summary>Kennung und Titel.</summary>
    Issue: TAtlasBulkIssue;
    /// <summary>Zeile AKey mit dem Titel ATitle aus AProject beim Tracker APlace.</summary>
    class function Create(const APlace, AProject, AKey, ATitle: string): TAtlasPickRow; static;
  end;

  /// <summary>Nimmt alle Treffer entgegen, höchstens cAtlasPickMaxHits. Ging es nicht, ist AIssues leer und AProblem
  /// nennt den Grund.</summary>
  TAtlasPickHitsProc = reference to procedure(const AIssues: TArray<TAtlasBulkIssue>; const AProblem: string);

  /// <summary>Was die Auswahl von der Quelle braucht; aufrufen nur im Hauptthread.</summary>
  IAtlasIssuesBulk = interface
    ['{3A7F60D2-E815-4C9B-B2A6-5F0C91D7E384}']
    /// <summary>Auswählen anbieten (issues.bulkCommands)?</summary>
    function Offered: Boolean;
    /// <summary>Je Zeile von AView ihr Tracker und Projekt.</summary>
    function Rows(const AView: TAtlasIssuesView): TArray<TAtlasPickRow>;
    /// <summary>Holt im Hintergrund die Kennungen aller Treffer der gewählten Abfrage von AProject. APlace ist der
    /// Tracker der Zeilen (TAtlasPickRow.Place); gehört AProject inzwischen zu einem anderen, kommt nur der Grund.
    /// ADone kommt im Hauptthread, aber nicht mehr, wenn das Modul vorher geht.</summary>
    procedure AllHits(const AProject, APlace: string; const ADone: TAtlasPickHitsProc);
    /// <summary>Zeigt den Dialog für AIssues aus AProject modal; ASource nennt die Abfrage. Hat er etwas geändert,
    /// fragt die Kachel danach neu. APlace ist der Tracker, bei dem AIssues ausgewählt wurden: Gehört AProject
    /// inzwischen zu einem anderen, geht kein Dialog auf, nichts bleibt ausgewählt, und Summary nennt den
    /// Grund.</summary>
    function Apply(const AProject, APlace, ASource: string; const AIssues: TArray<TAtlasBulkIssue>):
      TAtlasBulkResult;
  end;

implementation

{ TAtlasPickRow }

class function TAtlasPickRow.Create(const APlace, AProject, AKey, ATitle: string): TAtlasPickRow;
begin
  Result.Place := APlace;
  Result.Project := AProject;
  Result.Issue := TAtlasBulkIssue.Create(AKey, ATitle);
end;

end.
