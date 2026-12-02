unit Atlas.IDE.Tracker.Issues.IdeNewIssue;

// „Issue anlegen …“ in der IDE (#1268): aus dem Editor (Kontextmenü, Befehl
// Atlas.CreateIssue, Taste keys.createIssue) und aus Befunden des Fensters
// „Atlas-Prüfung“. Abschaltbar mit issues.create.
// - Vorschlag: Datei, Zeile, Methode und Auswahl aus der aktiven
//   Editoransicht, Branch und Commit der Arbeitskopie über TAtlasIdeVcs.Run
//   (im Hintergrund), Text und Titel aus Atlas.IDE.Tracker.Issues.NewIssue.
// - Tracker: der des aktiven Projekts (.atlas bzw. Zuordnung, #1261) zuerst,
//   dahinter die übrigen persönlichen Verbindungen (issues.connections).
// - Dialog TAtlasNewIssueDialog: nichts geht ohne „Anlegen“ hinaus. Listen
//   (Typ, Priorität, Zuständig) und das Anlegen laufen in eigenen Threads mit
//   höchstens 10 s, die Ergebnisse kommen über TAtlasMainThread.
// - Danach: TODO unter dem Cursor bekommt die Kennung (// TODO ATL-130: …),
//   sonst die Frage nach dem Kommentar // ATL-130; Kennung in die
//   Zwischenablage; Benachrichtigung mit „Im Browser öffnen“; auf Wunsch
//   „Beginnen“ wie in „Meine Issues“ (#765). Schlägt das Anlegen fehl, ändert
//   Atlas am Code nichts.
// - Protokoll anonym: Anbieter und Ergebnis, nie Adresse, Projekt, Titel,
//   Text oder Token.
// - Aus einem Absturzfall des Servers (#1355): Titel und Text (Stapel,
//   Version) vom Plugin-Kern; nach dem Anlegen öffnet „An Issue anhängen“
//   (#1276) mit den Dateien des Falls für das neue Issue.
// - GitHub-Vorlagen (#2137, abschaltbar mit issues.create.templates): Ist der
//   gewählte Tracker der des Projekts, liest Atlas .github/ISSUE_TEMPLATE aus
//   der Arbeitskopie (im Hintergrund), sonst lädt der Kern sie aus dem
//   Repository. Vorbelegung: Version des Plugins, Delphi-Version und IDE,
//   Code und Fundstelle; Zuordnung aus issues.github.templateFields, ergänzt
//   und überschrieben von tracker.templateFields der .atlas. „Im Browser
//   fortsetzen“ öffnet nur https-Adressen. Was GitHub nicht übernahm
//   (Meilenstein, Typ, Projekte), nennt die Benachrichtigung.
// Anbieter, Transport und „Beginnen“ kommen von TAtlasIdeIssues (Start).
// Dialog und Editor über TAtlasTrackerViews (IAtlasNewIssueDialogs,
// IAtlasNewIssueEditor; in der IDE Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog
// und …Hosting.NewIssuePlace), Rückfrage und Zwischenablage über
// TAtlasTrackerViews.Prompts, aktives Projekt und .atlas über
// TAtlasNewIssueServices (Shell). Base erreicht „Issue anlegen“ über
// IAtlasIssueCreation (Atlas.IDE.Tracker.Adapters.NewIssue an IAtlasNewIssueEntry,
// bereitgestellt von der Komposition des Moduls, #1455).

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Was „Issue anlegen“ von der IDE braucht; die Shell setzt es über TAtlasIdeNewIssue.Use. nil = fehlt.
  /// </summary>
  TAtlasNewIssueServices = record
    /// <summary>Aktives Projekt der IDE; '' ohne.</summary>
    ActiveProjectFile: TFunc<string>;
    /// <summary>tracker.templateFields aus der .atlas von AProject (#2137); leer ohne.</summary>
    TeamTemplateFields: TFunc<string, TArray<TAtlasTeamVariable>>;
  end;

  TAtlasIdeNewIssue = class
  private class var
    FServices: TAtlasNewIssueServices;
  public
    /// <summary>Dienste der IDE setzen (Shell beim Anmelden) bzw. mit Default(TAtlasNewIssueServices) leeren.
    /// </summary>
    class procedure Use(const AServices: TAtlasNewIssueServices); static;
    /// <summary>Aktives Projekt der IDE über die Dienste; '' ohne.</summary>
    class function ActiveProject: string; static;
    /// <summary>AIssues: Bereich „Meine Issues“ (Anbieter, Transport, Beginnen); AMessage: Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Start(AIssues: TAtlasIdeIssues; const AMessage: TProc<string>); static;
    /// <summary>Beim Entladen: auf laufende Anfragen warten (höchstens deren Zeitgrenze), danach wirkungslos.
    /// </summary>
    class procedure Stop; static;
    /// <summary>issues.create an und gestartet.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Aus dem Editor: Auswahl bzw. TODO an der Schreibmarke.</summary>
    class procedure FromEditor; static;
    /// <summary>Aus Befunden; mehrere ergeben ein Issue mit Liste.</summary>
    class procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>); static;
    /// <summary>Aus einem Absturzfall (#1355): ATitle und ADescription vorgeschlagen, AFiles nach dem Anlegen
    /// zum Anhängen vorgewählt.</summary>
    class procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>); static;
  end;

  /// <summary>IAtlasNewIssueEntry über TAtlasIdeNewIssue (Shell reicht es an die Adapter).</summary>
  TAtlasNewIssueEntry = class(TInterfacedObject, IAtlasNewIssueEntry)
  public
    function Enabled: Boolean;
    procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.IssueForms,
  Atlas.IDE.Tracker.Issues.NewIssue,
  Atlas.IDE.Tracker.Issues.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.NewIssuePlan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Texts;

const
  cVcsTimeoutMs = 2000;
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
  Report: TProc<string>;
  Threads: TList<TThread>;
  /// <summary>Tracker der letzten Sendung (Send): Dorthin gehen danach die Dateien eines Absturzfalls.</summary>
  LastTarget: TAtlasTrackerTarget;
  /// <summary>Projekt des offenen Dialogs (NewSetup): Nur für dessen Tracker gelten die Vorlagen der Arbeitskopie.
  /// </summary>
  DialogProject: string;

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
  mResolved := TAtlasIdeIssuesTargets.TrackerOf(AProject, mConnection);
  for mChoice in TAtlasNewIssuePlan.ChoicesFor(mResolved, mConnection, TAtlasSettings.Current.IssuesConnections,
    AIndex) do
  begin
    Result := Result + [TAtlasNewIssueTracker.Create(mChoice.Caption, mChoice.Target)];
  end;
end;

procedure OpenPage(const APage: string);
begin
  if TAtlasNewIssuePlan.Opens(APage) then
  begin
    TAtlasTrackerFiles.Shell.Open(APage);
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
  mEditor := TAtlasTrackerViews.NewIssueEditor;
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
  if TAtlasTrackerViews.Prompts.Confirm(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.InsertComment,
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
  if not TAtlasTrackerViews.Prompts.CopyText(AResult.Key) then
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
    Issues.Commands.StartIssue(mIssue);
  end;
end;

/// <summary>Ordner, ab dem die Vorlagen der Arbeitskopie gesucht werden: der des Projekts, wenn ATarget dessen
/// Tracker ist; sonst '' (Vorlagen aus dem Repository).</summary>
function TemplateStart(const ATarget: TAtlasTrackerTarget): string;
var
  mConnection: string;
begin
  Result := '';
  if TAtlasNewIssuePlan.TemplatesPossible(DialogProject <> '', TAtlasSettings.Current.IssuesCreateTemplates,
    ATarget) and TAtlasNewIssuePlan.SameTracker(TAtlasIdeIssuesTargets.TrackerOf(DialogProject, mConnection),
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
  mTemplates := TAtlasSettings.Current.IssuesCreateTemplates;
  mStart := TemplateStart(ATarget);
  RunInBackground(
    procedure
    var
      mLocal: TArray<TAtlasIssueFormFile>;
    begin
      mLocal := nil;
      if mStart <> '' then
      begin
        mLocal := TAtlasGitHubNewIssue.LocalFiles(TAtlasTrackerFiles.Files, mStart);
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
  if TAtlasTrackerViews.NewIssue.Execute(ASetup, LoadFields, Send, mResult, mStartNow) then
  begin
    Created(mResult, ASetup.Title, APlace, mStartNow);
  end;
end;

/// <summary>Branch und Commit des Ordners AFolder im Hintergrund, danach AThen im Hauptthread.</summary>
procedure WithHead(const AFolder: string; const AThen: TProc<string, string>);
var
  mBranch, mCommit: string;
  mThen: TProc<string, string>;
begin
  mBranch := '';
  mCommit := '';
  mThen := AThen;
  if (AFolder = '') or not TAtlasIdeVcs.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mHead: TAtlasVcsHead;
    begin
      mVcs := TAtlasIdeVcs.ForFolder(AFolder, cVcsTimeoutMs);
      if (mVcs <> nil) and (mVcs.Head(mHead) = TAtlasVcsOutcome.Ok) then
      begin
        mBranch := mHead.Branch;
        mCommit := mHead.Revision;
      end;
    end,
    procedure
    begin
      mThen(mBranch, mCommit);
    end) then
  begin
    mThen('', '');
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
  if not TAtlasTrackerViews.NewIssue.Execute(ASetup, LoadFields, Send, mResult, mStartNow) then
  begin
    Exit;
  end;
  Created(mResult, ASetup.Title, mPlace, mStartNow);
  if (Length(AFiles) > 0) and (Issues <> nil) and (mResult.Key <> '') then
  begin
    Issues.Commands.AttachFiles(LastTarget, mResult.Key, AFiles);
  end;
end;

function TeamFields(const AProject: string): TArray<TAtlasTeamVariable>;
begin
  Result := nil;
  if Assigned(TAtlasIdeNewIssue.FServices.TeamTemplateFields) then
  begin
    Result := TAtlasIdeNewIssue.FServices.TeamTemplateFields(AProject);
  end;
end;

function NewSetup(const AProject: string): TAtlasNewIssueSetup;
begin
  Result := TAtlasNewIssueSetup.Empty;
  DialogProject := AProject;
  Result.Trackers := TrackersOf(AProject, Result.TrackerIndex);
  Result.IncludeCode := TAtlasSettings.Current.IssuesCreateIncludeCode;
  Result.CanStart := (Issues <> nil) and Issues.Context.CanStart;
  Result.Facts := TAtlasIssueForms.FactsOf(CompilerVersion, cIdeBits);
  Result.Mappings := TAtlasIssueForms.MappingsOf(TAtlasSettings.Current.IssuesGitHubTemplateFields,
    TeamFields(AProject));
  Result.Rules := TAtlasNewIssueRules.Create;
  Result.OnBrowse :=
    procedure(AUrl: string)
    begin
      OpenPage(AUrl);
    end;
end;

{ TAtlasIdeNewIssue }

class procedure TAtlasIdeNewIssue.Use(const AServices: TAtlasNewIssueServices);
begin
  FServices := AServices;
end;

class function TAtlasIdeNewIssue.ActiveProject: string;
begin
  Result := '';
  if Assigned(FServices.ActiveProjectFile) then
  begin
    Result := FServices.ActiveProjectFile();
  end;
end;

class procedure TAtlasIdeNewIssue.Start(AIssues: TAtlasIdeIssues; const AMessage: TProc<string>);
begin
  Issues := AIssues;
  IssuesRef := AIssues;
  Report := AMessage;
end;

class procedure TAtlasIdeNewIssue.Stop;
var
  mThread: TThread;
begin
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
  LastTarget := Default(TAtlasTrackerTarget);
  DialogProject := '';
end;

class function TAtlasIdeNewIssue.Enabled: Boolean;
begin
  Result := (Issues <> nil) and TAtlasSettings.Current.IssuesCreate;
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
  if not TAtlasTrackerViews.NewIssueEditor.Capture(mPlace, mContext) then
  begin
    Say(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.NoEditor));
    Exit;
  end;
  mProject := ActiveProject;
  WithHead(ExtractFileDir(mContext.FileName),
    procedure(ABranch, ACommit: string)
    var
      mSetup: TAtlasNewIssueSetup;
      mFull: TAtlasNewIssueContext;
    begin
      if not Enabled then
      begin
        Exit;
      end;
      mFull := mContext;
      mFull.Branch := ABranch;
      mFull.Commit := ACommit;
      mSetup := NewSetup(mProject);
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
  mProject := ActiveProject;
  WithHead(ExtractFileDir(mProject),
    procedure(ABranch, ACommit: string)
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
      mContext.Branch := ABranch;
      mContext.Commit := ACommit;
      mSetup := NewSetup(mProject);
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
  mProject := ActiveProject;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mSetup: TAtlasNewIssueSetup;
    begin
      mSetup := NewSetup(mProject);
      mSetup.Title := mTitle;
      mSetup.Description := mDescription;
      ShowDialogWithFiles(mSetup, mFiles);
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

end.
