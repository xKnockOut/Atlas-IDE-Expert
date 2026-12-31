/// <summary>Vertrag der Sprint-Kachel zwischen IDE und Oberfläche: was sie zeigt und was sie auslöst.</summary>
/// <remarks>
/// Vertrag der Sprint-Kachel zwischen IDE und Oberfläche (#1277, #1443): was die
/// Kachel zeigt (TAtlasSprintTile) und was sie auslöst (IAtlasSprintSource). Die
/// Quelle setzt Atlas.IDE.Tracker.Issues.Internals.SprintTile um, gezeichnet wird in
/// Atlas.IDE.Tracker.Issues.Hosting.SprintTile.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SprintView;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.Plugin.Calls.Contract;

type
{$SCOPEDENUMS ON}
  TAtlasSprintTileStatus = (NoProject, NoTracker, NoBoard, NoSprint, Loading, Failed, Ready);
{$SCOPEDENUMS OFF}

  /// <summary>Was die Kachel zeigt.</summary>
  TAtlasSprintTile = record
    Status: TAtlasSprintTileStatus;
    Sprint: TAtlasSprintView;
    /// <summary>Der Stand ist alt (ohne Netz bzw. Fehler); Error nennt den Grund.</summary>
    Stale: Boolean;
    Error: TAtlasCiFetchError;
    /// <summary>Grund zu Error als Text für die Kachel („keine Antwort in 15 s“ …).</summary>
    ErrorText: string;
    Loading: Boolean;
    /// <summary>issues.sprint.burndown bzw. issues.sprint.compare.</summary>
    Burndown: Boolean;
    Compare: Boolean;
    /// <summary>„zuordnen …“ möglich (#1261).</summary>
    CanAssign: Boolean;
  end;

  IAtlasSprintSource = interface(IAtlasShownSource)
    /// <summary>Was die Kachel jetzt zeigt.</summary>
    ['{2F7C9B14-6E3A-4D58-8B1F-0A4C7E2D9561}']
    function View: TAtlasSprintTile;
    // Shown (IAtlasShownSource): Der Bereich wird gezeigt: bei Bedarf den Sprint im Hintergrund laden.
    /// <summary>Fenster „Atlas-Board“ (#1272).</summary>
    procedure OpenBoard;
    /// <summary>Board des Sprints im Browser öffnen.</summary>
    procedure BrowseBoard;
    /// <summary>„Meine Issues“ auf die eigenen offenen (ADone = False) bzw. erledigten Issues des Sprints
    /// filtern.</summary>
    procedure FilterIssues(ADone: Boolean);
    /// <summary>Dem Projekt einen Tracker zuordnen.</summary>
    procedure AssignProject;
  end;

implementation

end.
