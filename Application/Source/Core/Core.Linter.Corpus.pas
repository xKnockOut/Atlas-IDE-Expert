/// <summary>--run-corpus: Regelqualität an fremden Delphi-Projekten messen und mit dem letzten Lauf vergleichen.
/// </summary>
/// <remarks>
/// Host-Rolle Core: --run-corpus &lt;korpus.json&gt; [--compare &lt;vorlauf.run.json&gt;] (#3857). Liest die
/// Korpusliste (TCorpus.ParseList), holt Repositorys einmal mit git von github.com nach .atlas-corpus/&lt;Name&gt;
/// neben der Liste (danach wiederverwendet; zum Auffrischen den Ordner löschen; eine Kopie, die ein Abbruch
/// unterbrach, erkennt der nächste Lauf an der Datei &lt;Name&gt;~unfertig und holt sie neu) und prüft jedes
/// Projekt in einem eigenen Prozess wie --check --format json. Die Projekte laufen parallel, höchstens "parallel"
/// gleichzeitig und mit der Summe von "memoryMb" unter "memoryBudgetMb" (TCorpusMemoryGate).
///
/// Ablage neben der Liste: &lt;liste&gt;.run.json (TCorpusRuns, nur Zählungen und Fundstellen) und
/// bewertungen.csv (TCorpusRatings: neue Stichprobe offen angehängt, vorhandener Inhalt bleibt Byte für Byte; lässt
/// sich die Datei nicht lesen oder eine ihrer Zeilen nicht deuten, schreibt der Lauf nicht hinein). Verglichen
/// wird mit --compare oder, ohne Angabe, mit der Ablage des letzten Laufs. Bericht als Text (TCorpusReport) auf
/// stdout bzw. in --output. Exit-Code 0; 1, wenn ein Projekt scheiterte; 3 bei Aufruffehlern und wenn sich Bericht
/// oder Ablage nicht schreiben ließen.
///
/// Je Ordner läuft nur ein Korpuslauf: Listen im selben Ordner teilen sich Kopien und Bewertungsdatei. Solange er
/// läuft, hält er cLockFile daneben offen; ein zweiter meldet das und endet mit Exit-Code 3. Die leere Datei bleibt
/// liegen und sperrt dann nichts. Lässt sie sich nicht anlegen (Ordner ohne Schreibrecht), läuft er mit einer Meldung
/// ohne sie.
///
/// Ein Lauf dauert bis zu Stunden, deshalb verwirft ein einzelner Fehler ihn nicht: Eine Ausnahme bei einem Projekt
/// steht dort als Grund, die anderen laufen weiter. Warum die Stichprobe in der Bewertungsdatei fehlt (in Excel offen,
/// nicht deutbare Zeilen), steht im Bericht.
/// Die Ablage ersetzt der Lauf zuletzt: Scheitert der Bericht, vergleicht der nächste wieder mit dem Vorlauf. Für ein
/// gescheitertes Projekt übernimmt sie den letzten guten Stand (TCorpusRuns.KeepFailed), damit der nächste Lauf einen
/// Vergleich hat.
/// </remarks>
unit Core.Linter.Corpus;

interface

uses
  Core.Linter.Corpus.List,
  Core.Linter.Corpus.Run,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine,
  Core.GitCall;

type
  /// <summary>Prüft ATarget wie --check --format json; AJson die Ausgabe, sonst False mit AError.</summary>
  TCorpusCheck = reference to function(const ATarget: string; out AJson, AError: string): Boolean;
  /// <summary>Meldung, wenn ein Projekt fertig ist (im Thread des Aufrufers, in der Reihenfolge der Liste).</summary>
  TCorpusProgress = reference to procedure(const AProject: TCorpusProjectRun);

  /// <summary>Was der Korpuslauf von außen braucht.</summary>
  TCorpusHost = record
    Git: TGitCall;
    Check: TCorpusCheck;
  end;

  TLinterCorpus = class
  public const
    /// <summary>Ordner der Kopien neben der Liste.</summary>
    cCacheFolder = '.atlas-corpus';
    /// <summary>Endung der Datei neben einer Kopie, solange git sie anlegt; Projektnamen enthalten nie "~".</summary>
    cUnfinishedExtension = '~unfertig';
    /// <summary>Endung der Ablage statt der Endung der Liste.</summary>
    cRunExtension = '.run.json';
    /// <summary>Bewertungsdatei neben der Liste.</summary>
    cRatingsFile = 'bewertungen.csv';
    /// <summary>Sperrdatei neben der Liste; offen gehalten, solange in dem Ordner ein Korpuslauf läuft.</summary>
    cLockFile = '.atlas-corpus.lock';
    /// <summary>Höchstdauer einer Kopie von github.com.</summary>
    cCloneTimeoutMs = 30 * 60 * 1000;
  public
    /// <summary>Host mit dem Zugang AGit zu git und Prüfläufen des Servers AServer über ARunner; Meldungen der
    /// Prüfläufe in der Sprache dieses Prozesses.</summary>
    class function ProcessHost(const AGit: TGitCall; const ARunner: IAtlasVcsRunner; const AServer,
      AIndexCache: string): TCorpusHost; static;
    /// <summary>Ordner des Projekts: "folder" relativ zu AListFolder, sonst die Kopie unter cCacheFolder.</summary>
    class function RootOf(const AProject: TCorpusProject; const AListFolder: string): string; static;
    /// <summary>Kopiert bei Bedarf und prüft ein Projekt. Scheitert etwas, steht der Grund in Error, auch bei einer
    /// Ausnahme und wenn AHost keinen nennt: Ein leerer Error heißt gelungen.</summary>
    class function RunProject(const AProject: TCorpusProject; const AListFolder: string;
      const AHost: TCorpusHost): TCorpusProjectRun; static;
    /// <summary>Alle Projekte, parallel mit Obergrenze; Ergebnisse in der Reihenfolge der Liste.</summary>
    class function RunAll(const AList: TCorpusList; const AListFolder: string; const AHost: TCorpusHost;
      const AProgress: TCorpusProgress): TCorpusRun; static;
    /// <summary>Meldung, wenn im Ordner von AListFile gerade ein Korpuslauf läuft, auch der eines anderen Prozesses;
    /// sonst ''. Legt nichts an.</summary>
    class function BusyText(const AListFile: string): string; static;
    /// <summary>Befehl --run-corpus; Exit-Code wie im Kopf der Unit.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCorpusHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  System.DateUtils,
  Atlas.Text.Files,
  Atlas.Common.Checks.OrderedRun,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Core.Linter.Corpus.Gate,
  Core.Linter.Corpus.Ratings,
  Core.Linter.Corpus.Report,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Files;

{$SCOPEDENUMS ON}

type
  TLinterCorpusText = (MissingFolder, Unreadable, BadPrevious, Progress, Leftover, NoReason,
    RatingsUnreadable, RatingsBadLines, RunNotSaved, Busy, NoLock);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterCorpusText] of TAtlasText = (
    (De: 'Ordner %s fehlt'; En: 'Folder %s is missing'),
    (De: 'Die Korpusliste %s lässt sich nicht lesen'; En: 'The corpus list %s cannot be read'),
    (De: 'Der Vorlauf %s ist keine Ablage eines Korpuslaufs'; En: 'The previous run %s is not a stored corpus run'),
    (De: '[%d/%d] %s fertig'; En: '[%d/%d] %s done'),
    (De: 'Die unfertige Kopie %s lässt sich nicht löschen; bitte von Hand löschen';
    En: 'The unfinished copy %s cannot be deleted; please delete it by hand'),
    (De: 'Die Prüfung von %s endete ohne Angabe eines Grundes';
    En: 'The check of %s ended without giving a reason'),
    (De: 'Datei nicht lesbar'; En: 'file not readable'),
    (De: 'Zeilen %s nicht deutbar (Regel-ID, Datei, Zeile, Bewertung mit Komma oder Semikolon getrennt); die Datei ' +
    'bleibt unverändert, bis sie berichtigt sind';
    En: 'lines %s not understood (rule ID, file, line, rating separated by comma or semicolon); the file stays ' +
    'unchanged until they are corrected'),
    (De: 'Die Ablage %s ließ sich nicht ersetzen, der nächste Lauf vergleicht wieder mit dem Vorlauf. Grund: %s';
    En: 'The stored run %s could not be replaced, the next run compares with the previous one again. Reason: %s'),
    (De: 'Im Ordner %s läuft schon ein Korpuslauf; sein Ende abwarten und dann neu starten';
    En: 'A corpus run is already running in the folder %s; wait for its end, then start again'),
    (De: 'Die Sperrdatei %s lässt sich nicht anlegen; ein zweiter Korpuslauf in diesem Ordner fiele nicht auf. ' +
    'Grund: %s';
    En: 'The lock file %s cannot be created; a second corpus run in this folder would go unnoticed. Reason: %s'));
  /// <summary>Höchstdauer der Prüfung eines Projekts.</summary>
  cCheckTimeoutMs = 60 * 60 * 1000;
  /// <summary>So lange wartet ein Lauf auf die Sperrdatei: BusyText eines anderen Prozesses hält sie nur kurz.
  /// </summary>
  cLockWaitMs = 500;
  /// <summary>Abstand der Versuche in cLockWaitMs.</summary>
  cLockStepMs = 50;

/// <summary>Ordner, in dem --check ATarget prüft und zu dem es seine Pfade nennt: ATarget selbst oder der Ordner der
/// Projektdatei.</summary>
function CheckFolder(const ATarget: string): string;
begin
  Result := ATarget;
  if not TDirectory.Exists(ATarget) then
  begin
    Result := ExtractFileDir(ATarget);
  end;
end;

class function TLinterCorpus.ProcessHost(const AGit: TGitCall; const ARunner: IAtlasVcsRunner; const AServer,
  AIndexCache: string): TCorpusHost;
begin
  Result.Git := AGit;
  Result.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    var
      mArgs: TArray<string>;
      mFolder: string;
    begin
      mFolder := CheckFolder(ATarget);
      if not TDirectory.Exists(mFolder) then
      begin
        // Ohne Arbeitsordner startet kein Prozess; der Läufer meldete dann ein fehlendes Programm.
        AJson := '';
        AError := cTexts[TLinterCorpusText.MissingFolder].Fmt([mFolder]);
        Exit(False);
      end;
      mArgs := ['--check', ATarget, '--format', 'json', '--fail-on', 'never', '--locale',
        TAtlasLocale.Code(TAtlasLocale.Language)];
      if AIndexCache <> '' then
      begin
        mArgs := mArgs + ['--index-cache', AIndexCache];
      end;
      Result := TGitCalls.RunTool(ARunner, AServer, mFolder, mArgs, cCheckTimeoutMs).Ok(AJson);
      AError := '';
      if not Result then
      begin
        AError := Trim(AJson);
      end;
    end;
end;

class function TLinterCorpus.RootOf(const AProject: TCorpusProject; const AListFolder: string): string;
begin
  if AProject.Repo <> '' then
  begin
    Result := TPath.Combine(TPath.Combine(AListFolder, cCacheFolder), AProject.Name);
  end
  else
  begin
    Result := ExcludeTrailingPathDelimiter(TPath.Combine(AListFolder,
      AProject.Folder.Replace('/', PathDelim).Replace('\', PathDelim)));
  end;
end;

/// <summary>Kopiert das Repository nach ARoot; False mit dem Grund. Solange git arbeitet, steht AMark daneben: Endet
/// der Lauf mittendrin, bleibt die Datei stehen, und der nächste Lauf nimmt die halbe Kopie nicht für fertig.</summary>
function Clone(const AProject: TCorpusProject; const ARoot, AMark: string; const AHost: TCorpusHost;
  out AError: string): Boolean;
var
  mCache: string;
begin
  mCache := ExtractFileDir(ARoot);
  TDirectory.CreateDirectory(mCache);
  TAtomicFile.WriteBytes(AMark, nil);
  Result := AHost.Git(mCache, ['clone', '--depth', '1', '--quiet', TCorpus.RepoUrl(AProject.Repo),
    AProject.Name]).Ok(AError);
  if Result then
  begin
    TFile.Delete(AMark);
  end
  else
  begin
    AError := Format('git clone %s: %s', [TCorpus.RepoUrl(AProject.Repo), Trim(AError)]);
  end;
end;

/// <summary>Löscht die unfertige Kopie ARoot; False, wenn etwas davon gesperrt ist.</summary>
function DropUnfinished(const ARoot: string): Boolean;
{$IFDEF MSWINDOWS}
var
  mObjects, mFile: string;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  // git legt seine Objekte schreibgeschützt an, und so löscht Windows sie nicht.
  mObjects := TPath.Combine(ARoot, '.git\objects');
  try
    if TDirectory.Exists(mObjects) then
    begin
      for mFile in TDirectory.GetFiles(mObjects, '*', TSearchOption.soAllDirectories) do
      begin
        // Nur unter Windows übersetzt: Der Hinweis auf die Plattform (W1002) sagt hier nichts.
        {$WARN SYMBOL_PLATFORM OFF}
        TFile.SetAttributes(mFile, [TFileAttribute.faNormal]);
        {$WARN SYMBOL_PLATFORM DEFAULT}
      end;
    end;
  except
    on E: Exception do
    begin
      // Was gesperrt ist, meldet das Löschen.
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
  {$ENDIF}
  Result := TTextFiles.DeleteFolder(ARoot);
end;

/// <summary>Ordner des Projekts bereitstellen: "folder" muss es geben, ein Repository wird kopiert, wenn ARoot fehlt
/// oder unfertig ist; False mit dem Grund.</summary>
function EnsureRoot(const AProject: TCorpusProject; const ARoot: string; const AHost: TCorpusHost;
  out AError: string): Boolean;
var
  mMark: string;
begin
  AError := '';
  mMark := ARoot + TLinterCorpus.cUnfinishedExtension;
  if (AProject.Repo <> '') and TFile.Exists(mMark) and not DropUnfinished(ARoot) then
  begin
    AError := cTexts[TLinterCorpusText.Leftover].Fmt([ARoot]);
    Exit(False);
  end;
  Result := TDirectory.Exists(ARoot);
  if Result then
  begin
    Exit;
  end;
  if AProject.Repo <> '' then
  begin
    Result := Clone(AProject, ARoot, mMark, AHost, AError);
  end
  else
  begin
    AError := cTexts[TLinterCorpusText.MissingFolder].Fmt([ARoot]);
  end;
end;

/// <summary>Prüft das Projekt im Ordner ARoot; Units und Findings nach ARun, scheitert es, der Grund nach Error.
/// </summary>
procedure CheckInto(var ARun: TCorpusProjectRun; const AProject: TCorpusProject; const ARoot: string;
  const AHost: TCorpusHost);
var
  mTarget, mJson: string;
begin
  mTarget := TCorpus.CheckTarget(AProject, ARoot);
  if AHost.Check(mTarget, mJson, ARun.Error) then
  begin
    ARun.Findings := TCorpus.FindingsOf(AProject.Name, ARoot, CheckFolder(mTarget), mJson, ARun.Units,
      ARun.WithoutIndex, ARun.Error);
  end
  else if Trim(ARun.Error) = '' then
  begin
    ARun.Error := cTexts[TLinterCorpusText.NoReason].Fmt([mTarget]);
  end;
end;

function ExceptionText(AException: Exception): string;
begin
  Result := Format('%s: %s', [AException.ClassName, AException.Message]);
end;

class function TLinterCorpus.RunProject(const AProject: TCorpusProject; const AListFolder: string;
  const AHost: TCorpusHost): TCorpusProjectRun;
var
  mWatch: TStopwatch;
  mRoot: string;
begin
  Result := Default(TCorpusProjectRun);
  Result.Name := AProject.Name;
  mWatch := TStopwatch.StartNew;
  try
    mRoot := RootOf(AProject, AListFolder);
    if EnsureRoot(AProject, mRoot, AHost, Result.Error) then
    begin
      CheckInto(Result, AProject, mRoot, AHost);
    end;
  except
    // Grenze je Projekt: Sonst hielte TOrderedRun den Lauf an, und die fertigen Projekte gingen verloren.
    on E: Exception do
    begin
      Result.Error := ExceptionText(E);
    end;
  end;
  Result.Milliseconds := mWatch.ElapsedMilliseconds;
end;

class function TLinterCorpus.RunAll(const AList: TCorpusList; const AListFolder: string; const AHost: TCorpusHost;
  const AProgress: TCorpusProgress): TCorpusRun;
var
  mGate: TCorpusMemoryGate;
  mRuns: TArray<TCorpusProjectRun>;
  mWatch: TStopwatch;
begin
  Result := Default(TCorpusRun);
  Result.Date := TTimeZone.Local.ToUniversalTime(Now);
  Result.Parallel := TOrderedRun.ThreadsFor(AList.Parallel, Length(AList.Projects));
  SetLength(mRuns, Length(AList.Projects));
  mWatch := TStopwatch.StartNew;
  mGate := TCorpusMemoryGate.Create(Result.Parallel, AList.MemoryBudgetMb);
  try
    TOrderedRun.Execute(Length(AList.Projects), Result.Parallel,
      procedure(AIndex: Integer)
      begin
        mGate.Acquire(AList.Projects[AIndex].MemoryMb);
        try
          mRuns[AIndex] := RunProject(AList.Projects[AIndex], AListFolder, AHost);
        finally
          mGate.Release(AList.Projects[AIndex].MemoryMb);
        end;
      end,
      procedure(AIndex: Integer)
      begin
        if Assigned(AProgress) then
        begin
          AProgress(mRuns[AIndex]);
        end;
      end);
  finally
    mGate.Free;
  end;
  Result.Projects := mRuns;
  Result.Milliseconds := mWatch.ElapsedMilliseconds;
end;

/// <summary>Korpusliste aus AFileName; False mit Meldungen.</summary>
function ReadList(const AFileName: string; out AList: TCorpusList): Boolean;
var
  mText: string;
  mErrors: TArray<string>;
  mError: string;
begin
  AList := Default(TCorpusList);
  if not TLinterFiles.ReadText(AFileName, nil, mText) then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.Unreadable].Fmt([AFileName]));
    Exit(False);
  end;
  AList := TCorpus.ParseList(mText, mErrors);
  for mError in mErrors do
  begin
    TLinterOutput.Error(mError);
  end;
  Result := mErrors = nil;
end;

/// <summary>Vorlauf aus --compare (muss lesbar sein) oder aus der Ablage des letzten Laufs (darf fehlen).</summary>
function ReadPrevious(const AOptions: TCommandLineOptions; const ARunFile: string; out APrevious: TCorpusRun;
  out AHasPrevious: Boolean): Boolean;
var
  mFileName, mText: string;
begin
  APrevious := Default(TCorpusRun);
  mFileName := AOptions.CompareFile;
  if mFileName = '' then
  begin
    mFileName := ARunFile;
  end;
  AHasPrevious := TLinterFiles.ReadText(mFileName, nil, mText) and TCorpusRuns.Parse(mText, APrevious);
  Result := AHasPrevious or (AOptions.CompareFile = '');
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.BadPrevious].Fmt([AOptions.CompareFile]));
  end;
end;

/// <summary>Führt AWrite aus; '' oder der Grund, wenn eine Datei sich nicht schreiben lässt.</summary>
function WriteError(const AWrite: TProc): string;
begin
  Result := '';
  try
    AWrite();
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := E.Message;
    end;
  end;
end;

/// <summary>Inhalt der Bewertungsdatei und ihr Format; ohne Datei '' und UTF-8. False, wenn sie sich nicht lesen lässt.
/// </summary>
function ReadRatings(const AFileName: string; out AText: string; out AFormat: TFileFormat): Boolean;
begin
  AText := '';
  AFormat := TFileFormat.Create(TFileEncodingKind.Utf8, TLineBreakStyle.CRLF);
  Result := True;
  if TFile.Exists(AFileName) then
  try
    AText := TFileEncoding.LoadFromFile(AFileName, nil, AFormat);
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EFileEncodingError)) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

/// <summary>Hängt AText in der Kodierung AFormat an AFileName an; '' oder der Grund, wenn das nicht geht.</summary>
function AppendError(const AFileName, AText: string; const AFormat: TFileFormat): string;
var
  mFileName: string;
  mBytes: TBytes;
begin
  if AText = '' then
  begin
    Exit('');
  end;
  // Die Kodierung stellt die BOM voran; mitten in der Datei wäre sie ein Zeichen der ersten neuen Zeile.
  mBytes := Copy(TFileEncoding.EncodeKeepingLineBreaks(AText, AFormat),
    Length(TFileEncoding.EncodeKeepingLineBreaks('', AFormat)), MaxInt);
  mFileName := AFileName;
  Result := WriteError(
    procedure
    begin
      TLinterOutput.AppendBytes(mFileName, mBytes);
    end);
end;

/// <summary>Zeilennummern mit Komma, nach TCorpusRatings.cShownLines mit "…".</summary>
function LineNumbers(const ALines: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := IntToStr(ALines[0]);
  for mIndex := 1 to High(ALines) do
  begin
    if mIndex = TCorpusRatings.cShownLines then
    begin
      Exit(Result + ', …');
    end;
    Result := Result + ', ' + IntToStr(ALines[mIndex]);
  end;
end;

/// <summary>Hängt die Stichprobe an die Bewertungsdatei an; Bewertungen, die danach darin stehen. AError: warum die
/// Stichprobe nicht darin steht, sonst ''. Vorhandene Zeilen schreibt die Routine nie neu, sie sind Handarbeit.
/// </summary>
function UpdateRatings(const AFileName: string; const ARun: TCorpusRun; APerRule: Integer; out AError: string):
  TArray<TCorpusRating>;
var
  mText: string;
  mFormat: TFileFormat;
  mBadLines: TArray<Integer>;
  mNew: TArray<TCorpusRating>;
begin
  if not ReadRatings(AFileName, mText, mFormat) then
  begin
    AError := cTexts[TLinterCorpusText.RatingsUnreadable].Text;
    Exit(nil);
  end;
  Result := TCorpusRatings.Parse(mText, mBadLines);
  if mBadLines <> nil then
  begin
    // Diese Stellen können bewertet sein; die Stichprobe nähme sie sonst noch einmal offen auf.
    AError := cTexts[TLinterCorpusText.RatingsBadLines].Fmt([LineNumbers(mBadLines)]);
    Exit;
  end;
  mNew := TCorpusRatings.Sample(TCorpusRuns.Findings(ARun), Result, APerRule, FormatDateTime('yyyy-mm-dd', Now));
  AError := AppendError(AFileName, TCorpusRatings.Addition(mText, mNew), mFormat);
  if AError = '' then
  begin
    Result := Result + mNew;
  end;
end;

/// <summary>Ersetzt die Ablage AFileName durch ARun, für gescheiterte Projekte mit dem Stand aus der bisherigen Ablage;
/// False mit Meldung, wenn das nicht geht.</summary>
function SaveRun(const AFileName: string; const ARun: TCorpusRun): Boolean;
var
  mFileName, mStoredText, mJson, mError: string;
  mStored: TCorpusRun;
begin
  mFileName := AFileName;
  // Die Ablage, nicht der Vorlauf aus --compare: Der kann älter sein. Ohne lesbare Ablage bleibt mStored leer.
  TLinterFiles.ReadText(AFileName, nil, mStoredText);
  TCorpusRuns.Parse(mStoredText, mStored);
  mJson := TCorpusRuns.Json(TCorpusRuns.KeepFailed(ARun, mStored));
  mError := WriteError(
    procedure
    begin
      TLinterOutput.SaveUtf8(mFileName, mJson);
    end);
  Result := mError = '';
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.RunNotSaved].Fmt([AFileName, mError]));
  end;
end;

function ReportInput(const ARun, APrevious: TCorpusRun; AHasPrevious: Boolean;
  const ARatings: TArray<TCorpusRating>; const ARatingsFile, ARatingsError: string): TCorpusReportInput;
var
  mRate: TCorpusRuleRate;
begin
  Result.Run := ARun;
  Result.Comparison := TCorpusRuns.Compare(ARun, APrevious, AHasPrevious);
  Result.Rates := TCorpusRatings.Rates(ARatings);
  Result.Peaks := TCorpusRatings.Peaks(ARatings);
  Result.RatingsFile := ARatingsFile;
  Result.RatingsError := ARatingsError;
  Result.UnknownVerdicts := TCorpusRatings.UnknownVerdicts(ARatings);
  Result.OpenRatings := 0;
  for mRate in Result.Rates do
  begin
    Inc(Result.OpenRatings, mRate.Open);
  end;
end;

function ExitCodeOf(const ARun: TCorpusRun): Integer;
var
  mProject: TCorpusProjectRun;
begin
  Result := TFindingsOutput.cExitClean;
  for mProject in ARun.Projects do
  begin
    if mProject.Error <> '' then
    begin
      Result := TFindingsOutput.cExitFindings;
    end;
  end;
end;

function ProgressOf(ACount: Integer): TCorpusProgress;
var
  mDone: Integer;
begin
  mDone := 0;
  Result :=
    procedure(const AProject: TCorpusProjectRun)
    begin
      Inc(mDone);
      TLinterOutput.Error(cTexts[TLinterCorpusText.Progress].Fmt([mDone, ACount, AProject.Name]));
    end;
end;

/// <summary>Ordner der Liste AListFile, absolut.</summary>
function FolderOf(const AListFile: string): string;
begin
  Result := ExtractFileDir(ExpandFileName(AListFile));
end;

/// <summary>Sperrt den Ordner AFolder für andere Korpusläufe, bis der Aufrufer ALock freigibt. False mit Meldung, wenn
/// schon einer läuft; lässt sich die Datei nicht anlegen, True mit Meldung und ALock nil.</summary>
function LockFolder(const AFolder: string; out ALock: TStream): Boolean;
var
  mFileName, mError: string;
  mOpen: TTextExclusiveOpen;
begin
  mFileName := TPath.Combine(AFolder, TLinterCorpus.cLockFile);
  mOpen := TTextFiles.OpenExclusive(mFileName, True, cLockWaitMs, cLockStepMs, ALock, mError);
  Result := mOpen <> TTextExclusiveOpen.Locked;
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.Busy].Fmt([AFolder]));
  end
  else if mOpen <> TTextExclusiveOpen.Opened then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.NoLock].Fmt([mFileName, mError]));
  end;
end;

class function TLinterCorpus.BusyText(const AListFile: string): string;
var
  mFolder, mError: string;
  mLock: TStream;
begin
  Result := '';
  mFolder := FolderOf(AListFile);
  if TTextFiles.OpenExclusive(TPath.Combine(mFolder, cLockFile), False, mLock, mError) =
    TTextExclusiveOpen.Locked then
  begin
    Result := cTexts[TLinterCorpusText.Busy].Fmt([mFolder]);
  end;
  mLock.Free;
end;

/// <summary>Prüft die Projekte aus AList, schreibt Stichprobe, Bericht und Ablage; der Aufrufer hält die Sperre des
/// Ordners. Exit-Code wie TLinterCorpus.Run.</summary>
function RunLocked(const AOptions: TCommandLineOptions; const AList: TCorpusList; const AHost: TCorpusHost): Integer;
var
  mFolder, mRunFile, mRatingsFile, mRatingsError: string;
  mPrevious, mRun: TCorpusRun;
  mHasPrevious: Boolean;
  mRatings: TArray<TCorpusRating>;
begin
  mRunFile := ChangeFileExt(ExpandFileName(AOptions.RunCorpusFile), TLinterCorpus.cRunExtension);
  if not ReadPrevious(AOptions, mRunFile, mPrevious, mHasPrevious) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mFolder := FolderOf(AOptions.RunCorpusFile);
    mRatingsFile := TPath.Combine(mFolder, TLinterCorpus.cRatingsFile);
    mRun := TLinterCorpus.RunAll(AList, mFolder, AHost, ProgressOf(Length(AList.Projects)));
    mRatings := UpdateRatings(mRatingsFile, mRun, AList.SamplePerRule, mRatingsError);
    TLinterOutput.Write(AOptions, TCorpusReport.Text(ReportInput(mRun, mPrevious, mHasPrevious, mRatings,
      mRatingsFile, mRatingsError)));
    Result := ExitCodeOf(mRun);
    if not SaveRun(mRunFile, mRun) then
    begin
      Result := TFindingsOutput.cExitFailure;
    end;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(ExceptionText(E));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

class function TLinterCorpus.Run(const AOptions: TCommandLineOptions; const AHost: TCorpusHost): Integer;
var
  mList: TCorpusList;
  mLock: TStream;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadList(AOptions.RunCorpusFile, mList) or not LockFolder(FolderOf(AOptions.RunCorpusFile), mLock) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := RunLocked(AOptions, mList, AHost);
  finally
    mLock.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Corpus', cTexts);

end.
