/// <summary>Teile des Fensters „Atlas-Issue“: Kontext, Kurzabfrage, Checklisten und ihre Tests, Verknüpfungen,
/// Bilder, Kommentare, Sperren, Entwicklung, Feldleiste und Verlauf.</summary>
/// <remarks>
/// Teile des Fensters „Atlas-Issue“ (#1264): gemeinsamer Kontext, Kurzabfrage
/// für den Hover (#1265), Issue-Kennungen im Text (#2645), Checklisten (#1273) und Tests zu ihren Punkten
/// (#2644), Verknüpfungen (#1279), Bilder und Anhänge, Kommentare (#1278), Sperren mangels Recht (#2437), der
/// Reiter „Entwicklung“ (#1269), „Zusammenfassen“ mit KI (#2462), die Feldleiste (#2434) und der Reiter „Verlauf“
/// (#2451).
/// Legt sie an und gibt sie frei; die Vorschau (Atlas.IDE.Tracker.Issues.IssuePreview)
/// und das Laden (Atlas.IDE.Tracker.Issues.IssueLoad) arbeiten mit ihnen.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueParts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.IssueDevelopment,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueLookups,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.IssueChecklists,
  Atlas.IDE.Tracker.Issues.IssueTests,
  Atlas.IDE.Tracker.Issues.IssueLinkWrites,
  Atlas.IDE.Tracker.Issues.IssueMedia,
  Atlas.IDE.Tracker.Issues.IssueComments,
  Atlas.IDE.Tracker.Issues.IssueLocks,
  Atlas.IDE.Tracker.Issues.IssueSummary,
  Atlas.IDE.Tracker.Issues.IssueTextLinks,
  Atlas.IDE.Tracker.Issues.IssueFields,
  Atlas.IDE.Tracker.Issues.FieldPrompts,
  Atlas.IDE.Tracker.Issues.IssueHistory,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

type
  /// <summary>Was die Teile von außen brauchen.</summary>
  TAtlasIssuePartsHooks = record
    Provider: TAtlasIssuePreviewProviderHook;
    Transport: TAtlasIssuePreviewTransportHook;
    Comments: TAtlasIssueCommentHooks;
    /// <summary>Rechte im Tracker (#2437).</summary>
    Locks: TAtlasIssueLockHooks;
    /// <summary>Projektdatei des aktuellen Projekts für den Reiter „Entwicklung“ ('' ohne).</summary>
    Project: TFunc<string>;
    /// <summary>Tracker-Projekte und Verbindungen für Issue-Kennungen im Text (#2645) und als bekannte Server für
    /// Pull Requests im Reiter „Entwicklung“ (#2456).</summary>
    LinkTargets: TFunc<TArray<TAtlasTrackerTarget>>;
    /// <summary>Tests zu den Punkten der Checkliste (#2644).</summary>
    Tests: TAtlasIssueTestHooks;
    /// <summary>Issue neu laden (Checkliste nach einem abgewiesenen Abhaken).</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Gezeigtes Issue neu laden (nach Verknüpfen bzw. Kommentieren).</summary>
    Refresh: TProc;
    /// <summary>Eigener Anmeldename für „Ich“ in der Feldleiste; nil = unbekannt.</summary>
    Me: TAtlasIssueFieldsMe;
    /// <summary>Den Anmeldenamen merken, den die Feldleiste beim Tracker erfragt hat; nil = nirgends.</summary>
    KeepMe: TAtlasIssueFieldsKeepMe;
    /// <summary>Ein Feld des gezeigten Issues ist geändert (#2434): neu laden, nach einem Projektwechsel unter der
    /// neuen Kennung.</summary>
    FieldWritten: TProc<TAtlasIssueHistoryEntry>;
  end;

  TAtlasIdeIssueParts = class
  private
    FContext: TAtlasIdeIssueContext;
    FLookups: TAtlasIdeIssueLookups;
    FCommitPulls: IAtlasCommitPulls;
    FTextLinks: TAtlasIdeIssueTextLinks;
    FChecklists: TAtlasIdeIssueChecklists;
    FTests: TAtlasIdeIssueTests;
    FLinkWrites: TAtlasIdeIssueLinkWrites;
    FMedia: TAtlasIdeIssueMedia;
    FComments: TAtlasIdeIssueComments;
    /// <summary>Sperren mangels Recht (#2437).</summary>
    FLocks: TAtlasIdeIssueLocks;
    FSummary: TAtlasIdeIssueSummary;
    FDevelopment: TAtlasIdeIssueDevelopment;
    FDevelopmentRef: IInterface;
    /// <summary>Feldleiste; FFieldsRef hält sie am Leben.</summary>
    FFields: TAtlasIdeIssueFields;
    FFieldsRef: IInterface;
    /// <summary>Reiter „Verlauf“; FHistoryRef hält ihn am Leben.</summary>
    FHistory: TAtlasIdeIssueHistory;
    FHistoryRef: IInterface;
    /// <summary>Pull Requests zu einem Commit (#2588) anlegen; ACacheFolder wie im Konstruktor.</summary>
    procedure CreateCommitPulls(const ACacheFolder: string);
    /// <summary>Teil „Entwicklung“ anlegen; AProject liefert die Projektdatei, ATargets die Tracker, zu deren
    /// Servern ein Pull Request führen darf.</summary>
    procedure CreateDevelopment(const AProject: TFunc<string>; const ATargets: TFunc<TArray<TAtlasTrackerTarget>>);
    /// <summary>Feldleiste (#2434) anlegen; ACacheFolder wie im Konstruktor.</summary>
    procedure CreateFields(const AHooks: TAtlasIssuePartsHooks; const ACacheFolder: string);
    /// <summary>Reiter „Verlauf“ (#2451) anlegen.</summary>
    procedure CreateHistory;
  public
    /// <summary>AOwner hält die Teile am Leben, solange ein Rückruf ihn fängt (TAtlasIdeIssueContext.Keep);
    /// ACacheFolder: Ordner des Zwischenspeichers ('' = nur im Speicher).</summary>
    constructor Create(AOwner: TInterfacedObject; const AHooks: TAtlasIssuePartsHooks; const ACacheFolder: string);
    /// <summary>Hält die Teile mit Hintergrund an (StopWorkers) und gibt alle frei; vorher die Threads abgeben
    /// (TAtlasIdeIssueLoad.ReleaseThreads).</summary>
    destructor Destroy; override;
    /// <summary>Entwicklung, Feldleiste und Verlauf anhalten: Abfragen abbrechen, Verbindungen lösen. Vor dem Warten
    /// auf die Threads rufen; danach sind sie wirkungslos.</summary>
    procedure StopWorkers;
    /// <summary>Gemeinsamer Kontext.</summary>
    property Context: TAtlasIdeIssueContext read FContext;
    /// <summary>Kurzabfrage für den Hover.</summary>
    property Lookups: TAtlasIdeIssueLookups read FLookups;
    /// <summary>Pull Requests zu einem Commit für die Zeilenhistorie (#2588).</summary>
    property CommitPulls: IAtlasCommitPulls read FCommitPulls;
    /// <summary>Issue-Kennungen in Beschreibung und Kommentaren (#2645).</summary>
    property TextLinks: TAtlasIdeIssueTextLinks read FTextLinks;
    /// <summary>Checklisten.</summary>
    property Checklists: TAtlasIdeIssueChecklists read FChecklists;
    /// <summary>Tests zu den Punkten der Checkliste (#2644).</summary>
    property Tests: TAtlasIdeIssueTests read FTests;
    /// <summary>Verknüpfungen schreiben.</summary>
    property LinkWrites: TAtlasIdeIssueLinkWrites read FLinkWrites;
    /// <summary>Bilder und Anhänge.</summary>
    property Media: TAtlasIdeIssueMedia read FMedia;
    /// <summary>Kommentare.</summary>
    property Comments: TAtlasIdeIssueComments read FComments;
    /// <summary>Sperren mangels Recht (#2437).</summary>
    property Locks: TAtlasIdeIssueLocks read FLocks;
    /// <summary>Zusammenfassen mit KI (#2462).</summary>
    property Summary: TAtlasIdeIssueSummary read FSummary;
    /// <summary>Reiter „Entwicklung“.</summary>
    property Development: TAtlasIdeIssueDevelopment read FDevelopment;
    /// <summary>Feldleiste (#2434).</summary>
    property Fields: TAtlasIdeIssueFields read FFields;
    /// <summary>Reiter „Verlauf“ (#2451).</summary>
    property History: TAtlasIdeIssueHistory read FHistory;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.CommitPulls,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.PathSuggestions,
  Atlas.IDE.Tracker.Issues.Preview,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

{ TAtlasIdeIssueParts }

constructor TAtlasIdeIssueParts.Create(AOwner: TInterfacedObject; const AHooks: TAtlasIssuePartsHooks;
  const ACacheFolder: string);
begin
  inherited Create;
  FContext := TAtlasIdeIssueContext.Create(AOwner, AHooks.Provider, AHooks.Transport, ACacheFolder);
  FLookups := TAtlasIdeIssueLookups.Create(FContext);
  CreateCommitPulls(ACacheFolder);
  FTextLinks := TAtlasIdeIssueTextLinks.Create(FLookups, AHooks.LinkTargets);
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, AHooks.Reload);
  FTests := TAtlasIdeIssueTests.Create(FContext, FChecklists, AHooks.Tests);
  FLinkWrites := TAtlasIdeIssueLinkWrites.Create(FContext, AHooks.Refresh);
  FMedia := TAtlasIdeIssueMedia.Create(FContext);
  FComments := TAtlasIdeIssueComments.Create(FContext, AHooks.Comments, AHooks.Refresh);
  FLocks := TAtlasIdeIssueLocks.Create(FContext, FChecklists, AHooks.Locks);
  FSummary := TAtlasIdeIssueSummary.Create(FContext, ACacheFolder);
  CreateDevelopment(AHooks.Project, AHooks.LinkTargets);
  CreateFields(AHooks, ACacheFolder);
  CreateHistory;
end;

destructor TAtlasIdeIssueParts.Destroy;
begin
  // Ein Rückruf kann sie überleben lassen: Danach kennen sie den Kontext nicht mehr.
  StopWorkers;
  FDevelopment := nil;
  FDevelopmentRef := nil;
  FFields := nil;
  FFieldsRef := nil;
  FHistory := nil;
  FHistoryRef := nil;
  FSummary.Free;
  FLocks.Free;
  FComments.Free;
  FMedia.Free;
  FLinkWrites.Free;
  FTests.Free;
  FChecklists.Free;
  FCommitPulls := nil;
  FTextLinks.Free;
  FLookups.Free;
  FContext.Free;
  inherited;
end;

procedure TAtlasIdeIssueParts.StopWorkers;
begin
  if FDevelopment <> nil then
  begin
    FDevelopment.Stop;
  end;
  if FFields <> nil then
  begin
    FFields.Stop;
  end;
  if FHistory <> nil then
  begin
    FHistory.Stop;
  end;
end;

/// <summary>Anbieter und Zugang für die Pull Requests zu einem Commit in ATarget; im Hauptthread.</summary>
function ConnectCommitPulls(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasCommitPullSource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasCommitPullSource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerCommitPulls, Result.Provider) then
  begin
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
  end;
end;

procedure TAtlasIdeIssueParts.CreateCommitPulls(const ACacheFolder: string);
var
  mHooks: TAtlasCommitPullHooks;
  mContext: TAtlasIdeIssueContext;
begin
  // Eigene Routine: Die anonymen Methoden halten nur den Kontext; der Hintergrund hält dessen Besitzer.
  mContext := FContext;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasCommitPullSource
    begin
      Result := ConnectCommitPulls(mContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mContext.RunThen(TAtlasFeature.BlameIssues, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  mHooks.Connections :=
    function: TArray<TAtlasTrackerConnection>
    begin
      Result := TAtlasTrackerConnections.Read(TAtlasSettings.Current.IssuesConnections);
    end;
  mHooks.Origin :=
    function(AFolder: string): string
    begin
      Result := TAtlasTrackerPathSuggestions.OriginOfFolder(AFolder);
    end;
  FCommitPulls := TAtlasIdeCommitPulls.Create(mHooks, ACacheFolder);
end;

procedure TAtlasIdeIssueParts.CreateDevelopment(const AProject: TFunc<string>;
  const ATargets: TFunc<TArray<TAtlasTrackerTarget>>);
var
  mHooks: TAtlasIssueDevelopmentHooks;
  mContext: TAtlasIdeIssueContext;
  mProject: TFunc<string>;
begin
  // Eigene Routine: Die anonymen Methoden halten nur den Kontext und den Hook. Stop der Entwicklung löst sie wieder.
  mContext := FContext;
  mProject := AProject;
  mHooks := Default(TAtlasIssueDevelopmentHooks);
  mHooks.Targets := ATargets;
  mHooks.Provider :=
    function(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider
    begin
      Result := mContext.ProviderOf(ATarget);
    end;
  mHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mContext.TransportOf(AProvider, ATarget);
    end;
  mHooks.Project :=
    function: string
    begin
      Result := '';
      if Assigned(mProject) then
      begin
        Result := mProject();
      end;
    end;
  mHooks.Browse :=
    procedure(AUrl: string)
    begin
      TAtlasIssuePreview.Browse(AUrl);
    end;
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := mContext.View;
    end;
  FDevelopment := TAtlasIdeIssueDevelopment.Create(mHooks);
  FDevelopmentRef := FDevelopment;
end;

/// <summary>Anbieter und Zugang für die Feldleiste zu ATarget; leer, wenn der Anbieter keine Felder kann.</summary>
function ConnectFields(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasIssueFieldsSource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssueFieldsSource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerIssueFields, Result.Fields) then
  begin
    if not Supports(mProvider, IAtlasTrackerPeople, Result.People) then
    begin
      Result.People := nil;
    end;
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
    Result.LoginUrl := mProvider.ProbeUrl(ATarget);
  end;
end;

/// <summary>Dialoge der Feldleiste; eigene Routine, damit die anonymen Methoden nichts fangen.</summary>
procedure AddFieldDialogs(var AHooks: TAtlasIssueFieldsHooks);
begin
  AHooks.AskComment :=
    function(const ACaption: string; var AText: string): Boolean
    begin
      Result := TAtlasTrackerViews.Workflow.AskComment(ACaption, AText);
    end;
  AHooks.Confirm :=
    function(AText: string): Boolean
    begin
      Result := TAtlasTrackerViews.Prompts.Confirm(AText);
    end;
end;

procedure TAtlasIdeIssueParts.CreateFields(const AHooks: TAtlasIssuePartsHooks; const ACacheFolder: string);
var
  mHooks: TAtlasIssueFieldsHooks;
  mContext: TAtlasIdeIssueContext;
  mLocks: TAtlasIdeIssueLocks;
begin
  // Eigene Routine: Die anonymen Methoden halten nur Kontext und Sperren; der Hintergrund hält deren Besitzer.
  mContext := FContext;
  mLocks := FLocks;
  mHooks := Default(TAtlasIssueFieldsHooks);
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := mContext.View;
    end;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsSource
    begin
      Result := ConnectFields(mContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  mHooks.LockReason :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; const AField: TAtlasIssueField): string
    begin
      Result := mLocks.FieldLock(ATarget, AKey, AField);
    end;
  mHooks.Me := AHooks.Me;
  mHooks.KeepMe := AHooks.KeepMe;
  mHooks.Reload := AHooks.FieldWritten;
  AddFieldDialogs(mHooks);
  FFields := TAtlasIdeIssueFields.Create(mHooks, ACacheFolder, TAtlasTrackerFiles.Files);
  FFieldsRef := FFields;
end;

/// <summary>Anbieter und Zugang für den Verlauf zu ATarget; leer, wenn der Anbieter keinen Verlauf kann.</summary>
function ConnectHistory(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasIssueHistorySource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssueHistorySource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerHistory, Result.History) then
  begin
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
  end;
end;

procedure TAtlasIdeIssueParts.CreateHistory;
var
  mHooks: TAtlasIssueHistoryHooks;
  mContext: TAtlasIdeIssueContext;
begin
  // Eigene Routine wie bei der Feldleiste.
  mContext := FContext;
  mHooks := Default(TAtlasIssueHistoryHooks);
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := mContext.View;
    end;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueHistorySource
    begin
      Result := ConnectHistory(mContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  FHistory := TAtlasIdeIssueHistory.Create(mHooks);
  FHistoryRef := FHistory;
end;

end.
