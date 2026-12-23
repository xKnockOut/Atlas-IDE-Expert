/// <summary>„Nur neuer Code“ ohne VCL: hält die Antwort von atlas/changedLines und sagt, wann neu gefragt
/// wird.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ (#2374), ohne VCL: hält die Antwort von atlas/changedLines zwischen
/// und sagt, wann neu gefragt wird: beim ersten Mal, wenn Basis, Tage oder Arbeitskopie wechseln, wenn sich der Stand
/// ändert (Query.Stamp: Ablage bei Commit und Branchwechsel, Stamp; dazu gespeicherte Dateien) und spätestens alle
/// cRefreshMs. Eine Antwort gilt nur für die letzte Anfrage. Hat sich nur der Stand geändert, gilt die alte Antwort
/// bis zur neuen und auch nach einem Fehler; mit anderer Basis, anderen Tagen oder anderer Arbeitskopie wäre sie
/// falsch und wird mit der Anfrage vergessen. Nach einem Fehler wird nach cRetryMs wieder gefragt. NewOnly filtert die
/// Befunde einer Datei für die Statusleiste.
/// Texte (TAtlasNewCodeTexts): Der Server rechnet offene Dateien nach dem Text, den er vom Editor kennt. Bekommt er
/// einen anderen, wird nach cQuietMs Ruhe neu gefragt, und zwar nur nach den Texten: Git bzw. SVN läuft dafür nicht
/// noch einmal. Bis zur Antwort wandern die Bereiche mit dem Text mit, in dem die Befunde stehen; was dabei dazukommt,
/// gilt gleich als geändert. So passen Bereiche und Befunde zu jeder Zeit zum selben Text.
/// Die Zeit kommt als Millisekunden-Zähler herein (TThread.GetTickCount64 im Aufrufer), damit Tests sie setzen.
/// </remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeCache;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.NewCode;

type
  /// <summary>Wogegen und wo gefragt wird.</summary>
  TAtlasNewCodeQuery = record
    /// <summary>"Git", "SVN" oder '' ohne Versionsverwaltung.</summary>
    Vcs: string;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Datei, deren Arbeitskopie der Server vergleicht.</summary>
    FileName: string;
    /// <summary>uncommitted, branch oder days (problems.newCode.base).</summary>
    Base: string;
    Days: Integer;
    /// <summary>Stand der Ablage (Stamp); ändert er sich, wird neu gefragt.</summary>
    Stamp: string;
    /// <summary>Was verglichen wird, ohne den Stand: Eine Antwort dazu gilt für nichts anderes.</summary>
    function Subject: string;
    /// <summary>Alles, was eine neue Anfrage verlangt, als Text.</summary>
    function Key: string;
  end;

  TAtlasNewCodeCache = class
  public const
    /// <summary>Spätestens so oft neu fragen (ms).</summary>
    cRefreshMs = 60000;
    /// <summary>Nach einem Fehler so lange warten (ms).</summary>
    cRetryMs = 10000;
  private
    FAnswer: TAtlasChangedAnswer;
    FHave: Boolean;
    FPending: Boolean;
    FFailed: Boolean;
    FKey: string;
    /// <summary>Subject der letzten Anfrage.</summary>
    FSubject: string;
    FAskedAt: UInt64;
    FSerial: Integer;
  public
    /// <summary>Antwort und letzte Anfrage vergessen.</summary>
    procedure Clear;
    /// <summary>Soll für AQuery zur Zeit ANowMs gefragt werden? Ohne Versionsverwaltung nie.</summary>
    function Due(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Boolean;
    /// <summary>Anfrage gestellt; Ergebnis ist ihre Nummer für Arrive. Vergleicht sie etwas anderes als die letzte
    /// (Subject), gilt deren Antwort nicht mehr.</summary>
    function Start(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Integer;
    /// <summary>Dürfte jetzt nur nach geänderten Texten gefragt werden? Nur neben einer gültigen Antwort: Sonst ist
    /// ohnehin eine ganze Anfrage unterwegs oder an der Reihe.</summary>
    function Settled: Boolean;
    /// <summary>Anfrage nur nach geänderten Texten gestellt; Ergebnis ist ihre Nummer für Arrive. Die nächste ganze
    /// verschiebt sie nicht.</summary>
    function StartTexts: Integer;
    /// <summary>Antwort der Anfrage ASerial (AOk = False: Fehler, keine Antwort). False, wenn eine neuere Anfrage
    /// läuft; dann gilt sie nicht.</summary>
    function Arrive(ASerial: Integer; AOk: Boolean; const AAnswer: TAtlasChangedAnswer): Boolean;
    /// <summary>Befunde von AFileName in geänderten Zeilen; ohne ALines (Schalter aus) alle.</summary>
    class function NewOnly(const AFileName: string; const AProblems: TArray<TAtlasProblem>;
      const ALines: IAtlasNewCodeLines): TArray<TAtlasProblem>; static;
    /// <summary>Name der Versionsverwaltung wie in der Antwort des Servers; '' ohne.</summary>
    class function VcsName(AKind: TAtlasVcsKind): string; static;
    /// <summary>vcs.provider (auto, git, svn, off) als Wert.</summary>
    class function ProviderOf(const AText: string): TAtlasVcsProvider; static;
    /// <summary>Stand der Ablage aus den Zeiten der Dateien, die Commit und Branchwechsel schreiben (Git: HEAD und
    /// logs/HEAD in AGitDir, '' = .git unter der Wurzel; SVN: wc.db); AAge liefert die Zeit einer Datei (-1 ohne). ''
    /// ohne Arbeitskopie.</summary>
    class function Stamp(const ACopy: TAtlasVcsWorkingCopy; const AGitDir: string;
      const AAge: TFunc<string, Int64>): string; static;
    /// <summary>Letzte gültige Antwort.</summary>
    property Answer: TAtlasChangedAnswer read FAnswer;
    /// <summary>Es gibt eine Antwort.</summary>
    property Have: Boolean read FHave;
    /// <summary>True, solange eine Anfrage läuft.</summary>
    property Pending: Boolean read FPending;
    /// <summary>Die letzte Anfrage schlug fehl.</summary>
    property Failed: Boolean read FFailed;
  end;

  /// <summary>Eine offene Datei mit ihrem Text.</summary>
  TAtlasNewCodeText = record
    FileName: string;
    Text: string;
  end;

  /// <summary>Geänderte Zeilen der letzten Antwort, mitgeführt mit den Texten der offenen Dateien.</summary>
  TAtlasNewCodeTexts = class
  public const
    /// <summary>Nach einer Textänderung so lange Ruhe abwarten (ms).</summary>
    cQuietMs = 1000;
    /// <summary>Bis zu so vielen geänderten Zeilen gilt eine Änderung zwischen zwei Takten als ein Block; darüber sind
    /// es oft mehrere Stellen, dann wird Zeile für Zeile verglichen.</summary>
    cBlockLines = 20;
  private
    /// <summary>Texte, die der Server jetzt kennt, und seit wann (ms).</summary>
    FKnown: TArray<TAtlasNewCodeText>;
    FKnownAt: UInt64;
    /// <summary>Texte, die er bei der letzten Anfrage kannte.</summary>
    FAsked: TArray<TAtlasNewCodeText>;
    /// <summary>Texte, auf die sich FFiles bezieht.</summary>
    FTexts: TArray<TAtlasNewCodeText>;
    FFiles: TArray<TAtlasChangedFile>;
    FVersion: Integer;
    /// <summary>Bringt die Bereiche von AFileName vom Text AOld auf den Text ANew.</summary>
    procedure Move(const AFileName, AOld, ANew: string);
  public
    /// <summary>Bereiche vergessen (andere Basis oder Arbeitskopie).</summary>
    procedure Clear;
    /// <summary>Der Server kennt zur Zeit ANowMs die Texte ATexts.</summary>
    procedure Track(const ATexts: TArray<TAtlasNewCodeText>; ANowMs: UInt64);
    /// <summary>Kennt der Server seit cQuietMs andere Texte als bei der letzten Anfrage?</summary>
    function Due(ANowMs: UInt64): Boolean;
    /// <summary>Anfrage gestellt.</summary>
    procedure Ask;
    /// <summary>Antwort AAnswer auf die letzte Anfrage.</summary>
    procedure Arrive(const AAnswer: TAtlasChangedAnswer);
    /// <summary>Führt die Bereiche auf die Texte nach, in denen die Befunde jetzt stehen (AShown, '' = unbekannt).
    /// </summary>
    procedure Follow(const AShown: TFunc<string, string>);
    /// <summary>Geänderte Bereiche je Datei.</summary>
    property Files: TArray<TAtlasChangedFile> read FFiles;
    /// <summary>Zähler, der mit jeder anderen Fassung von Files steigt.</summary>
    property Version: Integer read FVersion;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Diff,
  Atlas.Text.Diff.Linear,
  Atlas.Text.Lines;

const
  cVcsNames: array[TAtlasVcsKind] of string = ('', 'Git', 'SVN');
  cProviderNames: array[TAtlasVcsProvider] of string = ('auto', 'git', 'svn', 'off');

{ TAtlasNewCodeQuery }

function TAtlasNewCodeQuery.Subject: string;
begin
  Result := string.Join('|', [Vcs, AnsiLowerCase(Root), Base, IntToStr(Days)]);
end;

function TAtlasNewCodeQuery.Key: string;
begin
  Result := Subject + '|' + Stamp;
end;

{ TAtlasNewCodeCache }

procedure TAtlasNewCodeCache.Clear;
begin
  FAnswer := Default(TAtlasChangedAnswer);
  FHave := False;
  FPending := False;
  FFailed := False;
  FKey := '';
  FSubject := '';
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
  if FFailed or not FHave then
  begin
    mWait := cRetryMs;
  end;
  Result := ANowMs >= FAskedAt + mWait;
end;

function TAtlasNewCodeCache.Start(const AQuery: TAtlasNewCodeQuery; ANowMs: UInt64): Integer;
begin
  if AQuery.Subject <> FSubject then
  begin
    Clear;
    FSubject := AQuery.Subject;
  end;
  Inc(FSerial);
  FKey := AQuery.Key;
  FAskedAt := ANowMs;
  FPending := True;
  Result := FSerial;
end;

function TAtlasNewCodeCache.Settled: Boolean;
begin
  Result := FHave and not FPending and not FFailed;
end;

function TAtlasNewCodeCache.StartTexts: Integer;
begin
  Inc(FSerial);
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

class function TAtlasNewCodeCache.Stamp(const ACopy: TAtlasVcsWorkingCopy; const AGitDir: string;
  const AAge: TFunc<string, Int64>): string;
var
  mStore: string;
begin
  case ACopy.Kind of
    TAtlasVcsKind.Git:
      begin
        // HEAD ändert sich beim Branchwechsel, logs/HEAD bei jedem Commit, Checkout und Reset.
        mStore := AGitDir;
        if mStore = '' then
        begin
          mStore := IncludeTrailingPathDelimiter(ACopy.Root) + '.git';
        end;
        mStore := IncludeTrailingPathDelimiter(mStore);
        Result := IntToStr(AAge(mStore + 'HEAD')) + '/' + IntToStr(AAge(mStore + 'logs' + PathDelim + 'HEAD'));
      end;
    TAtlasVcsKind.Svn:
      // Commit und Update schreiben die Datenbank der Arbeitskopie.
      Result := IntToStr(AAge(IncludeTrailingPathDelimiter(ACopy.Root) + '.svn' + PathDelim + 'wc.db'));
  else
    Result := '';
  end;
end;

{ TAtlasNewCodeTexts }

/// <summary>Gleiche Datei, ohne Rücksicht auf Schreibung und Trenner.</summary>
function SameFile(const ALeft, ARight: string): Boolean;
begin
  Result := SameText(StringReplace(ALeft, '/', '\', [rfReplaceAll]), StringReplace(ARight, '/', '\', [rfReplaceAll]));
end;

/// <summary>Dieselben Dateien mit denselben Texten?</summary>
function SameTexts(const ALeft, ARight: TArray<TAtlasNewCodeText>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex < Length(ALeft)) do
  begin
    Result := (ALeft[mIndex].FileName = ARight[mIndex].FileName) and (ALeft[mIndex].Text = ARight[mIndex].Text);
    Inc(mIndex);
  end;
end;

/// <summary>Die Bereiche ASpans als Text zum Vergleichen.</summary>
function SpansText(const ASpans: TArray<TAtlasChangedSpan>): string;
var
  mSpan: TAtlasChangedSpan;
begin
  Result := '';
  for mSpan in ASpans do
  begin
    Result := Result + ':' + IntToStr(mSpan.First) + '-' + IntToStr(mSpan.Last);
  end;
end;

/// <summary>Dateien und Bereiche AFiles als Text zum Vergleichen.</summary>
function FilesText(const AFiles: TArray<TAtlasChangedFile>): string;
var
  mFile: TAtlasChangedFile;
  mText: TStringBuilder;
begin
  mText := TStringBuilder.Create;
  try
    for mFile in AFiles do
    begin
      mText.Append('|').Append(mFile.FileName).Append(SpansText(mFile.Spans));
      if mFile.Whole then
      begin
        mText.Append('*');
      end;
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

/// <summary>Geänderte Blöcke von AOld nach ANew.</summary>
function BlocksBetween(const AOld, ANew: string): TArray<TTextLineHunk>;
var
  mPrefix, mSuffix, mOldCount, mNewCount: Integer;
  mBlock: TTextLineHunk;
begin
  // Ohne die Texte in Zeilen zu zerlegen: Das läuft im Hauptthread nach jeder Änderung.
  TTextDiff.CommonPrefixSuffix(AOld, ANew, mPrefix, mSuffix, mOldCount, mNewCount);
  mBlock.OldStart := mPrefix;
  mBlock.OldCount := mOldCount - mSuffix - mPrefix;
  mBlock.NewStart := mPrefix;
  mBlock.NewCount := mNewCount - mSuffix - mPrefix;
  if Min(mBlock.OldCount, mBlock.NewCount) <= TAtlasNewCodeTexts.cBlockLines then
  begin
    Result := TArray<TTextLineHunk>.Create(mBlock);
  end
  else
  begin
    Result := TTextLinearDiff.Hunks(TTextLines.SplitAtLineFeed(AOld), TTextLines.SplitAtLineFeed(ANew));
  end;
end;

/// <summary>Hängt die Zeilen AFirst bis ALast an ASpans, verbunden mit einem Bereich direkt davor; ohne Zeilen nichts.
/// </summary>
procedure AddSpan(var ASpans: TArray<TAtlasChangedSpan>; AFirst, ALast: Integer);
var
  mSpan: TAtlasChangedSpan;
begin
  if ALast < AFirst then
  begin
    Exit;
  end;
  if (ASpans <> nil) and (AFirst <= ASpans[High(ASpans)].Last + 1) then
  begin
    ASpans[High(ASpans)].Last := Max(ASpans[High(ASpans)].Last, ALast);
    Exit;
  end;
  mSpan.First := AFirst;
  mSpan.Last := ALast;
  ASpans := ASpans + [mSpan];
end;

/// <summary>ASpans nach den Änderungen ABlocks: Zeilen dahinter verschieben sich, ersetzte fallen weg, neue kommen
/// dazu.</summary>
function MovedSpans(const ASpans: TArray<TAtlasChangedSpan>;
  const ABlocks: TArray<TTextLineHunk>): TArray<TAtlasChangedSpan>;
var
  mResult: TArray<TAtlasChangedSpan>;

  /// <summary>Die Teile von ASpans in den unveränderten Zeilen AFrom bis ATo, um ADelta verschoben.</summary>
  procedure AddKept(AFrom, ATo, ADelta: Integer);
  var
    mSpan: TAtlasChangedSpan;
  begin
    for mSpan in ASpans do
    begin
      AddSpan(mResult, Max(mSpan.First, AFrom) + ADelta, Min(mSpan.Last, ATo) + ADelta);
    end;
  end;

var
  mBlock: TTextLineHunk;
  mFrom, mDelta: Integer;
begin
  mResult := nil;
  mFrom := 0;
  mDelta := 0;
  for mBlock in ABlocks do
  begin
    AddKept(mFrom, mBlock.OldStart - 1, mDelta);
    AddSpan(mResult, mBlock.NewStart, mBlock.NewStart + mBlock.NewCount - 1);
    mFrom := mBlock.OldStart + mBlock.OldCount;
    mDelta := mBlock.NewStart + mBlock.NewCount - mFrom;
  end;
  AddKept(mFrom, MaxInt, mDelta);
  Result := mResult;
end;

procedure TAtlasNewCodeTexts.Clear;
begin
  FTexts := nil;
  FFiles := nil;
  Inc(FVersion);
end;

procedure TAtlasNewCodeTexts.Track(const ATexts: TArray<TAtlasNewCodeText>; ANowMs: UInt64);
begin
  if not SameTexts(FKnown, ATexts) then
  begin
    FKnownAt := ANowMs;
  end;
  FKnown := ATexts;
end;

function TAtlasNewCodeTexts.Due(ANowMs: UInt64): Boolean;
begin
  Result := (ANowMs >= FKnownAt + cQuietMs) and not SameTexts(FKnown, FAsked);
end;

procedure TAtlasNewCodeTexts.Ask;
begin
  FAsked := FKnown;
end;

procedure TAtlasNewCodeTexts.Arrive(const AAnswer: TAtlasChangedAnswer);
begin
  // Eigene Kopie: Follow ändert die Texte an ihrem Platz.
  FTexts := Copy(FAsked);
  if FilesText(FFiles) <> FilesText(AAnswer.Files) then
  begin
    FFiles := Copy(AAnswer.Files);
    Inc(FVersion);
  end;
end;

procedure TAtlasNewCodeTexts.Move(const AFileName, AOld, ANew: string);
var
  mIndex, mFound: Integer;
  mSpans: TArray<TAtlasChangedSpan>;
  mFile: TAtlasChangedFile;
begin
  mFound := -1;
  mFile := Default(TAtlasChangedFile);
  mFile.FileName := AFileName;
  for mIndex := 0 to High(FFiles) do
  begin
    if SameFile(FFiles[mIndex].FileName, AFileName) then
    begin
      mFound := mIndex;
      mFile := FFiles[mIndex];
    end;
  end;
  if mFile.Whole then
  begin
    Exit;
  end;
  mSpans := MovedSpans(mFile.Spans, BlocksBetween(AOld, ANew));
  if SpansText(mSpans) = SpansText(mFile.Spans) then
  begin
    Exit;
  end;
  mFile.Spans := mSpans;
  if mFound < 0 then
  begin
    FFiles := FFiles + [mFile];
  end
  else
  begin
    FFiles[mFound] := mFile;
  end;
  Inc(FVersion);
end;

procedure TAtlasNewCodeTexts.Follow(const AShown: TFunc<string, string>);
var
  mIndex: Integer;
  mText: string;
begin
  if not Assigned(AShown) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FTexts) do
  begin
    mText := AShown(FTexts[mIndex].FileName);
    if mText <> '' then
    begin
      if mText <> FTexts[mIndex].Text then
      begin
        Move(FTexts[mIndex].FileName, FTexts[mIndex].Text, mText);
      end;
      // Auch gleich: Danach ist es dieselbe Zeichenkette, der nächste Vergleich kostet nichts.
      FTexts[mIndex].Text := mText;
    end;
  end;
end;

end.
