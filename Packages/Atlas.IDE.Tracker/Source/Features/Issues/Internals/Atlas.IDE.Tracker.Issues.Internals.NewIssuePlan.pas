/// <summary>Entscheidungen von „Issue anlegen …“, ohne IDE prüfbar; Regeln des Dialogs über
/// IAtlasNewIssueRules.</summary>
/// <remarks>
/// Entscheidungen von „Issue anlegen …“ (#1268) ohne IDE prüfbar (#1967); die Steuerung
/// (Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue) ruft nur noch Editor, Dialog, Hintergrund und Benachrichtigung:
/// - Auswahl der Tracker: der des aktiven Projekts zuerst, dahinter die übrigen persönlichen Verbindungen, und ihre
///   Beschriftung („Firma (GitHub · github.com)“);
/// - ob GitHub-Vorlagen der Arbeitskopie gelten (#2137) und ob eine Seite im Browser öffnen darf;
/// - Dialoge nacheinander (TAtlasNewIssueTurns);
/// - warum „Anlegen“ im gewählten Projekt gesperrt ist (#2437);
/// - Regeln des Dialogs (TAtlasNewIssueRules) und Texte zum Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

type
  /// <summary>Eintrag der Tracker-Auswahl im Dialog.</summary>
  TAtlasNewIssueChoice = record
    Caption: string;
    Target: TAtlasTrackerTarget;
  end;

  TAtlasNewIssuePlan = class
  public
    /// <summary>„Anbieter · Server“, mit Verbindungsnamen AConnection davor.</summary>
    class function CaptionOf(const AConnection: string; const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Tracker des Projekts AResolved (Verbindung AConnection, ohne Anbieter keiner; Sprache aus
    /// AConnections) zuerst, dahinter die übrigen AConnections; AIndex der vorgewählte (der erste), -1 ohne
    /// Einträge.</summary>
    class function Choices(const AResolved: TAtlasTrackerTarget; const AConnection: string;
      const AConnections: TArray<TAtlasTrackerConnection>; out AIndex: Integer): TArray<TAtlasNewIssueChoice>;
      static;
    /// <summary>Wie Choices mit den Verbindungen aus issues.connections (AConnectionsJson).</summary>
    class function ChoicesFor(const AResolved: TAtlasTrackerTarget; const AConnection, AConnectionsJson: string;
      out AIndex: Integer): TArray<TAtlasNewIssueChoice>; static;
    /// <summary>Gleicher Tracker: Anbieter, Server und Projekt ohne Groß-/Kleinschreibung.</summary>
    class function SameTracker(const A, B: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Kommen Vorlagen aus der Arbeitskopie in Frage: mit Projekt (AHasProject), GitHub und
    /// issues.create.templates (AEnabled)? Ob ATarget der Tracker des Projekts ist, prüft der Aufrufer.</summary>
    class function TemplatesPossible(AHasProject, AEnabled: Boolean; const ATarget: TAtlasTrackerTarget): Boolean;
      static;
    /// <summary>Darf die Seite APage im Browser öffnen (nur https)?</summary>
    class function Opens(const APage: string): Boolean; static;
    /// <summary>ASetup um die Hinweise zu einem Fehlerbericht (#2646) ergänzen: Name und Version AVersion des
    /// Projekts AProject ('' ohne), Wurzeln ARoot (Arbeitskopie, '' ohne) und Projektordner. Benutzernamen und Sprache
    /// setzt der Aufrufer.</summary>
    class procedure AddHints(var ASetup: TAtlasNewIssueSetup; const AProject, AVersion, ARoot: string); static;
    /// <summary>Grund, warum im Projekt von ATarget kein Issue entstehen darf (#2437, Setup.LockOf); '' = erlaubt
    /// bzw. unbekannt.</summary>
    class function LockOf(const ARights: IAtlasTrackerRights; const ATarget: TAtlasTrackerTarget): string; static;
  end;

  /// <summary>Dialoge „Issue anlegen“ nacheinander: Suche und Projekt gehören immer nur einem. Der Stand der
  /// Arbeitskopie kommt im Hintergrund, ein zweiter Auftrag kann also fertig werden, während der Dialog des ersten
  /// offen ist. Leer ist kein Dialog offen. Hauptthread.</summary>
  TAtlasNewIssueTurns = record
  private
    FRunning: Boolean;
    FWaiting: TArray<TProc>;
  public
    /// <summary>ADialog sofort ausführen; ist schon einer offen, erst danach.</summary>
    procedure Run(const ADialog: TProc);
    /// <summary>Beim Entladen: Was noch wartet, verfällt.</summary>
    procedure Clear;
  end;

  /// <summary>Regeln des Dialogs „Issue anlegen“ (IAtlasNewIssueRules): Vorlagen (#2137) über TAtlasIssueForms,
  /// Beschreibung über TAtlasNewIssues, Issue-Felder über TAtlasGitHubNewIssue, Vorwahl für Fehler über
  /// TAtlasBugDrafts, Texte zum Ergebnis.</summary>
  TAtlasNewIssueRules = class(TInterfacedObject, IAtlasNewIssueRules)
  public
    /// <inheritdoc/>
    function TitleOf(const AForm: TAtlasIssueForm; const ASuggested: string): string;
    /// <inheritdoc/>
    function Prefill(const AForm: TAtlasIssueForm; const AMappings: TAtlasIssueFormMappings;
      const AFacts: TAtlasIssueFormFacts): TAtlasIssueFormAnswers;
    /// <inheritdoc/>
    function Missing(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers): TArray<string>;
    /// <inheritdoc/>
    function Body(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers): string;
    /// <inheritdoc/>
    function OwnText(const AForm: TAtlasIssueForm; const ADescription: string; const AAnswers: TAtlasIssueFormAnswers;
      const AMappings: TAtlasIssueFormMappings; const AFacts: TAtlasIssueFormFacts): string;
    /// <inheritdoc/>
    function LinkFields(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers): TAtlasIssueFormMappings;
    /// <inheritdoc/>
    function BrowserUrl(const ALink: TAtlasIssueFormLink): string;
    /// <inheritdoc/>
    function RepositoryPage(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function Compose(const ADescription, ACode: string; AIncludeCode: Boolean): string;
    /// <inheritdoc/>
    function ValidValue(const AField: TAtlasGitHubIssueField; const AValue: string): Boolean;
    /// <inheritdoc/>
    function ResultText(const AResult: TAtlasNewIssueResult; const AProject, AServer: string): string;
    /// <inheritdoc/>
    function BugType(const ATypes: TArray<string>): string;
    /// <inheritdoc/>
    function BugForm(const AForms: TArray<TAtlasIssueForm>): Integer;
    /// <summary>Text zum Ergebnis; AProject für „Projekt unbekannt“, AServer für „kein Token“.</summary>
    class function ResultTextOf(const AResult: TAtlasNewIssueResult; const AProject, AServer: string): string;
      static;
    /// <summary>"Meilenstein, Typ, Projekt x" aus ADropped; '' ohne.</summary>
    class function DroppedText(const ADropped: TAtlasGitHubDropped): string; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Connections;

const
  cGitHubName = 'GitHub';
  cYouTrackName = 'YouTrack';
  cHttps = 'https://';

function Choice(const ACaption: string; const ATarget: TAtlasTrackerTarget): TAtlasNewIssueChoice;
begin
  Result.Caption := ACaption;
  Result.Target := ATarget;
end;

class function TAtlasNewIssuePlan.CaptionOf(const AConnection: string; const ATarget: TAtlasTrackerTarget): string;
var
  mProvider: string;
begin
  if SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    mProvider := cGitHubName;
  end
  else
  begin
    mProvider := cYouTrackName;
  end;
  Result := mProvider + ' · ' + ATarget.Server;
  if AConnection <> '' then
  begin
    Result := AConnection + ' (' + Result + ')';
  end;
end;

class function TAtlasNewIssuePlan.Choices(const AResolved: TAtlasTrackerTarget; const AConnection: string;
  const AConnections: TArray<TAtlasTrackerConnection>; out AIndex: Integer): TArray<TAtlasNewIssueChoice>;
var
  mResolved, mTarget: TAtlasTrackerTarget;
  mItem: TAtlasTrackerConnection;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AConnections) + 1);
  mCount := 0;
  mResolved := AResolved;
  mResolved.Language := TAtlasTrackerConnections.LanguageOf(AConnections, mResolved);
  if mResolved.Provider <> '' then
  begin
    Result[0] := Choice(CaptionOf(AConnection, mResolved), mResolved);
    mCount := 1;
  end;
  for mItem in AConnections do
  begin
    if (AConnection <> '') and SameText(mItem.Name, AConnection) then
    begin
      Continue;
    end;
    mTarget := TAtlasTrackerTarget.Create(mItem.Provider, mItem.Url, '', '');
    mTarget.Language := mItem.Language;
    Result[mCount] := Choice(CaptionOf(mItem.Name, mTarget), mTarget);
    Inc(mCount);
  end;
  SetLength(Result, mCount);
  AIndex := -1;
  if mCount > 0 then
  begin
    AIndex := 0;
  end;
end;

class function TAtlasNewIssuePlan.ChoicesFor(const AResolved: TAtlasTrackerTarget; const AConnection,
  AConnectionsJson: string; out AIndex: Integer): TArray<TAtlasNewIssueChoice>;
begin
  Result := Choices(AResolved, AConnection, TAtlasTrackerConnections.Read(AConnectionsJson), AIndex);
end;

class function TAtlasNewIssuePlan.SameTracker(const A, B: TAtlasTrackerTarget): Boolean;
begin
  Result := SameText(A.Provider, B.Provider) and SameText(A.Server, B.Server) and SameText(A.Project, B.Project);
end;

class function TAtlasNewIssuePlan.TemplatesPossible(AHasProject, AEnabled: Boolean;
  const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := AHasProject and SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) and AEnabled;
end;

class function TAtlasNewIssuePlan.Opens(const APage: string): Boolean;
begin
  Result := APage.StartsWith(cHttps, True);
end;

class procedure TAtlasNewIssuePlan.AddHints(var ASetup: TAtlasNewIssueSetup; const AProject, AVersion,
  ARoot: string);
begin
  ASetup.HintRules := TAtlasNewIssueHintRules.Create;
  ASetup.HintFacts.AtlasVersion := ASetup.Facts.Version;
  ASetup.HintFacts.ProjectName := ChangeFileExt(ExtractFileName(AProject), '');
  ASetup.HintFacts.ProjectVersion := AVersion;
  ASetup.HintFacts.Roots := nil;
  if ARoot <> '' then
  begin
    ASetup.HintFacts.Roots := [ARoot];
  end;
  if AProject <> '' then
  begin
    ASetup.HintFacts.Roots := ASetup.HintFacts.Roots + [ExtractFileDir(AProject)];
  end;
end;

class function TAtlasNewIssuePlan.LockOf(const ARights: IAtlasTrackerRights;
  const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasTrackerRightsPlan.Lock(ARights, TAtlasTrackerRightAsk.ForProject(ATarget, ATarget.Project),
    TAtlasTrackerRight.CreateIssue);
end;

{ TAtlasNewIssueTurns }

procedure TAtlasNewIssueTurns.Run(const ADialog: TProc);
var
  mCount: Integer;
  mNext: TProc;
begin
  mCount := Length(FWaiting);
  SetLength(FWaiting, mCount + 1);
  FWaiting[mCount] := ADialog;
  if FRunning then
  begin
    Exit;
  end;
  FRunning := True;
  try
    while Length(FWaiting) > 0 do
    begin
      mNext := FWaiting[0];
      Delete(FWaiting, 0, 1);
      mNext();
    end;
  finally
    FRunning := False;
  end;
end;

procedure TAtlasNewIssueTurns.Clear;
begin
  FWaiting := nil;
end;

{ TAtlasNewIssueRules }

function TAtlasNewIssueRules.TitleOf(const AForm: TAtlasIssueForm; const ASuggested: string): string;
begin
  Result := TAtlasIssueForms.TitleOf(AForm, ASuggested);
end;

function TAtlasNewIssueRules.Prefill(const AForm: TAtlasIssueForm; const AMappings: TAtlasIssueFormMappings;
  const AFacts: TAtlasIssueFormFacts): TAtlasIssueFormAnswers;
begin
  Result := TAtlasIssueForms.Prefill(AForm, AMappings, AFacts);
end;

function TAtlasNewIssueRules.Missing(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers):
  TArray<string>;
begin
  Result := TAtlasIssueForms.Missing(AForm, AAnswers);
end;

function TAtlasNewIssueRules.Body(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers): string;
begin
  Result := TAtlasIssueForms.Body(AForm, AAnswers);
end;

function TAtlasNewIssueRules.OwnText(const AForm: TAtlasIssueForm; const ADescription: string;
  const AAnswers: TAtlasIssueFormAnswers; const AMappings: TAtlasIssueFormMappings;
  const AFacts: TAtlasIssueFormFacts): string;
var
  mFacts: TAtlasIssueFormFacts;
begin
  // Vorbelegung ohne den Entwurf: Befund, Stapel und Code bleiben damit im Ergebnis.
  mFacts := AFacts;
  mFacts.Finding := '';
  mFacts.Stack := '';
  mFacts.Code := '';
  Result := TAtlasIssueForms.OwnText(AForm, ADescription, AAnswers, Prefill(AForm, AMappings, mFacts));
end;

function TAtlasNewIssueRules.LinkFields(const AForm: TAtlasIssueForm;
  const AAnswers: TAtlasIssueFormAnswers): TAtlasIssueFormMappings;
begin
  Result := TAtlasIssueForms.LinkFields(AForm, AAnswers);
end;

function TAtlasNewIssueRules.BrowserUrl(const ALink: TAtlasIssueFormLink): string;
begin
  Result := TAtlasIssueForms.BrowserUrl(ALink);
end;

function TAtlasNewIssueRules.RepositoryPage(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasGitHubNewIssue.RepositoryPage(ATarget);
end;

function TAtlasNewIssueRules.Compose(const ADescription, ACode: string; AIncludeCode: Boolean): string;
begin
  Result := TAtlasNewIssues.Compose(ADescription, ACode, AIncludeCode);
end;

function TAtlasNewIssueRules.ValidValue(const AField: TAtlasGitHubIssueField; const AValue: string): Boolean;
begin
  Result := TAtlasGitHubNewIssue.ValidValue(AField, AValue);
end;

function TAtlasNewIssueRules.ResultText(const AResult: TAtlasNewIssueResult; const AProject, AServer: string): string;
begin
  Result := ResultTextOf(AResult, AProject, AServer);
end;

class function TAtlasNewIssueRules.DroppedText(const ADropped: TAtlasGitHubDropped): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if ADropped.Milestone then
  begin
    mParts := mParts + [TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.DroppedMilestone)];
  end;
  if ADropped.IssueType then
  begin
    mParts := mParts + [TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.DroppedType)];
  end;
  if Length(ADropped.Projects) > 0 then
  begin
    mParts := mParts + [TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.DroppedProjects,
      [string.Join(', ', ADropped.Projects)])];
  end;
  Result := string.Join(', ', mParts);
end;

class function TAtlasNewIssueRules.ResultTextOf(const AResult: TAtlasNewIssueResult;
  const AProject, AServer: string): string;
begin
  case AResult.Outcome of
    TAtlasNewIssueOutcome.Created:
      begin
        Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Created, [AResult.Key]);
        // GitHub setzt Typ und Meilenstein nur mit Schreibrechten und schweigt sonst (#2137).
        if AResult.Dropped.Any then
        begin
          Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Dropped, [AResult.Key,
            DroppedText(AResult.Dropped)]);
        end;
      end;
    TAtlasNewIssueOutcome.NoToken:
      Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.NoToken, [AServer]);
    TAtlasNewIssueOutcome.NotConfigured:
      Result := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.NotConfigured);
    TAtlasNewIssueOutcome.Rejected:
      Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Rejected, [AResult.HttpStatus]);
    TAtlasNewIssueOutcome.ProjectUnknown:
      Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.ProjectUnknown, [AProject]);
    TAtlasNewIssueOutcome.Invalid:
      Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Invalid, [AResult.TrackerMessage]);
    TAtlasNewIssueOutcome.Unreadable:
      Result := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Unreadable);
    TAtlasNewIssueOutcome.ServerError:
      Result := TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.ServerError, [AResult.HttpStatus]);
  else
    Result := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Unreachable);
  end;
end;

function TAtlasNewIssueRules.BugType(const ATypes: TArray<string>): string;
begin
  Result := TAtlasBugDrafts.BugTypeOf(ATypes);
end;

function TAtlasNewIssueRules.BugForm(const AForms: TArray<TAtlasIssueForm>): Integer;
begin
  Result := TAtlasBugDrafts.BugFormOf(AForms);
end;

end.
