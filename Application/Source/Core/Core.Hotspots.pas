/// <summary>Versionsverwaltung für die Hotspots: IHotspotVcs mit git bzw. svn.</summary>
/// <remarks>
/// Host-Rolle Core: Versionsverwaltung für die Hotspots (#1354). Setzt
/// IHotspotVcs mit git bzw. svn über IAtlasVcsRunner um (wie die
/// Zeilenhistorie im Plugin, Atlas.Core.VersionControl.*); die Ausgaben zerlegt
/// THotspotHistory.
///
///   Wahl:     nächstliegende Arbeitskopie nach vcs.provider, Programme aus
///             vcs.git.path bzw. vcs.svn.path (#1285, wie --changed).
///   Stand:    git rev-parse HEAD bzw. svn info --show-item revision -r HEAD
///   Verlauf:  git log --numstat … bzw. svn log -v --xml -r HEAD:{Datum}
///   Methode:  IAtlasVcsLineHistory.LineHistory (git log -L bzw. svn log
///             --diff, rückwärts verfolgt), gefiltert auf den Zeitraum
///   Damals:   git rev-list -1 --before=… HEAD und git show &lt;Commit&gt;:&lt;Pfad&gt;
///             bzw. svn cat ^/&lt;Pfad&gt;@{Datum}
///
/// Alle Aufrufe ohne Rückfrage (Prozessläufer), mit Zeitlimit; der Server ist
/// kein Fenster und darf auch im Hauptthread warten.</remarks>
unit Core.Hotspots;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.VersionControlChanges;

type
  TCoreHotspotVcs = class(TInterfacedObject, IHotspotVcs)
  public const
    /// <summary>Höchstens so viele Commits je Methode (git log -L --max-count, SVN durchsuchte Revisionen).</summary>
    cMaxLineRevisions = 200;
  protected
    FKind: THotspotVcsKind;
    FRoot: string;
    FExecutable: string;
    FRunner: IAtlasVcsRunner;
    FLines: IAtlasVcsLineHistory;
    FTimeoutMs: Cardinal;
    /// <summary>SVN: Pfad der Arbeitskopie im Repository wie "/trunk" ('' bis zur ersten Abfrage).</summary>
    FPrefix: string;
    /// <summary>Führt das Programm der Versionsverwaltung mit AArguments aus; True mit der Ausgabe in AText, sonst
    /// AError.</summary>
    function Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal; out AText, AError: string): Boolean;
      overload;
    /// <summary>Wie oben mit dem Exit-Code (-1, wenn der Prozess nicht regulär endete) und stderr. stderr nennt
    /// Pfade und gehört weder in AError noch ins Protokoll; nur zum Erkennen fester Fehlerkennungen.</summary>
    function Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal; out AText, AError: string;
      out AExitCode: Integer; out AErrorText: string): Boolean; overload;
    /// <summary>Führt das Programm mit AArguments aus und gibt das Ergebnis des Prozesses, für Aufrufer, denen
    /// Erfolg oder Fehler nicht reicht (Zeitlimit, Abbruch). ABytes: über IAtlasVcsBytesRunner, wenn FRunner es
    /// kann.</summary>
    function RunTool(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
      ABytes: Boolean = False): TAtlasVcsRunResult;
    /// <summary>Ausgabe von AResult als Text ohne BOM; Zeilen, die kein UTF-8 sind (Unterschied einer ANSI-Datei),
    /// als Windows-1252.</summary>
    class function OutputText(const AResult: TAtlasVcsRunResult): string; static;
    /// <summary>Wurzel als Ziel für svn: Ohne "@" am Ende wäre ein "@" im Ordnernamen eine Peg-Revision.</summary>
    function SvnRoot: string;
    /// <summary>Pfad der Arbeitskopie im SVN-Repository in APrefix ohne %XX (einmal ermittelt); False mit AError.
    /// </summary>
    function SvnPrefix(out APrefix, AError: string): Boolean;
  private
    /// <summary>Text von AFileName im letzten Commit vor ADate aus Git.</summary>
    function GitTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
    /// <summary>Text von AFileName in der letzten Revision vor ADate aus SVN.</summary>
    function SvnTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
  public
    /// <summary>Zugang der Art AKind zur Arbeitskopie ARoot mit dem Programm AExecutable über ARunner, Zeilenhistorie
    /// aus ALines, Zeitlimit ATimeoutMs je Aufruf.</summary>
    constructor Create(AKind: THotspotVcsKind; const ARoot, AExecutable: string; const ARunner: IAtlasVcsRunner;
      const ALines: IAtlasVcsLineHistory; ATimeoutMs: Cardinal);
    /// <summary>Versionsverwaltung für AFolder nach vcs.* in ASettings; False mit AError ohne Arbeitskopie, bei
    /// vcs.provider = off oder fehlendem Programm. Legt ein Objekt der Klasse an, an der Detect aufgerufen wird.
    /// </summary>
    class function Detect(const AAccess: TCoreVcsAccess; const AFolder: string; const ASettings: TServerSettings;
      out AVcs: IHotspotVcs; out AError: string): Boolean;
    /// <inheritdoc/>
    function Kind: THotspotVcsKind;
    /// <inheritdoc/>
    function Root: string;
    /// <inheritdoc/>
    function Head: string;
    /// <inheritdoc/>
    function Log(ASince: TDateTime; out ACommits: TArray<THotspotCommit>; out AError: string): Boolean;
    /// <inheritdoc/>
    function LineLog(const AFileName: string; AFirstLine, ALastLine: Integer; ASince: TDateTime;
      out ACommits: TArray<THotspotLineCommit>): Boolean;
    /// <inheritdoc/>
    function TextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Encoding,
  Atlas.Text.Uris,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Common.Hotspots.History,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  THotspotVcsText = (NoWorkingCopy, NotInstalled, Failed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[THotspotVcsText] of TAtlasText = (
    (De: '%s liegt weder in einem Git-Repository noch in einer SVN-Arbeitskopie';
    En: '%s is neither in a Git repository nor in an SVN working copy'),
    (De: '%s ist nicht installiert (vcs.%s.path)'; En: '%s is not installed (vcs.%s.path)'),
    (De: '%s %s ist fehlgeschlagen (Exit-Code %d)'; En: '%s %s failed (exit code %d)'));

const
  /// <summary>Der Verlauf eines Jahres großer Repositorys braucht mehr als die üblichen Abfragen.</summary>
  cLogTimeoutMs = 300000;

{ TCoreHotspotVcs }

constructor TCoreHotspotVcs.Create(AKind: THotspotVcsKind; const ARoot, AExecutable: string;
  const ARunner: IAtlasVcsRunner; const ALines: IAtlasVcsLineHistory; ATimeoutMs: Cardinal);
begin
  inherited Create;
  FKind := AKind;
  FRoot := ExcludeTrailingPathDelimiter(ARoot);
  FExecutable := AExecutable;
  FRunner := ARunner;
  FLines := ALines;
  FTimeoutMs := ATimeoutMs;
end;

// Werkzeug für die Arbeitskopie AWorkingCopy; '' mit AError, wenn sie weder Git noch SVN ist.
function ToolOf(const AWorkingCopy: TAtlasVcsWorkingCopy; const ASettings: TServerSettings; const AFolder: string;
  out AKind: THotspotVcsKind; out AError: string): string;
begin
  Result := '';
  AError := '';
  AKind := THotspotVcsKind.Git;
  case AWorkingCopy.Kind of
    TAtlasVcsKind.Git:
      Result := TVcsChanges.ToolFor(TAtlasVcsKind.Git, ASettings.VcsGitPath);
    TAtlasVcsKind.Svn:
      begin
        AKind := THotspotVcsKind.Svn;
        Result := TVcsChanges.ToolFor(TAtlasVcsKind.Svn, ASettings.VcsSvnPath);
      end;
  else
    AError := cTexts[THotspotVcsText.NoWorkingCopy].Fmt([AFolder]);
    Exit;
  end;
  if Result = '' then
  begin
    AError := cTexts[THotspotVcsText.NotInstalled].Fmt([AtlasVcsKindName(AWorkingCopy.Kind),
      THotspots.KindName(AKind)]);
  end;
end;

// Zeitlimit eines Aufrufs: viermal vcs.timeoutSeconds (1–300), sonst 30 Sekunden.
function TimeoutMsOf(const ASettings: TServerSettings): Cardinal;
begin
  Result := 30000;
  if (ASettings.VcsTimeoutSeconds >= 1) and (ASettings.VcsTimeoutSeconds <= 300) then
  begin
    Result := Cardinal(ASettings.VcsTimeoutSeconds) * 1000 * 4;
  end;
end;

function TCoreHotspotVcs.Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText, AError: string): Boolean;
var
  mExitCode: Integer;
  mErrorText: string;
begin
  Result := Run(AArguments, ATimeoutMs, AText, AError, mExitCode, mErrorText);
end;

function TCoreHotspotVcs.RunTool(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  ABytes: Boolean): TAtlasVcsRunResult;
var
  mArguments: TArray<string>;
  mBytes: IAtlasVcsBytesRunner;
begin
  if FKind = THotspotVcsKind.Git then
  begin
    // Pfade mit Umlauten unverändert (UTF-8), keine Sperren im Repository.
    mArguments := TArray<string>.Create('--no-optional-locks', '-c', 'core.quotepath=off', '-c',
      'i18n.logOutputEncoding=UTF-8') + AArguments;
  end
  else
  begin
    mArguments := AArguments;
  end;
  if ABytes and Supports(FRunner, IAtlasVcsBytesRunner, mBytes) then
  begin
    Result := mBytes.RunBytes(FExecutable, mArguments, FRoot, ATimeoutMs);
  end
  else
  begin
    Result := FRunner.Run(FExecutable, mArguments, FRoot, ATimeoutMs);
  end;
end;

class function TCoreHotspotVcs.OutputText(const AResult: TAtlasVcsRunResult): string;
begin
  // Nicht TEncoding.UTF8: Das wirft in Delphi bei ungültigen Folgen (EEncodingError). Ein BOM (git show bzw. svn cat)
  // gehört nicht zum Quelltext: Der Lexer sähe sonst ein unbekanntes Zeichen vor "unit" und fände keine Routine.
  Result := TTextEncodingProbe.DecodeMixedLines(AResult.Output);
end;

function TCoreHotspotVcs.Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal; out AText, AError: string;
  out AExitCode: Integer; out AErrorText: string): Boolean;
var
  mResult: TAtlasVcsRunResult;
begin
  AText := '';
  AError := '';
  mResult := RunTool(AArguments, ATimeoutMs);
  AExitCode := mResult.ExitCode;
  AErrorText := mResult.ErrorText;
  if mResult.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    AExitCode := -1;
  end;
  Result := (mResult.Outcome = TAtlasVcsOutcome.Ok) and (mResult.ExitCode = 0);
  if Result then
  begin
    AText := OutputText(mResult);
  end
  else if mResult.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    AError := Format('%s: %s', [ExtractFileName(FExecutable), AtlasVcsOutcomeName(mResult.Outcome)]);
  end
  else
  begin
    AError := cTexts[THotspotVcsText.Failed].Fmt([ExtractFileName(FExecutable), AArguments[0],
      mResult.ExitCode]);
  end;
end;

function TCoreHotspotVcs.SvnRoot: string;
begin
  Result := FRoot + '@';
end;

function TCoreHotspotVcs.SvnPrefix(out APrefix, AError: string): Boolean;
var
  mText: string;
begin
  if FPrefix <> '' then
  begin
    APrefix := FPrefix;
    AError := '';
    Exit(True);
  end;
  Result := Run(['info', '--non-interactive', '--show-item', 'relative-url', SvnRoot], FTimeoutMs, mText, AError);
  APrefix := '';
  if not Result then
  begin
    Exit;
  end;
  // "^/trunk" → "/trunk"; die Wurzel des Repositorys ist "^/". Hier steht der Pfad mit %XX, im Log ohne.
  mText := TTextUris.PercentDecode(Trim(mText));
  if StartsStr('^', mText) then
  begin
    Delete(mText, 1, 1);
  end;
  if mText = '' then
  begin
    mText := '/';
  end;
  FPrefix := mText;
  APrefix := mText;
end;

function TCoreHotspotVcs.GitTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
var
  mRevision, mError, mErrorText: string;
  mExitCode: Integer;
begin
  Result := THotspotTextState.Unknown;
  AText := '';
  // Ohne Commit vor dem Datum reicht der Verlauf nicht so weit (neues oder flach geklontes Repository).
  if not Run(['rev-list', '-1', '--before=' + THotspotHistory.IsoDate(ADate), 'HEAD'], FTimeoutMs, mRevision,
    mError) or (Trim(mRevision) = '') then
  begin
    Exit;
  end;
  if Run(['show', Trim(mRevision) + ':' + AFileName], FTimeoutMs, AText, mError, mExitCode, mErrorText) then
  begin
    Result := THotspotTextState.Found;
  end
  else if mExitCode = 128 then
  begin
    // fatal: path '…' does not exist in '…'
    Result := THotspotTextState.Missing;
  end;
end;

function TCoreHotspotVcs.SvnTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
var
  mError, mPrefix, mErrorText: string;
  mExitCode: Integer;
begin
  Result := THotspotTextState.Unknown;
  AText := '';
  if not SvnPrefix(mPrefix, mError) then
  begin
    Exit;
  end;
  if not EndsStr('/', mPrefix) then
  begin
    mPrefix := mPrefix + '/';
  end;
  // Peg-Revision am Datum: der Pfad gilt in jenem Stand, auch wenn die Datei heute anders heißt.
  // svn kodiert die URL selbst, nur ein "%" hielte es für schon kodiert.
  if Run(['cat', '--non-interactive', '^' + (mPrefix + AFileName).Replace('%', '%25') + '@{' +
    THotspotHistory.IsoDate(ADate) + '}'], FTimeoutMs, AText, mError, mExitCode, mErrorText) then
  begin
    Result := THotspotTextState.Found;
  end
  else if (Pos('E160013', mErrorText) > 0) or (Pos('E195012', mErrorText) > 0) then
  begin
    // Pfad nicht gefunden bzw. nicht mit der Peg-Revision verbunden.
    Result := THotspotTextState.Missing;
  end;
end;

class function TCoreHotspotVcs.Detect(const AAccess: TCoreVcsAccess; const AFolder: string;
  const ASettings: TServerSettings; out AVcs: IHotspotVcs; out AError: string): Boolean;
var
  mProvider: TAtlasVcsProvider;
  mWorkingCopy: TAtlasVcsWorkingCopy;
  mExecutable: string;
  mKind: THotspotVcsKind;
  mRunner: IAtlasVcsRunner;
  mLines: IAtlasVcsLineHistory;
  mTimeoutMs: Cardinal;
  mFound: Boolean;
begin
  AVcs := nil;
  AError := '';
  mProvider := AtlasVcsProviderOf(ASettings.VcsProvider);
  if mProvider = TAtlasVcsProvider.Off then
  begin
    AError := 'Versionsverwaltung abgeschaltet (vcs.provider = off)';
    Exit(False);
  end;
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
  mExecutable := '';
  mKind := THotspotVcsKind.Git;
  mFound := False;
  try
    mWorkingCopy := TAtlasVcsDetection.Find(AFolder, mProvider);
    mExecutable := ToolOf(mWorkingCopy, ASettings, AFolder, mKind, AError);
    mFound := mExecutable <> '';
  except
    on E: EVcsChanges do
    begin
      AError := E.Message;
    end;
  end;
  if not mFound then
  begin
    Exit(False);
  end;
  mTimeoutMs := TimeoutMsOf(ASettings);
  mRunner := AAccess.Runner;
  if not Supports(AAccess.Open(mWorkingCopy, mRunner, mExecutable, mTimeoutMs),
    IAtlasVcsLineHistory, mLines) then
  begin
    mLines := nil;
  end;
  AVcs := Self.Create(mKind, mWorkingCopy.Root, mExecutable, mRunner, mLines, mTimeoutMs);
  Result := True;
end;

function TCoreHotspotVcs.Kind: THotspotVcsKind;
begin
  Result := FKind;
end;

function TCoreHotspotVcs.Root: string;
begin
  Result := FRoot;
end;

function TCoreHotspotVcs.Head: string;
var
  mText, mError: string;
begin
  if FKind = THotspotVcsKind.Git then
  begin
    if not Run(['rev-parse', 'HEAD'], FTimeoutMs, mText, mError) then
    begin
      mText := '';
    end;
  end
  else if not Run(['info', '--non-interactive', '--show-item', 'revision', '-r', 'HEAD', SvnRoot], FTimeoutMs,
    mText, mError) then
  begin
    mText := '';
  end;
  Result := Trim(mText);
end;

function TCoreHotspotVcs.Log(ASince: TDateTime; out ACommits: TArray<THotspotCommit>; out AError: string): Boolean;
var
  mText, mPrefix: string;
begin
  ACommits := nil;
  if FKind = THotspotVcsKind.Git then
  begin
    Result := Run(THotspotHistory.GitLogArguments(ASince), cLogTimeoutMs, mText, AError);
    if Result then
    begin
      ACommits := THotspotHistory.ParseGitLog(mText);
    end;
  end
  else
  begin
    Result := SvnPrefix(mPrefix, AError) and Run(THotspotHistory.SvnLogArguments(ASince, SvnRoot), cLogTimeoutMs,
      mText, AError);
    if Result then
    begin
      ACommits := THotspotHistory.ParseSvnLog(mText, mPrefix);
    end;
  end;
end;

function TCoreHotspotVcs.LineLog(const AFileName: string; AFirstLine, ALastLine: Integer; ASince: TDateTime;
  out ACommits: TArray<THotspotLineCommit>): Boolean;
var
  mCommits: TArray<TAtlasVcsLineCommit>;
  mCommit: TAtlasVcsLineCommit;
  mItem: THotspotLineCommit;
  mMessage: string;
begin
  ACommits := nil;
  Result := (FLines <> nil) and (FLines.LineHistory(AFileName, AFirstLine, ALastLine, cMaxLineRevisions,
    mCommits) = TAtlasVcsOutcome.Ok);
  if not Result then
  begin
    Exit;
  end;
  for mCommit in mCommits do
  begin
    // Neueste zuerst: ab dem ersten älteren Commit liegt alles vor dem Zeitraum.
    if mCommit.Date < ASince then
    begin
      Break;
    end;
    mItem := Default(THotspotLineCommit);
    mItem.Revision := mCommit.Revision;
    mItem.Author := mCommit.Author;
    mItem.Date := mCommit.Date;
    mMessage := Trim(mCommit.Message);
    if Pos(#10, mMessage) > 0 then
    begin
      mMessage := Trim(Copy(mMessage, 1, Pos(#10, mMessage) - 1));
    end;
    mItem.Summary := mMessage;
    THotspotHistory.CountPatch(mCommit.Patch, mItem.Added, mItem.Deleted);
    ACommits := ACommits + [mItem];
  end;
end;

function TCoreHotspotVcs.TextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
begin
  AText := '';
  if (AFileName = '') or StartsStr('-', AFileName) then
  begin
    Exit(THotspotTextState.Unknown);
  end;
  if FKind = THotspotVcsKind.Git then
  begin
    Result := GitTextAt(AFileName, ADate, AText);
  end
  else
  begin
    Result := SvnTextAt(AFileName, ADate, AText);
  end;
  if Result <> THotspotTextState.Found then
  begin
    AText := '';
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Hotspots', cTexts);

end.
