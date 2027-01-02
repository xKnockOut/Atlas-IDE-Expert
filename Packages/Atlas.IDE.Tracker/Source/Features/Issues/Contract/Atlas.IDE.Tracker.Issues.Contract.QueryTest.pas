/// <summary>Vertrag von „Testen“ einer Abfrage: Ursache und Ergebnis.</summary>
/// <remarks>
/// Ergebnis von „Testen“ im Dialog „Abfrage bearbeiten“ (#1263), ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.QueryTest;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ursache, der die Antwort des Trackers zugeordnet ist.</summary>
  TAtlasTrackerQueryOutcome = (Found, Empty, NoToken, NotConfigured, Rejected, ProjectUnknown, QueryRejected,
    Unreadable, ServerError, Unreachable, RateLimited);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis einer Testabfrage.</summary>
  TAtlasTrackerQueryTestResult = record
    Outcome: TAtlasTrackerQueryOutcome;
    /// <summary>Gelesene Issues (höchstens fünfzig).</summary>
    Count: Integer;
    /// <summary>Es gibt mehr als Count.</summary>
    More: Boolean;
    /// <summary>Die ersten Kennungen ("ATL-12", "#753").</summary>
    Keys: TArray<string>;
    /// <summary>Die gelesenen Issues selbst, Count Stück (#3807: Treffer einer eigenen Kachel).</summary>
    Issues: TArray<TAtlasTrackerIssue>;
    /// <summary>Meldung des Trackers bei 400/422 (einzeilig, gekürzt); '' ohne.</summary>
    TrackerMessage: string;
    /// <summary>HTTP-Status; 0 ohne Antwort.</summary>
    HttpStatus: Integer;
    ElapsedMs: Int64;
    /// <summary>Abfrage, wie sie an den Tracker ging (ohne Token).</summary>
    SentQuery: string;
    /// <summary>Erkannte Sprache der Oberfläche ("de", "en"); '' unbekannt oder nicht gefragt.</summary>
    Language: string;
    /// <summary>Vorschlag bei leerer Liste: die Vorlage „Mir zugewiesen“ in der Sprache der Oberfläche; '' ohne.
    /// </summary>
    SuggestedQuery: string;
    /// <summary>Ergebnis AOutcome mit der gesendeten Abfrage ASentQuery.</summary>
    class function Create(AOutcome: TAtlasTrackerQueryOutcome; const ASentQuery: string): TAtlasTrackerQueryTestResult;
      static;
  end;

  /// <summary>Ergebnis von „Testen“ (#1263), im Hauptthread.</summary>
  TAtlasQueryTestDone = reference to procedure(const AResult: TAtlasTrackerQueryTestResult);

implementation

{ TAtlasTrackerQueryTestResult }

class function TAtlasTrackerQueryTestResult.Create(AOutcome: TAtlasTrackerQueryOutcome;
  const ASentQuery: string): TAtlasTrackerQueryTestResult;
begin
  Result := Default(TAtlasTrackerQueryTestResult);
  Result.Keys := nil;
  Result.Issues := nil;
  Result.Outcome := AOutcome;
  Result.SentQuery := ASentQuery;
end;

end.
