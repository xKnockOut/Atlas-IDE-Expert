/// <summary>Kommentar-Editor in der IDE: was TAtlasCommentEditor je Tracker, Issue und Feld von der IDE
/// bekommt.</summary>
/// <remarks>
/// Kommentar-Editor in der IDE (#1278): was TAtlasCommentEditor von der IDE
/// bekommt, je Tracker, Issue und Feld; als IAtlasCommentAssist, sobald
/// Atlas.IDE.Tracker.Issues.Internals.IssuesHooks den Hook Adapt setzt.
/// - Benutzer für "@": über IAtlasTrackerPeople des Anbieters (YouTrack
///   /api/users, GitHub zuweisbare Benutzer), höchstens
///   TAtlasCommentEditing.cMaxSuggestions, im Hintergrund mit cTimeoutMs; dieselbe
///   Anfrage binnen TAtlasCommentPlan.cCacheMs ohne Netz.
/// - Issues für "#…" bzw. "ATL-…": wie die Befehlspalette (#1270, Search bzw.
///   Lookup); "ATL-" ohne Text zeigt die zuletzt geöffneten ohne Netz.
/// - Platzhalter: {issue} = Kennung, {branch}/{commit} aus der
///   Versionsverwaltung des Projektordners (TAtlasTrackerVcs.Run im Hintergrund),
///   {version} aus den Versionsinformationen des aktiven Projekts
///   (Dienst ProjectVersion der Shell, aktive Konfiguration und Plattform).
/// - Entwürfe in &lt;Zwischenspeicher&gt;\drafts.json (TAtlasCommentDrafts); die
///   Datei liest der Dienst einmal und schreibt sie bei jeder Änderung atomar.
/// - Eine neue Anfrage derselben Art ersetzt die alte, Cancel verwirft alle;
///   Antworten kommen im Hauptthread über TAtlasMainThread, nach Cancel oder
///   Stop nie.
/// - issues.commentEditor aus: Assist liefert nil, das Feld bleibt einfach.
/// - Protokoll anonym: Anbieter, Anzahl und Fehlerart, nie Suchtext, Kennung,
///   Kommentar oder Adresse.
/// Anbieter, Transport, zuletzt geöffnete Issues und Projektordner kommen über
/// Hooks („Meine Issues“).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeCommentAssist;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIdeCommentAssist = class;

  TAtlasCommentRecentHook = reference to function(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
  /// <summary>Macht aus der Hilfe eines Felds die Schnittstelle für den Editor; nil = keine Hilfe.</summary>
  TAtlasCommentAssistAdapt = reference to function(AAssist: TAtlasIdeCommentAssist): IAtlasCommentAssist;

  TAtlasCommentAssistHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Zuletzt in der Vorschau geöffnete Issues.</summary>
    Recent: TAtlasCommentRecentHook;
    /// <summary>Ordner des Projekts für {branch} und {commit}; '' ohne Projekt.</summary>
    Folder: TFunc<string>;
    /// <summary>Adapter auf IAtlasCommentAssist; ohne ihn liefert Assist nil.</summary>
    Adapt: TAtlasCommentAssistAdapt;
  end;

  /// <summary>Dienst hinter allen Kommentarfeldern: Entwurfsdatei, Zwischenspeicher der Benutzer, Threads.
  /// </summary>
  TAtlasIdeCommentService = class(TInterfacedObject)
  public const
    cTimeoutMs = 5000;
    cVcsTimeoutMs = 5000;
  private type
    TCachedUsers = record
      Users: TArray<TAtlasTrackerUser>;
      Tick: UInt64;
    end;
  private
    FHooks: TAtlasCommentAssistHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FStarted: Boolean;
    FFolder: string;
    FDrafts: TAtlasCommentDrafts;
    FDraftsLoaded: Boolean;
    FUsers: TDictionary<string, TCachedUsers>;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Datei der Entwürfe im Ordner des Dienstes; '' ohne Ordner.</summary>
    function DraftFile: string;
    /// <summary>Entwürfe einmal aus der Datei laden.</summary>
    procedure LoadDrafts;
    /// <summary>Entwürfe in die Datei schreiben.</summary>
    procedure SaveDrafts;
    /// <summary>Hintergrund-Threads freigeben; mit AWait auf ihr Ende warten.</summary>
    procedure ReleaseThreads(AWait: Boolean);
    /// <summary>Hintergrund-Thread AThread starten und halten.</summary>
    procedure AddWorker(AThread: TThread);
    /// <summary>Gemerkte Benutzer zu AKey, solange sie frisch sind.</summary>
    function CachedUsers(const AKey: string; out AUsers: TArray<TAtlasTrackerUser>): Boolean;
    /// <summary>Benutzer zu AKey merken (nur nach dem Start).</summary>
    procedure CacheUsers(const AKey: string; const AUsers: TArray<TAtlasTrackerUser>);
    /// <summary>Anbieter des Trackers ATarget; nil vor dem Start oder ohne.</summary>
    function ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
    /// <summary>Transport für AProvider und ATarget; nil vor dem Start oder ohne.</summary>
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    /// <summary>Zuletzt geöffnete Issues des Trackers ATarget.</summary>
    function RecentOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
    /// <summary>Ordner des aktiven Projekts; '' ohne.</summary>
    function ProjectFolder: string;
    /// <summary>Millisekunden seit dem Systemstart.</summary>
    class function NowMs: UInt64; static;
  public
    /// <summary>ACacheFolder: Ordner der Entwurfsdatei ('' = nur im Speicher). AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(const AHooks: TAtlasCommentAssistHooks; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Abbrechen, kurz auf die Threads warten, Hooks lösen; danach liefert Assist nil.</summary>
    procedure Stop;
    /// <summary>Für Tracker ATarget, Issue AKey und Feld AField (TAtlasCommentDrafts.Field…); nil mit
    /// issues.commentEditor aus oder nach Stop.</summary>
    function Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist;
    /// <summary>Entwurf löschen, ohne dass ein Feld gebunden ist (Kommentar gesendet, Feld inzwischen bei
    /// einem anderen Issue).</summary>
    procedure DeleteDraft(const ATarget: TAtlasTrackerTarget; const AKey, AField: string);
    /// <summary>issues.commentEditor an?</summary>
    class function Active: Boolean; static;
  end;

  /// <summary>Hilfe für ein Feld; erreicht den Editor, sobald die Shell sie freigibt (Hook Adapt).</summary>
  TAtlasIdeCommentAssist = class(TInterfacedObject, IAtlasCommentAssist)
  private
    FService: TAtlasIdeCommentService;
    FServiceRef: IInterface;
    FTarget: TAtlasTrackerTarget;
    FKey: string;
    FField: string;
    FUserGeneration: Integer;
    FIssueGeneration: Integer;
    FValueGeneration: Integer;
    FUserCancel: IAtlasCiCancel;
    FIssueCancel: IAtlasCiCancel;
    /// <summary>Laufende Suche nach Benutzern verwerfen.</summary>
    procedure CancelUsers;
    /// <summary>Laufende Suche nach Issues verwerfen.</summary>
    procedure CancelIssues;
    /// <summary>Antwort der Benutzersuche AGeneration: merken und an ADone, wenn sie noch zählt.</summary>
    procedure UsersAnswered(AGeneration: Integer; const AKey: string; ASucceeded: Boolean;
      const AUsers: TArray<TAtlasTrackerUser>; AError: TAtlasCiFetchError; const ADone: TAtlasCommentUsersDone);
    /// <summary>Antwort der Issue-Suche AGeneration an ADone, wenn sie noch zählt.</summary>
    procedure IssuesAnswered(AGeneration: Integer; ASucceeded: Boolean; const AIssues: TArray<TAtlasTrackerIssue>;
      AError: TAtlasCiFetchError; const ADone: TAtlasCommentIssuesDone);
    /// <summary>Werte der Platzhalter an ADone, wenn AGeneration noch zählt.</summary>
    procedure ValuesAnswered(AGeneration: Integer; const AValues: TAtlasCommentValues;
      const ADone: TAtlasCommentValuesDone);
    /// <summary>Lebt der Dienst noch (gestartet)?</summary>
    function Alive: Boolean;
    /// <summary>Version des aktiven Projekts in aktiver Konfiguration und Plattform; '' ohne
    /// Versionsinformationen.</summary>
    function VersionValue: string;
  public
    /// <summary>Hilfe für das Feld AField des Issues AKey beim Tracker ATarget über den Dienst AService.</summary>
    constructor Create(AService: TAtlasIdeCommentService; const ATarget: TAtlasTrackerTarget;
      const AKey, AField: string);
    destructor Destroy; override;
    { IAtlasCommentAssist }
    /// <inheritdoc/>
    function Target: TAtlasTrackerTarget;
    /// <inheritdoc/>
    function Snippets: TArray<TAtlasCommentSnippet>;
    /// <inheritdoc/>
    procedure FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
    /// <inheritdoc/>
    procedure FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
    /// <inheritdoc/>
    procedure Values(const ADone: TAtlasCommentValuesDone);
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
    /// <inheritdoc/>
    function DraftGroup: TAtlasCommentGroup;
    /// <inheritdoc/>
    procedure SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
    /// <inheritdoc/>
    procedure DeleteDraft;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Tracker.Issues.Internals.CommentPlan,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

{ TAtlasIdeCommentService }

constructor TAtlasIdeCommentService.Create(const AHooks: TAtlasCommentAssistHooks; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FFolder := ACacheFolder;
  FStarted := True;
  FDrafts := TAtlasCommentDrafts.Create;
  FUsers := TDictionary<string, TCachedUsers>.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasIdeCommentService.Destroy;
begin
  Stop;
  FWorkers.Free;
  FUsers.Free;
  FDrafts.Free;
  inherited;
end;

function TAtlasIdeCommentService.DraftFile: string;
begin
  Result := '';
  if FFolder <> '' then
  begin
    Result := TPath.Combine(FFolder, TAtlasCommentDrafts.cFileName);
  end;
end;

procedure TAtlasIdeCommentService.LoadDrafts;
begin
  if FDraftsLoaded then
  begin
    Exit;
  end;
  FDraftsLoaded := True;
  if DraftFile <> '' then
  begin
    FDrafts.LoadFromFile(DraftFile);
  end;
end;

procedure TAtlasIdeCommentService.SaveDrafts;
begin
  if DraftFile = '' then
  begin
    Exit;
  end;
  try
    FDrafts.SaveToFile(DraftFile);
  except
    // Die Entwürfe bleiben im Speicher; der Grund steht einmal im Protokoll.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(FDrafts.Kind, E);
  end;
end;

procedure TAtlasIdeCommentService.ReleaseThreads(AWait: Boolean);
begin
  FWorkers.Release(AWait);
end;

procedure TAtlasIdeCommentService.AddWorker(AThread: TThread);
begin
  FWorkers.Start(AThread);
end;

function TAtlasIdeCommentService.CachedUsers(const AKey: string; out AUsers: TArray<TAtlasTrackerUser>): Boolean;
var
  mEntry: TCachedUsers;
begin
  AUsers := nil;
  Result := FUsers.TryGetValue(AKey, mEntry) and TAtlasCommentPlan.UsersFresh(mEntry.Tick, NowMs);
  if Result then
  begin
    AUsers := mEntry.Users;
  end;
end;

procedure TAtlasIdeCommentService.CacheUsers(const AKey: string; const AUsers: TArray<TAtlasTrackerUser>);
var
  mEntry: TCachedUsers;
begin
  if not FStarted then
  begin
    Exit;
  end;
  mEntry.Users := AUsers;
  mEntry.Tick := NowMs;
  FUsers.AddOrSetValue(AKey, mEntry);
end;

function TAtlasIdeCommentService.ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
begin
  Result := nil;
  if FStarted and Assigned(FHooks.Provider) then
  begin
    Result := FHooks.Provider(ATarget.Provider);
  end;
end;

function TAtlasIdeCommentService.TransportOf(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
  if FStarted and (AProvider <> nil) and Assigned(FHooks.Transport) then
  begin
    Result := FHooks.Transport(AProvider, ATarget);
  end;
end;

function TAtlasIdeCommentService.RecentOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
begin
  Result := nil;
  if FStarted and Assigned(FHooks.Recent) then
  begin
    Result := FHooks.Recent(ATarget);
  end;
end;

function TAtlasIdeCommentService.ProjectFolder: string;
begin
  Result := '';
  if FStarted and Assigned(FHooks.Folder) then
  begin
    Result := FHooks.Folder();
  end;
end;

class function TAtlasIdeCommentService.NowMs: UInt64;
begin
  Result := GetTickCount64;
end;

procedure TAtlasIdeCommentService.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  ReleaseThreads(True);
  FUsers.Clear;
  FHooks := Default(TAtlasCommentAssistHooks);
end;

function TAtlasIdeCommentService.Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string):
  IAtlasCommentAssist;
var
  mAssist: TAtlasIdeCommentAssist;
  mKeep: IInterface;
begin
  Result := nil;
  if TAtlasCommentPlan.Assists(FStarted, Active, AKey) and Assigned(FHooks.Adapt) then
  begin
    mAssist := TAtlasIdeCommentAssist.Create(Self, ATarget, AKey, AField);
    // Ohne Adapter gibt mKeep die Hilfe am Ende wieder frei.
    mKeep := mAssist;
    Result := FHooks.Adapt(mAssist);
  end;
end;

procedure TAtlasIdeCommentService.DeleteDraft(const ATarget: TAtlasTrackerTarget; const AKey, AField: string);
begin
  LoadDrafts;
  if FDrafts.Delete(TAtlasCommentDrafts.TrackerKey(ATarget), AKey, AField) then
  begin
    SaveDrafts;
  end;
end;

class function TAtlasIdeCommentService.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesCommentEditor;
end;

{ TAtlasIdeCommentAssist }

constructor TAtlasIdeCommentAssist.Create(AService: TAtlasIdeCommentService; const ATarget: TAtlasTrackerTarget;
  const AKey, AField: string);
begin
  inherited Create;
  FService := AService;
  // Der Dienst lebt, solange ein Feld ihn hält; nach Stop antwortet er nicht mehr.
  FServiceRef := AService;
  FTarget := ATarget;
  FKey := AKey;
  FField := AField;
end;

destructor TAtlasIdeCommentAssist.Destroy;
begin
  Cancel;
  FServiceRef := nil;
  inherited;
end;

procedure TAtlasIdeCommentAssist.CancelUsers;
begin
  Inc(FUserGeneration);
  if FUserCancel <> nil then
  begin
    FUserCancel.Cancel;
  end;
  FUserCancel := nil;
end;

procedure TAtlasIdeCommentAssist.CancelIssues;
begin
  Inc(FIssueGeneration);
  if FIssueCancel <> nil then
  begin
    FIssueCancel.Cancel;
  end;
  FIssueCancel := nil;
end;

procedure TAtlasIdeCommentAssist.UsersAnswered(AGeneration: Integer; const AKey: string; ASucceeded: Boolean;
  const AUsers: TArray<TAtlasTrackerUser>; AError: TAtlasCiFetchError; const ADone: TAtlasCommentUsersDone);
begin
  if Alive then
  begin
    FService.ReleaseThreads(False);
  end;
  // Weitergetippt, abgebrochen oder Dienst beendet: diese Antwort zählt nicht.
  if not Alive or (AGeneration <> FUserGeneration) then
  begin
    Exit;
  end;
  FUserCancel := nil;
  if not ASucceeded then
  begin
    if TAtlasCommentPlan.LogsUsersError(AError) then
    begin
      TAtlasGuard.Log('Kommentar-Editor: Benutzer ' + FTarget.Provider + ' ohne Antwort (' +
        TAtlasCiBuild.ErrorKey(AError) + ')');
    end;
    ADone(nil);
    Exit;
  end;
  FService.CacheUsers(AKey, AUsers);
  ADone(AUsers);
end;

procedure TAtlasIdeCommentAssist.IssuesAnswered(AGeneration: Integer; ASucceeded: Boolean;
  const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError; const ADone: TAtlasCommentIssuesDone);
begin
  if Alive then
  begin
    FService.ReleaseThreads(False);
  end;
  if not Alive or (AGeneration <> FIssueGeneration) then
  begin
    Exit;
  end;
  FIssueCancel := nil;
  if not ASucceeded then
  begin
    if TAtlasCommentPlan.LogsIssuesError(AError) then
    begin
      TAtlasGuard.Log('Kommentar-Editor: Issue-Suche ' + FTarget.Provider + ' ohne Antwort (' +
        TAtlasCiBuild.ErrorKey(AError) + ')');
    end;
    ADone(nil);
    Exit;
  end;
  ADone(AIssues);
end;

procedure TAtlasIdeCommentAssist.ValuesAnswered(AGeneration: Integer; const AValues: TAtlasCommentValues;
  const ADone: TAtlasCommentValuesDone);
begin
  if not Alive or (AGeneration <> FValueGeneration) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      ADone(AValues);
    end);
end;

function TAtlasIdeCommentAssist.Alive: Boolean;
begin
  Result := (FService <> nil) and FService.FStarted;
end;

type
  /// <summary>Eine Benutzerabfrage, wie sie in den Hintergrund geht.</summary>
  TUserJob = record
    Generation: Integer;
    CacheKey: string;
    Text: string;
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    People: IAtlasTrackerPeople;
  end;

/// <summary>Arbeit des Hintergrundthreads der Benutzerabfrage; die Antwort geht über den Hauptthread an AOwner,
/// solange AKeep ihn hält. Eigene Routine: Die anonyme Methode hält nur ihre Parameter.</summary>
function UsersWorker(AOwner: TAtlasIdeCommentAssist; const AKeep: IInterface; const AJob: TUserJob;
  const ADone: TAtlasCommentUsersDone): TProc;
var
  mJob: TUserJob;
  mKeep: IInterface;
begin
  mJob := AJob;
  mKeep := AKeep;
  Result :=
    procedure
    var
      mFound: TArray<TAtlasTrackerUser>;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mFound := nil;
      mOk := False;
      mError := TAtlasCiFetchError.Network;
      try
        mOk := mJob.People.Users(TAtlasTrackerCall.Create(mJob.Target, mJob.Transport,
          TAtlasIdeCommentService.cTimeoutMs), mJob.Text, TAtlasCommentEditing.cMaxSuggestions, mFound, mError);
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mOk := False;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Kommentar-Editor: Benutzerabfrage mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mJob.Transport := nil;
      mJob.People := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            AOwner.UsersAnswered(mJob.Generation, mJob.CacheKey, mOk, mFound, mError, ADone);
          end;
        end);
    end;
end;

function TAtlasIdeCommentAssist.VersionValue: string;
var
  mServices: TAtlasTrackerServices;
begin
  // Version des aktiven Projekts in der aktiven Konfiguration und Plattform; '' ohne Versionsinformationen.
  Result := '';
  mServices := FService.FEnvironment.Views.Services;
  if Assigned(mServices.ProjectVersion) then
  begin
    Result := mServices.ProjectVersion();
  end;
end;

function TAtlasIdeCommentAssist.Target: TAtlasTrackerTarget;
begin
  Result := FTarget;
end;

type
  /// <summary>Eine Issue-Suche, wie sie in den Hintergrund geht.</summary>
  TIssueJob = record
    Generation: Integer;
    Query: TAtlasIssueSearchQuery;
    Provider: IAtlasTrackerProvider;
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
  end;

/// <summary>Issue zur Kennung bzw. Suche nach Text; False mit AError.</summary>
function FetchIssues(const AJob: TIssueJob; out AIssues: TArray<TAtlasTrackerIssue>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIssue: TAtlasTrackerIssue;
begin
  AIssues := nil;
  if AJob.Query.Kind <> TAtlasIssueSearchKind.Key then
  begin
    Exit(AJob.Provider.Search(TAtlasTrackerCall.Create(AJob.Target, AJob.Transport, TAtlasIdeCommentService.cTimeoutMs),
      AJob.Query.Text, TAtlasCommentEditing.cMaxSuggestions, AIssues, AError));
  end;
  Result := AJob.Provider.Lookup(AJob.Target, AJob.Transport, AJob.Query.Key, TAtlasIdeCommentService.cTimeoutMs,
    mIssue, AError);
  if Result then
  begin
    AIssues := [mIssue];
  end;
end;

/// <summary>Arbeit des Hintergrundthreads der Issue-Suche (siehe UsersWorker).</summary>
function IssuesWorker(AOwner: TAtlasIdeCommentAssist; const AKeep: IInterface; const AJob: TIssueJob;
  const ADone: TAtlasCommentIssuesDone): TProc;
var
  mJob: TIssueJob;
  mKeep: IInterface;
begin
  mJob := AJob;
  mKeep := AKeep;
  Result :=
    procedure
    var
      mIssues: TArray<TAtlasTrackerIssue>;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mOk := False;
      mError := TAtlasCiFetchError.Network;
      try
        mOk := FetchIssues(mJob, mIssues, mError);
      except
        on E: Exception do
        begin
          mOk := False;
          mIssues := nil;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Kommentar-Editor: Issue-Suche mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mJob.Transport := nil;
      mJob.Provider := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            AOwner.IssuesAnswered(mJob.Generation, mOk, mIssues, mError, ADone);
          end;
        end);
    end;
end;

function TAtlasIdeCommentAssist.Snippets: TArray<TAtlasCommentSnippet>;
begin
  Result := TAtlasCommentSnippets.Read(TAtlasTrackerIssuesSettings.Current.IssuesCommentSnippets,
    TAtlasStrings.Language = TAtlasLanguage.English);
end;

procedure TAtlasIdeCommentAssist.FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
var
  mJob: TUserJob;
  mUsers: TArray<TAtlasTrackerUser>;
begin
  CancelUsers;
  mJob := Default(TUserJob);
  mJob.Generation := FUserGeneration;
  if not Alive then
  begin
    Exit;
  end;
  mJob.Text := AText;
  mJob.CacheKey := TAtlasCommentPlan.UsersKey(TAtlasCommentDrafts.TrackerKey(FTarget), AText);
  // Rücktaste und neu getippt: dieselbe Liste ohne Netz.
  if FService.CachedUsers(mJob.CacheKey, mUsers) then
  begin
    ADone(mUsers);
    Exit;
  end;
  // Der Transport entsteht hier, damit die nächste Eingabe ihn abbrechen kann; er liest das Token ohne Dialog.
  if Supports(FService.ProviderOf(FTarget), IAtlasTrackerPeople, mJob.People) then
  begin
    mJob.Transport := FService.TransportOf(FService.ProviderOf(FTarget), FTarget);
  end;
  if mJob.Transport = nil then
  begin
    ADone(nil);
    Exit;
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FUserCancel) then
  begin
    FUserCancel := nil;
  end;
  mJob.Target := FTarget;
  FService.AddWorker(TThread.CreateAnonymousThread(UsersWorker(Self, Self, mJob, ADone)));
end;

procedure TAtlasIdeCommentAssist.FindIssues(const AQuery: TAtlasIssueSearchQuery;
  const ADone: TAtlasCommentIssuesDone);
var
  mJob: TIssueJob;
begin
  CancelIssues;
  mJob := Default(TIssueJob);
  mJob.Generation := FIssueGeneration;
  if not Alive then
  begin
    Exit;
  end;
  case AQuery.Kind of
    TAtlasIssueSearchKind.None:
      begin
        ADone(nil);
        Exit;
      end;
    TAtlasIssueSearchKind.Recent:
      begin
        // Ohne Netz: die zuletzt in der Vorschau geöffneten.
        ADone(TAtlasCommentPlan.Recent(FService.RecentOf(FTarget), TAtlasCommentEditing.cMaxSuggestions));
        Exit;
      end;
    TAtlasIssueSearchKind.Key, TAtlasIssueSearchKind.Text: ;
  end;
  mJob.Provider := FService.ProviderOf(FTarget);
  mJob.Transport := FService.TransportOf(mJob.Provider, FTarget);
  if mJob.Transport = nil then
  begin
    ADone(nil);
    Exit;
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FIssueCancel) then
  begin
    FIssueCancel := nil;
  end;
  mJob.Target := FTarget;
  mJob.Query := AQuery;
  FService.AddWorker(TThread.CreateAnonymousThread(IssuesWorker(Self, Self, mJob, ADone)));
end;

procedure TAtlasIdeCommentAssist.Values(const ADone: TAtlasCommentValuesDone);
var
  mValues: TAtlasCommentValues;
  mFolder: string;
  mGeneration: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeCommentAssist;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FService.FEnvironment.Views);
  Inc(FValueGeneration);
  mGeneration := FValueGeneration;
  if not Alive then
  begin
    Exit;
  end;
  // Kennung und Version sofort (Hauptthread, Open Tools API); Branch und Commit im Hintergrund.
  mValues := TAtlasCommentValues.Create(FKey, '', '', VersionValue);
  mFolder := FService.ProjectFolder;
  mKeep := Self;
  mOwner := Self;
  if (mFolder = '') or not mAccess.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mHead: TAtlasVcsHead;
    begin
      mVcs := mAccess.ForFolder(mFolder, TAtlasIdeCommentService.cVcsTimeoutMs);
      if (mVcs <> nil) and (mVcs.Head(mHead) = TAtlasVcsOutcome.Ok) then
      begin
        mValues := TAtlasCommentValues.Create(mValues.Issue, mHead.Branch, mHead.ShortRevision(mVcs.Kind),
          mValues.Version);
      end;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.ValuesAnswered(mGeneration, mValues, ADone);
      end;
    end) then
  begin
    ValuesAnswered(mGeneration, mValues, ADone);
  end;
end;

procedure TAtlasIdeCommentAssist.Cancel;
begin
  CancelUsers;
  CancelIssues;
  Inc(FValueGeneration);
end;

function TAtlasIdeCommentAssist.LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
begin
  AText := '';
  ASaved := 0;
  Result := False;
  if not Alive then
  begin
    Exit;
  end;
  FService.LoadDrafts;
  Result := FService.FDrafts.Get(TAtlasCommentDrafts.TrackerKey(FTarget), FKey, FField, AText, ASaved);
end;

function TAtlasIdeCommentAssist.DraftGroup: TAtlasCommentGroup;
begin
  Result := Default(TAtlasCommentGroup);
  if Alive then
  begin
    FService.LoadDrafts;
    Result := FService.FDrafts.GroupOf(TAtlasCommentDrafts.TrackerKey(FTarget), FKey, FField);
  end;
end;

procedure TAtlasIdeCommentAssist.SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
begin
  if not Alive then
  begin
    Exit;
  end;
  FService.LoadDrafts;
  FService.FDrafts.Put(TAtlasCommentDrafts.TrackerKey(FTarget), FKey, FField, AText,
    TTimeZone.Local.ToUniversalTime(Now));
  FService.FDrafts.Restrict(TAtlasCommentDrafts.TrackerKey(FTarget), FKey, FField, AGroup);
  FService.SaveDrafts;
end;

procedure TAtlasIdeCommentAssist.DeleteDraft;
begin
  if Alive then
  begin
    FService.DeleteDraft(FTarget, FKey, FField);
  end;
end;

end.
