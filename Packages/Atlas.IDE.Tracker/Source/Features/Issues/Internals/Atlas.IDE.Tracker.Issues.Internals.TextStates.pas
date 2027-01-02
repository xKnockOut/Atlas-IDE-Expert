/// <summary>Zustände hinter den Issue-Kennungen im Text: aus dem Zwischenspeicher, Unbekanntes nacheinander
/// nachladen (#2645).</summary>
/// <remarks>
/// Zustände hinter den Issue-Kennungen im Fenster „Atlas-Issue“ (#2645), ohne VCL und Open Tools API. StateOf liest
/// nur den Zwischenspeicher. Load fragt die Kennungen, deren Stand fehlt oder nicht mehr frisch ist, über die
/// Kurzabfrage des Hovers (IAtlasIssueLookups, #1265) ab:
/// - nacheinander, damit nie zwei Abfragen zugleich an eine Verbindung gehen, und höchstens cMaxLookups je Issue
///   (Ratenbegrenzung);
/// - ist ein Tracker nicht erreichbar oder ohne Zugang, fragt Atlas seine übrigen Kennungen nicht mehr; eine nicht
///   gefundene Kennung hält die anderen nicht auf;
/// - erst am Ende meldet AOnChanged einmal, falls ein Zustand dazugekommen ist.
/// Load eines anderen Issues und Cancel verwerfen, was noch wartet. Hat Cancel ein laufendes Nachladen getroffen
/// (Missed), holt CatchUp es nach, sobald das Fenster wieder zu sehen ist; Reset vergisst es.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TextStates;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks;

type
  /// <summary>Zustände zu Kennungen, mit Nachladen im Hintergrund.</summary>
  TAtlasIssueTextStates = class
  public const
    /// <summary>So viele Kennungen fragt Atlas je gezeigtem Issue höchstens nach.</summary>
    cMaxLookups = 20;
  private
    FLookups: IAtlasIssueLookups;
    FOnChanged: TProc;
    FQueue: TArray<TAtlasIssueTextLink>;
    /// <summary>Zählt Load und Cancel; ältere Antworten zählen nicht.</summary>
    FRun: Integer;
    /// <summary>Seit Load ist ein Zustand dazugekommen.</summary>
    FFound: Boolean;
    /// <summary>Eine Kurzabfrage dieses Durchgangs läuft.</summary>
    FAsking: Boolean;
    /// <summary>Schreibzugriff nur intern; siehe Missed.</summary>
    FMissed: Boolean;
    /// <summary>Kennungen ALinks nachladen, soweit nötig. AFound: am Ende auf jeden Fall melden.</summary>
    procedure Start(const ALinks: TArray<TAtlasIssueTextLink>; AFound: Boolean);
    /// <summary>Nächste Kennung abfragen; ohne weitere Ende melden.</summary>
    procedure Next;
    /// <summary>Kurzabfrage zu ALink für den Durchgang ARun starten.</summary>
    procedure Ask(const ALink: TAtlasIssueTextLink; ARun: Integer);
    /// <summary>Antwort zu ALink aus dem Durchgang ARun.</summary>
    procedure Answered(const ALink: TAtlasIssueTextLink; ARun: Integer; ASucceeded: Boolean;
      AError: TAtlasCiFetchError);
    /// <summary>Wartende Kennungen des Servers AServer verwerfen.</summary>
    procedure DropServer(const AServer: string);
  public
    /// <summary>Kurzabfrage ALookups; AOnChanged im Hauptthread, wenn neue Zustände da sind.</summary>
    constructor Create(const ALookups: IAtlasIssueLookups; const AOnChanged: TProc);
    /// <summary>Zustand von ALink aus dem Zwischenspeicher zum Zeigen; '' = unbekannt.</summary>
    function StateOf(const ALink: TAtlasIssueTextLink): string;
    /// <summary>Kennungen ALinks des gezeigten Issues nachladen, soweit nötig; Wartendes entfällt.</summary>
    procedure Load(const ALinks: TArray<TAtlasIssueTextLink>);
    /// <summary>Wartendes verwerfen; eine laufende Antwort zählt nicht mehr.</summary>
    procedure Cancel;
    /// <summary>Nach einem Abbruch (Missed) die Kennungen ALinks nachholen; sonst nichts.</summary>
    procedure CatchUp(const ALinks: TArray<TAtlasIssueTextLink>);
    /// <summary>Wie Cancel, und nichts bleibt nachzuholen: Ein anderes Issue wird gezeigt.</summary>
    procedure Reset;
    /// <summary>Cancel hat ein Nachladen abgebrochen, das seither niemand nachgeholt hat.</summary>
    property Missed: Boolean read FMissed;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.NoticeText;

{ TAtlasIssueTextStates }

constructor TAtlasIssueTextStates.Create(const ALookups: IAtlasIssueLookups; const AOnChanged: TProc);
begin
  inherited Create;
  FLookups := ALookups;
  FOnChanged := AOnChanged;
end;

function TAtlasIssueTextStates.StateOf(const ALink: TAtlasIssueTextLink): string;
var
  mDetails: TAtlasTrackerDetails;
begin
  Result := '';
  if FLookups.Peek(ALink.Target, ALink.Key, mDetails) then
  begin
    Result := TAtlasTrackerNoticeText.StateText(mDetails.State);
  end;
end;

procedure TAtlasIssueTextStates.Load(const ALinks: TArray<TAtlasIssueTextLink>);
begin
  Start(ALinks, False);
end;

procedure TAtlasIssueTextStates.CatchUp(const ALinks: TArray<TAtlasIssueTextLink>);
begin
  if FMissed then
  begin
    // Was vor und kurz nach dem Abbruch ankam, steht im Zwischenspeicher, aber noch nicht im Fenster.
    Start(ALinks, True);
  end;
end;

procedure TAtlasIssueTextStates.Start(const ALinks: TArray<TAtlasIssueTextLink>; AFound: Boolean);
var
  mLink: TAtlasIssueTextLink;
  mDetails: TAtlasTrackerDetails;
begin
  Reset;
  FFound := AFound;
  for mLink in ALinks do
  begin
    if (Length(FQueue) < cMaxLookups) and
      not (FLookups.Peek(mLink.Target, mLink.Key, mDetails) and FLookups.Fresh(mDetails)) then
    begin
      FQueue := FQueue + [mLink];
    end;
  end;
  Next;
end;

procedure TAtlasIssueTextStates.Cancel;
begin
  Inc(FRun);
  FQueue := nil;
  FMissed := FMissed or FAsking;
  FAsking := False;
end;

procedure TAtlasIssueTextStates.Reset;
begin
  Cancel;
  FMissed := False;
end;

procedure TAtlasIssueTextStates.Next;
var
  mLink: TAtlasIssueTextLink;
begin
  if Length(FQueue) > 0 then
  begin
    mLink := FQueue[0];
    Delete(FQueue, 0, 1);
    Ask(mLink, FRun);
  end
  else if FFound and Assigned(FOnChanged) then
  begin
    FFound := False;
    FOnChanged();
  end;
end;

procedure TAtlasIssueTextStates.Ask(const ALink: TAtlasIssueTextLink; ARun: Integer);
var
  mLink: TAtlasIssueTextLink;
begin
  // Eigene Routine: Die anonyme Methode fängt nur ihre Argumente.
  mLink := ALink;
  FAsking := True;
  FLookups.Lookup(mLink.Target, mLink.Key,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    begin
      Answered(mLink, ARun, ASucceeded, AError);
    end);
end;

procedure TAtlasIssueTextStates.Answered(const ALink: TAtlasIssueTextLink; ARun: Integer; ASucceeded: Boolean;
  AError: TAtlasCiFetchError);
begin
  if ARun <> FRun then
  begin
    Exit;
  end;
  FAsking := False;
  FFound := FFound or ASucceeded;
  if not ASucceeded and (AError <> TAtlasCiFetchError.NotFound) then
  begin
    DropServer(ALink.Target.Server);
  end;
  Next;
end;

procedure TAtlasIssueTextStates.DropServer(const AServer: string);
var
  mLink: TAtlasIssueTextLink;
  mKept: TArray<TAtlasIssueTextLink>;
begin
  mKept := nil;
  for mLink in FQueue do
  begin
    if mLink.Target.Server <> AServer then
    begin
      mKept := mKept + [mLink];
    end;
  end;
  FQueue := mKept;
end;

end.
