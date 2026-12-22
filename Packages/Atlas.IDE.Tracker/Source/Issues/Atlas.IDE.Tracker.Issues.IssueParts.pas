/// <summary>Teile des Fensters „Atlas-Issue“: Kontext, Kurzabfrage, Checklisten, Verknüpfungen, Bilder, Kommentare,
/// Entwicklung.</summary>
/// <remarks>
/// Teile des Fensters „Atlas-Issue“ (#1264): gemeinsamer Kontext, Kurzabfrage
/// für den Hover (#1265), Checklisten (#1273), Verknüpfungen (#1279), Bilder
/// und Anhänge, Kommentare (#1278), der Reiter „Entwicklung“ (#1269) und
/// „Zusammenfassen“ mit KI (#2462).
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
  Atlas.IDE.Tracker.Issues.IssueLinkWrites,
  Atlas.IDE.Tracker.Issues.IssueMedia,
  Atlas.IDE.Tracker.Issues.IssueComments,
  Atlas.IDE.Tracker.Issues.IssueSummary,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

type
  /// <summary>Was die Teile von außen brauchen.</summary>
  TAtlasIssuePartsHooks = record
    Provider: TAtlasIssuePreviewProviderHook;
    Transport: TAtlasIssuePreviewTransportHook;
    Comments: TAtlasIssueCommentHooks;
    /// <summary>Projektdatei des aktuellen Projekts für den Reiter „Entwicklung“ ('' ohne).</summary>
    Project: TFunc<string>;
    /// <summary>Issue neu laden (Checkliste nach einem abgewiesenen Abhaken).</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Gezeigtes Issue neu laden (nach Verknüpfen bzw. Kommentieren).</summary>
    Refresh: TProc;
  end;

  TAtlasIdeIssueParts = class
  private
    FContext: TAtlasIdeIssueContext;
    FLookups: TAtlasIdeIssueLookups;
    FCommitPulls: IAtlasCommitPulls;
    FChecklists: TAtlasIdeIssueChecklists;
    FLinkWrites: TAtlasIdeIssueLinkWrites;
    FMedia: TAtlasIdeIssueMedia;
    FComments: TAtlasIdeIssueComments;
    FSummary: TAtlasIdeIssueSummary;
    FDevelopment: TAtlasIdeIssueDevelopment;
    FDevelopmentRef: IInterface;
    /// <summary>Pull Requests zu einem Commit (#2588) anlegen; ACacheFolder wie im Konstruktor.</summary>
    procedure CreateCommitPulls(const ACacheFolder: string);
    /// <summary>Teil „Entwicklung“ anlegen; AProject liefert die Projektdatei.</summary>
    procedure CreateDevelopment(const AProject: TFunc<string>);
  public
    /// <summary>AOwner hält die Teile am Leben, solange ein Rückruf ihn fängt (TAtlasIdeIssueContext.Keep);
    /// ACacheFolder: Ordner des Zwischenspeichers ('' = nur im Speicher).</summary>
    constructor Create(AOwner: TInterfacedObject; const AHooks: TAtlasIssuePartsHooks; const ACacheFolder: string);
    /// <summary>Hält die Entwicklung an und gibt alle Teile frei; vorher die Threads abgeben
    /// (TAtlasIdeIssueLoad.ReleaseThreads).</summary>
    destructor Destroy; override;
    /// <summary>Gemeinsamer Kontext.</summary>
    property Context: TAtlasIdeIssueContext read FContext;
    /// <summary>Kurzabfrage für den Hover.</summary>
    property Lookups: TAtlasIdeIssueLookups read FLookups;
    /// <summary>Pull Requests zu einem Commit für die Zeilenhistorie (#2588).</summary>
    property CommitPulls: IAtlasCommitPulls read FCommitPulls;
    /// <summary>Checklisten.</summary>
    property Checklists: TAtlasIdeIssueChecklists read FChecklists;
    /// <summary>Verknüpfungen schreiben.</summary>
    property LinkWrites: TAtlasIdeIssueLinkWrites read FLinkWrites;
    /// <summary>Bilder und Anhänge.</summary>
    property Media: TAtlasIdeIssueMedia read FMedia;
    /// <summary>Kommentare.</summary>
    property Comments: TAtlasIdeIssueComments read FComments;
    /// <summary>Zusammenfassen mit KI (#2462).</summary>
    property Summary: TAtlasIdeIssueSummary read FSummary;
    /// <summary>Reiter „Entwicklung“.</summary>
    property Development: TAtlasIdeIssueDevelopment read FDevelopment;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.CommitPulls,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.PathSuggestions,
  Atlas.IDE.Tracker.Issues.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

{ TAtlasIdeIssueParts }

constructor TAtlasIdeIssueParts.Create(AOwner: TInterfacedObject; const AHooks: TAtlasIssuePartsHooks;
  const ACacheFolder: string);
begin
  inherited Create;
  FContext := TAtlasIdeIssueContext.Create(AOwner, AHooks.Provider, AHooks.Transport, ACacheFolder);
  FLookups := TAtlasIdeIssueLookups.Create(FContext);
  CreateCommitPulls(ACacheFolder);
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, AHooks.Reload);
  FLinkWrites := TAtlasIdeIssueLinkWrites.Create(FContext, AHooks.Refresh);
  FMedia := TAtlasIdeIssueMedia.Create(FContext);
  FComments := TAtlasIdeIssueComments.Create(FContext, AHooks.Comments, AHooks.Refresh);
  FSummary := TAtlasIdeIssueSummary.Create(FContext, ACacheFolder);
  CreateDevelopment(AHooks.Project);
end;

destructor TAtlasIdeIssueParts.Destroy;
begin
  if FDevelopment <> nil then
  begin
    FDevelopment.Stop;
  end;
  FDevelopment := nil;
  FDevelopmentRef := nil;
  FSummary.Free;
  FComments.Free;
  FMedia.Free;
  FLinkWrites.Free;
  FChecklists.Free;
  FCommitPulls := nil;
  FLookups.Free;
  FContext.Free;
  inherited;
end;

/// <summary>Pull Requests zu ACommit über Anbieter und Transport von AContext; ohne Token kein Netz. Läuft im
/// Hintergrund.</summary>
function FetchCommitPulls(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
var
  mProvider: IAtlasTrackerProvider;
  mSource: IAtlasTrackerCommitPulls;
  mTransport: IAtlasCiTransport;
begin
  APulls := nil;
  mProvider := AContext.ProviderOf(ATarget);
  if not Supports(mProvider, IAtlasTrackerCommitPulls, mSource) then
  begin
    AError := TAtlasCiFetchError.UnknownProvider;
    Exit(False);
  end;
  mTransport := AContext.TransportOf(mProvider, ATarget);
  if mTransport = nil then
  begin
    AError := TAtlasCiFetchError.Unauthorized;
    Exit(False);
  end;
  Result := mSource.CommitPulls(TAtlasTrackerCall.Create(ATarget, mTransport, TAtlasIssuePreview.cTimeoutMs), ACommit,
    APulls, AError);
end;

procedure TAtlasIdeIssueParts.CreateCommitPulls(const ACacheFolder: string);
var
  mHooks: TAtlasCommitPullHooks;
  mContext: TAtlasIdeIssueContext;
begin
  // Eigene Routine: Die anonymen Methoden halten nur den Kontext; der Hintergrund hält dessen Besitzer.
  mContext := FContext;
  mHooks.Fetch :=
    function(const ATarget: TAtlasTrackerTarget; const ACommit: string; out APulls: TArray<TAtlasCommitPull>;
      out AError: TAtlasCiFetchError): Boolean
    begin
      Result := FetchCommitPulls(mContext, ATarget, ACommit, APulls, AError);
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

procedure TAtlasIdeIssueParts.CreateDevelopment(const AProject: TFunc<string>);
var
  mHooks: TAtlasIssueDevelopmentHooks;
  mContext: TAtlasIdeIssueContext;
  mProject: TFunc<string>;
begin
  // Eigene Routine: Die anonymen Methoden halten nur den Kontext und den Hook. Stop der Entwicklung löst sie wieder.
  mContext := FContext;
  mProject := AProject;
  mHooks := Default(TAtlasIssueDevelopmentHooks);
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

end.
