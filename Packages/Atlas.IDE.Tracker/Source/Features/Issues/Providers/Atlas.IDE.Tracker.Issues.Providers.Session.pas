/// <summary>„Meine Issues“ für die Shell hinter IAtlasIssuesSession.</summary>
/// <remarks>
/// Legt die Sitzung samt „Issue anlegen“ an und hält sie; die Shell kennt nur den Vertrag. Die Teile (Befehle, Kacheln,
/// Tests, Angebote) halten die Sitzung selbst, auch wenn die Shell sie schon losgelassen hat.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.Session;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>„Meine Issues“ und „Issue anlegen“ für die Shell.</summary>
  TAtlasIssuesSession = class(TInterfacedObject, IAtlasIssuesSession)
  private
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FKeep: IInterface;
    FNewIssue: TAtlasIdeNewIssue;
    /// <summary>Hält FNewIssue.</summary>
    FNewIssueRef: IInterface;
  public
    /// <summary>AWelcome: Projekte der Willkommensseite (lebt bis nach Stop). AHooks: was die Sitzung von der IDE
    /// braucht. AMessage und ANewIssueMessage: Zeile in die Meldungsansicht, von „Meine Issues“ bzw. „Issue anlegen“.
    /// AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AWelcome: IAtlasTrackerWelcome;
      const AHooks: TAtlasIdeIssuesHooks; const AMessage, ANewIssueMessage: TProc<string>;
      const AEnvironment: IAtlasTrackerEnvironment);
    /// <summary>Ordner der Zwischenspeicher zu Issues (%LOCALAPPDATA%\Atlas\issues); auch ohne Sitzung.</summary>
    class function CacheFolder: string; static;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure QueryNow;
    /// <inheritdoc/>
    procedure AccessChanged;
    /// <inheritdoc/>
    function CodeTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function LinkTargets: TArray<TAtlasTrackerTarget>;
    /// <inheritdoc/>
    function ShowsAll: Boolean;
    /// <inheritdoc/>
    function ShownTarget: TAtlasTrackerTarget;
    /// <inheritdoc/>
    function CanStart: Boolean;
    /// <inheritdoc/>
    function TakeSearch(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function MentionHidden(const AProject, AUnitName: string): Boolean;
    /// <inheritdoc/>
    function HideMention(const AProject, AUnitName: string; AHidden: Boolean): Boolean;
    /// <inheritdoc/>
    function Lookups: IAtlasIssueLookups;
    /// <inheritdoc/>
    function CommitPulls: IAtlasCommitPulls;
    /// <inheritdoc/>
    function PaletteSearch: IAtlasIssuePaletteSearch;
    /// <inheritdoc/>
    function Commands: IAtlasIssuesCommands;
    /// <inheritdoc/>
    function Tiles: IAtlasIssuesTiles;
    /// <inheritdoc/>
    function Tests: IAtlasIssuesTests;
    /// <inheritdoc/>
    function NewOffers: IAtlasIssuesOffers;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.IssueLookups,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.SessionCommands,
  Atlas.IDE.Tracker.Issues.Internals.SessionOffers,
  Atlas.IDE.Tracker.Issues.Internals.SessionTests,
  Atlas.IDE.Tracker.Issues.Internals.SessionTiles;

/// <summary>Meldung „Rechte gelesen“ für ANewIssue. Hält es fest: Teile der Sitzung überleben sie.</summary>
function RightsReadOf(ANewIssue: TAtlasIdeNewIssue): TProc;
var
  mNewIssue: TAtlasIdeNewIssue;
  mKeep: IInterface;
begin
  mNewIssue := ANewIssue;
  mKeep := ANewIssue;
  Result :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mNewIssue.RightsRead;
      end;
    end;
end;

{ TAtlasIssuesSession }

constructor TAtlasIssuesSession.Create(const AWelcome: IAtlasTrackerWelcome;
  const AHooks: TAtlasIdeIssuesHooks; const AMessage, ANewIssueMessage: TProc<string>;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FIssues := TAtlasIdeIssues.Create(AWelcome, AMessage, AEnvironment);
  FKeep := FIssues;
  FIssues.Context.Hooks := AHooks;
  FNewIssue := TAtlasIdeNewIssue.Create(AEnvironment, ANewIssueMessage);
  FNewIssueRef := FNewIssue;
  FIssues.Services.OnRightsRead := RightsReadOf(FNewIssue);
end;

class function TAtlasIssuesSession.CacheFolder: string;
begin
  Result := TAtlasIdeIssuesTargets.IssuesFolder;
end;

procedure TAtlasIssuesSession.Start;
begin
  FIssues.Start;
  // Nach „Meine Issues“: Tracker, Transport und „Beginnen“ kommen von dort (#1268).
  FNewIssue.Start(FIssues);
end;

procedure TAtlasIssuesSession.Stop;
begin
  // Vor „Meine Issues“: wartet auf laufende Anfragen.
  FNewIssue.Stop;
  FIssues.Stop;
end;

procedure TAtlasIssuesSession.Refresh;
begin
  FIssues.Refresh;
end;

procedure TAtlasIssuesSession.QueryNow;
begin
  FIssues.QueryNow;
end;

procedure TAtlasIssuesSession.AccessChanged;
begin
  FIssues.Services.AccessChanged;
end;

function TAtlasIssuesSession.CodeTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := FIssues.Commands.CodeTarget(ATarget);
end;

function TAtlasIssuesSession.LinkTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := FIssues.Services.LinkTargets;
end;

function TAtlasIssuesSession.ShowsAll: Boolean;
begin
  Result := FIssues.Context.Selection.AllMode;
end;

function TAtlasIssuesSession.ShownTarget: TAtlasTrackerTarget;
begin
  Result := FIssues.Context.TargetOf(FIssues.Context.Selection.CurrentProject);
end;

function TAtlasIssuesSession.CanStart: Boolean;
begin
  Result := FIssues.Context.CanStart;
end;

function TAtlasIssuesSession.TakeSearch(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := FIssues.Services.Counting.Take(ATarget, 1);
end;

function TAtlasIssuesSession.MentionHidden(const AProject, AUnitName: string): Boolean;
begin
  Result := FIssues.Context.StateOf(AProject).MentionHidden(AUnitName);
end;

function TAtlasIssuesSession.HideMention(const AProject, AUnitName: string; AHidden: Boolean): Boolean;
var
  mState: TAtlasIssuesState;
begin
  mState := FIssues.Context.StateOf(AProject);
  Result := mState.HideMention(AUnitName, AHidden);
  if Result then
  begin
    FIssues.Context.SaveState(AProject, mState);
  end;
end;

function TAtlasIssuesSession.Lookups: IAtlasIssueLookups;
begin
  Result := nil;
  if FIssues.Services.Preview <> nil then
  begin
    Result := TAtlasIssueLookupsAccess.Create(FIssues.Services.Preview.Parts.Lookups);
  end;
end;

function TAtlasIssuesSession.CommitPulls: IAtlasCommitPulls;
begin
  Result := nil;
  if FIssues.Services.Preview <> nil then
  begin
    Result := FIssues.Services.Preview.Parts.CommitPulls;
  end;
end;

function TAtlasIssuesSession.PaletteSearch: IAtlasIssuePaletteSearch;
begin
  Result := nil;
  if FIssues.Services.PaletteSearch <> nil then
  begin
    Result := FIssues.Services.PaletteSearch;
  end;
end;

function TAtlasIssuesSession.Commands: IAtlasIssuesCommands;
begin
  Result := TAtlasIssuesSessionCommands.Create(FIssues, FNewIssue);
end;

function TAtlasIssuesSession.Tiles: IAtlasIssuesTiles;
begin
  Result := TAtlasIssuesSessionTiles.Create(FIssues);
end;

function TAtlasIssuesSession.Tests: IAtlasIssuesTests;
begin
  Result := TAtlasIssuesSessionTests.Create(FIssues);
end;

function TAtlasIssuesSession.NewOffers: IAtlasIssuesOffers;
begin
  Result := TAtlasIssuesSessionOffers.Create(FIssues, FNewIssue);
end;

end.
