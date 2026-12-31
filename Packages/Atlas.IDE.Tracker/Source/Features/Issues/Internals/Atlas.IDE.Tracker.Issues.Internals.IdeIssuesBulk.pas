/// <summary>Auswahl in „Meine Issues“ hinter der Kachel (#3804): Tracker je Zeile, alle Treffer, Dialog.</summary>
/// <remarks>
/// - Ein Befehl geht an einen Tracker. YouTrack nimmt Issues aller Projekte
///   eines Servers in einem Befehl, GitHub nur die eines Repositorys.
/// - Zwischen Auswählen und Befehl kann ein Projekt einen anderen Tracker
///   bekommen. „#12“ wäre dort ein anderes Issue: Dann geht nichts hinaus.
/// - Alle Treffer kommen im Hintergrund über dieselbe Adresse wie die Liste der
///   Kachel, nur mit höherer Grenze, ohne Pull Requests.
/// - Geht das Modul, hält Stop den offenen Dialog an; danach ist alles
///   wirkungslos.
/// - Protokoll anonym: Anbieter, Anzahl und Fehlerart.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeIssuesBulk;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeBulkSession,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryInfo,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Was „Meine Issues“ beiträgt; alle Felder sind gesetzt.</summary>
  TAtlasIssuesBulkHooks = record
    /// <summary>Anbieter und Transport mit Token, für Dialog und Treffer; der Transport auch im Hintergrund.</summary>
    Tracker: TAtlasQueryAssistHooks;
    /// <summary>Tracker eines Projekts mit seiner gewählten Abfrage.</summary>
    Target: TFunc<string, TAtlasTrackerTarget>;
    /// <summary>Hintergrundarbeit; endet mit dem Modul.</summary>
    Run: TAtlasQueryInfoRunHook;
    /// <summary>Tracker jetzt neu abfragen.</summary>
    Refresh: TProc;
  end;

  /// <summary>Setzt IAtlasIssuesBulk über Anbieter, Hintergrundarbeit und Dialog um.</summary>
  TAtlasIdeIssuesBulk = class(TInterfacedObject, IAtlasIssuesBulk)
  public const
    /// <summary>Zeitgrenze der Anfrage nach allen Treffern.</summary>
    cHitsTimeoutMs = 10000;
  private
    /// <summary>Beiträge von „Meine Issues“.</summary>
    FHooks: TAtlasIssuesBulkHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    /// <summary>Stop war da.</summary>
    FStopped: Boolean;
    /// <summary>Sitzung des offenen Dialogs; nil ohne.</summary>
    FSession: TAtlasIdeBulkSession;
    /// <summary>Tracker APlace zu ATarget: gleicher Wert = ein Befehl für beide; '' ohne Befehle.</summary>
    function PlaceOf(const ATarget: TAtlasTrackerTarget): string;
  public
    /// <summary>Auswahl über AHooks. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssuesBulkHooks; const AEnvironment: IAtlasTrackerEnvironment);
    { IAtlasIssuesBulk }
    /// <inheritdoc/>
    function Offered: Boolean;
    /// <inheritdoc/>
    function Rows(const AView: TAtlasIssuesView): TArray<TAtlasPickRow>;
    /// <inheritdoc/>
    procedure AllHits(const AProject, APlace: string; const ADone: TAtlasPickHitsProc);
    /// <inheritdoc/>
    function Apply(const AProject, APlace, ASource: string; const AIssues: TArray<TAtlasBulkIssue>):
      TAtlasBulkResult;
    /// <summary>Beim Abmelden des Moduls: Lauf und Prüfung des offenen Dialogs beenden, Haken lösen; danach
    /// wirkungslos.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Access;

const
  /// <summary>Protokollzeile zu einer gescheiterten Anfrage.</summary>
  cLogHits = 'Issues: alle Treffer bei %s nicht geholt (%s)'; // german-ok: Protokoll
  /// <summary>Trennt die Teile eines Trackers.</summary>
  cPlaceSeparator = '|';

/// <summary>Kennung und Titel von AIssues.</summary>
function PickedOf(const AIssues: TArray<TAtlasTrackerIssue>): TArray<TAtlasBulkIssue>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    Result[mIndex] := TAtlasBulkIssue.Create(AIssues[mIndex].Key, AIssues[mIndex].Title);
  end;
end;

/// <summary>Projekt der Zeile AIndex von AView.</summary>
function ProjectAt(const AView: TAtlasIssuesView; AIndex: Integer): string;
var
  mOrigin: TAtlasIssuesOrigin;
  mGroup: Integer;
begin
  Result := AView.Project;
  if AView.Together.OriginOf(AIndex, mOrigin) then
  begin
    Exit(mOrigin.Project);
  end;
  mGroup := TAtlasMyIssues.GroupOf(AView, AIndex);
  if mGroup >= 0 then
  begin
    Result := AView.Groups[mGroup].Project;
  end;
end;

/// <summary>Fragt AProvider nach allen Treffern der Abfrage von ACall; läuft im Hintergrund.</summary>
function HitsOf(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
  out AIssues: TArray<TAtlasTrackerIssue>): TAtlasCiFetchError;
var
  mStatus: Integer;
  mText: string;
begin
  AIssues := nil;
  if ACall.Transport = nil then
  begin
    Exit(TAtlasCiFetchError.NoCredentials);
  end;
  if not ACall.Transport.Get(AProvider.ListUrl(ACall.Target, cAtlasPickMaxHits), ACall.TimeoutMs, mStatus, mText,
    Result) then
  begin
    Exit;
  end;
  case mStatus of
    TAtlasHttpStatus.cOk:
      if not AProvider.ParseList(mText, cAtlasPickMaxHits, AIssues) then
      begin
        Result := TAtlasCiFetchError.Invalid;
      end;
    TAtlasHttpStatus.cUnauthorized, TAtlasHttpStatus.cForbidden:
      Result := TAtlasCiFetchError.Unauthorized;
  else
    Result := TAtlasCiFetchError.Network;
  end;
end;

{ TAtlasIdeIssuesBulk }

constructor TAtlasIdeIssuesBulk.Create(const AHooks: TAtlasIssuesBulkHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
end;

procedure TAtlasIdeIssuesBulk.Stop;
begin
  FStopped := True;
  FHooks := Default(TAtlasIssuesBulkHooks);
  if FSession <> nil then
  begin
    FSession.Stop;
  end;
end;

function TAtlasIdeIssuesBulk.Offered: Boolean;
begin
  Result := not FStopped and TAtlasTrackerIssuesSettings.Current.IssuesBulkCommands;
end;

function TAtlasIdeIssuesBulk.PlaceOf(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if not ATarget.Configured or
    not Supports(FHooks.Tracker.Provider(ATarget.Provider), IAtlasTrackerBulkCommands) then
  begin
    Exit;
  end;
  Result := ATarget.Provider + cPlaceSeparator + ATarget.Server;
  // Kennungen von YouTrack sind auf dem ganzen Server eindeutig, „#12“ nur im Repository.
  if ATarget.Provider <> TAtlasTrackerTarget.cYouTrack then
  begin
    Result := Result + cPlaceSeparator + ATarget.Project;
  end;
  Result := Result.ToLowerInvariant;
end;

function TAtlasIdeIssuesBulk.Rows(const AView: TAtlasIssuesView): TArray<TAtlasPickRow>;
var
  mIndex: Integer;
  mProject, mLast, mPlace: string;
begin
  Result := nil;
  if FStopped then
  begin
    Exit;
  end;
  SetLength(Result, Length(AView.Items));
  mLast := '';
  mPlace := '';
  for mIndex := 0 to High(Result) do
  begin
    mProject := ProjectAt(AView, mIndex);
    if (mIndex = 0) or (mProject <> mLast) then
    begin
      mPlace := PlaceOf(FHooks.Target(mProject));
      mLast := mProject;
    end;
    Result[mIndex] := TAtlasPickRow.Create(mPlace, mProject, AView.Items[mIndex].Key, AView.Items[mIndex].Title);
  end;
end;

procedure TAtlasIdeIssuesBulk.AllHits(const AProject, APlace: string; const ADone: TAtlasPickHitsProc);
var
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasTrackerTransportHook;
  mCall: TAtlasTrackerCall;
  mDone: TAtlasPickHitsProc;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  if FStopped then
  begin
    Exit;
  end;
  mCall := TAtlasTrackerCall.Create(FHooks.Target(AProject), nil, cHitsTimeoutMs);
  if PlaceOf(mCall.Target) <> APlace then
  begin
    ADone(nil, TAtlasBulkMessages.Text(TAtlasBulkMessageId.OtherTracker));
    Exit;
  end;
  mProvider := FHooks.Tracker.Provider(mCall.Target.Provider);
  if mProvider = nil then
  begin
    ADone(nil, TAtlasBulkMessages.HitsProblem(TAtlasCiFetchError.UnknownProvider));
    Exit;
  end;
  mTransport := FHooks.Tracker.Transport;
  mDone := ADone;
  // Endet die Arbeit mit einer Ausnahme, gilt das als Netzfehler.
  mError := TAtlasCiFetchError.Network;
  if not FHooks.Run(
    procedure
    begin
      mCall.Transport := mTransport(mProvider, mCall.Target);
      mError := HitsOf(mProvider, mCall, mIssues);
      mCall.Transport := nil;
    end,
    procedure
    begin
      if mError <> TAtlasCiFetchError.None then
      begin
        TAtlasGuard.Log(Format(cLogHits, [mCall.Target.Provider, TAtlasCiBuild.ErrorKey(mError)]));
        mDone(nil, TAtlasBulkMessages.HitsProblem(mError));
      end
      else if mIssues = nil then
      begin
        mDone(nil, TAtlasBulkMessages.Text(TAtlasBulkMessageId.NoHits));
      end
      else
      begin
        mDone(PickedOf(mIssues), '');
      end;
    end) then
  begin
    ADone(nil, TAtlasBulkMessages.HitsProblem(TAtlasCiFetchError.Network));
  end;
end;

function TAtlasIdeIssuesBulk.Apply(const AProject, APlace, ASource: string;
  const AIssues: TArray<TAtlasBulkIssue>): TAtlasBulkResult;
var
  mRequest: TAtlasBulkRequest;
  mSession: TAtlasIdeBulkSession;
  mKeep: IAtlasBulkSession;
begin
  Result := TAtlasBulkResult.Untouched(AIssues);
  if not Offered or (FSession <> nil) or (AIssues = nil) then
  begin
    Exit;
  end;
  mRequest := Default(TAtlasBulkRequest);
  mRequest.Source := ASource;
  mRequest.Target := FHooks.Target(AProject);
  if PlaceOf(mRequest.Target) <> APlace then
  begin
    Result.Stay := nil;
    Result.Summary := TAtlasBulkMessages.Text(TAtlasBulkMessageId.OtherTracker);
    Exit;
  end;
  // Der Befehl gilt den Issues, nicht der Abfrage.
  mRequest.Target.Query := '';
  mRequest.Issues := AIssues;
  mSession := TAtlasIdeBulkSession.Create(mRequest.Target, FHooks.Tracker);
  mKeep := mSession;
  FSession := mSession;
  try
    Result := FEnvironment.Views.Bulk.Execute(mRequest, mKeep);
  finally
    FSession := nil;
    mSession.Stop;
  end;
  // Nach jedem Lauf: Auch ohne Antwort kann der Tracker geändert haben.
  if not FStopped and (Result.Summary <> '') then
  begin
    FHooks.Refresh();
  end;
end;

end.
