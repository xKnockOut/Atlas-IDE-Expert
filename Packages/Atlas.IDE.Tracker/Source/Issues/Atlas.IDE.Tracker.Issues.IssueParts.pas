/// <summary>Teile des Fensters „Atlas-Issue“: Kontext, Kurzabfrage, Checklisten und ihre Tests, Verknüpfungen,
/// Bilder, Kommentare, Sperren, Entwicklung, Feldleiste, Verlauf, Stimmen und Reaktionen.</summary>
/// <remarks>
/// Teile des Fensters „Atlas-Issue“ (#1264): gemeinsamer Kontext, Kurzabfrage
/// für den Hover (#1265), Issue-Kennungen im Text (#2645), Checklisten (#1273) und Tests zu ihren Punkten
/// (#2644), Tags (#3803), Verknüpfungen (#1279), Bilder und Anhänge, Kommentare (#1278), Sperren mangels Recht
/// (#2437), der Reiter „Entwicklung“ (#1269), „Zusammenfassen“ mit KI (#2462), die Feldleiste (#2434), der Reiter
/// „Verlauf“ (#2451), Stimmen und Reaktionen (#2457).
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
  Atlas.IDE.Tracker.Issues.IssueTags,
  Atlas.IDE.Tracker.Issues.IssueLinkWrites,
  Atlas.IDE.Tracker.Issues.IssueMedia,
  Atlas.IDE.Tracker.Issues.IssueComments,
  Atlas.IDE.Tracker.Issues.IssueLocks,
  Atlas.IDE.Tracker.Issues.IssueSummary,
  Atlas.IDE.Tracker.Issues.IssueTextLinks,
  Atlas.IDE.Tracker.Issues.IssueFields,
  Atlas.IDE.Tracker.Issues.FieldPrompts,
  Atlas.IDE.Tracker.Issues.IssueHistory,
  Atlas.IDE.Tracker.Issues.IssueReactions,
  Atlas.IDE.Tracker.Issues.IssueWiring,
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
    /// <summary>Tags des Issues (#3803); Run setzen die Teile selbst.</summary>
    Tags: TAtlasIssueTagHooks;
    /// <summary>Issue neu laden (Checkliste nach einem abgewiesenen Abhaken, Stimme oder Reaktion).</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Gezeigtes Issue neu laden (nach Verknüpfen bzw. Kommentieren).</summary>
    Refresh: TProc;
    /// <summary>Eigener Anmeldename für „Ich“ in der Feldleiste und an eigenen Reaktionen; nil = unbekannt.</summary>
    Me: TAtlasIssueFieldsMe;
    /// <summary>Den Anmeldenamen merken, den die Feldleiste beim Tracker erfragt hat; nil = nirgends.</summary>
    KeepMe: TAtlasIssueFieldsKeepMe;
    /// <summary>Zahl der Stimmen eines Issues gelesen bzw. geändert (#2457); nil = niemand fragt danach.</summary>
    Votes: TAtlasIssueVotesHook;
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
    /// <summary>Wert von Tags.</summary>
    FTags: TAtlasIdeIssueTags;
    FLinkWrites: TAtlasIdeIssueLinkWrites;
    FMedia: TAtlasIdeIssueMedia;
    FComments: TAtlasIdeIssueComments;
    /// <summary>Sperren mangels Recht (#2437).</summary>
    FLocks: TAtlasIdeIssueLocks;
    FSummary: TAtlasIdeIssueSummary;
    /// <summary>Teile, die zählende Objekte sind: Entwicklung, Feldleiste, Verlauf, Stimmen und Reaktionen.</summary>
    FWorkers: TAtlasIssueWorkers;
    /// <summary>Pull Requests zu einem Commit (#2588) anlegen; ACacheFolder wie im Konstruktor.</summary>
    procedure CreateCommitPulls(const ACacheFolder: string);
    /// <summary>Tags (#3803) mit den Verbindungen AHooks anlegen.</summary>
    procedure CreateTags(const AHooks: TAtlasIssuePartsHooks);
    /// <summary>Teil „Entwicklung“ anlegen; AProject liefert die Projektdatei, ATargets die Tracker, zu deren
    /// Servern ein Pull Request führen darf.</summary>
    procedure CreateDevelopment(const AProject: TFunc<string>; const ATargets: TFunc<TArray<TAtlasTrackerTarget>>);
  public
    /// <summary>AOwner hält die Teile am Leben, solange ein Rückruf ihn fängt (TAtlasIdeIssueContext.Keep);
    /// ACacheFolder: Ordner des Zwischenspeichers ('' = nur im Speicher).</summary>
    constructor Create(AOwner: TInterfacedObject; const AHooks: TAtlasIssuePartsHooks; const ACacheFolder: string);
    /// <summary>Hält die Teile mit Hintergrund an (StopWorkers) und gibt alle frei; vorher die Threads abgeben
    /// (TAtlasIdeIssueLoad.ReleaseThreads).</summary>
    destructor Destroy; override;
    /// <summary>Entwicklung, Feldleiste, Verlauf und Reaktionen anhalten: Abfragen abbrechen, Verbindungen lösen. Vor
    /// dem Warten auf die Threads rufen; danach sind sie wirkungslos.</summary>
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
    /// <summary>Tags des Issues (#3803).</summary>
    property Tags: TAtlasIdeIssueTags read FTags;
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
    property Development: TAtlasIdeIssueDevelopment read FWorkers.Development;
    /// <summary>Feldleiste (#2434).</summary>
    property Fields: TAtlasIdeIssueFields read FWorkers.Fields;
    /// <summary>Reiter „Verlauf“ (#2451).</summary>
    property History: TAtlasIdeIssueHistory read FWorkers.History;
    /// <summary>Stimmen und Reaktionen (#2457).</summary>
    property Reactions: TAtlasIdeIssueReactions read FWorkers.Reactions;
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
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

/// <summary>Was die Feldleiste von AHooks braucht; den Rest verdrahtet TAtlasIssueWiring.</summary>
function FieldHooks(const AHooks: TAtlasIssuePartsHooks): TAtlasIssueFieldsHooks;
begin
  Result := Default(TAtlasIssueFieldsHooks);
  Result.Me := AHooks.Me;
  Result.KeepMe := AHooks.KeepMe;
  Result.Reload := AHooks.FieldWritten;
end;

/// <summary>Was Stimmen und Reaktionen von AHooks brauchen; den Rest verdrahtet TAtlasIssueWiring.</summary>
function ReactionHooks(const AHooks: TAtlasIssuePartsHooks): TAtlasIssueReactionsHooks;
var
  mMe: TAtlasIssueFieldsMe;
begin
  Result := Default(TAtlasIssueReactionsHooks);
  Result.Reload := AHooks.Reload;
  Result.Votes := AHooks.Votes;
  mMe := AHooks.Me;
  if Assigned(mMe) then
  begin
    // Zwei Typen gleicher Signatur: Delphi 12 nimmt den einen nicht für den anderen.
    Result.Me :=
      function(const ATarget: TAtlasTrackerTarget): string
      begin
        Result := mMe(ATarget);
      end;
  end;
end;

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
  CreateTags(AHooks);
  FLinkWrites := TAtlasIdeIssueLinkWrites.Create(FContext, AHooks.Refresh);
  FMedia := TAtlasIdeIssueMedia.Create(FContext);
  FComments := TAtlasIdeIssueComments.Create(FContext, AHooks.Comments, AHooks.Refresh);
  FLocks := TAtlasIdeIssueLocks.Create(FContext, FChecklists, AHooks.Locks);
  FSummary := TAtlasIdeIssueSummary.Create(FContext, ACacheFolder);
  CreateDevelopment(AHooks.Project, AHooks.LinkTargets);
  FWorkers.Fields := TAtlasIssueWiring.Fields(FContext, FLocks, FieldHooks(AHooks), ACacheFolder);
  FWorkers.Keep(FWorkers.Fields);
  FWorkers.History := TAtlasIssueWiring.History(FContext);
  FWorkers.Keep(FWorkers.History);
  FWorkers.Reactions := TAtlasIssueWiring.Reactions(FContext, FLocks, ReactionHooks(AHooks));
  FWorkers.Keep(FWorkers.Reactions);
end;

destructor TAtlasIdeIssueParts.Destroy;
begin
  // Ein Rückruf kann sie überleben lassen: Danach kennen sie den Kontext nicht mehr.
  StopWorkers;
  FWorkers := Default(TAtlasIssueWorkers);
  FSummary.Free;
  FLocks.Free;
  FComments.Free;
  FMedia.Free;
  FLinkWrites.Free;
  FTags.Free;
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
  FWorkers.Stop;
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

procedure TAtlasIdeIssueParts.CreateTags(const AHooks: TAtlasIssuePartsHooks);
var
  mHooks: TAtlasIssueTagHooks;
  mContext: TAtlasIdeIssueContext;
begin
  // Eigene Routine: Die anonyme Methode hält nur den Kontext; der Hintergrund hält dessen Besitzer.
  mContext := FContext;
  mHooks := AHooks.Tags;
  mHooks.Reload := AHooks.Reload;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  FTags := TAtlasIdeIssueTags.Create(FContext, mHooks);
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
  FWorkers.Development := TAtlasIdeIssueDevelopment.Create(mHooks);
  FWorkers.Keep(FWorkers.Development);
end;

end.
