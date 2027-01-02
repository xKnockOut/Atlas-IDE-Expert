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
/// - Dialog „Issue anlegen“: Angelegt wird nur mit „Anlegen“; die Suche nach
///   ähnlichen Issues (issues.create.duplicates) sendet vorher Begriffe an
///   den gewählten Tracker. Listen
///   (Typ, Priorität, Zuständig) und das Anlegen laufen im Hintergrund
///   (TAtlasIdeNewIssueRequests).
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
/// AEnvironment.Views.Prompts, aktives Projekt und .atlas über
/// AEnvironment.Views.Services (Shell). Base erreicht „Issue anlegen“ über
/// IAtlasIssueCreation (Atlas.IDE.Tracker.Adapters.NewIssue an IAtlasNewIssueEntry,
/// bereitgestellt von der Komposition des Moduls, #1455).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue;

interface

uses
  System.SysUtils,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueRequests,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueSimilar,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan;

type
  /// <summary>Titel und Text eines Vorschlags; Branch und Commit sind '' ohne Versionsverwaltung.</summary>
  TAtlasNewIssueCompose = reference to procedure(const ABranch, ACommit: string; out ATitle, ADescription: string);

  /// <summary>„Issue anlegen“ für Editor, Befunde, Abstürze, Notizen und Fehlerberichte; gehört der Sitzung.</summary>
  TAtlasIdeNewIssue = class(TInterfacedObject, IAtlasNewIssueEntry)
  private
    /// <summary>Anbieter, Transport und „Beginnen“; nil vor Start und nach Stop.</summary>
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FIssuesRef: IInterface;
    /// <summary>Bleibt nach Stop stehen: Ein noch offener Dialog und die Meldung „Issue angelegt“ fragen sie weiter,
    /// sie ist dann still.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    /// <summary>Ähnliche Issues für alle Dialoge; ein Objekt, damit die Minutengrenze über sie hinweg gilt.</summary>
    FSimilar: TAtlasIdeNewIssueSimilar;
    /// <summary>Hält FSimilar.</summary>
    FSimilarRef: IAtlasNewIssueSimilar;
    /// <summary>Listen lesen und Issue senden.</summary>
    FRequests: TAtlasIdeNewIssueRequests;
    /// <summary>Hält FRequests.</summary>
    FRequestsRef: IInterface;
    /// <summary>Zeile in die Meldungsansicht; nil nach Stop.</summary>
    FReport: TProc<string>;
    /// <summary>Reihenfolge der Dialoge (ReadInTurn).</summary>
    FTurns: TAtlasNewIssueTurns;
    /// <summary>Prüft „Anlegen“ im offenen Dialog neu (#2437, Setup.Watch); nil = keiner offen.</summary>
    FRecheck: TProc;
    /// <summary>AText in die Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>AKey an den Ort APlace schreiben, wenn Datei und Zeile noch so dastehen: ein TODO bekommt die Kennung,
    /// sonst nach Rückfrage ein Kommentar // ATL-130.</summary>
    procedure Mark(const APlace: TAtlasNewIssuePlace; const AKey: string);
    /// <summary>Nach dem Anlegen: Kennung verteilen, benachrichtigen, auf Wunsch beginnen.</summary>
    procedure Created(const AResult: TAtlasNewIssueResult; const ATitle: string; const APlace: TAtlasNewIssuePlace;
      AStartNow: Boolean);
    /// <summary>Dialog zeigen und nach dem Anlegen die Kennung verteilen (Hauptthread).</summary>
    procedure ShowDialog(const ASetup: TAtlasNewIssueSetup; const APlace: TAtlasNewIssuePlace);
    /// <summary>Wie ShowDialog, danach „An Issue anhängen“ mit AFiles für das neue Issue (#1355).</summary>
    procedure ShowDialogWithFiles(const ASetup: TAtlasNewIssueSetup; const AFiles: TArray<TAtlasAttachFile>);
    /// <summary>Dialog mit dem Entwurf zu ASource (#2643); der Code bleibt, wie er ist.</summary>
    procedure ShowBugDialog(const ASource: TAtlasIssueDraftSource; const AHead: TAtlasBugDraftHead);
    /// <summary>Grund, warum im Projekt von ATarget kein Issue entstehen darf (#2437); '' = erlaubt bzw. unbekannt.
    /// </summary>
    function CreateLock(ATarget: TAtlasTrackerTarget): string;
    /// <summary>ARecheck nach jedem Lesen der Rechte ausführen; nil, sobald der Dialog weg ist.</summary>
    procedure WatchRights(ARecheck: TProc);
    /// <summary>Vorbelegung für das Projekt AProject; ARoot ist die Arbeitskopie ('' unbekannt).</summary>
    function NewSetup(const AProject, ARoot: string): TAtlasNewIssueSetup;
    /// <summary>Stand der Arbeitskopie von AFolder lesen ('' = keine), dann AShow damit ausführen, sobald kein anderer
    /// Dialog offen ist. NewSetup erst in AShow rufen: Es gilt für den Dialog, der gerade öffnet.</summary>
    procedure ReadInTurn(const AFolder: string; const AShow: TProc<TAtlasBugDraftHead>);
  public
    /// <summary>AEnvironment: Fenster, Dateizugriff und Shell; AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const AEnvironment: IAtlasTrackerEnvironment; const AMessage: TProc<string>);
    /// <summary>AIssues: Bereich „Meine Issues“ (Anbieter, Transport, Beginnen), schon gestartet.</summary>
    procedure Start(AIssues: TAtlasIdeIssues);
    /// <summary>Beim Entladen: auf laufende Anfragen warten (höchstens deren Zeitgrenze), danach wirkungslos.
    /// </summary>
    procedure Stop;
    /// <summary>Rechte im Tracker gelesen (#2437): Der offene Dialog prüft „Anlegen“ neu.</summary>
    procedure RightsRead;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <summary>Aus dem Editor: Auswahl bzw. TODO an der Schreibmarke.</summary>
    procedure FromEditor;
    /// <inheritdoc/>
    procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
    /// <inheritdoc/>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
    /// <summary>Vorschlag für das Projekt AProject (#3336): Titel und Text aus ACompose mit Branch und Commit des
    /// Ordners AFolder; die Codezeile APlace bekommt danach die Kennung wie bei FromEditor. ADone genau einmal im
    /// Hauptthread: True, wenn das Issue angelegt ist; beim Entladen entfällt es.</summary>
    procedure FromDraft(const AProject, AFolder: string; const APlace: TAtlasNewIssuePlace;
      const ACompose: TAtlasNewIssueCompose; const ADone: TProc<Boolean>);
    /// <summary>Enabled und issues.create.fromCrash an (#2643).</summary>
    function BugsEnabled: Boolean;
    /// <summary>Entwurf zu einer Exception, einem Absturz- oder Leckbericht (#2643).</summary>
    procedure FromBug(const ASource: TAtlasIssueDraftSource);
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueHead,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssue,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.LogRedaction,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

const
  cLogClipboard = 'Issue anlegen: Zwischenablage belegt';
  /// <summary>Bitbreite der IDE für die Vorbelegung „Delphi 13 (64-Bit-IDE)“.</summary>
{$IFDEF WIN64}
  cIdeBits = 64;
{$ELSE}
  cIdeBits = 32;
{$ENDIF}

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

/// <summary>Tracker des aktiven Projekts zuerst, dahinter die übrigen Verbindungen.</summary>
function TrackersOf(const AEnvironment: IAtlasTrackerEnvironment; const AProject: string;
  out AIndex: Integer): TArray<TAtlasNewIssueTracker>;
var
  mResolved: TAtlasTrackerTarget;
  mConnection: string;
  mChoice: TAtlasNewIssueChoice;
begin
  Result := nil;
  mResolved := TAtlasIdeIssuesTargets.TrackerOf(AEnvironment.Views, AProject, mConnection);
  for mChoice in TAtlasNewIssuePlan.ChoicesFor(mResolved, mConnection,
    TAtlasTrackerIssuesSettings.Current.IssuesConnections,
    AIndex) do
  begin
    Result := Result + [TAtlasNewIssueTracker.Create(mChoice.Caption, mChoice.Target)];
  end;
end;

/// <summary>Seite APage im Browser öffnen, sofern es eine https-Adresse ist.</summary>
procedure OpenPage(const AEnvironment: IAtlasTrackerEnvironment; const APage: string);
begin
  if TAtlasNewIssuePlan.Opens(APage) then
  begin
    AEnvironment.Shell.Open(APage);
  end;
end;

/// <summary>Aktives Projekt der IDE über die Dienste der Shell; '' ohne.</summary>
function IdeProject(const AEnvironment: IAtlasTrackerEnvironment): string;
begin
  Result := '';
  if Assigned(AEnvironment.Views.Services.ActiveProjectFile) then
  begin
    Result := AEnvironment.Views.Services.ActiveProjectFile();
  end;
end;

/// <summary>Zuordnung der Vorlagenfelder aus der .atlas des Projekts AProject.</summary>
function TeamFields(const AEnvironment: IAtlasTrackerEnvironment; const AProject: string): TAtlasIssueFormMappings;
begin
  Result := nil;
  if Assigned(AEnvironment.Views.Services.TeamTemplateFields) then
  begin
    Result := AEnvironment.Views.Services.TeamTemplateFields(AProject);
  end;
end;

/// <summary>Version des aktiven Projekts, wenn AProject es ist; sonst '' (die Projektoptionen anderer Projekte liest
/// Atlas dafür nicht).</summary>
function VersionOf(const AEnvironment: IAtlasTrackerEnvironment; const AProject: string): string;
begin
  Result := '';
  if (AProject <> '') and SameText(AProject, IdeProject(AEnvironment)) and
    Assigned(AEnvironment.Views.Services.ProjectVersion) then
  begin
    Result := AEnvironment.Views.Services.ProjectVersion();
  end;
end;

{ TAtlasIdeNewIssue }

procedure TAtlasIdeNewIssue.Say(const AText: string);
begin
  TAtlasCalls.Send(FReport, AText);
end;

procedure TAtlasIdeNewIssue.Mark(const APlace: TAtlasNewIssuePlace; const AKey: string);
var
  mEditor: IAtlasNewIssueEditor;
  mLine, mNew: string;
  mTodo: TAtlasTodoComment;
begin
  mEditor := FEnvironment.Views.NewIssueEditor;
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
  if FEnvironment.Views.Prompts.Confirm(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.InsertComment,
    [TAtlasNewIssues.KeyComment(AKey)])) then
  begin
    mEditor.WriteLine(APlace, TAtlasNewIssues.WithKeyComment(mLine, AKey));
  end;
end;

procedure TAtlasIdeNewIssue.Created(const AResult: TAtlasNewIssueResult; const ATitle: string;
  const APlace: TAtlasNewIssuePlace; AStartNow: Boolean);
var
  mPage, mText: string;
  mIssue: TAtlasTrackerIssue;
  mEnvironment: IAtlasTrackerEnvironment;
begin
  // Die Meldung überlebt das Modul: nur die Umgebung festhalten, nicht Self.
  mEnvironment := FEnvironment;
  Mark(APlace, AResult.Key);
  if not FEnvironment.Views.Prompts.CopyText(AResult.Key) then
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
      OpenPage(mEnvironment, mPage);
    end)]) = TAtlasNotificationMode.Show then
  begin
    Say(mText + ' ' + mPage);
  end;
  if AStartNow and (FIssues <> nil) then
  begin
    mIssue := TAtlasTrackerIssue.Empty;
    mIssue.Key := AResult.Key;
    mIssue.Number := AResult.Number;
    mIssue.Title := ATitle;
    // In dem Tracker, an den der Dialog gesendet hat: Bei „Alle …“ ist sein Projekt nicht das zuletzt bediente.
    FIssues.Commands.StartIssue(FRequests.LastTarget, mIssue, FRequests.Project);
  end;
end;

procedure TAtlasIdeNewIssue.ShowDialog(const ASetup: TAtlasNewIssueSetup; const APlace: TAtlasNewIssuePlace);
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
begin
  if FEnvironment.Views.NewIssue.Execute(ASetup, FRequests.OnLoad(), FRequests.OnSend(), mResult, mStartNow) then
  begin
    Created(mResult, ASetup.Title, APlace, mStartNow);
  end;
end;

procedure TAtlasIdeNewIssue.ShowDialogWithFiles(const ASetup: TAtlasNewIssueSetup;
  const AFiles: TArray<TAtlasAttachFile>);
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
  mPlace: TAtlasNewIssuePlace;
begin
  // Aus einem Fall ändert Atlas den Code nicht.
  mPlace := TAtlasNewIssuePlace.None;
  if not FEnvironment.Views.NewIssue.Execute(ASetup, FRequests.OnLoad(), FRequests.OnSend(), mResult, mStartNow) then
  begin
    Exit;
  end;
  Created(mResult, ASetup.Title, mPlace, mStartNow);
  if (Length(AFiles) > 0) and (FIssues <> nil) and (mResult.Key <> '') then
  begin
    FIssues.Commands.AttachFiles(FRequests.LastTarget, mResult.Key, AFiles);
  end;
end;

function TAtlasIdeNewIssue.CreateLock(ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if FIssues <> nil then
  begin
    Result := TAtlasNewIssuePlan.LockOf(FIssues.Services.Rights.Link, ATarget);
  end;
end;

procedure TAtlasIdeNewIssue.WatchRights(ARecheck: TProc);
begin
  FRecheck := ARecheck;
end;

function TAtlasIdeNewIssue.NewSetup(const AProject, ARoot: string): TAtlasNewIssueSetup;
var
  mEnvironment: IAtlasTrackerEnvironment;
begin
  Result := TAtlasNewIssueSetup.Empty;
  FRequests.Project := AProject;
  Result.Trackers := TrackersOf(FEnvironment, AProject, Result.TrackerIndex);
  Result.IncludeCode := TAtlasTrackerIssuesSettings.Current.IssuesCreateIncludeCode;
  Result.CanStart := (FIssues <> nil) and FIssues.Context.CanStart;
  Result.Facts := TAtlasIssueForms.FactsOf(CompilerVersion, cIdeBits);
  Result.Mappings := TAtlasIssueForms.MappingsWith(TAtlasTrackerIssuesSettings.Current.IssuesGitHubTemplateFields,
    TeamFields(FEnvironment, AProject));
  Result.Rules := TAtlasNewIssueRules.Create;
  if TAtlasTrackerIssuesSettings.Current.IssuesCreateDuplicates then
  begin
    Result.Similar := FSimilarRef;
  end;
  // Fehlerberichte vor dem Anlegen prüfen (#2646).
  if TAtlasTrackerIssuesSettings.Current.IssuesCreateBugCheck then
  begin
    TAtlasNewIssuePlan.AddHints(Result, AProject, VersionOf(FEnvironment, AProject), ARoot);
    Result.HintFacts.English := TAtlasTextLanguage.IsEnglish;
    Result.HintFacts.Identity := TAtlasLogRedactor.EnvironmentIdentity;
  end;
  mEnvironment := FEnvironment;
  Result.OnBrowse :=
    procedure(AUrl: string)
    begin
      OpenPage(mEnvironment, AUrl);
    end;
  Result.LockOf := CreateLock;
  Result.Watch := WatchRights;
end;

procedure TAtlasIdeNewIssue.ShowBugDialog(const ASource: TAtlasIssueDraftSource; const AHead: TAtlasBugDraftHead);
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

procedure TAtlasIdeNewIssue.ReadInTurn(const AFolder: string; const AShow: TProc<TAtlasBugDraftHead>);
var
  mShow: TProc<TAtlasBugDraftHead>;
  mKeep: IInterface;
begin
  mShow := AShow;
  // Lesen und Dialog überdauern die Sitzung: AShow greift auf Self zu.
  mKeep := Self;
  TAtlasIdeNewIssueHead.Read(TAtlasTrackerVcs.Create(FEnvironment.Views), AFolder,
    procedure(AHead: TAtlasBugDraftHead)
    var
      mHead: TAtlasBugDraftHead;
    begin
      mHead := AHead;
      if mKeep <> nil then
      begin
        FTurns.Run(
          procedure
          begin
            mShow(mHead);
          end);
      end;
    end);
end;

constructor TAtlasIdeNewIssue.Create(const AEnvironment: IAtlasTrackerEnvironment; const AMessage: TProc<string>);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FReport := AMessage;
end;

procedure TAtlasIdeNewIssue.Start(AIssues: TAtlasIdeIssues);
var
  mSimilar: TAtlasIdeNewIssueSimilar;
  mRequests: TAtlasIdeNewIssueRequests;
begin
  FIssues := AIssues;
  FIssuesRef := AIssues;
  mSimilar := TAtlasIdeNewIssueSimilar.Create(AIssues);
  FSimilarRef := mSimilar;
  FSimilar := mSimilar;
  mRequests := TAtlasIdeNewIssueRequests.Create(AIssues);
  FRequestsRef := mRequests;
  FRequests := mRequests;
end;

procedure TAtlasIdeNewIssue.Stop;
begin
  FTurns.Clear;
  if FSimilar <> nil then
  begin
    FSimilar.Stop;
  end;
  FSimilar := nil;
  FSimilarRef := nil;
  // Bleibt danach stehen: Ein noch offener Dialog fragt weiter und bekommt nichts mehr.
  if FRequests <> nil then
  begin
    FRequests.Stop;
  end;
  FIssues := nil;
  FIssuesRef := nil;
  FReport := nil;
  FRecheck := nil;
end;

procedure TAtlasIdeNewIssue.RightsRead;
begin
  TAtlasCalls.Call(FRecheck);
end;

function TAtlasIdeNewIssue.Enabled: Boolean;
begin
  Result := (FIssues <> nil) and TAtlasTrackerIssuesSettings.Shared.IssuesCreate;
end;

procedure TAtlasIdeNewIssue.FromEditor;
var
  mProject: string;
  mContext: TAtlasNewIssueContext;
  mPlace: TAtlasNewIssuePlace;
begin
  if not Enabled then
  begin
    Exit;
  end;
  if not FEnvironment.Views.NewIssueEditor.Capture(mPlace, mContext) then
  begin
    Say(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.NoEditor));
    Exit;
  end;
  mProject := IdeProject(FEnvironment);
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

procedure TAtlasIdeNewIssue.FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
var
  mProject: string;
  mFindings: TArray<TAtlasNewIssueFinding>;
begin
  if not Enabled or (Length(AFindings) = 0) then
  begin
    Exit;
  end;
  mFindings := AFindings;
  mProject := IdeProject(FEnvironment);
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

procedure TAtlasIdeNewIssue.FromCrash(const ATitle, ADescription: string;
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
  mProject := IdeProject(FEnvironment);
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

procedure TAtlasIdeNewIssue.FromDraft(const AProject, AFolder: string; const APlace: TAtlasNewIssuePlace;
  const ACompose: TAtlasNewIssueCompose; const ADone: TProc<Boolean>);
var
  mProject: string;
  mPlace: TAtlasNewIssuePlace;
  mCompose: TAtlasNewIssueCompose;
  mDone: TProc<Boolean>;
begin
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
            if FEnvironment.Views.NewIssue.Execute(mSetup, FRequests.OnLoad(), FRequests.OnSend(), mResult,
              mStartNow) then
            begin
              mCreated := True;
              Created(mResult, mSetup.Title, mPlace, mStartNow);
            end;
          end);
      end;
      mDone(mCreated);
    end);
end;

function TAtlasIdeNewIssue.BugsEnabled: Boolean;
begin
  Result := Enabled and TAtlasTrackerIssuesSettings.Current.IssuesCreateFromCrash;
end;

procedure TAtlasIdeNewIssue.FromBug(const ASource: TAtlasIssueDraftSource);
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
    mSource.Project := IdeProject(FEnvironment);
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

end.
