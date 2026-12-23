/// <summary>Typen der Issue-Vorschau: Verlauf, Abzeichen, Zeitabstand, Behebung, Ladeschritt und verknüpfte
/// Issues.</summary>
/// <remarks>
/// Typen der Issue-Vorschau (#1264), die Fenster und Ablauf teilen: Verlaufseintrag, Abzeichen,
/// Zeitabstand, angebotene Behebung eines Fehlers, Ladeschritt und Öffnen eines verknüpften Issues.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Preview;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
  TAtlasIssueHistoryEntry = record
    Target: TAtlasTrackerTarget;
    Key: string;
    /// <summary>Eintrag für das Issue AKey beim Tracker ATarget; Kennung ohne Leerraum am Rand.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const AKey: string): TAtlasIssueHistoryEntry; static;
    /// <summary>Zeigt AOther auf dasselbe Issue (Server, Projekt und Kennung ohne Groß- und Kleinschreibung)?</summary>
    function SameAs(const AOther: TAtlasIssueHistoryEntry): Boolean;
  end;

{$SCOPEDENUMS ON}
  TAtlasIssueBadgeKind = (State, Priority, Kind, Assignee, Sprint, LabelName, Created, Updated);
  TAtlasIssueAgeUnit = (JustNow, Minutes, Hours, Days, Months, Years);
  /// <summary>Was das Fenster bei einem Fehler anbietet.</summary>
  TAtlasIssueFix = (None, EnterToken, Settings, Browser, Retry);
  /// <summary>Ergebnis eines Ladens: ein weiterer Wunsch wartet (der zählt), veraltet (ein neuerer läuft),
  /// zeigen bzw. Fehler zeigen.</summary>
  TAtlasIssueLoadStep = (Pending, Outdated, Show, Fail);
  /// <summary>Verknüpftes Issue oder Link im Text öffnen: in der Vorschau, seine Seite, Seite aus der eingetragenen
  /// Adresse, gar nicht.</summary>
  TAtlasIssueLinkOpen = (Preview, Page, IssuePage, None);
{$SCOPEDENUMS OFF}

  TAtlasIssueBadge = record
    Kind: TAtlasIssueBadgeKind;
    Text: string;
    /// <summary>Created, Updated: Zeitpunkt (UTC).</summary>
    Time: TDateTime;
  end;

  TAtlasIssueAge = record
    UnitKind: TAtlasIssueAgeUnit;
    Count: Integer;
  end;

implementation

{ TAtlasIssueHistoryEntry }

class function TAtlasIssueHistoryEntry.Create(const ATarget: TAtlasTrackerTarget;
  const AKey: string): TAtlasIssueHistoryEntry;
begin
  Result.Target := ATarget;
  Result.Key := Trim(AKey);
end;

function TAtlasIssueHistoryEntry.SameAs(const AOther: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := SameText(Target.Server, AOther.Target.Server) and SameText(Target.Project, AOther.Target.Project) and
    SameText(Key, AOther.Key);
end;

end.
