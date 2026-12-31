/// <summary>Issues in der Befehlspalette suchen: Quelle der Palette für den Tracker des aktiven Projekts.</summary>
/// <remarks>
/// Issues in der Befehlspalette suchen (#1270, issues.paletteSearch): Quelle
/// der Palette für den Tracker des aktiven Projekts (IAtlasIssuePaletteSearch, für die Palette über
/// Atlas.IDE.Tracker.Adapters.PaletteSearch).
/// - Auslöser und Anfrage aus Atlas.IDE.Tracker.Issues.Internals.PaletteSearch: "#Text",
///   "#42", bei YouTrack "ATL-12" und "ATL-Text"; andere Eingaben bleiben
///   bei den Befehlen, ohne Netz.
/// - Die Abfrage beim Tracker (entprellt, eine Anfrage zur Zeit, Zeitgrenze
///   5 s, letzte Antwort) steht in Atlas.IDE.Tracker.Issues.Internals.IdeIssueSearchFetch. Bis
///   zur Antwort steht „Suche im Tracker …“ in der Gruppe „Issues“ unter den
///   Befehlen; die Befehle erscheinen sofort.
/// - Enthält der Suchtext einen Doppelpunkt, ist er eine Abfrage: Vorschläge
///   stehen vor den Treffern, eine Fehlerstelle in der Statuszeile (#2438,
///   issues.queryAssist, Atlas.IDE.Tracker.Issues.Internals.IdePaletteAssist). Suche und
///   Vorschläge kommen unabhängig; jede Ankunft zeigt die Gruppe neu.
/// - Leeres "#": die zuletzt in „Atlas-Issue“ geöffneten Issues (höchstens
///   10, aus der Vorschau) ohne Netzabfrage.
/// - Enter öffnet die Vorschau (#1264; mit issues.preview aus den Browser),
///   Strg+Enter beginnt das Issue wie in „Meine Issues“, Umschalt+Enter öffnet
///   den Browser, Strg+C kopiert die Kennung.
/// - Andere Eingaben zeigen die Übergänge des aktuellen Issues (#2124, Hook
///   States, issues.statusState) als Gruppe „Aktuelles Issue“; Enter führt
///   den Übergang aus (Hook StateRun). Ohne Netz, auch mit issues.paletteSearch
///   aus.
/// - Mit issues.paletteSearch aus gibt es keine Suche und keinen Netzzugriff.
/// Ziel, Transport, Vorschau, „Beginnen“ und die zuletzt geöffneten Issues
/// kommen über Hooks („Meine Issues“).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearchPlan,
  Atlas.IDE.Tracker.Issues.Internals.IdePaletteAssist,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssueSearchFetch,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryAssist,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Tracker.Issues.Contract.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Tracker des aktiven Projekts; nil ohne Anbieter bzw. Server.</summary>
  TAtlasIssueSearchTargetHook = reference to function(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
  TAtlasIssueSearchRecentHook = reference to function(const ATarget: TAtlasTrackerTarget):
    TArray<TAtlasTrackerIssue>;
  TAtlasIssueSearchShowHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string);
  /// <summary>Übergänge des aktuellen Issues, die zur Eingabe passen (#2124); nil ohne.</summary>
  TAtlasIssueSearchStatesHook = reference to function(const APattern: string): TArray<TAtlasCommand>;

  TAtlasIssueSearchHooks = record
    Target: TAtlasIssueSearchTargetHook;
    /// <summary>Transport mit dem Token aus dem Anmeldespeicher; nil ohne Token. Ohne Dialog.</summary>
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Issue in „Atlas-Issue“ zeigen.</summary>
    Show: TAtlasIssueSearchShowHook;
    /// <summary>issues.preview an (sonst öffnet Enter den Browser).</summary>
    PreviewActive: TFunc<Boolean>;
    Recent: TAtlasIssueSearchRecentHook;
    /// <summary>„Beginnen“ wie in „Meine Issues“, im Projekt mit diesem Tracker.</summary>
    Start: TProc<TAtlasTrackerTarget, TAtlasTrackerIssue>;
    /// <summary>„Beginnen“ möglich: ein gezeigtes Projekt hat diesen Tracker.</summary>
    CanStart: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Report: TProc<string>;
    States: TAtlasIssueSearchStatesHook;
    /// <summary>Zeile aus States ausführen; False, wenn sie nicht von dort stammt.</summary>
    StateRun: TFunc<string, Boolean>;
  end;

  TAtlasIdeIssueSearch = class(TInterfacedObject, IAtlasIssuePaletteSearch)
  private
    FHooks: TAtlasIssueSearchHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    FShow: TProc<TAtlasPaletteGroup>;
    FFetch: TAtlasIdeIssueSearchFetch;
    FFetchRef: IInterface;
    FIssues: TArray<TAtlasTrackerIssue>;
    /// <summary>Zuletzt gezeigte Gruppe ohne Vorschläge.</summary>
    FGroup: TAtlasPaletteGroup;
    /// <summary>Fragt die Vorschläge.</summary>
    FQueryAssist: TAtlasIdeQueryAssist;
    /// <summary>Hält FQueryAssist.</summary>
    FQueryAssistRef: IAtlasQueryAssist;
    /// <summary>Vorschläge und Fehlerstelle zum Suchtext (#2438).</summary>
    FAssist: TAtlasIdePaletteAssist;
    /// <summary>Legt die Abfrage-Hilfe an.</summary>
    procedure CreateAssist;
    /// <summary>Antwort der Suche AQuery zeigen: Treffer, Hinweis oder Fehler.</summary>
    procedure Answered(const AQuery: TAtlasIssueSearchQuery; AAnswer: TAtlasIssueSearchAnswer;
      const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
    /// <summary>Treffer AIssues als Gruppe ATitle zeigen; ohne Treffer ein Hinweis.</summary>
    procedure ShowIssues(const ATitle: string; const AQuery: TAtlasIssueSearchQuery;
      const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Gruppe nur mit dem Zustand AStatus zeigen.</summary>
    procedure ShowStatus(const AStatus: string);
    /// <summary>Gruppe AGroup mit den Vorschlägen dazu in der Palette zeigen.</summary>
    procedure ShowGroup(const AGroup: TAtlasPaletteGroup);
    /// <summary>Übergänge des aktuellen Issues zur Eingabe (#2124); ohne passende keine Gruppe.</summary>
    procedure ShowStates(const APattern: string);
    /// <summary>Ohne Tracker gehört "#…" trotzdem nicht zu den Befehlen: Hinweis statt stiller Leere.</summary>
    procedure ShowNoTracker(const APattern: string);
    /// <summary>Zuletzt gesehene Issues ("#" allein).</summary>
    procedure ShowRecent(const AQuery: TAtlasIssueSearchQuery);
    /// <summary>Kennung oder Text: dieselbe Eingabe wie zuletzt aus der letzten Antwort, sonst nach der Wartezeit
    /// fragen.</summary>
    procedure ShowOrSearch(const AQuery: TAtlasIssueSearchQuery);
    /// <summary>Übergang des aktuellen Issues (#2124): Enter und Strg+Enter führen ihn aus, die übrigen Tasten
    /// nichts. True, wenn AItem von dort stammt.</summary>
    function RanState(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction): Boolean;
    /// <summary>Text zum Fehler AError der Suche AQuery; '' ohne Meldung.</summary>
    function ErrorText(AError: TAtlasCiFetchError; const AQuery: TAtlasIssueSearchQuery): string;
    /// <summary>Issue AKey im Browser öffnen.</summary>
    procedure Browse(const AKey: string);
  public
    /// <summary>Quelle mit den Haken AHooks. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssueSearchHooks; const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Abbrechen, kurz auf Anfragen warten, Hooks lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>issues.paletteSearch an?</summary>
    class function Active: Boolean; static;
    { IAtlasIssuePaletteSearch }
    /// <inheritdoc/>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <inheritdoc/>
    procedure Changed(const APattern: string);
    /// <inheritdoc/>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <inheritdoc/>
    procedure Closed;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasIdeIssueSearch }

constructor TAtlasIdeIssueSearch.Create(const AHooks: TAtlasIssueSearchHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
var
  mOwner: TAtlasIdeIssueSearch;
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FMessage := TAtlasMessageSink.Create(FHooks.Report);
  FStarted := True;
  // Die Abfrage lebt, solange eine Anfrage läuft; Stop löst ihren Rückruf.
  mOwner := Self;
  FFetch := TAtlasIdeIssueSearchFetch.Create(FHooks.Transport,
    procedure(const AQuery: TAtlasIssueSearchQuery; AAnswer: TAtlasIssueSearchAnswer;
      const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError)
    begin
      mOwner.Answered(AQuery, AAnswer, AIssues, AError);
    end, TAtlasIssueSearchUse.Palette, AEnvironment);
  FFetchRef := FFetch;
  CreateAssist;
end;

procedure TAtlasIdeIssueSearch.CreateAssist;
var
  mHooks: TAtlasQueryAssistHooks;
  mFetch: TAtlasIdeIssueSearchFetch;
begin
  // Dieselbe Verbindung wie die Suche; Stop löst alle Rückrufe.
  mFetch := FFetch;
  mHooks := Default(TAtlasQueryAssistHooks);
  mHooks.Transport := FHooks.Transport;
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mFetch.Provider;
    end;
  FQueryAssist := TAtlasIdeQueryAssist.Create(mHooks);
  FQueryAssistRef := FQueryAssist;
  FAssist := TAtlasIdePaletteAssist.Create(FQueryAssistRef,
    procedure
    begin
      ShowGroup(FGroup);
    end);
  FFetch.OnDue :=
    procedure
    begin
      FAssist.Ask(FFetch.Target);
    end;
end;

destructor TAtlasIdeIssueSearch.Destroy;
begin
  Stop;
  FFetch := nil;
  FFetchRef := nil;
  FAssist.Free;
  FQueryAssist := nil;
  FQueryAssistRef := nil;
  inherited;
end;

procedure TAtlasIdeIssueSearch.Answered(const AQuery: TAtlasIssueSearchQuery; AAnswer: TAtlasIssueSearchAnswer;
  const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
begin
  if not FStarted or not Assigned(FShow) then
  begin
    Exit;
  end;
  case AAnswer of
    TAtlasIssueSearchAnswer.Show:
      ShowIssues(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesGroup), AQuery, AIssues);
    TAtlasIssueSearchAnswer.Ignore:
      ; // Abgebrochen: Eine neuere Eingabe zeigt ihr eigenes Ergebnis.
    TAtlasIssueSearchAnswer.Error:
      ShowStatus(ErrorText(AError, AQuery));
  end;
end;

procedure TAtlasIdeIssueSearch.ShowIssues(const ATitle: string; const AQuery: TAtlasIssueSearchQuery;
  const AIssues: TArray<TAtlasTrackerIssue>);
var
  mStatus: string;
begin
  FIssues := AIssues;
  if Length(AIssues) = 0 then
  begin
    mStatus := TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesNone);
  end
  else
  begin
    mStatus := TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesKeys);
  end;
  ShowGroup(TAtlasPaletteGroup.Create(ATitle, mStatus, AQuery.Highlight, TAtlasIssuePaletteSearch.Rows(AIssues)));
end;

procedure TAtlasIdeIssueSearch.ShowStatus(const AStatus: string);
begin
  FIssues := nil;
  ShowGroup(TAtlasPaletteGroup.Create(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesGroup), AStatus, '',
    nil));
end;

procedure TAtlasIdeIssueSearch.ShowGroup(const AGroup: TAtlasPaletteGroup);
begin
  FGroup := AGroup;
  if Assigned(FShow) then
  begin
    FShow(FAssist.Extend(AGroup));
  end;
end;

function TAtlasIdeIssueSearch.ErrorText(AError: TAtlasCiFetchError; const AQuery: TAtlasIssueSearchQuery): string;
begin
  Result := '';
  case TAtlasIssuePaletteSearchPlan.ErrorOf(AError, AQuery.Kind) of
    TAtlasIssueSearchError.Config:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueFetchConfig);
    TAtlasIssueSearchError.Token:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken);
    TAtlasIssueSearchError.KeyNotFound:
      Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueFetchNotFound, [AQuery.Key]);
    TAtlasIssueSearchError.NoneFound:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesNone);
    TAtlasIssueSearchError.Timeout:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesTimeout);
    TAtlasIssueSearchError.Network:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorNetwork);
    TAtlasIssueSearchError.Invalid:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorInvalid);
  end;
end;

procedure TAtlasIdeIssueSearch.ShowStates(const APattern: string);
var
  mRows: TArray<TAtlasCommand>;
begin
  mRows := nil;
  if Assigned(FHooks.States) then
  begin
    mRows := FHooks.States(APattern);
  end;
  FIssues := nil;
  if Length(mRows) = 0 then
  begin
    ShowGroup(TAtlasPaletteGroup.None);
    Exit;
  end;
  ShowGroup(TAtlasPaletteGroup.Create(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.PaletteStateGroup),
    TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.PaletteStateStatus), Trim(APattern), mRows));
end;

procedure TAtlasIdeIssueSearch.ShowNoTracker(const APattern: string);
begin
  if Active and TAtlasIssuePaletteSearchPlan.IsIssueInput(APattern) then
  begin
    ShowStatus(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesNoTracker));
  end
  else
  begin
    ShowStates(APattern);
  end;
end;

procedure TAtlasIdeIssueSearch.ShowRecent(const AQuery: TAtlasIssueSearchQuery);
var
  mRecent: TArray<TAtlasTrackerIssue>;
begin
  mRecent := nil;
  if Assigned(FHooks.Recent) then
  begin
    mRecent := FHooks.Recent(FFetch.Target);
  end;
  if Length(mRecent) = 0 then
  begin
    ShowStatus(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesNoRecent));
  end
  else
  begin
    ShowIssues(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesRecent), AQuery, mRecent);
  end;
end;

procedure TAtlasIdeIssueSearch.ShowOrSearch(const AQuery: TAtlasIssueSearchQuery);
var
  mLast: TArray<TAtlasTrackerIssue>;
begin
  if FFetch.Last(AQuery, mLast) then
  begin
    ShowIssues(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesGroup), AQuery, mLast);
    FAssist.Ask(FFetch.Target);
  end
  else
  begin
    ShowStatus(TAtlasIssueMessages.Text(TAtlasIssueMessageId.PaletteIssuesSearching));
    FFetch.Search(AQuery);
  end;
end;

procedure TAtlasIdeIssueSearch.Browse(const AKey: string);
var
  mUrl: string;
begin
  if FFetch.Provider = nil then
  begin
    Exit;
  end;
  // Nur die Seite aus der eingetragenen Adresse; nie eine Adresse aus der Antwort.
  mUrl := FFetch.Provider.IssuePage(FFetch.Target, AKey);
  TAtlasIssuePreview.Browse(FEnvironment.Shell, mUrl);
end;

procedure TAtlasIdeIssueSearch.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FFetch.Stop;
  FQueryAssist.Stop;
  FShow := nil;
  FHooks := Default(TAtlasIssueSearchHooks);
  FMessage.Clear;
end;

class function TAtlasIdeIssueSearch.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPaletteSearch;
end;

procedure TAtlasIdeIssueSearch.Opened(const AShow: TProc<TAtlasPaletteGroup>);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  FShow := nil;
  FIssues := nil;
  mProvider := nil;
  mTarget := Default(TAtlasTrackerTarget);
  if FStarted then
  begin
    // Die Übergänge des aktuellen Issues (#2124) gibt es auch ohne Suche im Tracker.
    FShow := AShow;
    if Active and Assigned(FHooks.Target) then
    begin
      // Einmal je Öffnen: Tracker des aktiven Projekts (liest die .atlas, kein Netz).
      mProvider := FHooks.Target(mTarget);
    end;
  end;
  FAssist.Clear;
  FFetch.Open(mProvider, mTarget);
end;

procedure TAtlasIdeIssueSearch.Changed(const APattern: string);
var
  mQuery: TAtlasIssueSearchQuery;
begin
  if not Assigned(FShow) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Palette,
    procedure
    begin
      // Jede Eingabe ersetzt die laufende Anfrage.
      FFetch.Cancel;
      if FFetch.Provider = nil then
      begin
        ShowNoTracker(APattern);
        Exit;
      end;
      mQuery := TAtlasIssuePaletteSearch.Parse(FFetch.Target, APattern);
      FAssist.Changed(APattern, mQuery);
      case mQuery.Kind of
        TAtlasIssueSearchKind.None:
          ShowStates(APattern);
        TAtlasIssueSearchKind.Recent:
          ShowRecent(mQuery);
      else
        ShowOrSearch(mQuery);
      end;
    end);
end;

procedure TAtlasIdeIssueSearch.Closed;
begin
  FShow := nil;
  FFetch.Close;
  FAssist.Clear;
  FIssues := nil;
end;

function TAtlasIdeIssueSearch.RanState(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction): Boolean;
begin
  Result := FStarted and TAtlasIssuePaletteSearchPlan.RunsState(AAction) and Assigned(FHooks.StateRun) and
    FHooks.StateRun(AItem.Id);
end;

procedure TAtlasIdeIssueSearch.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
var
  mIssue: TAtlasTrackerIssue;
begin
  if RanState(AItem, AAction) or not FStarted or
    not TAtlasIssuePaletteSearchPlan.IssueOf(FIssues, AItem, mIssue) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Palette,
    procedure
    begin
      case AAction of
        TAtlasPaletteAction.Open:
          if Assigned(FHooks.Show) and Assigned(FHooks.PreviewActive) and FHooks.PreviewActive() then
          begin
            FHooks.Show(FFetch.Target, mIssue.Key);
          end
          else
          begin
            Browse(mIssue.Key);
          end;
        TAtlasPaletteAction.Start:
          if Assigned(FHooks.Start) and Assigned(FHooks.CanStart) and FHooks.CanStart(FFetch.Target) then
          begin
            FHooks.Start(FFetch.Target, mIssue);
          end
          else
          begin
            FMessage.Say(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.PaletteIssuesCannotStart, [mIssue.Key]));
          end;
        TAtlasPaletteAction.Browse:
          Browse(mIssue.Key);
        TAtlasPaletteAction.Copy:
          FEnvironment.Views.Prompts.CopyText(mIssue.Key);
        TAtlasPaletteAction.Toggle:
          begin
            // Schalten gibt es nur für Einstellungen (#1884); Alt+Enter auf einem Issue tut nichts.
          end;
      end;
    end);
end;

end.
