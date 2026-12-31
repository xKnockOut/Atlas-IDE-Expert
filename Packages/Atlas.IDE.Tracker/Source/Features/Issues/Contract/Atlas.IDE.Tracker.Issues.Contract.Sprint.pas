/// <summary>Vertrag der Sprint-Kachel: was die Kachel vom Sprint zeigt und woher die Arbeitstage kommen.</summary>
/// <remarks>
/// Vertrag der Sprint-Kachel (#1277, #1443): TAtlasSprintView, was die Kachel
/// vom Sprint zeigt. Berechnet in Atlas.IDE.Tracker.Issues.Internals.Sprint, gezeigt über
/// Atlas.IDE.Tracker.Issues.Contract.SprintView. IAtlasTrackerWorkDays setzt um, wer die Arbeitstage kennt
/// (YouTrack).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Sprint;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Arbeitstage des Trackers (#1277); optional neben IAtlasTrackerBoards, im Hintergrund.</summary>
  IAtlasTrackerWorkDays = interface
    ['{6B1E4D27-3A8C-4F95-B7D2-1C9E5A3F8B64}']
    /// <summary>Arbeitstage 1 = Montag … 7 = Sonntag; False ohne Antwort (dann gilt Montag bis Freitag).</summary>
    function WorkDays(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ADays: TArray<Integer>): Boolean;
  end;

  /// <summary>Was die Kachel vom Sprint zeigt.</summary>
  TAtlasSprintView = record
    /// <summary>Ein Sprint mit Zeitraum ist da.</summary>
    Known: Boolean;
    /// <summary>Ein Sprint ist da, auch ohne Zeitraum (#3449: in YouTrack ohne Beginn und Ende angelegt). Ohne
    /// Zeitraum gelten nur Name und Zahlen, nicht Tage, Burndown und Vergleich.</summary>
    Present: Boolean;
    Name: string;
    Start: TDateTime;
    Finish: TDateTime;
    /// <summary>Board im Browser; '' unbekannt.</summary>
    Page: string;
    DayCount: Integer;
    /// <summary>Arbeitstage des Sprints (Datum, UTC); Tag k des Diagramms endet mit Dates[k - 1].</summary>
    Dates: TArray<TDateTime>;
    DaysLeft: Integer;
    /// <summary>Arbeitstage bis heute (Ist-Linie hat Today + 1 Punkte).</summary>
    Today: Integer;
    UsesPoints: Boolean;
    /// <summary>Anmeldename bekannt: Zahlen „meine …“ gelten.</summary>
    MineKnown: Boolean;
    MineOpen: TArray<TAtlasTrackerIssue>;
    MineDone: TArray<TAtlasTrackerIssue>;
    Total: Double;
    TeamDone: Double;
    TeamLeft: Double;
    /// <summary>Rest nach k Arbeitstagen, k = 0 … Today.</summary>
    Actual: TArray<Double>;
    /// <summary>Ideallinie, k = 0 … DayCount.</summary>
    Ideal: TArray<Double>;
    HasPrevious: Boolean;
    PreviousName: string;
    /// <summary>Rest des Vorsprints auf diesen Sprint normiert und auf Total skaliert, k = 0 … DayCount.</summary>
    Previous: TArray<Double>;
    /// <summary>Erledigt im Vorsprint am selben Sprinttag (in seiner Einheit).</summary>
    PreviousDone: Double;
    /// <summary>Erledigt in diesem Sprint bis heute (Done[Today]).</summary>
    DoneToday: Double;
    /// <summary>Velocity der letzten Sprints, ältester zuerst (höchstens drei).</summary>
    Velocity: TArray<Double>;
    VelocityNames: TArray<string>;
    /// <summary>Die Ist-Linie stammt ganz oder bis zu einem früheren Tag aus dem Bericht des Trackers; Ideal und
    /// Previous beginnen dann bei seinem ersten Wert über 0. Alle übrigen Zahlen bleiben die der Karten.</summary>
    FromReport: Boolean;
    Fetched: TDateTime;
  end;

implementation

end.
