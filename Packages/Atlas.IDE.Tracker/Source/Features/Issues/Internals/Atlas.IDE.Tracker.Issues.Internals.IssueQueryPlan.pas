/// <summary>Abfragen für eigene Kacheln ohne IDE und Netz: Auswahl, Ziel einer Anfrage, Ergebnis und
/// Fehlertext.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807), Teil des Trackers, ohne IDE und Netz.
/// - Queries: die benannten Abfragen aus issues.queries, die für eine Verbindung gelten, nach derselben Regel wie in
///   „Meine Issues“ (ohne Verbindung überall, sonst gleicher Name oder gleicher Server). Die Vorgabe „Mir zugewiesen“
///   steht nicht in den Einstellungen und ist darum keine Abfrage zur Auswahl.
/// - RouteOf: Ohne Verbindung läuft eine Abfrage beim Tracker des Delphi-Projekts, mit genau den Treffern wie in
///   „Meine Issues“; gehört sie zu einem anderen Tracker, bei dessen Verbindung. Mit Verbindung zählt das
///   Delphi-Projekt nicht, nur das Tracker-Projekt der Abfrage: Die Kachel zeigt in jedem Projekt dasselbe.
/// - FingerprintOf: Kennzeichen dieses Ziels. Der Name einer Abfrage bleibt gleich, wenn ihr Text, ihr Projekt oder der
///   Server ihrer Verbindung ein anderer wird; daran erkennt die Kachel, dass ihre Treffer nicht mehr passen.
/// - ResultOf: die Auswertung von „Testen“ (TAtlasTrackerQueryTest.Evaluate) als Antwort für die Kachel. Der
///   Fehlertext nennt nur den Grund, mit HTTP-Status, wenn einer kam; „Laden gescheitert: “ setzt die Kachel davor.
/// - Gespeicherte Suchen des Trackers (#2439): RouteOf nennt Ziel und Kennung, ihre Abfrage weiß nur der Tracker. Das
///   Kennzeichen hängt darum an der Kennung; eine dort umformulierte Suche zeigt die Kachel ab dem nächsten Laden.
/// Hauptthread und Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest;

type
{$SCOPEDENUMS ON}
  /// <summary>Was einer Anfrage fehlt: nichts, Tracker des Projekts, Verbindung, Repository (GitHub), benannte Abfrage,
  /// gespeicherte Suche.</summary>
  TAtlasIssueQueryGap = (None, NoTracker, NoConnection, NoRepository, QueryGone, SavedGone);
{$SCOPEDENUMS OFF}

  /// <summary>Stand der Einstellungen, zu dem eine Anfrage gehört.</summary>
  TAtlasIssueQueryBook = record
    /// <summary>Benannte Abfragen (issues.queries).</summary>
    Queries: TArray<TAtlasTrackerQuery>;
    /// <summary>Persönliche Verbindungen (issues.connections).</summary>
    Connections: TArray<TAtlasTrackerConnection>;
    /// <summary>Tracker des Delphi-Projekts; ohne Anbieter, wenn keiner eingerichtet ist.</summary>
    ProjectTarget: TAtlasTrackerTarget;
    /// <summary>Name seiner Verbindung; '' beim Tracker aus der .atlas.</summary>
    ProjectConnection: string;
  end;

  /// <summary>Wohin eine Anfrage geht bzw. was ihr fehlt.</summary>
  TAtlasIssueQueryRoute = record
    /// <summary>Was fehlt; None = Target ist vollständig.</summary>
    Gap: TAtlasIssueQueryGap;
    /// <summary>Name der Abfrage bzw. gespeicherten Suche, für den Fehlertext.</summary>
    Query: string;
    /// <summary>Kennung der gespeicherten Suche; '' bei einer benannten Abfrage. Target.Query ist dann leer.</summary>
    SavedId: string;
    /// <summary>Verbindung, über die gefragt wird; '' = Tracker des Delphi-Projekts.</summary>
    Connection: string;
    /// <summary>Tracker, Projekt und Abfrage. Soweit bekannt auch mit Lücke gefüllt, damit sich alte Treffer noch
    /// öffnen lassen.</summary>
    Target: TAtlasTrackerTarget;
  end;

  /// <summary>Auswahl, Ziel und Ergebnis der Abfragen.</summary>
  TAtlasIssueQueryPlan = class
  public
    /// <summary>Verbindungen aus ABook in ihrer Reihenfolge; ACaption nennt den Anzeigenamen eines Anbieters ('' =
    /// unbekannt, dann sein Name aus den Einstellungen).</summary>
    class function Connections(const ABook: TAtlasIssueQueryBook; const ACaption: TFunc<string, string>):
      TArray<TAtlasIssueQueryConnection>; static;
    /// <summary>Benannte Abfragen aus ABook, die für AConnection gelten ('' = alle).</summary>
    class function Queries(const ABook: TAtlasIssueQueryBook; const AConnection: string):
      TArray<TAtlasIssueQueryRef>; static;
    /// <summary>Tracker, Projekt und Abfrage zu AQuery.</summary>
    class function RouteOf(const ABook: TAtlasIssueQueryBook; const AQuery: TAtlasIssueQueryRef):
      TAtlasIssueQueryRoute; static;
    /// <summary>Kennzeichen dessen, was ARoute fragt, bzw. ihrer Lücke. Ein Hash aus Anbieter, Adresse ohne Parameter,
    /// Tracker-Projekt und Abfrage; Zugänge stehen im Ziel nicht.</summary>
    class function FingerprintOf(const ARoute: TAtlasIssueQueryRoute): string; static;
    /// <summary>Antwort auf eine Anfrage, der etwas fehlt; bei None leer und geladen.</summary>
    class function GapResult(const ARoute: TAtlasIssueQueryRoute): TAtlasIssueQueryResult; static;
    /// <summary>Antwort zur Auswertung AAnswer mit höchstens AMaxItems Treffern.</summary>
    class function ResultOf(const AAnswer: TAtlasTrackerQueryTestResult; AMaxItems: Integer):
      TAtlasIssueQueryResult; static;
    /// <summary>Gespeicherte Suchen AQueries der Verbindung AConnection zur Auswahl.</summary>
    class function SavedRefs(const AQueries: TArray<TAtlasSavedQuery>; const AConnection: string):
      TArray<TAtlasIssueQueryRef>; static;
    /// <summary>Antwort, wenn der Tracker seine gespeicherten Suchen wegen AError nicht nennt.</summary>
    class function SavedFailure(AError: TAtlasCiFetchError): TAtlasIssueQueryResult; static;
  end;

implementation

uses
  System.Hash,
  System.Math,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.QueryTest;

const
  cGapOutcomes: array[TAtlasIssueQueryGap] of TAtlasIssueQueryOutcome = (TAtlasIssueQueryOutcome.Loaded,
    TAtlasIssueQueryOutcome.NotConfigured, TAtlasIssueQueryOutcome.NotConfigured,
    TAtlasIssueQueryOutcome.NotConfigured, TAtlasIssueQueryOutcome.NotFound, TAtlasIssueQueryOutcome.NotFound);
  /// <summary>Texte zu den Lücken ab NoTracker; %s ist bei NoConnection die Verbindung, sonst die Abfrage.</summary>
  cGapTexts: array[TAtlasIssueQueryGap.NoTracker..TAtlasIssueQueryGap.SavedGone] of TAtlasIssueMessageId = (
    TAtlasIssueMessageId.IssueQueryNoTracker, TAtlasIssueMessageId.IssueQueryNoConnection,
    TAtlasIssueMessageId.IssueQueryNoRepository, TAtlasIssueMessageId.IssueQueryGone,
    TAtlasIssueMessageId.IssueQuerySavedGone);
  cMsPerSecond = 1000;
  /// <summary>Lücke einer gespeicherten Suche ohne bzw. mit Kennung.</summary>
  cSavedGaps: array[Boolean] of TAtlasIssueQueryGap = (TAtlasIssueQueryGap.SavedGone, TAtlasIssueQueryGap.None);

/// <summary>Zeigen AFirst und ASecond auf denselben Server desselben Anbieters (oder heißen gleich)?</summary>
function SameTracker(const ABook: TAtlasIssueQueryBook; const AFirst, ASecond: string): Boolean;
var
  mFirst, mSecond: Integer;
  mServer: string;
begin
  Result := SameText(AFirst, ASecond);
  mFirst := TAtlasTrackerConnections.IndexOfName(ABook.Connections, AFirst);
  mSecond := TAtlasTrackerConnections.IndexOfName(ABook.Connections, ASecond);
  if not Result and (mFirst >= 0) and (mSecond >= 0) then
  begin
    mServer := ABook.Connections[mFirst].Target.Server;
    Result := (mServer <> '') and SameText(mServer, ABook.Connections[mSecond].Target.Server) and
      SameText(ABook.Connections[mFirst].Provider, ABook.Connections[mSecond].Provider);
  end;
end;

/// <summary>Verbindung, über die AFound für AQuery läuft; '' = Tracker des Delphi-Projekts.</summary>
function ConnectionFor(const ABook: TAtlasIssueQueryBook; const AQuery: TAtlasIssueQueryRef;
  const AFound: TAtlasTrackerQuery): string;
begin
  Result := AQuery.Connection;
  if (Result = '') and (AFound.Connection <> '') and not TAtlasTrackerQueries.Applies(AFound, ABook.ProjectTarget,
    ABook.ProjectConnection, ABook.Connections) then
  begin
    Result := AFound.Connection;
  end;
end;

/// <summary>Was dem Ziel von ARoute fehlt.</summary>
function TargetGap(const ARoute: TAtlasIssueQueryRoute): TAtlasIssueQueryGap;
begin
  Result := TAtlasIssueQueryGap.None;
  if ARoute.Target.Configured then
  begin
    Exit;
  end;
  if ARoute.Target.Server <> '' then
  begin
    // Nur bei GitHub fehlt trotz Server noch etwas.
    Result := TAtlasIssueQueryGap.NoRepository;
  end
  else if ARoute.Connection <> '' then
  begin
    Result := TAtlasIssueQueryGap.NoConnection;
  end
  else
  begin
    Result := TAtlasIssueQueryGap.NoTracker;
  end;
end;

/// <summary>Grund, aus dem der Tracker keine Treffer lieferte.</summary>
function ReasonOf(const AAnswer: TAtlasTrackerQueryTestResult): string;
begin
  case AAnswer.Outcome of
    TAtlasTrackerQueryOutcome.NoToken:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueQueryNoToken);
    TAtlasTrackerQueryOutcome.Rejected:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryTokenRejected, [AAnswer.HttpStatus]);
    TAtlasTrackerQueryOutcome.ProjectUnknown:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryProjectUnknown, [AAnswer.HttpStatus]);
    TAtlasTrackerQueryOutcome.QueryRejected:
      begin
        Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryRejected, [AAnswer.HttpStatus]);
        if AAnswer.TrackerMessage <> '' then
        begin
          Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryRejectedReason,
            [AAnswer.HttpStatus, AAnswer.TrackerMessage]);
        end;
      end;
    TAtlasTrackerQueryOutcome.Unreadable:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryUnreadable, [AAnswer.HttpStatus]);
    TAtlasTrackerQueryOutcome.ServerError:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryServerError, [AAnswer.HttpStatus]);
    TAtlasTrackerQueryOutcome.RateLimited:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryRateLimited, [AAnswer.HttpStatus]);
    TAtlasTrackerQueryOutcome.Unreachable:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryUnreachable,
        [TAtlasTrackerQueryTest.cTimeoutMs div cMsPerSecond]);
  else
    Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueQueryNoTracker);
  end;
end;

/// <summary>Ausgang für die Kachel zum Ausgang AOutcome der Auswertung.</summary>
function OutcomeOf(AOutcome: TAtlasTrackerQueryOutcome): TAtlasIssueQueryOutcome;
begin
  case AOutcome of
    TAtlasTrackerQueryOutcome.Found, TAtlasTrackerQueryOutcome.Empty:
      Result := TAtlasIssueQueryOutcome.Loaded;
    TAtlasTrackerQueryOutcome.NoToken, TAtlasTrackerQueryOutcome.Rejected:
      Result := TAtlasIssueQueryOutcome.Unauthorized;
    TAtlasTrackerQueryOutcome.NotConfigured:
      Result := TAtlasIssueQueryOutcome.NotConfigured;
    TAtlasTrackerQueryOutcome.ProjectUnknown:
      Result := TAtlasIssueQueryOutcome.NotFound;
  else
    Result := TAtlasIssueQueryOutcome.Failed;
  end;
end;

{ TAtlasIssueQueryPlan }

class function TAtlasIssueQueryPlan.Connections(const ABook: TAtlasIssueQueryBook;
  const ACaption: TFunc<string, string>): TArray<TAtlasIssueQueryConnection>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ABook.Connections));
  for mIndex := 0 to High(ABook.Connections) do
  begin
    Result[mIndex].Name := ABook.Connections[mIndex].Name;
    Result[mIndex].Provider := ACaption(ABook.Connections[mIndex].Provider);
    if Result[mIndex].Provider = '' then
    begin
      Result[mIndex].Provider := ABook.Connections[mIndex].Provider;
    end;
  end;
end;

class function TAtlasIssueQueryPlan.Queries(const ABook: TAtlasIssueQueryBook; const AConnection: string):
  TArray<TAtlasIssueQueryRef>;
var
  mQuery: TAtlasTrackerQuery;
  mRef: TAtlasIssueQueryRef;
begin
  Result := nil;
  for mQuery in ABook.Queries do
  begin
    if (AConnection = '') or (mQuery.Connection = '') or SameTracker(ABook, mQuery.Connection, AConnection) then
    begin
      mRef := Default(TAtlasIssueQueryRef);
      mRef.Kind := TAtlasIssueQueryKind.Named;
      mRef.Name := mQuery.Name;
      mRef.Connection := AConnection;
      if AConnection = '' then
      begin
        mRef.Connection := mQuery.Connection;
      end;
      Result := Result + [mRef];
    end;
  end;
end;

class function TAtlasIssueQueryPlan.RouteOf(const ABook: TAtlasIssueQueryBook; const AQuery: TAtlasIssueQueryRef):
  TAtlasIssueQueryRoute;
var
  mFound: TAtlasTrackerQuery;
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueQueryRoute);
  mFound := Default(TAtlasTrackerQuery);
  Result.Query := AQuery.Name;
  if AQuery.Kind = TAtlasIssueQueryKind.Saved then
  begin
    Result.SavedId := AQuery.Id;
    Result.Gap := cSavedGaps[AQuery.Id <> ''];
  end
  else
  begin
    Result.Gap := TAtlasIssueQueryGap.QueryGone;
    mIndex := TAtlasTrackerQueries.IndexOfName(ABook.Queries, AQuery.Name);
    if mIndex >= 0 then
    begin
      Result.Gap := TAtlasIssueQueryGap.None;
      mFound := ABook.Queries[mIndex];
    end;
  end;
  Result.Connection := ConnectionFor(ABook, AQuery, mFound);
  mIndex := TAtlasTrackerConnections.IndexOfName(ABook.Connections, Result.Connection);
  if Result.Connection = '' then
  begin
    Result.Target := ABook.ProjectTarget;
  end
  else if mIndex >= 0 then
  begin
    Result.Target := ABook.Connections[mIndex].Target;
  end;
  Result.Target.Query := mFound.Query;
  if mFound.Project <> '' then
  begin
    Result.Target.Project := mFound.Project;
  end;
  if Result.Gap = TAtlasIssueQueryGap.None then
  begin
    Result.Gap := TargetGap(Result);
  end;
end;

class function TAtlasIssueQueryPlan.FingerprintOf(const ARoute: TAtlasIssueQueryRoute): string;
var
  mText: string;
begin
  mText := IntToStr(Ord(ARoute.Gap));
  // Mit Lücke wird nichts gefragt: Dann zählt nur sie (eine Adresse mit Benutzer gilt als fehlende Verbindung).
  if ARoute.Gap = TAtlasIssueQueryGap.None then
  begin
    mText := string.Join(#10, TArray<string>.Create(mText, ARoute.Target.Provider,
      LowerCase(ARoute.Target.Url.Split(['?', '#'])[0]), LowerCase(ARoute.Target.Project), ARoute.Target.Query,
      ARoute.SavedId));
  end;
  Result := THashSHA2.GetHashString(mText);
end;

class function TAtlasIssueQueryPlan.GapResult(const ARoute: TAtlasIssueQueryRoute): TAtlasIssueQueryResult;
var
  mSubject: string;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := cGapOutcomes[ARoute.Gap];
  if ARoute.Gap <> TAtlasIssueQueryGap.None then
  begin
    mSubject := ARoute.Query;
    if ARoute.Gap = TAtlasIssueQueryGap.NoConnection then
    begin
      mSubject := ARoute.Connection;
    end;
    Result.ErrorText := TAtlasIssueMessages.Fmt(cGapTexts[ARoute.Gap], [mSubject]);
  end;
end;

class function TAtlasIssueQueryPlan.ResultOf(const AAnswer: TAtlasTrackerQueryTestResult; AMaxItems: Integer):
  TAtlasIssueQueryResult;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := OutcomeOf(AAnswer.Outcome);
  if Result.Outcome <> TAtlasIssueQueryOutcome.Loaded then
  begin
    Result.ErrorText := ReasonOf(AAnswer);
    Exit;
  end;
  Result.Total := AAnswer.Count;
  Result.More := AAnswer.More;
  SetLength(Result.Items, Max(0, Min(AMaxItems, Integer(Length(AAnswer.Issues)))));
  for mIndex := 0 to High(Result.Items) do
  begin
    Result.Items[mIndex].Key := AAnswer.Issues[mIndex].Key;
    Result.Items[mIndex].Title := AAnswer.Issues[mIndex].Title;
    Result.Items[mIndex].State := AAnswer.Issues[mIndex].State;
  end;
end;

class function TAtlasIssueQueryPlan.SavedRefs(const AQueries: TArray<TAtlasSavedQuery>; const AConnection: string):
  TArray<TAtlasIssueQueryRef>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AQueries));
  for mIndex := 0 to High(AQueries) do
  begin
    Result[mIndex].Kind := TAtlasIssueQueryKind.Saved;
    Result[mIndex].Id := AQueries[mIndex].Id;
    Result[mIndex].Name := AQueries[mIndex].Name;
    Result[mIndex].Connection := AConnection;
    Result[mIndex].Owner := AQueries[mIndex].Owner;
    if AQueries[mIndex].Mine then
    begin
      Result[mIndex].Owner := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueQueryMine);
    end;
  end;
end;

class function TAtlasIssueQueryPlan.SavedFailure(AError: TAtlasCiFetchError): TAtlasIssueQueryResult;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := TAtlasIssueQueryOutcome.Failed;
  case AError of
    TAtlasCiFetchError.Unauthorized, TAtlasCiFetchError.NoCredentials:
      begin
        Result.Outcome := TAtlasIssueQueryOutcome.Unauthorized;
        Result.ErrorText := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueQueryTokenRefused);
      end;
    TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout:
      Result.ErrorText := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueQueryUnreachable,
        [TAtlasTrackerQueryTest.cTimeoutMs div cMsPerSecond]);
  else
    Result.ErrorText := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueQuerySavedUnreadable);
  end;
end;

end.
