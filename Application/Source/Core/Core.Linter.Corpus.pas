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
/// bewertungen.csv (TCorpusRatings: neue Stichprobe offen angehängt, vorhandene Bewertungen bleiben). Verglichen
/// wird mit --compare oder, ohne Angabe, mit der Ablage des letzten Laufs. Bericht als Text (TCorpusReport) auf
/// stdout bzw. in --output. Exit-Code 0; 1, wenn ein Projekt scheiterte; 3 bei Aufruffehlern und wenn sich Bericht
/// oder Ablage nicht schreiben ließen.
///
/// Ein Lauf dauert bis zu Stunden, deshalb verwirft ein einzelner Fehler ihn nicht: Eine Ausnahme bei einem Projekt
/// steht dort als Grund, die anderen laufen weiter. Eine gesperrte Bewertungsdatei (in Excel offen) steht im Bericht.
/// Die Ablage ersetzt der Lauf zuletzt: Scheitert der Bericht, vergleicht der nächste wieder mit dem Vorlauf.
/// </remarks>
unit Core.Linter.Corpus;

interface

uses
  Atlas.Common.Findings.Corpus,
  Atlas.Common.Findings.CorpusRun,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine;

type
  /// <summary>git mit AArgs im Ordner AWorkingDir; False mit dem Grund in AOutput.</summary>
  TCorpusGit = reference to function(const AWorkingDir: string; const AArgs: TArray<string>; out AOutput: string):
    Boolean;
  /// <summary>Prüft ATarget wie --check --format json; AJson die Ausgabe, sonst False mit AError.</summary>
  TCorpusCheck = reference to function(const ATarget: string; out AJson, AError: string): Boolean;
  /// <summary>Meldung, wenn ein Projekt fertig ist (im Thread des Aufrufers, in der Reihenfolge der Liste).</summary>
  TCorpusProgress = reference to procedure(const AProject: TCorpusProjectRun);

  /// <summary>Was der Korpuslauf von außen braucht.</summary>
  TCorpusHost = record
    Git: TCorpusGit;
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
  public
    /// <summary>git und Prüfläufe desselben Servers über ARunner; Meldungen der Prüfläufe in der Sprache dieses
    /// Prozesses.</summary>
    class function ProcessHost(const ARunner: IAtlasVcsRunner; const AGit, AServer, AIndexCache: string):
      TCorpusHost; static;
    /// <summary>Ordner des Projekts: "folder" relativ zu AListFolder, sonst die Kopie unter cCacheFolder.</summary>
    class function RootOf(const AProject: TCorpusProject; const AListFolder: string): string; static;
    /// <summary>Kopiert bei Bedarf und prüft ein Projekt. Scheitert etwas, steht der Grund in Error, auch bei einer
    /// Ausnahme und wenn AHost keinen nennt: Ein leerer Error heißt gelungen.</summary>
    class function RunProject(const AProject: TCorpusProject; const AListFolder: string;
      const AHost: TCorpusHost): TCorpusProjectRun; static;
    /// <summary>Alle Projekte, parallel mit Obergrenze; Ergebnisse in der Reihenfolge der Liste.</summary>
    class function RunAll(const AList: TCorpusList; const AListFolder: string; const AHost: TCorpusHost;
      const AProgress: TCorpusProgress): TCorpusRun; static;
    /// <summary>Befehl --run-corpus; Exit-Code wie im Kopf der Unit.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCorpusHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.DateUtils,
  Atlas.Text.Files,
  Atlas.Common.Checks.OrderedRun,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Findings.CorpusGate,
  Atlas.Common.Findings.CorpusRatings,
  Atlas.Common.Findings.CorpusReport,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.CheckCi,
  Core.Linter.Output,
  Core.Linter.Files;

{$SCOPEDENUMS ON}

type
  TLinterCorpusText = (MissingFolder, Unreadable, BadPrevious, Progress, Leftover, NoReason,
    RatingsUnreadable, RunNotSaved);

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
    (De: 'Die Ablage %s ließ sich nicht ersetzen, der nächste Lauf vergleicht wieder mit dem Vorlauf. Grund: %s';
    En: 'The stored run %s could not be replaced, the next run compares with the previous one again. Reason: %s'));
  /// <summary>Höchstdauer einer Kopie von github.com.</summary>
  cCloneTimeoutMs = 30 * 60 * 1000;
  /// <summary>Höchstdauer der Prüfung eines Projekts.</summary>
  cCheckTimeoutMs = 60 * 60 * 1000;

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

class function TLinterCorpus.ProcessHost(const ARunner: IAtlasVcsRunner; const AGit, AServer, AIndexCache: string):
  TCorpusHost;
begin
  Result.Git :=
    function(const AWorkingDir: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      Result := TCheckCi.RunText(ARunner, AGit, AWorkingDir, AArgs, cCloneTimeoutMs, AOutput);
    end;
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
      Result := TCheckCi.RunText(ARunner, AServer, mFolder, mArgs, cCheckTimeoutMs, AJson);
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
    AProject.Name], AError);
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
        TFile.SetAttributes(mFile, [TFileAttribute.faNormal]);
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
    ARun.Findings := TCorpus.FindingsOf(AProject.Name, ARoot, CheckFolder(mTarget), mJson, ARun.Units, ARun.Error);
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
  if not TLinterFiles.ReadText(AFileName, mText) then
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
  AHasPrevious := TLinterFiles.ReadText(mFileName, mText) and TCorpusRuns.Parse(mText, APrevious);
  Result := AHasPrevious or (AOptions.CompareFile = '');
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterCorpusText.BadPrevious].Fmt([AOptions.CompareFile]));
  end;
end;

/// <summary>Schreibt AText nach AFileName; '' oder der Grund, wenn die Datei sich nicht schreiben lässt.</summary>
function SaveError(const AFileName, AText: string): string;
begin
  Result := '';
  try
    TLinterOutput.SaveUtf8(AFileName, AText);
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

/// <summary>Hängt die Stichprobe an die Bewertungsdatei an; Bewertungen, die danach darin stehen. AError: warum die
/// Stichprobe nicht darin steht, sonst ''.</summary>
function UpdateRatings(const AFileName: string; const ARun: TCorpusRun; APerRule: Integer; out AError: string):
  TArray<TCorpusRating>;
var
  mText: string;
  mAll: TArray<TCorpusRating>;
begin
  if not TLinterFiles.ReadText(AFileName, mText) and TFile.Exists(AFileName) then
  begin
    // Schreiben würde die Bewertungen des Benutzers verwerfen.
    AError := cTexts[TLinterCorpusText.RatingsUnreadable].Text;
    Exit(nil);
  end;
  Result := TCorpusRatings.Parse(mText);
  mAll := Result + TCorpusRatings.Sample(TCorpusRuns.Findings(ARun), Result, APerRule,
    FormatDateTime('yyyy-mm-dd', Now));
  AError := SaveError(AFileName, TCorpusRatings.Csv(mAll));
  if AError = '' then
  begin
    Result := mAll;
  end;
end;

/// <summary>Ersetzt die Ablage AFileName durch ARun; False mit Meldung, wenn das nicht geht.</summary>
function SaveRun(const AFileName: string; const ARun: TCorpusRun): Boolean;
var
  mError: string;
begin
  mError := SaveError(AFileName, TCorpusRuns.Json(ARun));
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

class function TLinterCorpus.Run(const AOptions: TCommandLineOptions; const AHost: TCorpusHost): Integer;
var
  mList: TCorpusList;
  mFolder, mRunFile, mRatingsFile, mRatingsError: string;
  mPrevious, mRun: TCorpusRun;
  mHasPrevious: Boolean;
  mRatings: TArray<TCorpusRating>;
begin
  TLinterOutput.Warnings(AOptions);
  mRunFile := ChangeFileExt(ExpandFileName(AOptions.RunCorpusFile), cRunExtension);
  if not ReadList(AOptions.RunCorpusFile, mList) or
    not ReadPrevious(AOptions, mRunFile, mPrevious, mHasPrevious) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mFolder := ExtractFileDir(ExpandFileName(AOptions.RunCorpusFile));
    mRatingsFile := TPath.Combine(mFolder, cRatingsFile);
    mRun := RunAll(mList, mFolder, AHost, ProgressOf(Length(mList.Projects)));
    mRatings := UpdateRatings(mRatingsFile, mRun, mList.SamplePerRule, mRatingsError);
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

end.
