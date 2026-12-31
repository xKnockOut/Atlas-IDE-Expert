/// <summary>Versionsverwaltung für die Hotspots: IHotspotVcs mit git bzw. svn.</summary>
/// <remarks>
/// Host-Adapter: Versionsverwaltung für die Hotspots (#1354). Setzt
/// IHotspotVcs mit git bzw. svn über IAtlasVcsRunner um (wie die
/// Zeilenhistorie im Plugin, Atlas.VersionControl.Repository.*); die Ausgaben zerlegt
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
/// Alle Aufrufe über den gemeinsamen Zugang (TGitCalls), ohne Rückfrage und mit
/// Zeitlimit; der Server ist kein Fenster und darf auch im Hauptthread warten.</remarks>
unit Adapters.VersionControl.Hotspots;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.GitCall,
  Core.VersionControlChanges;

type
  THotspotVcsTool = class(TInterfacedObject, IHotspotVcs)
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
    /// <summary>Führt das Programm mit AArguments aus und gibt das Ergebnis, für Aufrufer, denen Erfolg oder Fehler
    /// nicht reicht (Exit-Code, Fehlerkennung in stderr, Zeitlimit, Abbruch); git mit den festen Optionen von
    /// TGitCalls. stderr nennt Pfade und gehört weder in AError noch ins Protokoll. ABytes, nur für git: über
    /// IAtlasVcsBytesRunner, wenn FRunner es kann.</summary>
    function RunTool(const AArguments: TArray<string>; ATimeoutMs: Cardinal; ABytes: Boolean = False): TToolResult;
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
  Atlas.Text.Uris,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Common.Hotspots.History,
  Atlas.Common.Hotspots.Keys,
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

{ THotspotVcsTool }

constructor THotspotVcsTool.Create(AKind: THotspotVcsKind; const ARoot, AExecutable: string;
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

function THotspotVcsTool.RunTool(const AArguments: TArray<string>; ATimeoutMs: Cardinal; ABytes: Boolean):
  TToolResult;
var
  mBytes: IAtlasVcsBytesRunner;
begin
  if ABytes and Supports(FRunner, IAtlasVcsBytesRunner, mBytes) then
  begin
    Result := TToolResult.From(mBytes.RunBytes(FExecutable, TGitCalls.FixedOptions + AArguments, FRoot, ATimeoutMs),
      FExecutable, ATimeoutMs);
  end
  else if FKind = THotspotVcsKind.Git then
  begin
    Result := TGitCalls.Run(FRunner, FExecutable, FRoot, AArguments, ATimeoutMs);
  end
  else
  begin
    Result := TGitCalls.RunTool(FRunner, FExecutable, FRoot, AArguments, ATimeoutMs);
  end;
end;

function THotspotVcsTool.Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText, AError: string): Boolean;
var
  mResult: TToolResult;
begin
  AText := '';
  AError := '';
  mResult := RunTool(AArguments, ATimeoutMs);
  Result := mResult.Ok;
  if Result then
  begin
    AText := mResult.Text;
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

function THotspotVcsTool.SvnRoot: string;
begin
  Result := FRoot + '@';
end;

function THotspotVcsTool.SvnPrefix(out APrefix, AError: string): Boolean;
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

function THotspotVcsTool.GitTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
var
  mRevision, mError: string;
  mResult: TToolResult;
begin
  Result := THotspotTextState.Unknown;
  AText := '';
  // Ohne Commit vor dem Datum reicht der Verlauf nicht so weit (neues oder flach geklontes Repository).
  if not Run(['rev-list', '-1', '--before=' + THotspotHistory.IsoDate(ADate), 'HEAD'], FTimeoutMs, mRevision,
    mError) or (Trim(mRevision) = '') then
  begin
    Exit;
  end;
  mResult := RunTool(['show', Trim(mRevision) + ':' + AFileName], FTimeoutMs);
  if mResult.Ok then
  begin
    AText := mResult.Text;
    Result := THotspotTextState.Found;
  end
  else if mResult.ExitCode = TGitCalls.cFatal then
  begin
    // fatal: path '…' does not exist in '…'
    Result := THotspotTextState.Missing;
  end;
end;

function THotspotVcsTool.SvnTextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
var
  mError, mPrefix: string;
  mResult: TToolResult;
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
  mResult := RunTool(['cat', '--non-interactive', '^' + (mPrefix + AFileName).Replace('%', '%25') + '@{' +
    THotspotHistory.IsoDate(ADate) + '}'], FTimeoutMs);
  if mResult.Ok then
  begin
    AText := mResult.Text;
    Result := THotspotTextState.Found;
  end
  else if (Pos('E160013', mResult.ErrorText) > 0) or (Pos('E195012', mResult.ErrorText) > 0) then
  begin
    // Pfad nicht gefunden bzw. nicht mit der Peg-Revision verbunden.
    Result := THotspotTextState.Missing;
  end;
end;

class function THotspotVcsTool.Detect(const AAccess: TCoreVcsAccess; const AFolder: string;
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

function THotspotVcsTool.Kind: THotspotVcsKind;
begin
  Result := FKind;
end;

function THotspotVcsTool.Root: string;
begin
  Result := FRoot;
end;

function THotspotVcsTool.Head: string;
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

function THotspotVcsTool.Log(ASince: TDateTime; out ACommits: TArray<THotspotCommit>; out AError: string): Boolean;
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

function THotspotVcsTool.LineLog(const AFileName: string; AFirstLine, ALastLine: Integer; ASince: TDateTime;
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

function THotspotVcsTool.TextAt(const AFileName: string; ADate: TDateTime; out AText: string): THotspotTextState;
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
  TAtlasTextTables.Add('Adapters.VersionControl.Hotspots', cTexts);

end.
