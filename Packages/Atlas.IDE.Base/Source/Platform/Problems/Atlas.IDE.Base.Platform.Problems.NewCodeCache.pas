/// <summary>„Nur neuer Code“ ohne VCL: hält die Antwort von atlas/changedLines und sagt, wann neu gefragt
/// wird.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ (#2374), ohne VCL: hält die Antwort von atlas/changedLines zwischen
/// und sagt, wann neu gefragt wird: beim ersten Mal, wenn Basis, Tage oder Arbeitskopie wechseln, wenn sich der Stand
/// ändert (Query.Stamp: Ablage bei Commit und Branchwechsel, Stamp; dazu die gespeicherte Datei) und spätestens alle
/// cRefreshMs. Eine Antwort gilt nur für die letzte Anfrage; schlägt sie fehl, bleibt die alte, und ohne Antwort
/// wird erst nach cRetryMs wieder gefragt. Ungespeicherte und nicht übertragene Zeilen offener Puffer kommen aus den
/// Änderungsmarken dazu (WithBuffer): Die Bereiche des Servers gelten für den Stand auf der Platte, die Marken für den
/// Puffer. Gelöschte Blöcke zählen nicht. NewOnly filtert die Befunde einer Datei für die Statusleiste.
/// Die Zeit kommt als Millisekunden-Zähler herein (TThread.GetTickCount64 im Aufrufer), damit Tests sie setzen.
/// </remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeCache;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.NewCode;

type
  /// <summary>Wogegen und wo gefragt wird.</summary>
  TAtlasNewCodeQuery = record
    /// <summary>"Git", "SVN" oder '' ohne Versionsverwaltung.</summary>
    Vcs: string;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Datei, deren Arbeitsbereich der Server nimmt.</summary>
    FileName: string;
    /// <summary>uncommitted, branch oder days (problems.newCode.base).</summary>
    Base: string;
    Days: Integer;
    /// <summary>Stand der Ablage (Stamp); ändert er sich, wird neu gefragt.</summary>
    Stamp: string;
    /// <summary>Alles, was eine neue Anfrage verlangt, als Text.</summary>
    function Key: string;
  end;

  TAtlasNewCodeCache = class
  public const
    /// <summary>Spätestens so oft neu fragen (ms).</summary>
    cRefreshMs = 60000;
    /// <summary>Nach einem Fehler ohne Antwort so lange warten (ms).</summary>
    cRetryMs = 10000;
  private
    FAnswer: TAtlasChangedAnswer;
    FHave: Boolean;
    FPending: Boolean;
    FFailed: Boolean;
    FKey: string;
    FAskedAt: UInt64;
    FSerial: Integer;
  public
    /// <summary>Antwort vergessen (Schalter aus, andere Arbeitskopie).</summary>
    procedure Clear;
    /// <summary>Soll für AQuery zur Zeit ANowMs gefragt werden? Ohne Versionsverwaltung nie.</summary>
    function Due(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Boolean;
    /// <summary>Anfrage gestellt; Ergebnis ist ihre Nummer für Arrive.</summary>
    function Start(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Integer;
    /// <summary>Antwort der Anfrage ASerial (AOk = False: Fehler, keine Antwort). False, wenn eine neuere Anfrage
    /// läuft; dann gilt sie nicht.</summary>
    function Arrive(ASerial: Integer; AOk: Boolean; const AAnswer: TAtlasChangedAnswer): Boolean;
    /// <summary>AAnswer und die Änderungsmarken AChanges des Puffers AFileName zusammen.</summary>
    class function WithBuffer(const AAnswer: TAtlasChangedAnswer; const AFileName: string;
      const AChanges: TAtlasLineChangeList): TAtlasChangedAnswer; static;
    /// <summary>Befunde von AFileName in geänderten Zeilen; ohne ALines (Schalter aus) alle.</summary>
    class function NewOnly(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
      const ALines: IAtlasNewCodeLines): TArray<TAtlasProblem>; static;
    /// <summary>Name der Versionsverwaltung wie in der Antwort des Servers; '' ohne.</summary>
    class function VcsName(AKind: TAtlasVcsKind): string; static;
    /// <summary>vcs.provider (auto, git, svn, off) als Wert.</summary>
    class function ProviderOf(const AText: string): TAtlasVcsProvider; static;
    /// <summary>Stand der Ablage aus den Zeiten der Dateien, die Commit und Branchwechsel schreiben (Git: HEAD und
    /// logs/HEAD, SVN: wc.db); AAge liefert die Zeit einer Datei (-1 ohne). '' ohne Arbeitskopie.</summary>
    class function Stamp(const ACopy: TAtlasVcsWorkingCopy; const AAge: TFunc<string, Int64>): string; static;
    /// <summary>Letzte gültige Antwort.</summary>
    property Answer: TAtlasChangedAnswer read FAnswer;
    /// <summary>Es gibt eine Antwort.</summary>
    property Have: Boolean read FHave;
    /// <summary>True, solange eine Anfrage läuft.</summary>
    property Pending: Boolean read FPending;
    /// <summary>Die letzte Anfrage schlug fehl.</summary>
    property Failed: Boolean read FFailed;
  end;

implementation

const
  cVcsNames: array[TAtlasVcsKind] of string = ('', 'Git', 'SVN');
  cProviderNames: array[TAtlasVcsProvider] of string = ('auto', 'git', 'svn', 'off');

{ TAtlasNewCodeQuery }

function TAtlasNewCodeQuery.Key: string;
begin
  Result := string.Join('|', [Vcs, AnsiLowerCase(Root), Base, IntToStr(Days), Stamp]);
end;

{ TAtlasNewCodeCache }

procedure TAtlasNewCodeCache.Clear;
begin
  FAnswer := Default(TAtlasChangedAnswer);
  FHave := False;
  FPending := False;
  FFailed := False;
  FKey := '';
  FAskedAt := 0;
  // Eine noch laufende Anfrage gilt danach nicht mehr.
  Inc(FSerial);
end;

function TAtlasNewCodeCache.Due(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Boolean;
var
  mWait: UInt64;
begin
  if AQuery.Vcs = '' then
  begin
    Exit(False);
  end;
  // Andere Basis, Arbeitskopie oder anderer Stand der Ablage: sofort, auch wenn noch eine Anfrage läuft.
  if (FKey = '') or (AQuery.Key <> FKey) then
  begin
    Exit(True);
  end;
  if FPending then
  begin
    Exit(False);
  end;
  mWait := cRefreshMs;
  if not FHave then
  begin
    mWait := cRetryMs;
  end;
  Result := ANowMs >= FAskedAt + mWait;
end;

function TAtlasNewCodeCache.Start(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Integer;
begin
  Inc(FSerial);
  FKey := AQuery.Key;
  FAskedAt := ANowMs;
  FPending := True;
  Result := FSerial;
end;

function TAtlasNewCodeCache.Arrive(ASerial: Integer; AOk: Boolean; const AAnswer: TAtlasChangedAnswer): Boolean;
begin
  Result := FPending and (ASerial = FSerial);
  if not Result then
  begin
    Exit;
  end;
  FPending := False;
  FFailed := not AOk;
  if AOk then
  begin
    FAnswer := AAnswer;
    FHave := True;
  end;
end;

/// <summary>Bereiche der hinzugefügten und geänderten Blöcke; gelöschte haben keine Zeile im Puffer.</summary>
function SpansOf(const AChanges: TAtlasLineChangeList): TArray<TAtlasChangedSpan>;
var
  mChange: TAtlasLineChange;
  mSpan: TAtlasChangedSpan;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if (mChange.Kind <> TAtlasLineChangeKind.Deleted) and (mChange.Count > 0) then
    begin
      mSpan.First := mChange.Line;
      mSpan.Last := mChange.Line + mChange.Count - 1;
      Result := Result + [mSpan];
    end;
  end;
end;

/// <summary>Gleiche Datei, ohne Rücksicht auf Schreibung und Trenner.</summary>
function SameFile(const ALeft, ARight: string): Boolean;
begin
  Result := SameText(StringReplace(ALeft, '/', '\', [rfReplaceAll]), StringReplace(ARight, '/', '\', [rfReplaceAll]));
end;

class function TAtlasNewCodeCache.WithBuffer(const AAnswer: TAtlasChangedAnswer; const AFileName: string;
  const AChanges: TAtlasLineChangeList): TAtlasChangedAnswer;
var
  mSpans: TArray<TAtlasChangedSpan>;
  mIndex: Integer;
  mFile: TAtlasChangedFile;
begin
  Result := AAnswer;
  // Eigene Kopie der Liste: Die Antwort im Zwischenspeicher bleibt unverändert.
  Result.Files := Copy(AAnswer.Files);
  mSpans := SpansOf(AChanges);
  if mSpans = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result.Files) do
  begin
    if SameFile(Result.Files[mIndex].FileName, AFileName) then
    begin
      Result.Files[mIndex].Spans := Result.Files[mIndex].Spans + mSpans;
      Exit;
    end;
  end;
  mFile := Default(TAtlasChangedFile);
  mFile.FileName := AFileName;
  mFile.Spans := mSpans;
  Result.Files := Result.Files + [mFile];
end;

class function TAtlasNewCodeCache.NewOnly(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
  const ALines: IAtlasNewCodeLines): TArray<TAtlasProblem>;
var
  mProblem: TAtlasProblem;
begin
  if ALines = nil then
  begin
    Exit(AProblems);
  end;
  Result := nil;
  for mProblem in AProblems do
  begin
    if ALines.Touches(AFileName, mProblem.StartLine, mProblem.EndLine) then
    begin
      Result := Result + [mProblem];
    end;
  end;
end;

class function TAtlasNewCodeCache.VcsName(AKind: TAtlasVcsKind): string;
begin
  Result := cVcsNames[AKind];
end;

class function TAtlasNewCodeCache.ProviderOf(const AText: string): TAtlasVcsProvider;
var
  mProvider: TAtlasVcsProvider;
begin
  for mProvider := Low(TAtlasVcsProvider) to High(TAtlasVcsProvider) do
  begin
    if SameText(Trim(AText), cProviderNames[mProvider]) then
    begin
      Exit(mProvider);
    end;
  end;
  Result := TAtlasVcsProvider.Auto;
end;

class function TAtlasNewCodeCache.Stamp(const ACopy: TAtlasVcsWorkingCopy; const AAge: TFunc<string, Int64>): string;
var
  mStore: string;
begin
  case ACopy.Kind of
    TAtlasVcsKind.Git:
      begin
        // HEAD ändert sich beim Branchwechsel, logs/HEAD bei jedem Commit, Checkout und Reset.
        mStore := IncludeTrailingPathDelimiter(ACopy.Root) + '.git' + PathDelim;
        Result := IntToStr(AAge(mStore + 'HEAD')) + '/' + IntToStr(AAge(mStore + 'logs' + PathDelim + 'HEAD'));
      end;
    TAtlasVcsKind.Svn:
      // Commit und Update schreiben die Datenbank der Arbeitskopie.
      Result := IntToStr(AAge(IncludeTrailingPathDelimiter(ACopy.Root) + '.svn' + PathDelim + 'wc.db'));
  else
    Result := '';
  end;
end;

end.
