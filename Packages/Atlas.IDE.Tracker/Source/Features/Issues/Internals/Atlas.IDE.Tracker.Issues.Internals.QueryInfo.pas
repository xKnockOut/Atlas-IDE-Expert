/// <summary>Zusatzangaben der Klappliste „Abfrage“: gespeicherte Suchen laden und Treffer zählen.</summary>
/// <remarks>
/// TAtlasQueryInfoReader läuft im Hintergrund, TAtlasQueryCountClock (wann neu
/// zu zählen ist) nur im Hauptthread; beide ohne IDE und Oberfläche (#2439,
/// #2440). Der Reader lädt zuerst die Suchen des Trackers, falls fällig, dann
/// eine Zahl je Abfrage, die eigenen zuerst; -1 heißt unbekannt.
/// Grenzen: GitHub erlaubt dreißig Suchen je Minute. Davon nimmt das Zählen je
/// Projekt höchstens acht und über alle Projekte cGitHubPerMinute. Ohne Anmeldung oder Netz hört es sofort auf, nach
/// cMaxErrors anderen Fehlern ebenfalls; eine einzelne abgelehnte Abfrage
/// (Tippfehler) hält die übrigen nicht auf.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.QueryInfo;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

type
  /// <summary>Was zu fragen ist.</summary>
  TAtlasQueryInfoPlan = record
    /// <summary>Tracker und Projekt; die Abfrage darin gilt nicht.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Eigene Abfragen (issues.queries bzw. die Vorgabe).</summary>
    Own: TArray<TAtlasTrackerQuery>;
    /// <summary>Gemerkte Suchen; gelten, solange keine neuen geladen sind.</summary>
    Saved: TArray<TAtlasSavedQuery>;
    /// <summary>Gespeicherte Suchen neu laden.</summary>
    LoadSaved: Boolean;
    /// <summary>Treffer je Abfrage zählen.</summary>
    CountHits: Boolean;
  end;

  /// <summary>Antwort auf einen Plan.</summary>
  TAtlasQueryInfo = record
    /// <summary>Saved ist neu geladen; sonst gelten die gemerkten.</summary>
    SavedLoaded: Boolean;
    /// <summary>Gespeicherte Suchen.</summary>
    Saved: TArray<TAtlasSavedQuery>;
    /// <summary>Gezählte Abfragen: eigene, dann gespeicherte.</summary>
    Queries: TArray<TAtlasTrackerQuery>;
    /// <summary>Treffer zu Queries (gleicher Index), -1 unbekannt; leer, wenn nicht gezählt wurde.</summary>
    Counts: TArray<Integer>;
    /// <summary>Letzter Fehler; None ohne.</summary>
    Error: TAtlasCiFetchError;
  end;

  /// <summary>Wann die Treffer je Projekt neu zu zählen sind: alle cAgainMinutes, mit anderen Abfragen oder einem
  /// anderen Tracker. Hält dabei das Suchlimit von GitHub ein. Nur im Hauptthread.</summary>
  TAtlasQueryCountClock = class
  public const
    /// <summary>So lange gelten gezählte Treffer, wie die Liste von „Meine Issues“.</summary>
    cAgainMinutes = 10;
    /// <summary>So viele Suchen je Minute nimmt das Zählen bei GitHub: Der Rest bleibt den Listen.</summary>
    cGitHubPerMinute = 16;
  private type
    /// <summary>Was zuletzt gezählt wurde und bis wann es gilt.</summary>
    TCounted = record
      /// <summary>Tracker, Kennungen und Suchtexte der gezählten Abfragen.</summary>
      Signature: string;
      /// <summary>Ab dann neu zählen.</summary>
      Again: TAtlasDeadline;
    end;
  private
    /// <summary>Projekt zu seiner letzten Zählung.</summary>
    FCounted: TDictionary<string, TCounted>;
    /// <summary>Suchen bei GitHub in der laufenden Minute.</summary>
    FSpent: Integer;
    /// <summary>Ende dieser Minute.</summary>
    FMinute: TAtlasDeadline;
    /// <summary>Tracker ATarget ohne seine Abfrage, Kennungen und Suchtexte von AQueries.</summary>
    class function SignatureOf(const ATarget: TAtlasTrackerTarget; const AQueries: TArray<TAtlasTrackerQuery>):
      string; static;
    /// <summary>So viele Suchen kostet das Zählen von AQueries bei GitHub; bei anderen Trackern 0.</summary>
    class function CostOf(const ATarget: TAtlasTrackerTarget; const AQueries: TArray<TAtlasTrackerQuery>): Integer;
      static;
  public
    /// <summary>Alles ist fällig.</summary>
    constructor Create;
    /// <summary>Gibt die Fristen frei.</summary>
    destructor Destroy; override;
    /// <summary>Sind die Treffer von AQueries bei ATarget in AProject zu zählen? Nicht, solange das Suchlimit von
    /// GitHub dafür nicht reicht.</summary>
    function Due(const AProject: string; const ATarget: TAtlasTrackerTarget;
      const AQueries: TArray<TAtlasTrackerQuery>): Boolean;
    /// <summary>Das Zählen von AQueries bei ATarget beginnt: vom Suchlimit abziehen.</summary>
    procedure Spend(const ATarget: TAtlasTrackerTarget; const AQueries: TArray<TAtlasTrackerQuery>);
    /// <summary>AQueries sind in AProject gezählt, auch wenn es misslang.</summary>
    procedure Counted(const AProject: string; const ATarget: TAtlasTrackerTarget;
      const AQueries: TArray<TAtlasTrackerQuery>);
    /// <summary>Alles gleich neu zählen.</summary>
    procedure Expire;
  end;

  /// <summary>Fragt den Tracker nach Suchen und Zahlen.</summary>
  TAtlasQueryInfoReader = class
  public const
    /// <summary>Höchstens so viele Abfragen zählt YouTrack.</summary>
    cMaxCounted = 30;
    /// <summary>Höchstens so viele Abfragen zählt GitHub.</summary>
    cMaxCountedGitHub = 8;
    /// <summary>Nach so vielen Fehlern hört das Zählen auf.</summary>
    cMaxErrors = 3;
    /// <summary>Zeit je Aufruf in Millisekunden.</summary>
    cTimeoutMs = 5000;
  private
    /// <summary>Hält AError auch die folgenden Aufrufe auf (Anmeldung, Netz)?</summary>
    class function Fatal(AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Gespeicherte Suchen in AInfo laden, wenn der Anbieter welche hat.</summary>
    class procedure LoadSaved(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
      var AInfo: TAtlasQueryInfo); static;
    /// <summary>Treffer der Abfragen von AInfo zählen, bis AStop True liefert.</summary>
    class procedure CountHits(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
      const AStop: TFunc<Boolean>; var AInfo: TAtlasQueryInfo); static;
  public
    /// <summary>APlan bei AProvider über ATransport ausführen; AStop bricht zwischen zwei Aufrufen ab.</summary>
    class function Ask(const AProvider: IAtlasTrackerProvider; const ATransport: IAtlasCiTransport;
      const APlan: TAtlasQueryInfoPlan; const AStop: TFunc<Boolean>): TAtlasQueryInfo; static;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi;

const
  /// <summary>Millisekunden je Minute.</summary>
  cMinuteMs = 60 * 1000;

{ TAtlasQueryCountClock }

constructor TAtlasQueryCountClock.Create;
begin
  inherited Create;
  FCounted := TDictionary<string, TCounted>.Create;
  FMinute := TAtlasDeadline.Passed;
end;

destructor TAtlasQueryCountClock.Destroy;
begin
  FCounted.Free;
  inherited;
end;

class function TAtlasQueryCountClock.CostOf(const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasTrackerQuery>): Integer;
begin
  Result := 0;
  if SameText(ATarget.Provider, TAtlasGitHubApi.cProviderName) then
  begin
    Result := Min(TAtlasQueryInfoReader.cMaxCountedGitHub, Length(AQueries));
  end;
end;

class function TAtlasQueryCountClock.SignatureOf(const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasTrackerQuery>): string;
var
  mTarget: TAtlasTrackerTarget;
  mQuery: TAtlasTrackerQuery;
begin
  mTarget := ATarget;
  mTarget.Query := '';
  Result := mTarget.Key + #10;
  for mQuery in AQueries do
  begin
    Result := Result + mQuery.Key + #9 + mQuery.Query + #10;
  end;
end;

function TAtlasQueryCountClock.Due(const AProject: string; const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasTrackerQuery>): Boolean;
var
  mCounted: TCounted;
begin
  Result := (Length(AQueries) > 0) and (not FCounted.TryGetValue(AProject, mCounted) or mCounted.Again.Reached or
    (mCounted.Signature <> SignatureOf(ATarget, AQueries))) and
    (FMinute.Reached or (FSpent + CostOf(ATarget, AQueries) <= cGitHubPerMinute));
end;

procedure TAtlasQueryCountClock.Spend(const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasTrackerQuery>);
begin
  if FMinute.Reached then
  begin
    FMinute := TAtlasDeadline.After(cMinuteMs);
    FSpent := 0;
  end;
  Inc(FSpent, CostOf(ATarget, AQueries));
end;

procedure TAtlasQueryCountClock.Counted(const AProject: string; const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasTrackerQuery>);
var
  mCounted: TCounted;
begin
  mCounted.Signature := SignatureOf(ATarget, AQueries);
  mCounted.Again := TAtlasDeadline.After(cAgainMinutes * cMinuteMs);
  FCounted.AddOrSetValue(AProject, mCounted);
end;

procedure TAtlasQueryCountClock.Expire;
begin
  FCounted.Clear;
end;

{ TAtlasQueryInfoReader }

class function TAtlasQueryInfoReader.Fatal(AError: TAtlasCiFetchError): Boolean;
begin
  Result := not (AError in [TAtlasCiFetchError.None, TAtlasCiFetchError.NotFound, TAtlasCiFetchError.Server,
    TAtlasCiFetchError.Invalid]);
end;

class procedure TAtlasQueryInfoReader.LoadSaved(const AProvider: IAtlasTrackerProvider;
  const ACall: TAtlasTrackerCall; var AInfo: TAtlasQueryInfo);
var
  mReader: IAtlasTrackerSavedQueries;
  mSaved: TArray<TAtlasSavedQuery>;
begin
  if Supports(AProvider, IAtlasTrackerSavedQueries, mReader) then
  begin
    AInfo.SavedLoaded := mReader.SavedQueries(ACall, mSaved, AInfo.Error);
    if AInfo.SavedLoaded then
    begin
      AInfo.Saved := mSaved;
      AInfo.Error := TAtlasCiFetchError.None;
    end;
  end;
end;

class procedure TAtlasQueryInfoReader.CountHits(const AProvider: IAtlasTrackerProvider;
  const ACall: TAtlasTrackerCall; const AStop: TFunc<Boolean>; var AInfo: TAtlasQueryInfo);
var
  mCounter: IAtlasTrackerIssueCounts;
  mCall: TAtlasTrackerCall;
  mIndex, mLast, mErrors: Integer;
begin
  SetLength(AInfo.Counts, Length(AInfo.Queries));
  for mIndex := 0 to High(AInfo.Counts) do
  begin
    AInfo.Counts[mIndex] := cAtlasCountUnknown;
  end;
  if Fatal(AInfo.Error) or not Supports(AProvider, IAtlasTrackerIssueCounts, mCounter) then
  begin
    Exit;
  end;
  mLast := cMaxCounted;
  if SameText(AProvider.Name, TAtlasGitHubApi.cProviderName) then
  begin
    mLast := cMaxCountedGitHub;
  end;
  mLast := Min(mLast, Length(AInfo.Queries)) - 1;
  mCall := ACall;
  mErrors := 0;
  mIndex := 0;
  while (mIndex <= mLast) and (mErrors < cMaxErrors) and not Fatal(AInfo.Error) and not AStop() do
  begin
    mCall.Target.Query := AInfo.Queries[mIndex].Query;
    if not mCounter.CountIssues(mCall, AInfo.Counts[mIndex], AInfo.Error) then
    begin
      AInfo.Counts[mIndex] := cAtlasCountUnknown;
      Inc(mErrors);
    end;
    Inc(mIndex);
  end;
end;

class function TAtlasQueryInfoReader.Ask(const AProvider: IAtlasTrackerProvider;
  const ATransport: IAtlasCiTransport; const APlan: TAtlasQueryInfoPlan; const AStop: TFunc<Boolean>):
  TAtlasQueryInfo;
var
  mCall: TAtlasTrackerCall;
begin
  Result := Default(TAtlasQueryInfo);
  Result.Counts := nil;
  Result.Saved := APlan.Saved;
  Result.Error := TAtlasCiFetchError.None;
  mCall := TAtlasTrackerCall.Create(APlan.Target, ATransport, cTimeoutMs);
  if APlan.LoadSaved then
  begin
    LoadSaved(AProvider, mCall, Result);
  end;
  Result.Queries := TAtlasTrackerQueries.WithSaved(APlan.Own, Result.Saved, APlan.Target);
  if APlan.CountHits then
  begin
    CountHits(AProvider, mCall, AStop, Result);
  end;
end;

end.
