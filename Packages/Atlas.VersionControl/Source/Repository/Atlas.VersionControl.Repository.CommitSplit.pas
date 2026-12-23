/// <summary>Gemeinsames der Umsetzungen von IAtlasVcsCommitSplit (#2589): Inhalt einer Datei nach einem Teil ihrer
/// Änderungen und Abbruch eines Laufs.</summary>
/// <remarks>
/// Ohne Prozesse. TAtlasVcsSplitContent rechnet byteweise: Zeilen enden am LF, der Rest einschließlich CR, BOM und
/// Kodierung bleibt unangetastet: So passt der Inhalt zu den Blobs von Git, gleich ob autocrlf an ist. Unveränderte
/// Zeilen kommen aus dem Ausgangsstand, übernommene Blöcke aus dem neuen.</remarks>
unit Atlas.VersionControl.Repository.CommitSplit;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

type
  /// <summary>Setzt Dateistände aus Blöcken zusammen.</summary>
  TAtlasVcsSplitContent = class
  private
    /// <summary>Anfang jeder Zeile von ABytes und als letzter Eintrag die Länge.</summary>
    class function LineStarts(const ABytes: TBytes): TArray<Integer>; static;
  public
    /// <summary>Ist das ein Block für die ganze Datei (ohne Zeilen)?</summary>
    class function IsWhole(const ABlock: TAtlasVcsSplitBlock): Boolean; static;
    /// <summary>Passen die Blöcke ABlocks (aufsteigend) genau zu den Ständen AOld und ANew? Außerhalb der Blöcke müssen
    /// die Zeilen bis auf ihre Zeilenenden gleich sein.</summary>
    class function Fits(const AOld, ANew: TBytes; const ABlocks: TArray<TAtlasVcsSplitBlock>): Boolean; static;
    /// <summary>AOld mit den Blöcken der Commits 0..ACommit aus ANew; die Blöcke müssen passen (Fits).</summary>
    class function Compose(const AOld, ANew: TBytes; const ABlocks: TArray<TAtlasVcsSplitBlock>;
      ACommit: Integer): TBytes; static;
    /// <summary>Sind mit dem Commit ACommit alle Blöcke von AFile übernommen?</summary>
    class function IsComplete(const AFile: TAtlasVcsSplitFile; ACommit: Integer): Boolean; static;
    /// <summary>Hat der Commit ACommit einen Block von AFile?</summary>
    class function Touches(const AFile: TAtlasVcsSplitFile; ACommit: Integer): Boolean; static;
    /// <summary>Erster Commit mit einem Block von AFile; cNoCommit ohne.</summary>
    class function FirstCommit(const AFile: TAtlasVcsSplitFile): Integer; static;
    /// <summary>Kennung des Inhalts ABytes einer Datei auf der Platte: Server und Plugin rechnen sie gleich.</summary>
    class function Stamp(const ABytes: TBytes): string; static;
    /// <summary>Wie Stamp für die Datei AFileName auf der Platte, stückweise gelesen: Große Dateien stehen nie ganz im
    /// Speicher. EStreamError, wenn sie sich nicht lesen lässt.</summary>
    class function StampOfFile(const AFileName: string): string; static;
    /// <summary>Argumente für git, deren Ausgabe den ausgewählten Teil beschreibt; Stamp davon ist seine Kennung. Liest
    /// nur: git write-tree schriebe den Index neu und sperrte ihn dafür.</summary>
    class function StagedArguments: TArray<string>; static;
  end;

  /// <summary>Bricht das Verteilen oder Zurücknehmen ab; verlässt die Umsetzungen nie.</summary>
  EAtlasVcsSplitStopped = class(Exception)
  private
    FProblem: TAtlasVcsSplitProblem;
    FOutcome: TAtlasVcsOutcome;
  public
    /// <summary>Abbruch wegen AProblem mit der Meldung ADetails des Programms.</summary>
    constructor CreateFor(AProblem: TAtlasVcsSplitProblem; const ADetails: string);
    /// <summary>Abbruch, wenn AAnswer nicht gelungen ist: Outcome, wenn das Programm nicht lief, sonst Rejected mit
    /// seiner Meldung.</summary>
    class procedure Check(const AAnswer: TAtlasVcsRunResult); static;
    /// <summary>Grund.</summary>
    property Problem: TAtlasVcsSplitProblem read FProblem;
    /// <summary>Nicht Ok, wenn das Programm fehlt oder nicht antwortet.</summary>
    property Outcome: TAtlasVcsOutcome read FOutcome;
  end;

  /// <summary>Ein Lauf von Apply.</summary>
  TAtlasVcsSplitRun = class
  public
    /// <summary>Stellt den Stand vor dem Lauf wieder her und nennt in AResult, was sich nicht herstellen ließ.
    /// </summary>
    procedure Rollback(var AResult: TAtlasVcsSplitResult); virtual; abstract;
    /// <summary>Commit, an dem der Lauf gerade ist; -1 vor dem ersten.</summary>
    function Current: Integer; virtual; abstract;
    /// <summary>Nimmt den Lauf nach dem Fehler AError zurück und beschreibt ihn in AResult. Ein Abbruch (Entladen der
    /// IDE) hält das nicht auf. Scheitert es, ist das Problem NotRestored und das Ergebnis Ok, auch nach einem
    /// Zeitlimit: Sonst erführe niemand davon. Dasselbe gilt für HeadMoved, das Rollback selbst setzt.</summary>
    function Undo(AError: Exception; var AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
  end;

implementation

uses
  System.Classes,
  System.Hash,
  Atlas.VersionControl.Repository.Internals.Text,
  Atlas.VersionControl.Repository.Tools;

const
  cLf = 10;
  cCr = 13;
  /// <summary>So viele Bytes liest StampOfFile auf einmal.</summary>
  cChunk = 1024 * 1024;

type
  /// <summary>Hängt Zeilen aneinander.</summary>
  TLineSink = record
    /// <summary>Inhalt; nur die ersten Size Bytes gelten.</summary>
    Bytes: TBytes;
    /// <summary>Länge des Inhalts.</summary>
    Size: Integer;
    /// <summary>Hängt AData an.</summary>
    procedure Append(const AData: TBytes; AFrom, ATo: Integer);
    /// <summary>Hängt die Bytes AFrom..ATo-1 von ASource an, eine oder mehrere ganze Zeilen. Fehlt der Zeile davor das
    /// Ende, weil sie die letzte ihres Standes war, kommt es dazu.</summary>
    procedure AddLines(const ASource: TBytes; AFrom, ATo: Integer);
  end;

/// <summary>Endet die letzte Zeile mit Zeilenende in den Bytes AFrom..ATo-1 von ABytes mit CR LF?</summary>
function EndsWithCrlf(const ABytes: TBytes; AFrom, ATo: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := ATo - 1;
  while (mIndex >= AFrom) and (ABytes[mIndex] <> cLf) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex > AFrom) and (ABytes[mIndex - 1] = cCr);
end;

{ TLineSink }

procedure TLineSink.Append(const AData: TBytes; AFrom, ATo: Integer);
begin
  if ATo <= AFrom then
  begin
    Exit;
  end;
  if Size + ATo - AFrom > Length(Bytes) then
  begin
    SetLength(Bytes, 2 * (Size + ATo - AFrom));
  end;
  Move(AData[AFrom], Bytes[Size], ATo - AFrom);
  Inc(Size, ATo - AFrom);
end;

procedure TLineSink.AddLines(const ASource: TBytes; AFrom, ATo: Integer);
begin
  if ATo <= AFrom then
  begin
    Exit;
  end;
  if (Size > 0) and (Bytes[Size - 1] <> cLf) then
  begin
    if EndsWithCrlf(Bytes, 0, Size) or EndsWithCrlf(ASource, AFrom, ATo) then
    begin
      Append(TBytes.Create(cCr), 0, 1);
    end;
    Append(TBytes.Create(cLf), 0, 1);
  end;
  Append(ASource, AFrom, ATo);
end;

/// <summary>Ende der Zeile von ABytes, die bei AFrom beginnt und bei ATo endet, ohne CR und LF.</summary>
function TextEnd(const ABytes: TBytes; AFrom, ATo: Integer): Integer;
begin
  Result := ATo;
  while (Result > AFrom) and ((ABytes[Result - 1] = cLf) or (ABytes[Result - 1] = cCr)) do
  begin
    Dec(Result);
  end;
end;

{ TAtlasVcsSplitContent }

class function TAtlasVcsSplitContent.LineStarts(const ABytes: TBytes): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  mCount := 1;
  for mIndex := 0 to High(ABytes) - 1 do
  begin
    if ABytes[mIndex] = cLf then
    begin
      Inc(mCount);
    end;
  end;
  if ABytes = nil then
  begin
    mCount := 0;
  end;
  Result := nil;
  SetLength(Result, mCount + 1);
  Result[mCount] := Length(ABytes);
  mCount := 1;
  for mIndex := 0 to High(ABytes) - 1 do
  begin
    if ABytes[mIndex] = cLf then
    begin
      Result[mCount] := mIndex + 1;
      Inc(mCount);
    end;
  end;
end;

class function TAtlasVcsSplitContent.IsWhole(const ABlock: TAtlasVcsSplitBlock): Boolean;
begin
  Result := (ABlock.OldCount = 0) and (ABlock.NewCount = 0);
end;

class function TAtlasVcsSplitContent.Fits(const AOld, ANew: TBytes;
  const ABlocks: TArray<TAtlasVcsSplitBlock>): Boolean;
var
  mOld, mNew: TArray<Integer>;

  /// <summary>Sind ACount Zeilen ab AOldLine und ANewLine bis auf die Zeilenenden gleich?</summary>
  function SameLines(AOldLine, ANewLine, ACount: Integer): Boolean;
  var
    mLine, mLength: Integer;
  begin
    for mLine := 0 to ACount - 1 do
    begin
      mLength := TextEnd(AOld, mOld[AOldLine + mLine], mOld[AOldLine + mLine + 1]) - mOld[AOldLine + mLine];
      if (mLength <> TextEnd(ANew, mNew[ANewLine + mLine], mNew[ANewLine + mLine + 1]) - mNew[ANewLine + mLine]) or
        ((mLength > 0) and not CompareMem(@AOld[mOld[AOldLine + mLine]], @ANew[mNew[ANewLine + mLine]],
        mLength)) then
      begin
        Exit(False);
      end;
    end;
    Result := True;
  end;

var
  mBlock: TAtlasVcsSplitBlock;
  mOldLine, mNewLine: Integer;
begin
  mOld := LineStarts(AOld);
  mNew := LineStarts(ANew);
  mOldLine := 0;
  mNewLine := 0;
  for mBlock in ABlocks do
  begin
    // Der Abstand zum Block davor ist in beiden Ständen gleich, und der Block liegt ganz im Text.
    if (mBlock.OldStart < mOldLine) or (mBlock.OldStart - mOldLine <> mBlock.NewStart - mNewLine) or
      (mBlock.OldStart + mBlock.OldCount > High(mOld)) or (mBlock.NewStart + mBlock.NewCount > High(mNew)) or
      not SameLines(mOldLine, mNewLine, mBlock.OldStart - mOldLine) then
    begin
      Exit(False);
    end;
    mOldLine := mBlock.OldStart + mBlock.OldCount;
    mNewLine := mBlock.NewStart + mBlock.NewCount;
  end;
  Result := (High(mOld) - mOldLine = High(mNew) - mNewLine) and SameLines(mOldLine, mNewLine, High(mOld) - mOldLine);
end;

class function TAtlasVcsSplitContent.Compose(const AOld, ANew: TBytes; const ABlocks: TArray<TAtlasVcsSplitBlock>;
  ACommit: Integer): TBytes;
var
  mOld, mNew: TArray<Integer>;
  mBlock: TAtlasVcsSplitBlock;
  mSink: TLineSink;
  mLine: Integer;
begin
  mOld := LineStarts(AOld);
  mNew := LineStarts(ANew);
  mSink := Default(TLineSink);
  mLine := 0;
  for mBlock in ABlocks do
  begin
    if (mBlock.Commit = TAtlasVcsSplitBlock.cNoCommit) or (mBlock.Commit > ACommit) then
    begin
      Continue;
    end;
    mSink.AddLines(AOld, mOld[mLine], mOld[mBlock.OldStart]);
    mSink.AddLines(ANew, mNew[mBlock.NewStart], mNew[mBlock.NewStart + mBlock.NewCount]);
    mLine := mBlock.OldStart + mBlock.OldCount;
  end;
  mSink.AddLines(AOld, mOld[mLine], Length(AOld));
  Result := Copy(mSink.Bytes, 0, mSink.Size);
end;

class function TAtlasVcsSplitContent.IsComplete(const AFile: TAtlasVcsSplitFile; ACommit: Integer): Boolean;
var
  mBlock: TAtlasVcsSplitBlock;
begin
  Result := True;
  for mBlock in AFile.Blocks do
  begin
    if (mBlock.Commit = TAtlasVcsSplitBlock.cNoCommit) or (mBlock.Commit > ACommit) then
    begin
      Exit(False);
    end;
  end;
end;

class function TAtlasVcsSplitContent.Touches(const AFile: TAtlasVcsSplitFile; ACommit: Integer): Boolean;
var
  mBlock: TAtlasVcsSplitBlock;
begin
  Result := False;
  for mBlock in AFile.Blocks do
  begin
    if mBlock.Commit = ACommit then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasVcsSplitContent.FirstCommit(const AFile: TAtlasVcsSplitFile): Integer;
var
  mBlock: TAtlasVcsSplitBlock;
begin
  Result := TAtlasVcsSplitBlock.cNoCommit;
  for mBlock in AFile.Blocks do
  begin
    if (mBlock.Commit <> TAtlasVcsSplitBlock.cNoCommit) and ((Result = TAtlasVcsSplitBlock.cNoCommit) or
      (mBlock.Commit < Result)) then
    begin
      Result := mBlock.Commit;
    end;
  end;
end;

class function TAtlasVcsSplitContent.Stamp(const ABytes: TBytes): string;
var
  mHash: THashSHA2;
begin
  mHash := THashSHA2.Create;
  mHash.Update(ABytes);
  Result := mHash.HashAsString;
end;

class function TAtlasVcsSplitContent.StampOfFile(const AFileName: string): string;
var
  mHash: THashSHA2;
  mStream: TFileStream;
  mBuffer: TBytes;
  mCount: Integer;
begin
  mHash := THashSHA2.Create;
  mBuffer := nil;
  SetLength(mBuffer, cChunk);
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    repeat
      mCount := mStream.Read(mBuffer[0], cChunk);
      if mCount > 0 then
      begin
        mHash.Update(mBuffer, mCount);
      end;
    until mCount <= 0;
  finally
    mStream.Free;
  end;
  Result := mHash.HashAsString;
end;

class function TAtlasVcsSplitContent.StagedArguments: TArray<string>;
begin
  Result := ['diff-index', '--cached', '--raw', '-z', '--no-renames', '--no-abbrev', 'HEAD', '--'];
end;

{ EAtlasVcsSplitStopped }

constructor EAtlasVcsSplitStopped.CreateFor(AProblem: TAtlasVcsSplitProblem; const ADetails: string);
begin
  inherited Create(ADetails);
  FProblem := AProblem;
  FOutcome := TAtlasVcsOutcome.Ok;
end;

class procedure EAtlasVcsSplitStopped.Check(const AAnswer: TAtlasVcsRunResult);
var
  mError: EAtlasVcsSplitStopped;
begin
  if (AAnswer.Outcome = TAtlasVcsOutcome.Ok) and (AAnswer.ExitCode = 0) then
  begin
    Exit;
  end;
  // Hooks schreiben ihre Meldung je nach Skript auf stderr oder stdout.
  mError := EAtlasVcsSplitStopped.CreateFor(TAtlasVcsSplitProblem.Rejected,
    Trim(AAnswer.ErrorText + #10 + VcsConsoleText(AAnswer.Output)));
  mError.FOutcome := AAnswer.Outcome;
  raise mError;
end;

{ TAtlasVcsSplitRun }

function TAtlasVcsSplitRun.Undo(AError: Exception; var AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
  AResult.Commits := nil;
  AResult.Problem := TAtlasVcsSplitProblem.Rejected;
  AResult.FailedCommit := Current;
  AResult.Details := AError.Message;
  if AError is EAtlasVcsSplitStopped then
  begin
    AResult.Problem := EAtlasVcsSplitStopped(AError).Problem;
    Result := EAtlasVcsSplitStopped(AError).Outcome;
  end;
  TAtlasVcsCancellation.Block;
  try
    try
      Rollback(AResult);
    except
      on E: Exception do
      begin
        AResult.Problem := TAtlasVcsSplitProblem.NotRestored;
        AResult.Details := Trim(AResult.Details + #10 + E.Message);
        Result := TAtlasVcsOutcome.Ok;
      end;
    end;
  finally
    TAtlasVcsCancellation.Unblock;
  end;
  if AResult.Problem = TAtlasVcsSplitProblem.HeadMoved then
  begin
    // Auch nach einem Zeitlimit: Der Benutzer muss wissen, dass nichts zurückgenommen ist.
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

end.
