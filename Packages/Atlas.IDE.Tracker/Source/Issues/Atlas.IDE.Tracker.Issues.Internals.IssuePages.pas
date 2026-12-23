/// <summary>Seitenweises Lesen einer Liste des Trackers in einer gemeinsamen Zeitgrenze.</summary>
/// <remarks>
/// Gemeinsam für GitHub (page=n) und YouTrack ($skip=n) (#2139): Eine Seite mit
/// weniger als cPageSize Einträgen ist die letzte. Fehlt eine Seite, ist sie
/// kein JSON-Array oder reicht die Zeit nicht, gilt die ganze Liste als nicht
/// gelesen. Ist der Hintergrund-Thread beendet (Atlas wird entladen), kommt
/// keine weitere Seite.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuePages;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Nimmt die Einträge einer Seite auf; False beendet das Lesen (genug Einträge).</summary>
  TAtlasIssuePageTake = reference to function(AItems: TJSONArray): Boolean;

  /// <summary>Liest eine Liste Seite für Seite.</summary>
  TAtlasIssuePages = class
  public const
    /// <summary>Einträge je Seite (größte Seite der REST-API von GitHub).</summary>
    cPageSize = 100;
    /// <summary>Zeitgrenze je Seite, höchstens der Rest der ganzen Abfrage.</summary>
    cPageTimeoutMs = 15000;
  public
    /// <summary>Liest höchstens AMaxPages Seiten unter den Adressen AUrlOf(0), AUrlOf(1) … und reicht jede an
    /// ATake. True, wenn keine Seite fehlte; sonst nennt AError den Grund. AWatch läuft seit dem Beginn der
    /// Abfrage, ACall.TimeoutMs gilt für alle Seiten zusammen.</summary>
    class function Read(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; AMaxPages: Integer;
      const AUrlOf: TFunc<Integer, string>; const ATake: TAtlasIssuePageTake;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Wie Read; ein Fehler trägt dazu den Status und die Meldung von GitHub (#2434).</summary>
    class function ReadPages(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; AMaxPages: Integer;
      const AUrlOf: TFunc<Integer, string>; const ATake: TAtlasIssuePageTake): TAtlasTrackerWriteResult; static;
    /// <summary>Adressen der Seiten von AUrl (mit Query) für ReadPages: AUrl&amp;page=1, 2 …</summary>
    class function PageUrls(const AUrl: string): TFunc<Integer, string>; static;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi;

/// <summary>Soll der laufende Hintergrund-Thread enden?</summary>
function Cancelled: Boolean;
begin
  // CheckTerminated wirft im Hauptthread und in fremden Threads; dort gibt es nichts abzubrechen.
  Result := not TThread.CurrentThread.ExternalThread and TThread.CheckTerminated;
end;

/// <summary>Holt die Seite AUrl in der restlichen Zeit; Fehler ohne Zeit oder Antwort 200.</summary>
function FetchPage(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AUrl: string;
  out AText: string): TAtlasTrackerWriteResult;
var
  mRest, mStatus: Integer;
begin
  AText := '';
  mRest := Min(TAtlasIssuePages.cPageTimeoutMs, TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs));
  if (mRest <= 0) or Cancelled then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, ''));
  end;
  Result := TAtlasGitHubApi.GetAnswer(ACall.Transport, AUrl, mRest, AText, mStatus);
end;

{ TAtlasIssuePages }

class function TAtlasIssuePages.Read(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; AMaxPages: Integer;
  const AUrlOf: TFunc<Integer, string>; const ATake: TAtlasIssuePageTake; out AError: TAtlasCiFetchError): Boolean;
begin
  AError := ReadPages(ACall, AWatch, AMaxPages, AUrlOf, ATake).Error;
  Result := AError = TAtlasCiFetchError.None;
end;

class function TAtlasIssuePages.PageUrls(const AUrl: string): TFunc<Integer, string>;
begin
  Result :=
    function(APage: Integer): string
    begin
      Result := AUrl + '&page=' + IntToStr(APage + 1);
    end;
end;

class function TAtlasIssuePages.ReadPages(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
  AMaxPages: Integer; const AUrlOf: TFunc<Integer, string>;
  const ATake: TAtlasIssuePageTake): TAtlasTrackerWriteResult;
var
  mPage: Integer;
  mText: string;
  mItems: TJSONArray;
  mMore: Boolean;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  mPage := 0;
  mMore := True;
  while mMore and (mPage < AMaxPages) do
  begin
    Result := FetchPage(ACall, AWatch, AUrlOf(mPage), mText);
    if not Result.Succeeded then
    begin
      Exit;
    end;
    mItems := TJsonRead.ParseArray(mText);
    try
      if mItems = nil then
      begin
        Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, TAtlasHttpStatus.cOk, ''));
      end;
      mMore := ATake(mItems) and (mItems.Count >= cPageSize);
    finally
      mItems.Free;
    end;
    Inc(mPage);
  end;
end;

end.
