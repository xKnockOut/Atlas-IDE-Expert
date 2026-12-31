/// <summary>Pull Requests zu einem Commit für den Hover: Repository finden, im Hintergrund fragen, merken.</summary>
/// <remarks>
/// Pull Requests zu einem Commit für den Hover der Zeilenhistorie (#2588):
/// View liest den Zwischenspeicher und stößt höchstens eine Abfrage je Commit
/// an. Alles Fremde (Netz, Hintergrund, Uhr, Verbindungen, origin) kommt über
/// TAtlasCommitPullHooks. Anbieter und Zugang holt noch der Hauptthread, der
/// Hintergrund bekommt nur die fertigen Interfaces. Fehler bleiben still: Der
/// Hover zeigt dann, was er ohne diese Abfrage zeigt. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommitPulls;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.CommitPullCache,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Womit der Hintergrund fragt.</summary>
  TAtlasCommitPullSource = record
    /// <summary>Anbieter; nil, wenn er keine Pull Requests zu Commits kennt.</summary>
    Provider: IAtlasTrackerCommitPulls;
    /// <summary>Zugang mit Token; nil ohne Token.</summary>
    Transport: IAtlasCiTransport;
  end;

  /// <summary>Anbieter und Zugang zum Repository; läuft im Hauptthread, ohne Netz.</summary>
  TAtlasCommitPullConnect = reference to function(const ATarget: TAtlasTrackerTarget): TAtlasCommitPullSource;
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread, auch nach einer Ausnahme in AWork (nicht mehr nach
  /// dem Anhalten); False, wenn nichts startet.</summary>
  TAtlasCommitPullRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was die Abfrage von außen braucht; alle gesetzt.</summary>
  TAtlasCommitPullHooks = record
    /// <summary>Anbieter und Zugang.</summary>
    Connect: TAtlasCommitPullConnect;
    /// <summary>Hintergrund.</summary>
    Run: TAtlasCommitPullRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Eingetragene Verbindungen zu Trackern.</summary>
    Connections: TFunc<TArray<TAtlasTrackerConnection>>;
    /// <summary>URL von origin zu einem Ordner; '' ohne.</summary>
    Origin: TFunc<string, string>;
  end;

  /// <summary>Pull Requests zu einem Commit mit Zwischenspeicher.</summary>
  TAtlasIdeCommitPulls = class(TInterfacedObject, IAtlasCommitPulls)
  public const
    /// <summary>So viele Sekunden gilt das gelesene origin eines Ordners.</summary>
    cOriginSeconds = 60;
    /// <summary>Zeitgrenze einer Anfrage in Millisekunden.</summary>
    cTimeoutMs = 10000;
  private type
    /// <summary>Laufende Abfrage.</summary>
    TJob = record
      /// <summary>Repository.</summary>
      Target: TAtlasTrackerTarget;
      /// <summary>Ganzer Hash.</summary>
      Commit: string;
      /// <summary>Zeit des Commits (UTC).</summary>
      Date: TDateTime;
      /// <summary>Schlüssel in FRunning.</summary>
      Id: string;
      /// <summary>Meldung an den Hover.</summary>
      Changed: TProc;
    end;
    /// <summary>Ergebnis einer Abfrage.</summary>
    TAnswer = record
      /// <summary>Kam eine Antwort?</summary>
      Ok: Boolean;
      /// <summary>Fehler ohne Antwort.</summary>
      Error: TAtlasCiFetchError;
      /// <summary>Pull Requests zum Commit.</summary>
      Pulls: TArray<TAtlasCommitPull>;
    end;
  private
    FHooks: TAtlasCommitPullHooks;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    FFolder: string;
    FCache: TAtlasCommitPullCache;
    FRunning: TList<string>;
    FPruned: Boolean;
    FOriginFolder: string;
    FOrigin: string;
    FOriginAt: TDateTime;
    /// <summary>URL von origin zu AFolder, höchstens cOriginSeconds alt.</summary>
    function OriginOf(const AFolder: string): string;
    /// <summary>AAnswer zu AJob merken und bei Neuem melden.</summary>
    procedure Finished(const AJob: TJob; const AAnswer: TAnswer);
    /// <summary>AJob im Hintergrund starten; False, wenn nichts startet.</summary>
    function Start(const AJob: TJob): Boolean;
    /// <summary>Abfrage zu AAsk im Repository ATarget anstoßen, wenn sie fällig ist und nicht schon läuft.</summary>
    procedure Ask(const AAsk: TAtlasCommitPullAsk; const ATarget: TAtlasTrackerTarget; const AChanged: TProc);
  public
    /// <summary>AFolder: Ordner des Zwischenspeichers; '' = nur im Speicher. AFiles: Dateizugriff.</summary>
    constructor Create(const AHooks: TAtlasCommitPullHooks; const AFolder: string; const AFiles: IAtlasTrackerFiles);
    destructor Destroy; override;
    /// <inheritdoc/>
    function View(const AAsk: TAtlasCommitPullAsk; const AChanged: TProc): TAtlasCommitPullView;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Tracker.Issues.Internals.CommitPullPlan,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls;

const
  cSecondsPerDay = 24 * 60 * 60;

/// <summary>Pull Requests zu ACommit im Repository ATarget über ASource; ohne Anbieter oder Token kein Netz. Läuft im
/// Hintergrund.</summary>
function Fetch(const ASource: TAtlasCommitPullSource; const ATarget: TAtlasTrackerTarget; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
begin
  APulls := nil;
  if ASource.Provider = nil then
  begin
    AError := TAtlasCiFetchError.UnknownProvider;
    Exit(False);
  end;
  if ASource.Transport = nil then
  begin
    AError := TAtlasCiFetchError.Unauthorized;
    Exit(False);
  end;
  Result := ASource.Provider.CommitPulls(TAtlasTrackerCall.Create(ATarget, ASource.Transport,
    TAtlasIdeCommitPulls.cTimeoutMs), ACommit, APulls, AError);
end;

{ TAtlasIdeCommitPulls }

constructor TAtlasIdeCommitPulls.Create(const AHooks: TAtlasCommitPullHooks; const AFolder: string;
  const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FHooks := AHooks;
  FFolder := AFolder;
  FCache := TAtlasCommitPullCache.Create(AFolder, AFiles);
  FRunning := TList<string>.Create;
end;

destructor TAtlasIdeCommitPulls.Destroy;
begin
  FRunning.Free;
  FCache.Free;
  inherited;
end;

function TAtlasIdeCommitPulls.OriginOf(const AFolder: string): string;
var
  mNow: TDateTime;
begin
  mNow := FHooks.Now();
  if not TPathKeys.Same(AFolder, FOriginFolder) or (Abs(mNow - FOriginAt) * cSecondsPerDay >= cOriginSeconds) then
  begin
    FOrigin := FHooks.Origin(AFolder);
    FOriginFolder := AFolder;
    FOriginAt := mNow;
  end;
  Result := FOrigin;
end;

procedure TAtlasIdeCommitPulls.Finished(const AJob: TJob; const AAnswer: TAnswer);
var
  mBefore: TArray<TAtlasCommitPull>;
begin
  FRunning.Remove(AJob.Id);
  if not AAnswer.Ok then
  begin
    FCache.Failed(AJob.Target, AJob.Commit, AAnswer.Error, FHooks.Now());
    Exit;
  end;
  FCache.Get(AJob.Target, AJob.Commit, mBefore);
  FCache.Put(AJob.Target, AJob.Commit, AJob.Date, FHooks.Now(), AAnswer.Pulls);
  if (Length(mBefore) > 0) or (Length(AAnswer.Pulls) > 0) then
  begin
    AJob.Changed();
  end;
end;

function TAtlasIdeCommitPulls.Start(const AJob: TJob): Boolean;
var
  mKeep: IAtlasCommitPulls;
  mJob: TJob;
  mSource: TAtlasCommitPullSource;
  mAnswer: TAnswer;
  mPrune: string;
  mNow: TDateTime;
  mFiles: IAtlasTrackerFiles;
begin
  mFiles := FFiles;
  // Der Hintergrund hält das Objekt; nach dem Anhalten kommt nur die Meldung nicht mehr.
  mKeep := Self;
  mJob := AJob;
  mSource := FHooks.Connect(AJob.Target);
  // Bricht die Abfrage mit einer Ausnahme ab, fängt sie der Hintergrund: Dann gilt sie wie ohne Netz.
  mAnswer := Default(TAnswer);
  mAnswer.Error := TAtlasCiFetchError.Network;
  mNow := FHooks.Now();
  mPrune := '';
  if not FPruned then
  begin
    mPrune := FFolder;
  end;
  Result := FHooks.Run(
    procedure
    begin
      TAtlasCommitPullCache.Prune(mFiles, mPrune, mNow);
      mAnswer.Ok := Fetch(mSource, mJob.Target, mJob.Commit, mAnswer.Pulls, mAnswer.Error);
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        Finished(mJob, mAnswer);
      end;
    end);
  FPruned := FPruned or Result;
end;

procedure TAtlasIdeCommitPulls.Ask(const AAsk: TAtlasCommitPullAsk; const ATarget: TAtlasTrackerTarget;
  const AChanged: TProc);
var
  mJob: TJob;
begin
  mJob.Target := ATarget;
  mJob.Commit := AAsk.Commit;
  mJob.Date := AAsk.Date;
  mJob.Id := LowerCase(ATarget.Key + '|' + AAsk.Commit);
  mJob.Changed := AChanged;
  if FRunning.Contains(mJob.Id) or not FCache.Due(ATarget, AAsk.Commit, FHooks.Now()) then
  begin
    Exit;
  end;
  FRunning.Add(mJob.Id);
  if not Start(mJob) then
  begin
    FRunning.Remove(mJob.Id);
  end;
end;

function TAtlasIdeCommitPulls.View(const AAsk: TAtlasCommitPullAsk; const AChanged: TProc): TAtlasCommitPullView;
begin
  Result := Default(TAtlasCommitPullView);
  if TAtlasCommitPullPlan.TargetFor(AAsk.Target, FHooks.Connections(), OriginOf(AAsk.Folder), Result.Target) and
    (TAtlasGitHubCommitPulls.Url(Result.Target, AAsk.Commit) <> '') then
  begin
    Ask(AAsk, Result.Target, AChanged);
    FCache.Get(Result.Target, AAsk.Commit, Result.Pulls);
  end;
  Result.Keys := TAtlasCommitPullPlan.Keys(AAsk.Pattern, AAsk.Keys, Result.Target, Result.Pulls);
end;

end.
