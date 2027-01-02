/// <summary>Korpuslauf im Hintergrund für run_corpus: starten, Stand nennen, abbrechen.</summary>
/// <remarks>
/// Host-Rolle Core: Korpuslauf (#3857) für das MCP-Werkzeug run_corpus. Ein Lauf dauert Minuten und klont
/// Repositorys; das Werkzeug wartet deshalb nicht, sondern startet den eigenen Server mit --run-corpus in einem
/// Hintergrund-Thread und kehrt sofort zurück. Ein weiterer Aufruf nennt den Stand (letzte Meldungen des Laufs)
/// oder nach dem Ende den Bericht. Es läuft höchstens ein Korpuslauf je Server; beim Beenden des Servers bricht er ab,
/// samt den Prüfläufen und git, die er gestartet hat (WholeTree). Läuft im Ordner der Liste schon einer eines anderen
/// Prozesses, startet keiner (TLinterCorpus.BusyText), und der letzte Bericht bleibt stehen.
///
/// Beendet ist ein Lauf nur mit Exit-Code 0 oder 1 und neuem Bericht; alles andere (Abbruch von außen, Absturz) ist
/// gescheitert. Der alte Bericht verschwindet deshalb mit dem Start.
///
/// Ablage und Bewertungen wie bei --run-corpus (Core.Linter.Corpus), dazu der Bericht als &lt;liste&gt;.report.txt:
/// Nach einem Neustart des Servers nennt der Stand diesen letzten Bericht.</remarks>
unit Core.Linter.CorpusJob;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Process.Contract;

type
  /// <summary>Anfrage aus den Argumenten von run_corpus.</summary>
  TCorpusJobRequest = record
    /// <summary>Korpusliste (absolut); beim Starten nötig.</summary>
    ListFile: string;
    /// <summary>Ablage eines früheren Laufs zum Vergleich (absolut); '' = der letzte Lauf.</summary>
    CompareFile: string;
    /// <summary>Nur den Stand nennen, nichts starten.</summary>
    StatusOnly: Boolean;
    /// <summary>Den laufenden Korpuslauf abbrechen.</summary>
    Cancel: Boolean;
    /// <summary>Prüft den Ordner jedes Projekts, auch die Kopie eines Repositorys (sie kann eine Verknüpfung sein), und
    /// löst eine Ausnahme aus, wenn er nicht erlaubt ist; nil = alle erlaubt.</summary>
    CheckFolder: TProc<string>;
  end;

  /// <summary>Was der Hintergrundlauf von außen braucht.</summary>
  TCorpusJobHost = record
    /// <summary>Neuer Prozess je Lauf.</summary>
    NewProcess: TFunc<IProcessRunner>;
    /// <summary>Programmdatei des Servers.</summary>
    Server: string;
  end;

  /// <summary>Höchstens ein Korpuslauf im Hintergrund, mit Stand und Abbruch.</summary>
  TLinterCorpusJob = class
  public const
    /// <summary>Endung des Berichts statt der Endung der Liste.</summary>
    cReportExtension = '.report.txt';
  private type
{$SCOPEDENUMS ON}
    TJobState = (None, Running, Done, Failed, Cancelled);
{$SCOPEDENUMS OFF}
  private
    FHost: TCorpusJobHost;
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FWorker: TThread;
    /// <summary>Prozess des laufenden Laufs, zum Abbrechen; sonst nil.</summary>
    FProcess: IProcessRunner;
    FState: TJobState;
    /// <summary>Liste des letzten Laufs dieses Servers; '' vor dem ersten.</summary>
    FListFile: string;
    /// <summary>Letzte Ausgabezeilen des Laufs (Fortschritt und Fehler).</summary>
    FLines: TArray<string>;
    /// <summary>Hängt ALine an FLines und behält die letzten.</summary>
    procedure AddLine(const ALine: string);
    /// <summary>AddLine als Methodenreferenz. Eigene Routine: Entstünde sie in JobProc in einer Variablen, die dessen
    /// anonyme Methode einfängt, hielte sich deren Rahmen selbst fest und käme nie frei.</summary>
    function LineEvent: TProcessLineEvent;
    /// <summary>Arbeit des Hintergrund-Threads: AProcess mit ARequest ausführen und das Ende melden; AReport ist der
    /// Bericht, den der Lauf schreibt.</summary>
    function JobProc(const AProcess: IProcessRunner; const ARequest: TProcessRequest; const AReport: string): TProc;
    /// <summary>Zustand nach dem Exit-Code ACode; nennt den Grund, wenn der Lauf ohne Meldung starb.</summary>
    function StateAfter(ACode: Integer; const AReport: string): TJobState;
    /// <summary>Übernimmt das Ende des Laufs.</summary>
    procedure Finish(AState: TJobState);
    /// <summary>Startet den Lauf; der Aufrufer hält die Sperre und hat den Zustand geprüft.</summary>
    procedure StartJob(const ARequest: TCorpusJobRequest);
    /// <summary>Stand als Text; AListFile für den letzten Bericht, wenn dieser Server noch nichts startete.</summary>
    function StateText(const AListFile: string): string;
  public
    /// <summary>Auftrag ohne Lauf.</summary>
    constructor Create(const AHost: TCorpusJobHost);
    /// <summary>Bricht einen laufenden Korpuslauf ab und wartet auf sein Ende.</summary>
    destructor Destroy; override;
    /// <summary>Startet einen Lauf, bricht ihn ab oder nennt den Stand; läuft schon einer mit einer anderen Liste, sagt
    /// die Antwort, dass die neue nicht gestartet ist. AFailed bei Fehlern des Aufrufs (Liste fehlt
    /// oder ist ungültig) und nach einem gescheiterten Lauf; die Antwort ist dann die Meldung.</summary>
    function Run(const ARequest: TCorpusJobRequest; out AFailed: Boolean): string;
    /// <summary>Wartet, bis kein Lauf mehr läuft (Freigeben, Tests).</summary>
    procedure WaitIdle;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Core.Linter.Corpus.List,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Corpus,
  Core.Linter.Files;

{$SCOPEDENUMS ON}

type
  TCorpusJobText = (Heading, None, Running, Done, Failed, Cancelled, List, Messages, NextStatus, LastReport, NoList,
    Unreadable, MissingCompare, NoReport, NotStarted);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TCorpusJobText] of TAtlasText = (
    (De: 'Korpuslauf'; En: 'Corpus run'),
    (De: 'Dieser Server hat noch keinen Korpuslauf gestartet; starten mit list.';
    En: 'This server has not started a corpus run yet; start one with list.'),
    (De: 'Der Korpuslauf läuft im Hintergrund. Je nach Zahl und Größe der Projekte dauert er Minuten bis Stunden; ' +
    'ein zweiter startet erst danach.';
    En: 'The corpus run runs in the background. Depending on the number and size of the projects it takes minutes ' +
    'to hours; a second one starts only afterwards.'),
    (De: 'Der Korpuslauf ist beendet.'; En: 'The corpus run has finished.'),
    (De: 'Der Korpuslauf ist gescheitert.'; En: 'The corpus run failed.'),
    (De: 'Der Korpuslauf wurde abgebrochen.'; En: 'The corpus run was cancelled.'),
    (De: 'Liste'; En: 'List'),
    (De: 'Letzte Meldungen'; En: 'Last messages'),
    (De: 'Stand und Bericht mit run_corpus und status true, Abbruch mit cancel true.';
    En: 'State and report with run_corpus and status true, cancel with cancel true.'),
    (De: 'Letzter Bericht'; En: 'Last report'),
    (De: 'Die Korpusliste (list) fehlt'; En: 'The corpus list (list) is missing'),
    (De: 'Die Korpusliste %s lässt sich nicht lesen'; En: 'The corpus list %s cannot be read'),
    (De: 'Der Vorlauf %s fehlt'; En: 'The previous run %s is missing'),
    (De: 'Der Prüflauf endete ohne Bericht (Exit-Code %d).'; En: 'The run ended without a report (exit code %d).'),
    (De: 'Nicht gestartet: %s. Es läuft noch ein Korpuslauf mit einer anderen Liste; sein Ende abwarten oder ihn mit ' +
    'cancel true abbrechen.';
    En: 'Not started: %s. A corpus run with another list is still running; wait for its end or cancel it with ' +
    'cancel true.'));
  /// <summary>So viele Ausgabezeilen eines Laufs nennt der Stand.</summary>
  cKeptLines = 10;

function Txt(AText: TCorpusJobText): string;
begin
  Result := cTexts[AText].Text;
end;

function ReportFileOf(const AListFile: string): string;
begin
  Result := ChangeFileExt(AListFile, TLinterCorpusJob.cReportExtension);
end;

/// <summary>Fehler der Anfrage vor dem Start; '' wenn sie passt. Fragt ARequest.CheckFolder für den Ordner der Kopien
/// und je Projekt.</summary>
function RequestError(const ARequest: TCorpusJobRequest): string;
var
  mText, mFolder: string;
  mErrors: TArray<string>;
  mList: TCorpusList;
  mProject: TCorpusProject;
begin
  if ARequest.ListFile = '' then
  begin
    Exit(Txt(TCorpusJobText.NoList));
  end;
  if not TLinterFiles.ReadText(ARequest.ListFile, nil, mText) then
  begin
    Exit(cTexts[TCorpusJobText.Unreadable].Fmt([ARequest.ListFile]));
  end;
  if (ARequest.CompareFile <> '') and not TFile.Exists(ARequest.CompareFile) then
  begin
    Exit(cTexts[TCorpusJobText.MissingCompare].Fmt([ARequest.CompareFile]));
  end;
  mList := TCorpus.ParseList(mText, mErrors);
  Result := string.Join(sLineBreak, mErrors);
  if (Result = '') and Assigned(ARequest.CheckFolder) then
  begin
    mFolder := ExtractFileDir(ARequest.ListFile);
    // Der Ordner der Kopien selbst: Führt er als Verknüpfung hinaus, fällt das an einer Kopie, die es noch nicht gibt,
    // nicht auf.
    ARequest.CheckFolder(TPath.Combine(mFolder, TLinterCorpus.cCacheFolder));
    for mProject in mList.Projects do
    begin
      ARequest.CheckFolder(TLinterCorpus.RootOf(mProject, mFolder));
    end;
  end;
  if Result = '' then
  begin
    // Der Start löscht den letzten Bericht; der Lauf selbst merkte erst danach, dass der Ordner belegt ist.
    Result := TLinterCorpus.BusyText(ARequest.ListFile);
  end;
end;

/// <summary>Aufruf des eigenen Servers mit --run-corpus für ARequest, in der Sprache dieses Prozesses: Kommt sie von
/// --locale, kennt der neue Prozess sie sonst nicht.</summary>
function ServerRequest(const AServer: string; const ARequest: TCorpusJobRequest): TProcessRequest;
begin
  Result := Default(TProcessRequest);
  Result.Executable := AServer;
  Result.Utf8Output := True;
  Result.WholeTree := True;
  Result.WorkingDir := ExtractFileDir(ARequest.ListFile);
  Result.Arguments := ['--run-corpus', ARequest.ListFile, '--output', ReportFileOf(ARequest.ListFile),
    '--locale', TAtlasLocale.Code(TAtlasLocale.Language)];
  if ARequest.CompareFile <> '' then
  begin
    Result.Arguments := Result.Arguments + ['--compare', ARequest.CompareFile];
  end;
end;

constructor TLinterCorpusJob.Create(const AHost: TCorpusJobHost);
begin
  inherited Create;
  FHost := AHost;
  FLock := TAtlasSharedLock.New;
end;

destructor TLinterCorpusJob.Destroy;
var
  mRequest: TCorpusJobRequest;
  mFailed: Boolean;
begin
  mRequest := Default(TCorpusJobRequest);
  mRequest.Cancel := True;
  Run(mRequest, mFailed);
  WaitIdle;
  FreeAndNil(FWorker);
  FLock.Free;
  inherited Destroy;
end;

procedure TLinterCorpusJob.AddLine(const ALine: string);
begin
  System.TMonitor.Enter(FLock);
  try
    FLines := FLines + [ALine];
    if Length(FLines) > cKeptLines then
    begin
      Delete(FLines, 0, Length(FLines) - cKeptLines);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLinterCorpusJob.LineEvent: TProcessLineEvent;
begin
  Result := AddLine;
end;

procedure TLinterCorpusJob.Finish(AState: TJobState);
begin
  System.TMonitor.Enter(FLock);
  try
    FState := AState;
    FProcess := nil;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLinterCorpusJob.StateAfter(ACode: Integer; const AReport: string): TJobState;
begin
  if ((ACode = TFindingsOutput.cExitClean) or (ACode = TFindingsOutput.cExitFindings)) and TFile.Exists(AReport) then
  begin
    Exit(TJobState.Done);
  end;
  Result := TJobState.Failed;
  // Exit-Code 3 hat der Lauf selbst begründet; ein Absturz oder ein Abbruch von außen sagt nichts.
  if ACode <> TFindingsOutput.cExitFailure then
  begin
    AddLine(cTexts[TCorpusJobText.NoReport].Fmt([ACode]));
  end;
end;

function TLinterCorpusJob.JobProc(const AProcess: IProcessRunner; const ARequest: TProcessRequest;
  const AReport: string): TProc;
var
  mProcess: IProcessRunner;
  mRequest: TProcessRequest;
  mReport: string;
  mOnLine: TProcessLineEvent;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein. Die Methode als Methodenreferenz schon hier:
  // Innerhalb der anonymen Methode bricht FPC mit einem internen Fehler ab.
  mProcess := AProcess;
  mRequest := ARequest;
  mReport := AReport;
  mOnLine := LineEvent();
  Result :=
    procedure
    var
      mState: TJobState;
    begin
      try
        mState := StateAfter(mProcess.Run(mRequest, mOnLine), mReport);
      except
        on EProcessCancelled do
          mState := TJobState.Cancelled;
        on E: Exception do
        begin
          mState := TJobState.Failed;
          AddLine(E.Message);
        end;
      end;
      Finish(mState);
    end;
end;

procedure TLinterCorpusJob.StartJob(const ARequest: TCorpusJobRequest);
var
  mProcess: IProcessRunner;
  mReport: string;
begin
  // Der vorige Arbeiter ist fertig (nicht mehr Running), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  mReport := ReportFileOf(ARequest.ListFile);
  if TFile.Exists(mReport) then
  begin
    TFile.Delete(mReport);
  end;
  mProcess := FHost.NewProcess();
  FWorker := TThread.CreateAnonymousThread(JobProc(mProcess, ServerRequest(FHost.Server, ARequest), mReport));
  FWorker.FreeOnTerminate := False;
  FLines := nil;
  FWorker.Start;
  // Erst jetzt: Scheitert etwas davor, bleibt der alte Zustand. Das Ende meldet der Arbeiter unter derselben Sperre,
  // also immer danach.
  FListFile := ARequest.ListFile;
  FProcess := mProcess;
  FState := TJobState.Running;
end;

function TLinterCorpusJob.StateText(const AListFile: string): string;
const
  cSentences: array[TJobState] of TCorpusJobText = (TCorpusJobText.None, TCorpusJobText.Running, TCorpusJobText.Done,
    TCorpusJobText.Failed, TCorpusJobText.Cancelled);
var
  mList, mReport: string;
begin
  Result := '## ' + Txt(TCorpusJobText.Heading) + sLineBreak + sLineBreak + Txt(cSentences[FState]) + sLineBreak;
  mList := FListFile;
  if FState = TJobState.None then
  begin
    mList := AListFile;
  end;
  if mList <> '' then
  begin
    Result := Result + '- ' + Txt(TCorpusJobText.List) + ': ' + mList + sLineBreak;
  end;
  if (FState <> TJobState.Done) and (FLines <> nil) then
  begin
    Result := Result + sLineBreak + Txt(TCorpusJobText.Messages) + ':' + sLineBreak + '```' + sLineBreak +
      string.Join(sLineBreak, FLines) + sLineBreak + '```' + sLineBreak;
  end;
  if FState = TJobState.Running then
  begin
    Result := Result + sLineBreak + Txt(TCorpusJobText.NextStatus) + sLineBreak;
  end
  else if (FState in [TJobState.None, TJobState.Done]) and (mList <> '') and
    TLinterFiles.ReadText(ReportFileOf(mList), nil, mReport) then
  begin
    if FState = TJobState.None then
    begin
      Result := Result + sLineBreak + Txt(TCorpusJobText.LastReport) + ':' + sLineBreak;
    end;
    Result := Result + sLineBreak + '```' + sLineBreak + mReport.TrimRight + sLineBreak + '```' + sLineBreak;
  end;
end;

function TLinterCorpusJob.Run(const ARequest: TCorpusJobRequest; out AFailed: Boolean): string;
var
  mStart, mChecked: Boolean;
  mNote: string;
begin
  AFailed := False;
  mNote := '';
  mStart := not ARequest.StatusOnly and not ARequest.Cancel;
  mChecked := mStart and (TTextLocked.ReadMonitored<TJobState>(FLock, FState) <> TJobState.Running);
  if mChecked then
  begin
    // Liest Dateien und fragt CheckFolder: ohne Sperre.
    Result := RequestError(ARequest);
    AFailed := Result <> '';
    if AFailed then
    begin
      Exit;
    end;
  end;
  System.TMonitor.Enter(FLock);
  try
    if ARequest.Cancel and (FProcess <> nil) then
    begin
      FProcess.Cancel;
    end
    else if mChecked and (FState <> TJobState.Running) then
    begin
      StartJob(ARequest);
    end
    else if mStart and (ARequest.ListFile <> '') and not TPathKeys.Same(ARequest.ListFile, FListFile) then
    begin
      mNote := cTexts[TCorpusJobText.NotStarted].Fmt([ARequest.ListFile]) + sLineBreak + sLineBreak;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if ARequest.Cancel then
  begin
    WaitIdle;
  end;
  System.TMonitor.Enter(FLock);
  try
    Result := mNote + StateText(ARequest.ListFile);
    AFailed := FState = TJobState.Failed;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TLinterCorpusJob.WaitIdle;
begin
  // Nur Run gibt Arbeiter frei, und nur wenn keiner mehr läuft; warten ohne Sperre.
  TTextLocked.WaitForWorker(FLock, FWorker);
end;

initialization
  TAtlasTextTables.Add('Core.Linter.CorpusJob', cTexts);

end.
