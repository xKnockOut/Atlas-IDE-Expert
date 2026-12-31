/// <summary>Issue-Suche beim Tracker ausführen: Grenzen je Benutzer, Minutengrenze und eine oder zwei Anfragen je
/// Suche, ohne Thread und Uhr.</summary>
/// <remarks>
/// Gemeinsam für die Befehlspalette (#1270) und die ähnlichen Issues beim Anlegen (#3805); den Hintergrundthread und
/// den Takt stellt Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearchFetch.
/// - Die Tracker verknüpfen Suchwörter mit UND: Viele Begriffe treffen genau, aber oft nichts. Findet die Suche nach
///   AQuery.Text zu wenig, folgt eine zweite nach AQuery.Wider. Die Palette lässt Wider leer und fragt nur einmal.
/// - TAtlasIssueSearchBudget begrenzt Suchen, die das Tippen auslöst: GitHub erlaubt 30 je Minute.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SearchRun;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Grenzen einer Suche.</summary>
  TAtlasIssueSearchLimits = record
    /// <summary>Wartezeit nach der letzten Eingabe und Mindestabstand zweier Suchen.</summary>
    DelayMs: Integer;
    /// <summary>Höchstens so viele Treffer je Anfrage.</summary>
    MaxResults: Integer;
    /// <summary>Ab so vielen Treffern entfällt die zweite Anfrage (TAtlasIssueSearchQuery.Wider).</summary>
    Enough: Integer;
    /// <summary>Zeitgrenze je Anfrage.</summary>
    TimeoutMs: Integer;
    /// <summary>Höchstens so viele Suchen in 60 s; 0 = ohne Grenze.</summary>
    MaxPerMinute: Integer;
    /// <summary>Befehlspalette (#1270): 300 ms, 20 Treffer, 5 s, ohne Minutengrenze.</summary>
    class function Palette: TAtlasIssueSearchLimits; static;
    /// <summary>Dialog „Issue anlegen“ (#3805): 600 ms, 10 Treffer, genug ab 5, 5 s, 10 Suchen je Minute.</summary>
    class function NewIssue: TAtlasIssueSearchLimits; static;
  end;

  /// <summary>Gleitendes Fenster von 60 s mit Zeit von außen (Millisekunden, monoton).</summary>
  TAtlasIssueSearchBudget = class
  private
    FMaxPerMinute: Integer;
    /// <summary>Zeiten der letzten Suchen, höchstens FMaxPerMinute, älteste zuerst.</summary>
    FUsed: TArray<UInt64>;
  public
    /// <summary>Höchstens AMaxPerMinute Suchen in 60 s; 0 = ohne Grenze.</summary>
    constructor Create(AMaxPerMinute: Integer);
    /// <summary>Ist in den letzten 60 s noch eine Suche frei?</summary>
    function HasRoom(ANowMs: UInt64): Boolean;
    /// <summary>Eine Suche verbraucht.</summary>
    procedure Use(ANowMs: UInt64);
  end;

  /// <summary>Eine Suche beim Tracker; im Hintergrund aufzurufen.</summary>
  TAtlasIssueSearchRun = class
  private
    /// <summary>ASecond ohne die Kennungen aus AFirst an AFirst anhängen.</summary>
    class function Joined(const AFirst, ASecond: TArray<TAtlasTrackerIssue>): TArray<TAtlasTrackerIssue>; static;
  public
    /// <summary>Kennung nachschlagen bzw. Text suchen; zu wenige Treffer: zweite Anfrage mit AQuery.Wider. False mit
    /// AError, wenn die erste Anfrage scheitert; scheitert nur die zweite, bleiben die Treffer der ersten. Die
    /// Zeitgrenze steht in ALimits, nicht in ACall.</summary>
    class function Fetch(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
      const AQuery: TAtlasIssueSearchQuery; const ALimits: TAtlasIssueSearchLimits;
      out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch;

const
  cMinuteMs = 60000;

{ TAtlasIssueSearchLimits }

class function TAtlasIssueSearchLimits.Palette: TAtlasIssueSearchLimits;
begin
  Result := Default(TAtlasIssueSearchLimits);
  Result.DelayMs := TAtlasIssuePaletteSearch.cDelayMs;
  Result.MaxResults := TAtlasIssuePaletteSearch.cMaxResults;
  Result.TimeoutMs := TAtlasIssuePaletteSearch.cTimeoutMs;
end;

class function TAtlasIssueSearchLimits.NewIssue: TAtlasIssueSearchLimits;
const
  cDelayMs = 600;
  cMaxResults = 10;
  cEnough = 5;
  cTimeoutMs = 5000;
  cMaxPerMinute = 10;
begin
  Result.DelayMs := cDelayMs;
  Result.MaxResults := cMaxResults;
  Result.Enough := cEnough;
  Result.TimeoutMs := cTimeoutMs;
  Result.MaxPerMinute := cMaxPerMinute;
end;

{ TAtlasIssueSearchBudget }

constructor TAtlasIssueSearchBudget.Create(AMaxPerMinute: Integer);
begin
  inherited Create;
  FMaxPerMinute := AMaxPerMinute;
end;

function TAtlasIssueSearchBudget.HasRoom(ANowMs: UInt64): Boolean;
begin
  // Use hält höchstens FMaxPerMinute Zeiten: Voll ist das Fenster, solange die älteste davon noch darin liegt.
  Result := (FMaxPerMinute <= 0) or (Length(FUsed) < FMaxPerMinute) or (FUsed[0] + cMinuteMs <= ANowMs);
end;

procedure TAtlasIssueSearchBudget.Use(ANowMs: UInt64);
begin
  if FMaxPerMinute <= 0 then
  begin
    Exit;
  end;
  if Length(FUsed) >= FMaxPerMinute then
  begin
    Delete(FUsed, 0, Length(FUsed) - FMaxPerMinute + 1);
  end;
  FUsed := FUsed + [ANowMs];
end;

{ TAtlasIssueSearchRun }

class function TAtlasIssueSearchRun.Joined(const AFirst, ASecond: TArray<TAtlasTrackerIssue>):
  TArray<TAtlasTrackerIssue>;
var
  mIssue, mKnown: TAtlasTrackerIssue;
  mFound: Boolean;
begin
  Result := Copy(AFirst);
  for mIssue in ASecond do
  begin
    mFound := False;
    for mKnown in Result do
    begin
      mFound := mFound or SameText(mKnown.Key, mIssue.Key);
    end;
    if not mFound then
    begin
      Result := Result + [mIssue];
    end;
  end;
end;

class function TAtlasIssueSearchRun.Fetch(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
  const AQuery: TAtlasIssueSearchQuery; const ALimits: TAtlasIssueSearchLimits;
  out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
var
  mCall: TAtlasTrackerCall;
  mIssue: TAtlasTrackerIssue;
  mMore: TArray<TAtlasTrackerIssue>;
  mIgnored: TAtlasCiFetchError;
begin
  AIssues := nil;
  if AQuery.Kind = TAtlasIssueSearchKind.Key then
  begin
    Result := AProvider.Lookup(ACall.Target, ACall.Transport, AQuery.Key, ALimits.TimeoutMs, mIssue, AError);
    if Result then
    begin
      AIssues := [mIssue];
    end;
    Exit;
  end;
  mCall := TAtlasTrackerCall.Create(ACall.Target, ACall.Transport, ALimits.TimeoutMs);
  Result := AProvider.Search(mCall, AQuery.Text, ALimits.MaxResults, AIssues, AError);
  // Eine abgebrochene Suche schickt auch die zweite Anfrage nicht mehr: Der Transport merkt sich den Abbruch.
  if Result and (AQuery.Wider <> '') and (Length(AIssues) < ALimits.Enough) and
    AProvider.Search(mCall, AQuery.Wider, ALimits.MaxResults, mMore, mIgnored) then
  begin
    AIssues := Joined(AIssues, mMore);
  end;
end;

end.
