/// <summary>Versionsverwaltung der Symbolgeschichte: ISymbolHistoryVcs mit git bzw. svn.</summary>
/// <remarks>
/// Host-Rolle Core: Versionsverwaltung der Symbolgeschichte (#2641). Setzt ISymbolHistoryVcs mit git bzw. svn um,
/// auf derselben Grundlage wie die Hotspots (THotspotVcsTool: Wahl der Arbeitskopie, Programm, Zeitlimit).
///
///   Zeilen:   git log --format=… --max-count=N mit TSymbolCommits.PatchOptions und
///             -L&lt;a&gt;,&lt;b&gt;:&lt;Pfad&gt; &lt;Stand&gt;; SVN nur im heutigen Stand
///             über IAtlasVcsLineHistory.LineHistory (svn log --diff)
///   Commit:   git show --format= --name-status -M &lt;Commit&gt;
///   Text:     git show &lt;Stand&gt;[^]:&lt;Pfad&gt; bzw. svn cat -r BASE &lt;Pfad&gt;
///   Verlauf:  Liste der Commits und git log -S bzw. -G mit Unterschied in Stücken (#2289, TTextHistoryScan), davor
///             git ls-files für die Schreibweise des Pfads; bei Umlauten im Suchtext je Stück ein zweites git log
///             mit LC_ALL=C für ANSI-Units; nur Git
///
/// Umbenennen und Verschieben über ältere Stände gibt es nur mit Git.</remarks>
unit Adapters.VersionControl.SymbolHistory;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.History.Contract,
  Atlas.Common.History.TextScan,
  Core.GitCall,
  Core.VersionControlChanges,
  Adapters.VersionControl.Hotspots;

type
  TSymbolHistoryVcsTool = class(THotspotVcsTool, ISymbolHistoryVcs, ITextHistoryVcs)
  private
    /// <summary>Commits, die die Zeilen AFirstLine bis ALastLine von APath bis ARevision ändern, aus git log
    /// -L.</summary>
    function GitLineLog(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer;
      out ACommits: TArray<TSymbolLineCommit>): Boolean;
    /// <summary>Commits, die die Zeilen AFirstLine bis ALastLine von APath ändern, aus der Zeilenhistorie von
    /// SVN.</summary>
    function SvnLineLog(const APath: string; AFirstLine, ALastLine, AMaxCount: Integer;
      out ACommits: TArray<TSymbolLineCommit>): Boolean;
    /// <summary>Vollständiger Pfad zum Pfad APath relativ zur Arbeitskopie.</summary>
    function FullPath(const APath: string): string;
    /// <summary>Ende des Prozesses AResult für die Suche im Verlauf; AText: seine Ausgabe, bei Failed die Meldung von
    /// git.</summary>
    class function TextOutcome(const AResult: TToolResult; out AText: string): TTextHistoryRunOutcome; static;
    /// <summary>Ein git-Aufruf der Suche im Verlauf mit seinem Ende statt nur Erfolg oder Fehler; bei Failed steht in
    /// AText die Meldung von git.</summary>
    function RunText(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
      out AText: string): TTextHistoryRunOutcome;
    /// <summary>Wie RunText, git vergleicht einzelne Bytes (IAtlasVcsBytesRunner).</summary>
    function RunBytes(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
      out AText: string): TTextHistoryRunOutcome;
    /// <summary>APath in der Schreibweise des Repositorys (TTextHistory.PathInRepository); '' bleibt leer.</summary>
    function SpelledPath(const APath: string): string;
  public
    function ISymbolHistoryVcs.LineLog = SymbolLineLog;
    function ISymbolHistoryVcs.TextAt = SymbolTextAt;
    /// <summary>ISymbolHistoryVcs.LineLog: höchstens AMaxCount Commits, die die Zeilen AFirstLine bis ALastLine von
    /// APath ändern; mit Git bis ARevision, mit SVN aus der Zeilenhistorie.</summary>
    function SymbolLineLog(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer;
      out ACommits: TArray<TSymbolLineCommit>): Boolean;
    /// <inheritdoc/>
    function CommitFiles(const ARevision: string; out AFiles: TArray<THotspotFileChange>): Boolean;
    /// <summary>ISymbolHistoryVcs.TextAt: Text von APath in Revision ARevision, mit ABefore im Stand davor.</summary>
    function SymbolTextAt(const APath, ARevision: string; ABefore: Boolean; out AText: string): THotspotTextState;
    /// <summary>Suche im Verlauf (#2289); ohne Zeitgrenze in AQuery gilt vcs.timeoutSeconds. False mit SVN.</summary>
    function TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
    /// <summary>Versionsverwaltung für AFolder nach vcs.* in ASettings; False mit AError wie
    /// THotspotVcsTool.Detect.</summary>
    class function DetectHistory(const AAccess: TCoreVcsAccess; const AFolder: string;
      const ASettings: TServerSettings; out AVcs: ISymbolHistoryVcs; out AError: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.Classes,
  Atlas.Common.History.Commits,
  Atlas.Common.History.TextSearch,
  Atlas.VersionControl.Repository.Contract;

/// <summary>Pfad oder Stand, der für git wie eine Option aussähe.</summary>
function LooksLikeOption(const AText: string): Boolean;
begin
  Result := StartsStr('-', AText);
end;

/// <summary>Taugt die Anfrage für git bzw. svn: Pfad und Stand ohne "-" vorn, Bereich und Anzahl ab 1.</summary>
function ValidLineQuery(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer): Boolean;
begin
  Result := (APath <> '') and not LooksLikeOption(APath) and not LooksLikeOption(ARevision);
  Result := Result and (AFirstLine >= 1) and (ALastLine >= AFirstLine) and (AMaxCount >= 1);
end;

function LineCommitOf(const ACommit: TAtlasVcsLineCommit): TSymbolLineCommit;
begin
  Result.Revision := ACommit.Revision;
  Result.Author := ACommit.Author;
  Result.Date := ACommit.Date;
  Result.Message := ACommit.Message;
  Result.Patch := Copy(ACommit.Patch);
end;

function LineCommitsOf(const ACommits: TArray<TAtlasVcsLineCommit>): TArray<TSymbolLineCommit>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ACommits));
  for mIndex := 0 to High(ACommits) do
  begin
    Result[mIndex] := LineCommitOf(ACommits[mIndex]);
  end;
end;

{ TSymbolHistoryVcsTool }

class function TSymbolHistoryVcsTool.DetectHistory(const AAccess: TCoreVcsAccess; const AFolder: string;
  const ASettings: TServerSettings; out AVcs: ISymbolHistoryVcs; out AError: string): Boolean;
var
  mVcs: IHotspotVcs;
begin
  AVcs := nil;
  Result := TSymbolHistoryVcsTool.Detect(AAccess, AFolder, ASettings, mVcs, AError) and Supports(mVcs, ISymbolHistoryVcs,
    AVcs);
end;

function TSymbolHistoryVcsTool.FullPath(const APath: string): string;
begin
  Result := IncludeTrailingPathDelimiter(FRoot) + APath.Replace('/', PathDelim);
end;

function TSymbolHistoryVcsTool.GitLineLog(const APath, ARevision: string; AFirstLine, ALastLine,
  AMaxCount: Integer; out ACommits: TArray<TSymbolLineCommit>): Boolean;
var
  mRevision, mText, mError: string;
begin
  ACommits := nil;
  mRevision := ARevision;
  if mRevision = '' then
  begin
    mRevision := 'HEAD';
  end;
  Result := Run(TArray<string>.Create('log', '--format=' + TSymbolCommits.cLineLogFormat, '--max-count=' +
    IntToStr(AMaxCount)) + TSymbolCommits.PatchOptions + TArray<string>.Create('-L' + IntToStr(AFirstLine) + ',' +
    IntToStr(ALastLine) + ':' + APath, mRevision), FTimeoutMs, mText, mError);
  if Result then
  begin
    ACommits := TSymbolCommits.ParseLineLog(mText);
  end;
end;

function TSymbolHistoryVcsTool.SvnLineLog(const APath: string; AFirstLine, ALastLine, AMaxCount: Integer;
  out ACommits: TArray<TSymbolLineCommit>): Boolean;
var
  mCommits: TArray<TAtlasVcsLineCommit>;
begin
  ACommits := nil;
  Result := (FLines <> nil) and (FLines.LineHistory(FullPath(APath), AFirstLine, ALastLine, AMaxCount,
    mCommits) = TAtlasVcsOutcome.Ok);
  if Result then
  begin
    ACommits := LineCommitsOf(mCommits);
  end;
end;

function TSymbolHistoryVcsTool.SymbolLineLog(const APath, ARevision: string; AFirstLine, ALastLine,
  AMaxCount: Integer; out ACommits: TArray<TSymbolLineCommit>): Boolean;
begin
  ACommits := nil;
  if not ValidLineQuery(APath, ARevision, AFirstLine, ALastLine, AMaxCount) then
  begin
    Exit(False);
  end;
  if FKind = THotspotVcsKind.Git then
  begin
    Result := GitLineLog(APath, ARevision, AFirstLine, ALastLine, AMaxCount, ACommits);
  end
  else
  begin
    Result := (ARevision = '') and SvnLineLog(APath, AFirstLine, ALastLine, AMaxCount, ACommits);
  end;
end;

function TSymbolHistoryVcsTool.CommitFiles(const ARevision: string; out AFiles: TArray<THotspotFileChange>): Boolean;
var
  mText, mError: string;
begin
  AFiles := nil;
  Result := (FKind = THotspotVcsKind.Git) and (ARevision <> '') and not LooksLikeOption(ARevision) and
    Run(['show', '--format=', '--name-status', '-M', ARevision], FTimeoutMs, mText, mError);
  if Result then
  begin
    AFiles := TSymbolCommits.ParseNameStatus(mText);
  end;
end;

function TSymbolHistoryVcsTool.SymbolTextAt(const APath, ARevision: string; ABefore: Boolean;
  out AText: string): THotspotTextState;
var
  mRevision: string;
  mArguments: TArray<string>;
  mResult: TToolResult;
begin
  AText := '';
  Result := THotspotTextState.Unknown;
  if (APath = '') or LooksLikeOption(APath) or LooksLikeOption(ARevision) then
  begin
    Exit;
  end;
  if FKind = THotspotVcsKind.Git then
  begin
    mRevision := ARevision;
    if mRevision = '' then
    begin
      mRevision := 'HEAD';
    end;
    if ABefore then
    begin
      mRevision := mRevision + '^';
    end;
    mArguments := TArray<string>.Create('show', mRevision + ':' + APath);
  end
  else if (ARevision = '') and not ABefore then
  begin
    // "@" am Ende: ein "@" im Pfad wäre sonst eine Peg-Revision.
    mArguments := TArray<string>.Create('cat', '--non-interactive', '-r', 'BASE', FullPath(APath) + '@');
  end
  else
  begin
    Exit;
  end;
  mResult := RunTool(mArguments, FTimeoutMs);
  if mResult.Ok then
  begin
    AText := mResult.Text;
    Result := THotspotTextState.Found;
  end
  // Git: fatal: path '…' does not exist in '…'; SVN: Pfad nicht unter Versionskontrolle.
  else if (mResult.ExitCode = TGitCalls.cFatal) or (Pos('E200009', mResult.ErrorText) > 0) or
    (Pos('E155010', mResult.ErrorText) > 0) then
  begin
    Result := THotspotTextState.Missing;
  end;
end;

/// <summary>Zeile „fatal: …“ bzw. „error: …“ aus stderr von git, ohne eine solche die erste.</summary>
function GitMessage(const AErrorText: string): string;
var
  mLines: TArray<string>;
  mLine: string;
begin
  Result := '';
  mLines := AErrorText.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  for mLine in mLines do
  begin
    if StartsStr('fatal: ', mLine) or StartsStr('error: ', mLine) then
    begin
      Exit(mLine);
    end;
  end;
  if Length(mLines) > 0 then
  begin
    Result := mLines[0];
  end;
end;

class function TSymbolHistoryVcsTool.TextOutcome(const AResult: TToolResult;
  out AText: string): TTextHistoryRunOutcome;
begin
  AText := '';
  if AResult.Ok then
  begin
    AText := AResult.Text;
    Exit(TTextHistoryRunOutcome.Ok);
  end;
  if AResult.TooLarge then
  begin
    Exit(TTextHistoryRunOutcome.TooLarge);
  end;
  case AResult.Outcome of
    TAtlasVcsOutcome.TimedOut:
      Result := TTextHistoryRunOutcome.TimedOut;
    TAtlasVcsOutcome.Cancelled:
      Result := TTextHistoryRunOutcome.Cancelled;
  else
    AText := GitMessage(AResult.ErrorText);
    Result := TTextHistoryRunOutcome.Failed;
  end;
end;

function TSymbolHistoryVcsTool.RunText(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText: string): TTextHistoryRunOutcome;
begin
  Result := TextOutcome(RunTool(AArguments, ATimeoutMs), AText);
end;

function TSymbolHistoryVcsTool.RunBytes(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText: string): TTextHistoryRunOutcome;
begin
  Result := TextOutcome(RunTool(AArguments, ATimeoutMs, True), AText);
end;

function TSymbolHistoryVcsTool.SpelledPath(const APath: string): string;
var
  mListing, mError: string;
begin
  Result := APath;
  if (APath <> '') and Run(['ls-files', '--', ':(icase,literal)' + APath], FTimeoutMs, mListing, mError) then
  begin
    Result := TTextHistory.PathInRepository(APath, mListing);
  end;
end;

function TSymbolHistoryVcsTool.TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
var
  mHost: TTextHistoryHost;
  mQuery: TTextHistoryQuery;
begin
  mHost := Default(TTextHistoryHost);
  AResult := Default(TTextHistoryResult);
  if FKind <> THotspotVcsKind.Git then
  begin
    Exit(False);
  end;
  mHost.Run := RunText;
  if Supports(FRunner, IAtlasVcsBytesRunner) then
  begin
    mHost.RunBytes := RunBytes;
  end;
  mHost.Clock :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
  mHost.TimeoutMs := FTimeoutMs;
  mQuery := AQuery;
  mQuery.Path := SpelledPath(AQuery.Path);
  Result := TTextHistoryScan.Run(mQuery, mHost, AResult);
end;

end.
