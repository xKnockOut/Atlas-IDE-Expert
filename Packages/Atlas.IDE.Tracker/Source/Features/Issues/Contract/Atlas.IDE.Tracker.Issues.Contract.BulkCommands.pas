/// <summary>Vertrag für einen Befehl auf mehrere Issues (#3804): prüfen und je Issue schreiben.</summary>
/// <remarks>
/// Der Befehl ist Text in der Sprache des Trackers: bei YouTrack ein Befehl
/// (Sprint 42), bei GitHub die Schreibweise der Suche (label:bug, -label:,
/// assignee:, milestone:). Der Anbieter prüft ihn, ohne etwas zu ändern, und
/// schreibt ihn an ein Issue. Den Lauf über mehrere Issues macht
/// Atlas.IDE.Tracker.Issues.Internals.BulkRun; die Rückfrage stellt immer der Aufrufer.
/// Der Vertrag kennt kein Fenster, damit ihn auch „Versionen und Releases“
/// (#2453) benutzen kann.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

const
  /// <summary>Höchstens so viele Issues ändert ein Lauf.</summary>
  cAtlasBulkMaxIssues = 50;

type
{$SCOPEDENUMS ON}
  /// <summary>Was mit einem Issue geschehen ist.</summary>
  TAtlasBulkOutcome = (
    /// <summary>Nicht begonnen: abgebrochen, nach einem Fehler aufgehört oder über der Obergrenze.</summary>
    Open,
    /// <summary>Der Tracker hat den Befehl angenommen.</summary>
    Changed,
    /// <summary>Am Issue ist nichts geändert: Der Tracker hat abgelehnt oder war schon beim Lesen nicht erreichbar.
    /// </summary>
    Rejected,
    /// <summary>Gesendet, aber ohne brauchbare Antwort oder nur zum Teil übernommen: Das Issue kann geändert sein.
    /// </summary>
    Unclear,
    /// <summary>Nichts zu tun: Am Issue steht schon alles, was der Befehl verlangt. Gesendet wurde nichts.</summary>
    Unchanged);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Issue eines Laufs mit seinem Ergebnis.</summary>
  TAtlasBulkItem = record
    /// <summary>Kennung, z. B. ATL-12 oder #12.</summary>
    Key: string;
    /// <summary>Was mit dem Issue geschehen ist.</summary>
    Outcome: TAtlasBulkOutcome;
    /// <summary>Fehler, HTTP-Status und Text des Trackers; Ok, solange nichts gesendet wurde.</summary>
    Result: TAtlasTrackerWriteResult;
    /// <summary>Noch nicht begonnenes Issue AKey.</summary>
    class function Create(const AKey: string): TAtlasBulkItem; static;
    /// <summary>Issue AKey, an das nichts gesendet wurde: unverändert, wenn AResult Ok ist, sonst abgelehnt.</summary>
    class function Unsent(const AKey: string; const AResult: TAtlasTrackerWriteResult): TAtlasBulkItem; static;
    /// <summary>Issue AKey nach einem Schreibzugriff mit dem Ergebnis AResult: Ohne Antwort und bei einem Fehler des
    /// Servers (ab 500) ist offen, ob er noch gewirkt hat.</summary>
    class function Sent(const AKey: string; const AResult: TAtlasTrackerWriteResult): TAtlasBulkItem; static;
    /// <summary>Ist das Issue so, wie der Befehl es verlangt, also geändert oder schon vorher so?</summary>
    function Done: Boolean;
  end;

  /// <summary>Ergebnis der Prüfung eines Befehls.</summary>
  TAtlasCommandCheck = record
    /// <summary>Der Befehl lässt sich anwenden.</summary>
    Valid: Boolean;
    /// <summary>Was er an jedem Issue ändert, je Teilbefehl ein Text ohne HTML; leer, wenn er nicht gilt.</summary>
    Effects: TArray<string>;
    /// <summary>Warum er nicht gilt; '' bei einem gültigen und bei einem leeren Befehl.</summary>
    Problem: string;
    /// <summary>Text und Einfügemarke der Prüfung, Vorschläge und Fehlerstellen dazu.</summary>
    Answer: TAtlasQueryAnswer;
    /// <summary>Ungeprüfter Befehl AText mit Einfügemarke ACaret: gilt nicht, ohne Grund.</summary>
    class function None(const AText: string; ACaret: Integer): TAtlasCommandCheck; static;
  end;

  /// <summary>Befehle prüfen und schreiben (optional, über Supports am Anbieter); beides läuft im Hintergrund.
  /// </summary>
  IAtlasTrackerBulkCommands = interface
    ['{8B0F5D36-71CE-4A9B-9D42-E63A07C1F58B}']
    /// <summary>Prüft ACommand für die Issues AKeys, ohne etwas zu ändern; ACaret = Einfügemarke ab 0 für die
    /// Vorschläge. True mit ACheck, wenn der Tracker geantwortet hat, auch wenn der Befehl nicht gilt. Befehle, die
    /// Issues löschen, gelten nie. Bei False steht in ACheck.Problem der Text, mit dem der Tracker die Prüfung
    /// ablehnt, z. B. welches Issue es nicht gibt; '' ohne.</summary>
    function CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Wendet ACommand auf das Issue AKey an, in höchstens ACall.TimeoutMs. YouTrack bekommt den Text
    /// unverändert. Nichts wird wiederholt. Ob das Issue geändert ist, weiß nur der Anbieter: Er allein weiß, ob
    /// schon etwas gesendet war. Der Aufrufer hat ACommand vorher geprüft; RunCommand holt das nicht nach.
    /// </summary>
    function RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
  end;

implementation

const
  /// <summary>Ab diesem HTTP-Status hat der Server selbst versagt.</summary>
  cServerError = 500;

{ TAtlasBulkItem }

class function TAtlasBulkItem.Create(const AKey: string): TAtlasBulkItem;
begin
  Result.Key := AKey;
  Result.Outcome := TAtlasBulkOutcome.Open;
  Result.Result := TAtlasTrackerWriteResult.Ok;
end;

class function TAtlasBulkItem.Unsent(const AKey: string; const AResult: TAtlasTrackerWriteResult): TAtlasBulkItem;
begin
  Result.Key := AKey;
  Result.Result := AResult;
  Result.Outcome := TAtlasBulkOutcome.Unchanged;
  if AResult.Error <> TAtlasCiFetchError.None then
  begin
    Result.Outcome := TAtlasBulkOutcome.Rejected;
  end;
end;

class function TAtlasBulkItem.Sent(const AKey: string; const AResult: TAtlasTrackerWriteResult): TAtlasBulkItem;
begin
  Result := Unsent(AKey, AResult);
  if AResult.Error = TAtlasCiFetchError.None then
  begin
    Result.Outcome := TAtlasBulkOutcome.Changed;
  end
  else if (AResult.Error in [TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout, TAtlasCiFetchError.Cancelled]) or
    (AResult.Status >= cServerError) then
  begin
    Result.Outcome := TAtlasBulkOutcome.Unclear;
  end;
end;

function TAtlasBulkItem.Done: Boolean;
begin
  Result := Outcome in [TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Unchanged];
end;

{ TAtlasCommandCheck }

class function TAtlasCommandCheck.None(const AText: string; ACaret: Integer): TAtlasCommandCheck;
begin
  Result.Valid := False;
  Result.Effects := nil;
  Result.Problem := '';
  Result.Answer := TAtlasQueryAnswer.None(AText, ACaret);
end;

end.
