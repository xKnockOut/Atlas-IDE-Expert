/// <summary>„Issue anlegen …“ in der IDE: aus dem Editor und aus Befunden des Fensters „Atlas-Prüfung“.</summary>
/// <remarks>
/// „Issue anlegen …“ in der IDE (#1268): aus dem Editor (Kontextmenü, Befehl
/// Atlas.CreateIssue, Taste keys.createIssue) und aus Befunden des Fensters
/// „Atlas-Prüfung“. Abschaltbar mit issues.create.
/// - Vorschlag: Datei, Zeile, Methode und Auswahl aus der aktiven
///   Editoransicht, Branch und Commit der Arbeitskopie über TAtlasIdeNewIssueHead
///   (im Hintergrund), Text und Titel aus Atlas.IDE.Tracker.Issues.Internals.NewIssue.
/// - Tracker: der des aktiven Projekts (.atlas bzw. Zuordnung, #1261) zuerst,
///   dahinter die übrigen persönlichen Verbindungen (issues.connections).
/// - Dialog „Issue anlegen“: nichts geht ohne „Anlegen“ hinaus. Listen
///   (Typ, Priorität, Zuständig) und das Anlegen laufen in eigenen Threads mit
///   höchstens 10 s, die Ergebnisse kommen über TAtlasMainThread.
/// - Danach: TODO unter dem Cursor bekommt die Kennung (// TODO ATL-130: …),
///   sonst die Frage nach dem Kommentar // ATL-130; Kennung in die
///   Zwischenablage; Benachrichtigung mit „Im Browser öffnen“; auf Wunsch
///   „Beginnen“ wie in „Meine Issues“ (#765). Schlägt das Anlegen fehl, ändert
///   Atlas am Code nichts.
/// - Protokoll anonym: Anbieter und Ergebnis, nie Adresse, Projekt, Titel,
///   Text oder Token.
/// - Aus einem Absturzfall des Servers (#1355): Titel und Text (Stapel,
///   Version) vom Plugin-Kern; nach dem Anlegen öffnet „An Issue anhängen“
///   (#1276) mit den Dateien des Falls für das neue Issue.
/// - GitHub-Vorlagen (#2137, abschaltbar mit issues.create.templates): Ist der
///   gewählte Tracker der des Projekts, liest Atlas .github/ISSUE_TEMPLATE aus
///   der Arbeitskopie (im Hintergrund), sonst lädt der Kern sie aus dem
///   Repository. Vorbelegung: Version des Plugins, Delphi-Version und IDE,
///   Code und Fundstelle; Zuordnung aus issues.github.templateFields, ergänzt
///   und überschrieben von tracker.templateFields der .atlas. „Im Browser
///   fortsetzen“ öffnet nur https-Adressen. Was GitHub nicht übernahm
///   (Meilenstein, Typ, Projekte), nennt die Benachrichtigung.
/// - Aus einer Notiz (#3336, FromDraft): Titel und Text vom Aufrufer, sobald Branch
///   und Commit bekannt sind; er erfährt, ob das Issue angelegt ist.
/// - Fehler-Issue aus einer Exception, einem Absturz- oder Leckbericht (#2643,
///   abschaltbar mit issues.create.fromCrash): Entwurf aus TAtlasBugDrafts mit
///   dem Stand der Arbeitskopie und Suchtext für ähnliche Issues.
/// - Ähnliche Issues (#3805, abschaltbar mit issues.create.duplicates): Der
///   Dialog fragt TAtlasIdeNewIssueSimilar; „Stattdessen kommentieren“ zählt
///   für die Aufrufer wie „Abbrechen“.
/// - Dialoge öffnen nacheinander (ReadInTurn): Suche und Projekt gehören immer
///   nur einem.
/// - Rechte (#2437): Fehlt „Issue anlegen“ im gewählten Projekt, sperrt der
///   Dialog „Anlegen“ (Setup.LockOf); RightsRead meldet ihm neu gelesene.
/// Anbieter, Transport und „Beginnen“ kommen von TAtlasIdeIssues (Start).
/// Dialog und Editor über IAtlasTrackerViews (IAtlasNewIssueDialogs,
/// IAtlasNewIssueEditor; in der IDE Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog
/// und …Hosting.NewIssuePlace), Rückfrage und Zwischenablage über
/// Environment.Views.Prompts, aktives Projekt und .atlas über
/// Environment.Views.Services (Shell). Base erreicht „Issue anlegen“ über
/// IAtlasIssueCreation (Atlas.IDE.Tracker.Adapters.NewIssue an IAtlasNewIssueEntry,
/// bereitgestellt von der Komposition des Moduls, #1455).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue;

interface

uses
  System.SysUtils,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Titel und Text eines Vorschlags; Branch und Commit sind '' ohne Versionsverwaltung.</summary>
  TAtlasNewIssueCompose = reference to procedure(const ABranch, ACommit: string; out ATitle, ADescription: string);

  TAtlasIdeNewIssue = class
  public
    /// <summary>AIssues: Bereich „Meine Issues“ (Anbieter, Transport, Beginnen); AMessage: Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Start(AIssues: TAtlasIdeIssues; const AMessage: TProc<string>); static;
    /// <summary>Beim Entladen: auf laufende Anfragen warten (höchstens deren Zeitgrenze), danach wirkungslos.
    /// </summary>
    class procedure Stop; static;
    /// <summary>Rechte im Tracker gelesen (#2437): Der offene Dialog prüft „Anlegen“ neu.</summary>
    class procedure RightsRead; static;
    /// <summary>issues.create an und gestartet.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Aus dem Editor: Auswahl bzw. TODO an der Schreibmarke.</summary>
    class procedure FromEditor; static;
    /// <summary>Aus Befunden; mehrere ergeben ein Issue mit Liste.</summary>
    class procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>); static;
    /// <summary>Aus einem Absturzfall (#1355): ATitle und ADescription vorgeschlagen, AFiles nach dem Anlegen
    /// zum Anhängen vorgewählt.</summary>
    class procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>); static;
    /// <summary>Vorschlag für das Projekt AProject (#3336): Titel und Text aus ACompose mit Branch und Commit des
    /// Ordners AFolder; die Codezeile APlace bekommt danach die Kennung wie bei FromEditor. ADone genau einmal im
    /// Hauptthread: True, wenn das Issue angelegt ist; beim Entladen entfällt es.</summary>
    class procedure FromDraft(const AProject, AFolder: string; const APlace: TAtlasNewIssuePlace;
      const ACompose: TAtlasNewIssueCompose; const ADone: TProc<Boolean>); static;
    /// <summary>Enabled und issues.create.fromCrash an (#2643).</summary>
    class function BugsEnabled: Boolean; static;
    /// <summary>Entwurf zu einer Exception, einem Absturz- oder Leckbericht (#2643).</summary>
    class procedure FromBug(const ASource: TAtlasIssueDraftSource); static;
  end;

  /// <summary>IAtlasNewIssueEntry über TAtlasIdeNewIssue (Shell reicht es an die Adapter).</summary>
  TAtlasNewIssueEntry = class(TInterfacedObject, IAtlasNewIssueEntry)
  public
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
    /// <inheritdoc/>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
    /// <inheritdoc/>
    function BugsEnabled: Boolean;
    /// <inheritdoc/>
    procedure FromBug(const ASource: TAtlasIssueDraftSource);
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueHead,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueSimilar,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.LogRedaction,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

const
  cOutcomeKeys: array[TAtlasNewIssueOutcome] of string = ('created', 'noToken', 'notConfigured', 'rejected',
    'projectUnknown', 'invalid', 'unreadable', 'serverError', 'unreachable');
  cLogAborted = 'Issue anlegen: Anfrage mit %s abgebrochen';
  cLogClipboard = 'Issue anlegen: Zwischenablage belegt';
  cLogOutcome = 'Issue anlegen: %s, %s';
  /// <summary>Bitbreite der IDE für die Vorbelegung „Delphi 13 (64-Bit-IDE)“.</summary>
{$IFDEF WIN64}
  cIdeBits = 64;
{$ELSE}
  cIdeBits = 32;
{$ENDIF}

var
  Issues: TAtlasIdeIssues;
  IssuesRef: IInterface;
  /// <summary>Umgebung von Issues. Bleibt nach Stop stehen: Ein noch offener Dialog und die Meldung „Issue angelegt“
  /// fragen sie weiter, sie ist dann still.</summary>
  Environment: IAtlasTrackerEnvironment;
  /// <summary>Ähnliche Issues für alle Dialoge; ein Objekt, damit die Minutengrenze über sie hinweg gilt.</summary>
  Similar: TAtlasIdeNewIssueSimilar;
  SimilarRef: IAtlasNewIssueSimilar;
  Report: TProc<string>;
  Threads: TList<TThread>;
  /// <summary>Tracker der letzten Sendung (Send): Dorthin gehen danach die Dateien eines Absturzfalls, und dort
  /// beginnt „gleich beginnen“.</summary>
  LastTarget: TAtlasTrackerTarget;
  /// <summary>Projekt des offenen Dialogs (NewSetup): Nur für dessen Tracker gelten die Vorlagen der Arbeitskopie.
  /// </summary>
  DialogProject: string;
  /// <summary>Reihenfolge der Dialoge (ReadInTurn).</summary>
  Turns: TAtlasNewIssueTurns;
  /// <summary>Prüft „Anlegen“ im offenen Dialog neu (#2437, Setup.Watch); nil = keiner offen.</summary>
  Recheck: TProc;

function Labels: TAtlasNewIssueLabels;
begin
  Result.Location := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelLocation);
  Result.Line := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelLine);
  Result.Method := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelMethod);
  Result.Branch := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelBranch);
  Result.Commit := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelCommit);
  Result.Findings := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.LabelFindings);
  Result.FindingsTitle := TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.FindingsTitle);
end;

procedure Say(const AText: string);
begin
  if Assigned(Report) then
  begin
    Report(AText);
  end;
end;

/// <summary>AWork im Hintergrund, danach ADone über TAtlasMainThread; beim Entladen verfällt ADone.</summary>
procedure RunInBackground(const AWork: TProc; const ADone: TProc);
var
  mThread: TThread;
begin
  if Threads = nil then
  begin
    Threads := TList<TThread>.Create;
  end;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AWork();
      except
        on E: Exception do
          TAtlasGuard.Log(Format(cLogAborted, [E.ClassName], TFormatSettings.Invariant));
      end;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if (Threads = nil) or not Threads.Contains(mThread) then
          begin
            Exit;
          end;
          Threads.Remove(mThread);
          mThread.WaitFor;
          mThread.Free;
          ADone();
        end);
    end);
  mThread.FreeOnTerminate := False;
  Threads.Add(mThread);
  mThread.Start;
end;

/// <summary>Tracker des aktiven Projekts zuerst, dahinter die übrigen Verbindungen.</summary>
function TrackersOf(const AProject: string; out AIndex: Integer): TArray<TAtlasNewIssueTracker>;
var
  mResolved: TAtlasTrackerTarget;
  mConnection: string;
  mChoice: TAtlasNewIssueChoice;
begin
  Result := nil;
  mResolved := TAtlasIdeIssuesTargets.TrackerOf(Environment.Views, AProject, mConnection);
  for mChoice in TAtlasNewIssuePlan.ChoicesFor(mResolved, mConnection,
    TAtlasTrackerIssuesSettings.Current.IssuesConnections,
    AIndex) do
  begin
    Result := Result + [TAtlasNewIssueTracker.Create(mChoice.Caption, mChoice.Target)];
  end;
end;

procedure OpenPage(const APage: string);
begin
  if TAtlasNewIssuePlan.Opens(APage) then
  begin
    Environment.Shell.Open(APage);
  end;
end;

/// <summary>AKey an den Ort APlace schreiben, wenn Datei und Zeile noch so dastehen: ein TODO bekommt die Kennung,
/// sonst nach Rückfrage ein Kommentar // ATL-130.</summary>
procedure Mark(const APlace: TAtlasNewIssuePlace; const AKey: string);
var
  mEditor: IAtlasNewIssueEditor;
  mLine, mNew: string;
  mTodo: TAtlasTodoComment;
begin
  mEditor := Environment.Views.NewIssueEditor;
  if not APlace.Valid or not mEditor.LineAt(APlace, mLine) or (mLine <> APlace.LineText) then
  begin
    Exit;
  end;
  if TAtlasNewIssues.TodoAt(mLine, mTodo) then
  begin
    mNew := TAtlasNewIssues.WithKey(mLine, AKey);
    if (mNew <> mLine) and mEditor.WriteLine(APlace, mNew) then
    begin
      Say(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.TodoChanged, [Trim(mNew)]));
    end;
    Exit;
  end;
  if Environment.Views.Prompts.Confirm(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.InsertComment,
    [TAtlasNewIssues.KeyComment(AKey)])) then
  begin
    mEditor.WriteLine(APlace, TAtlasNewIssues.WithKeyComment(mLine, AKey));
  end;
end;

procedure Created(const AResult: TAtlasNewIssueResult; const ATitle: string; const APlace: TAtlasNewIssuePlace;
  AStartNow: Boolean);
var
  mPage, mText: string;
  mIssue: TAtlasTrackerIssue;
begin
  Mark(APlace, AResult.Key);
  if not Environment.Views.Prompts.CopyText(AResult.Key) then
  begin
    // Zwischenablage gerade von einem anderen Programm belegt: die Meldung nennt die Kennung trotzdem.
    TAtlasGuard.Log(cLogClipboard);
  end;
  mPage := AResult.Page;
  // Mit dem, was GitHub nicht übernahm (#2137).
  mText := TAtlasNewIssueRules.ResultTextOf(AResult, '', '');
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cNewIssue, TAtlasNotificationSeverity.Info,
    TAtlasStrings.Text(TAtlasTextId.NewIssueCreatedTitle), mText,
    [TAtlasNotificationCenter.Action(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Open),
    procedure
    begin
      OpenPage(mPage);
    end)]) = TAtlasNotificationMode.Show then
  begin
    Say(mText + ' ' + mPage);
  end;
  if AStartNow and (Issues <> nil) then
  begin
    mIssue := TAtlasTrackerIssue.Empty;
    mIssue.Key := AResult.Key;
    mIssue.Number := AResult.Number;
    mIssue.Title := ATitle;
    // In dem Tracker, an den der Dialog gesendet hat: Bei „Alle …“ ist sein Projekt nicht das zuletzt bediente.
    Issues.Commands.StartIssue(LastTarget, mIssue, DialogProject);
  end;
end;

/// <summary>Ordner, ab dem die Vorlagen der Arbeitskopie gesucht werden: der des Projekts, wenn ATarget dessen
/// Tracker ist; sonst '' (Vorlagen aus dem Repository).</summary>
function TemplateStart(const ATarget: TAtlasTrackerTarget): string;
var
  mConnection: string;
begin
  Result := '';
  if TAtlasNewIssuePlan.TemplatesPossible(DialogProject <> '',
    TAtlasTrackerIssuesSettings.Current.IssuesCreateTemplates,
    ATarget) and TAtlasNewIssuePlan.SameTracker(TAtlasIdeIssuesTargets.TrackerOf(Environment.Views, DialogProject,
      mConnection),
    ATarget) then
  begin
    Result := ExtractFileDir(DialogProject);
  end;
end;

procedure LoadFields(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mFields: TAtlasNewIssueFields;
  mLoaded, mTemplates: Boolean;
  mDone: TAtlasNewIssueFieldsDone;
  mStart: string;
begin
  if Issues = nil then
  begin
    Exit;
  end;
  mProvider := Issues.Context.ProviderOf(ATarget.Provider);
  mTarget := ATarget;
  mFields := TAtlasNewIssueFields.Empty;
  mLoaded := False;
  mDone := ADone;
  mTemplates := TAtlasTrackerIssuesSettings.Current.IssuesCreateTemplates;
  mStart := TemplateStart(ATarget);
  RunInBackground(
    procedure
    var
      mLocal: TArray<TAtlasIssueFormFile>;
    begin
      mLocal := nil;
      if mStart <> '' then
      begin
        mLocal := TAtlasGitHubNewIssue.LocalFiles(Environment.Files, mStart);
      end;
      mLoaded := TAtlasNewIssues.LoadFields(mProvider, mTarget, Issues.Context.TransportOf(mProvider, mTarget),
        TAtlasGitHubMetaRequest.Create(mTemplates, mLocal), mFields);
    end,
    procedure
    begin
      mDone(mFields, mLoaded);
    end);
end;

procedure Send(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
  const ADone: TAtlasNewIssueSendDone);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mDraft: TAtlasNewIssueDraft;
  mResult: TAtlasNewIssueResult;
  mDone: TAtlasNewIssueSendDone;
begin
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  if Issues = nil then
  begin
    ADone(mResult);
    Exit;
  end;
  mProvider := Issues.Context.ProviderOf(ATarget.Provider);
  mTarget := ATarget;
  LastTarget := ATarget;
  mDraft := ADraft;
  mDone := ADone;
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreachable);
  RunInBackground(
    procedure
    begin
      mResult := TAtlasNewIssues.CreateIssue(mProvider, mTarget, Issues.Context.TransportOf(mProvider, mTarget),
        mDraft);
    end,
    procedure
    begin
      // Anonym: Anbieter und Ergebnis, nie Adresse, Projekt, Titel oder Kennung.
      TAtlasGuard.Log(Format(cLogOutcome, [mTarget.Provider, cOutcomeKeys[mResult.Outcome]],
        TFormatSettings.Invariant));
      mDone(mResult);
    end);
end;

/// <summary>Dialog zeigen und nach dem Anlegen die Kennung verteilen (Hauptthread).</summary>
procedure ShowDialog(const ASetup: TAtlasNewIssueSetup; const APlace: TAtlasNewIssuePlace);
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
begin
  if Environment.Views.NewIssue.Execute(ASetup, LoadFields, Send, mResult, mStartNow) then
  begin
    Created(mResult, ASetup.Title, APlace, mStartNow);
  end;
end;

/// <summary>Wie ShowDialog, danach „An Issue anhängen“ mit AFiles für das neue Issue (#1355).</summary>
procedure ShowDialogWithFiles(const ASetup: TAtlasNewIssueSetup; const AFiles: TArray<TAtlasAttachFile>);
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
  mPlace: TAtlasNewIssuePlace;
begin
  // Aus einem Fall ändert Atlas den Code nicht.
  mPlace := TAtlasNewIssuePlace.None;
  if not Environment.Views.NewIssue.Execute(ASetup, LoadFields, Send, mResult, mStartNow) then
  begin
    Exit;
  end;
  Created(mResult, ASetup.Title, mPlace, mStartNow);
  if (Length(AFiles) > 0) and (Issues <> nil) and (mResult.Key <> '') then
  begin
    Issues.Commands.AttachFiles(LastTarget, mResult.Key, AFiles);
  end;
end;

/// <summary>Aktives Projekt der IDE über die Dienste der Shell; '' ohne.</summary>
function IdeProject: string;
begin
  Result := '';
  if Assigned(Environment.Views.Services.ActiveProjectFile) then
  begin
    Result := Environment.Views.Services.ActiveProjectFile();
  end;
end;

function TeamFields(const AProject: string): TAtlasIssueFormMappings;
begin
  Result := nil;
  if Assigned(Environment.Views.Services.TeamTemplateFields) then
  begin
    Result := Environment.Views.Services.TeamTemplateFields(AProject);
  end;
end;

/// <summary>Version des aktiven Projekts, wenn AProject es ist; sonst '' (die Projektoptionen anderer Projekte liest
/// Atlas dafür nicht).</summary>
function VersionOf(const AProject: string): string;
begin
  Result := '';
  if (AProject <> '') and SameText(AProject, IdeProject) and
    Assigned(Environment.Views.Services.ProjectVersion) then
  begin
    Result := Environment.Views.Services.ProjectVersion();
  end;
end;

/// <summary>Grund, warum im Projekt von ATarget kein Issue entstehen darf (#2437); '' = erlaubt bzw. unbekannt.
/// </summary>
function CreateLock(ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if Issues <> nil then
  begin
    Result := TAtlasNewIssuePlan.LockOf(Issues.Services.Rights.Link, ATarget);
  end;
end;

/// <summary>ARecheck nach jedem Lesen der Rechte ausführen; nil, sobald der Dialog weg ist.</summary>
procedure WatchRights(ARecheck: TProc);
begin
  Recheck := ARecheck;
end;

/// <summary>Vorbelegung für das Projekt AProject; ARoot ist die Arbeitskopie ('' unbekannt).</summary>
function NewSetup(const AProject, ARoot: string): TAtlasNewIssueSetup;
begin
  Result := TAtlasNewIssueSetup.Empty;
  DialogProject := AProject;
  Result.Trackers := TrackersOf(AProject, Result.TrackerIndex);
  Result.IncludeCode := TAtlasTrackerIssuesSettings.Current.IssuesCreateIncludeCode;
  Result.CanStart := (Issues <> nil) and Issues.Context.CanStart;
  Result.Facts := TAtlasIssueForms.FactsOf(CompilerVersion, cIdeBits);
  Result.Mappings := TAtlasIssueForms.MappingsWith(TAtlasTrackerIssuesSettings.Current.IssuesGitHubTemplateFields,
    TeamFields(AProject));
  Result.Rules := TAtlasNewIssueRules.Create;
  if TAtlasTrackerIssuesSettings.Current.IssuesCreateDuplicates then
  begin
    Result.Similar := SimilarRef;
  end;
  // Fehlerberichte vor dem Anlegen prüfen (#2646).
  if TAtlasTrackerIssuesSettings.Current.IssuesCreateBugCheck then
  begin
    TAtlasNewIssuePlan.AddHints(Result, AProject, VersionOf(AProject), ARoot);
    Result.HintFacts.English := TAtlasTextLanguage.IsEnglish;
    Result.HintFacts.Identity := TAtlasLogRedactor.EnvironmentIdentity;
  end;
  Result.OnBrowse :=
    procedure(AUrl: string)
    begin
      OpenPage(AUrl);
    end;
  Result.LockOf := CreateLock;
  Result.Watch := WatchRights;
end;

/// <summary>Dialog mit dem Entwurf zu ASource (#2643); der Code bleibt, wie er ist.</summary>
procedure ShowBugDialog(const ASource: TAtlasIssueDraftSource; const AHead: TAtlasBugDraftHead);
var
  mSetup: TAtlasNewIssueSetup;
  mFacts: TAtlasBugDraftFacts;
  mPlace: TAtlasNewIssuePlace;
begin
  mSetup := NewSetup(ASource.Project, AHead.Root);
  mFacts := Default(TAtlasBugDraftFacts);
  mFacts.English := TAtlasTextLanguage.IsEnglish;
  mFacts.Identity := TAtlasLogRedactor.EnvironmentIdentity;
  mFacts.Head := AHead;
  TAtlasBugDrafts.Fill(mSetup, ASource, mFacts);
  mSetup.SimilarQuery := TAtlasBugDrafts.SimilarQuery(ASource);
  mPlace := TAtlasNewIssuePlace.None;
  ShowDialog(mSetup, mPlace);
end;

/// <summary>Stand der Arbeitskopie von AFolder lesen ('' = keine), dann AShow damit ausführen, sobald kein anderer
/// Dialog offen ist. NewSetup erst in AShow rufen: Es gilt für den Dialog, der gerade öffnet.</summary>
procedure ReadInTurn(const AFolder: string; const AShow: TProc<TAtlasBugDraftHead>);
var
  mShow: TProc<TAtlasBugDraftHead>;
begin
  mShow := AShow;
  TAtlasIdeNewIssueHead.Read(TAtlasTrackerVcs.Create(Environment.Views), AFolder,
    procedure(AHead: TAtlasBugDraftHead)
    var
      mHead: TAtlasBugDraftHead;
    begin
      mHead := AHead;
      Turns.Run(
        procedure
        begin
          mShow(mHead);
        end);
    end);
end;

{ TAtlasIdeNewIssue }

class procedure TAtlasIdeNewIssue.Start(AIssues: TAtlasIdeIssues; const AMessage: TProc<string>);
begin
  Issues := AIssues;
  IssuesRef := AIssues;
  Environment := AIssues.Context.Environment;
  Similar := TAtlasIdeNewIssueSimilar.Create(AIssues);
  SimilarRef := Similar;
  Report := AMessage;
end;

class procedure TAtlasIdeNewIssue.Stop;
var
  mThread: TThread;
begin
  Turns.Clear;
  if Similar <> nil then
  begin
    Similar.Stop;
  end;
  Similar := nil;
  SimilarRef := nil;
  if Threads <> nil then
  begin
    // Höchstens die Zeitgrenze einer Anfrage (10 s); danach kommt kein Ergebnis mehr an.
    for mThread in Threads do
    begin
      mThread.WaitFor;
      mThread.Free;
    end;
    FreeAndNil(Threads);
  end;
  Issues := nil;
  IssuesRef := nil;
  Report := nil;
  Recheck := nil;
  LastTarget := Default(TAtlasTrackerTarget);
  DialogProject := '';
end;

class procedure TAtlasIdeNewIssue.RightsRead;
begin
  if Assigned(Recheck) then
  begin
    Recheck();
  end;
end;

class function TAtlasIdeNewIssue.Enabled: Boolean;
begin
  Result := (Issues <> nil) and TAtlasTrackerIssuesSettings.Shared.IssuesCreate;
end;

class procedure TAtlasIdeNewIssue.FromEditor;
var
  mProject: string;
  mContext: TAtlasNewIssueContext;
  mPlace: TAtlasNewIssuePlace;
begin
  if not Enabled then
  begin
    Exit;
  end;
  if not Environment.Views.NewIssueEditor.Capture(mPlace, mContext) then
  begin
    Say(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.NoEditor));
    Exit;
  end;
  mProject := IdeProject;
  ReadInTurn(ExtractFileDir(mContext.FileName),
    procedure(AHead: TAtlasBugDraftHead)
    var
      mSetup: TAtlasNewIssueSetup;
      mFull: TAtlasNewIssueContext;
    begin
      if not Enabled then
      begin
        Exit;
      end;
      mFull := mContext;
      mFull.Branch := AHead.Branch;
      mFull.Commit := AHead.Commit;
      mSetup := NewSetup(mProject, AHead.Root);
      mSetup.Title := TAtlasNewIssues.TitleOf(mFull);
      mSetup.Description := TAtlasNewIssues.DescriptionOf(mFull, Labels);
      mSetup.Code := TAtlasNewIssues.CodeOf(mFull);
      TAtlasGuard.Run(TAtlasFeature.Tracker,
        procedure
        begin
          ShowDialog(mSetup, mPlace);
        end);
    end);
end;

class procedure TAtlasIdeNewIssue.FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
var
  mProject: string;
  mFindings: TArray<TAtlasNewIssueFinding>;
begin
  if not Enabled or (Length(AFindings) = 0) then
  begin
    Exit;
  end;
  mFindings := AFindings;
  mProject := IdeProject;
  ReadInTurn(ExtractFileDir(mProject),
    procedure(AHead: TAtlasBugDraftHead)
    var
      mSetup: TAtlasNewIssueSetup;
      mContext: TAtlasNewIssueContext;
      mPlace: TAtlasNewIssuePlace;
    begin
      if not Enabled then
      begin
        Exit;
      end;
      mContext := TAtlasNewIssueContext.Empty;
      mContext.Branch := AHead.Branch;
      mContext.Commit := AHead.Commit;
      mSetup := NewSetup(mProject, AHead.Root);
      mSetup.Title := TAtlasNewIssues.TitleOfFindings(mFindings, Labels);
      mSetup.Description := TAtlasNewIssues.DescriptionOfFindings(mFindings, mContext, Labels);
      mSetup.Code := TAtlasNewIssues.CodeOfFindings(mFindings);
      // Aus Befunden ändert Atlas den Code nicht.
      mPlace := TAtlasNewIssuePlace.None;
      TAtlasGuard.Run(TAtlasFeature.Tracker,
        procedure
        begin
          ShowDialog(mSetup, mPlace);
        end);
    end);
end;

class procedure TAtlasIdeNewIssue.FromCrash(const ATitle, ADescription: string;
  const AFiles: TArray<TAtlasAttachFile>);
var
  mProject, mTitle, mDescription: string;
  mFiles: TArray<TAtlasAttachFile>;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mTitle := ATitle;
  mDescription := ADescription;
  mFiles := AFiles;
  mProject := IdeProject;
  // Ohne Stand der Arbeitskopie: Der Absturz geschah im Server, nicht im Projekt.
  ReadInTurn('',
    procedure(AHead: TAtlasBugDraftHead)
    begin
      if not Enabled then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.Tracker,
        procedure
        var
          mSetup: TAtlasNewIssueSetup;
        begin
          mSetup := NewSetup(mProject, '');
          mSetup.Title := mTitle;
          mSetup.Description := mDescription;
          ShowDialogWithFiles(mSetup, mFiles);
        end);
    end);
end;

class procedure TAtlasIdeNewIssue.FromDraft(const AProject, AFolder: string; const APlace: TAtlasNewIssuePlace;
  const ACompose: TAtlasNewIssueCompose; const ADone: TProc<Boolean>);
var
  mProject: string;
  mPlace: TAtlasNewIssuePlace;
  mCompose: TAtlasNewIssueCompose;
  mDone: TProc<Boolean>;
begin
  if Environment = nil then
  begin
    ADone(False);
    Exit;
  end;
  mProject := AProject;
  mPlace := APlace;
  mCompose := ACompose;
  mDone := ADone;
  ReadInTurn(AFolder,
    procedure(AHead: TAtlasBugDraftHead)
    var
      mCreated: Boolean;
      mHead: TAtlasBugDraftHead;
    begin
      mHead := AHead;
      mCreated := False;
      if Enabled then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          var
            mSetup: TAtlasNewIssueSetup;
            mResult: TAtlasNewIssueResult;
            mStartNow: Boolean;
          begin
            mSetup := NewSetup(mProject, mHead.Root);
            mCompose(mHead.Branch, mHead.Commit, mSetup.Title, mSetup.Description);
            if Environment.Views.NewIssue.Execute(mSetup, LoadFields, Send, mResult, mStartNow) then
            begin
              mCreated := True;
              Created(mResult, mSetup.Title, mPlace, mStartNow);
            end;
          end);
      end;
      mDone(mCreated);
    end);
end;

class function TAtlasIdeNewIssue.BugsEnabled: Boolean;
begin
  Result := Enabled and TAtlasTrackerIssuesSettings.Current.IssuesCreateFromCrash;
end;

class procedure TAtlasIdeNewIssue.FromBug(const ASource: TAtlasIssueDraftSource);
var
  mSource: TAtlasIssueDraftSource;
begin
  if not BugsEnabled then
  begin
    Exit;
  end;
  mSource := ASource;
  if mSource.Project = '' then
  begin
    mSource.Project := IdeProject;
  end;
  ReadInTurn(ExtractFileDir(mSource.Project),
    procedure(AHead: TAtlasBugDraftHead)
    var
      mHead: TAtlasBugDraftHead;
    begin
      mHead := AHead;
      if BugsEnabled then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            ShowBugDialog(mSource, mHead);
          end);
      end;
    end);
end;

{ TAtlasNewIssueEntry }

function TAtlasNewIssueEntry.Enabled: Boolean;
begin
  Result := TAtlasIdeNewIssue.Enabled;
end;

procedure TAtlasNewIssueEntry.FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
begin
  TAtlasIdeNewIssue.FromFindings(AFindings);
end;

procedure TAtlasNewIssueEntry.FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
begin
  TAtlasIdeNewIssue.FromCrash(ATitle, ADescription, AFiles);
end;

function TAtlasNewIssueEntry.BugsEnabled: Boolean;
begin
  Result := TAtlasIdeNewIssue.BugsEnabled;
end;

procedure TAtlasNewIssueEntry.FromBug(const ASource: TAtlasIssueDraftSource);
begin
  TAtlasIdeNewIssue.FromBug(ASource);
end;

end.
