/// <summary>Vorauswahl von find_breaking_change: geänderte Dateien, die den Test laut Aufrufgraph erreichen.</summary>
/// <remarks>
/// Host-Rolle Core: Vorauswahl von find_breaking_change (#4003). Für jede geänderte Pascal-Datei und jedes Formular
/// ermittelt sie die betroffenen Tests (wie get_affected_tests, #1353) aus den geänderten Zeilen, auf dem weitesten
/// Weg, den die Analyse geht. Eine Datei scheidet nur aus, wenn diese Suche keinen der gesuchten Tests fand. Alles
/// andere bleibt Kandidat: gelöschte Dateien, Daten- und Projektdateien, Dateien außerhalb der Projekte und Suchen,
/// die an Zeit oder Stellenzahl endeten. Alle Dateien zusammen haben cTotalMs: Ist die Zeit verbraucht, bleiben die
/// übrigen ungeprüft Kandidaten, das kostet Läufe, aber kein Ergebnis. Liegt die Ursache trotzdem in einer
/// ausgeschiedenen Datei, merkt das der Lauf (Core.BreakingChange) am roten Ausgangsstand.</remarks>
unit Core.BreakingChange.Reach;

interface

uses
  System.SysUtils,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.AffectedTests,
  Core.BreakingChange.Blocks;

type
  /// <summary>Woraus die Vorauswahl liest.</summary>
  TBreakingChangeReachSources = record
    /// <summary>Namensauflösung, Symbolindex und Dateitexte des jetzigen Stands.</summary>
    Current: TCoreAffectedSources;
    /// <summary>Projektdateien, Testprogramme und Optionen der Analyse.</summary>
    Request: TAffectedRequest;
    /// <summary>Abbruchwunsch; nil = kein Abbruch. Eine Datei allein kann bis zum Zeitlimit der Analyse
    /// dauern.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Uhr in Millisekunden für das Zeitlimit der ganzen Vorauswahl; nil = Stoppuhr.</summary>
    Clock: TFunc<Int64>;
  end;

  /// <summary>Vorauswahl der geänderten Dateien.</summary>
  TBreakingChangeReach = class
  public const
    /// <summary>So lange dauert die Vorauswahl aller Dateien zusammen höchstens, in Millisekunden.</summary>
    cTotalMs = 60000;
  public
    /// <summary>Pfade aus AFiles (Repository ARoot, Blöcke ABlocks), die einen der Tests ATests
    /// (Unit.Fixture.Methode oder Unit.Fixture) erreichen können; nil nach einem Abbruch.</summary>
    class function Find(const ASources: TBreakingChangeReachSources; const ARoot: string;
      const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
      const ATests: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.StrUtils,
  System.Diagnostics,
  System.Math,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CustomCancellation,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests;

const
  /// <summary>Dateien, deren Weg zum Test die Analyse verfolgen kann.</summary>
  cTracedExtensions: array[0..3] of string = ('.pas', '.inc', '.dfm', '.fmx');

/// <summary>Geänderte Zeilen der Datei AFileIndex aus ihren Blöcken.</summary>
function ChangedLinesOf(const APath: string; AFileIndex: Integer; const ABlocks: TArray<TBreakingChangeBlock>):
  TChangedLines;
var
  mBlock: TBreakingChangeBlock;
  mSpan: TLineSpan;
begin
  Result := Default(TChangedLines);
  Result.Path := APath;
  for mBlock in ABlocks do
  begin
    if mBlock.FileIndex <> AFileIndex then
    begin
      Continue;
    end;
    if mBlock.NewCount = 0 then
    begin
      Result.Gaps := Result.Gaps + [mBlock.NewStart];
    end
    else
    begin
      mSpan.First := mBlock.NewStart;
      mSpan.Last := mBlock.NewStart + mBlock.NewCount - 1;
      Result.Spans := Result.Spans + [mSpan];
    end;
  end;
end;

/// <summary>Nennt AFound einen der gesuchten Tests, oder endete die Suche vorzeitig?</summary>
function MayReach(const AFound: TAffectedResult; const ATests: TArray<string>): Boolean;
var
  mTest: TAffectedTest;
begin
  if AFound.All or (AFound.Skipped <> nil) or (AFound.Limits * [TImpactLimit.Count, TImpactLimit.Time] <> []) then
  begin
    Exit(True);
  end;
  for mTest in AFound.Tests do
  begin
    if TCoreAffectedTests.IsWanted(mTest.Name, ATests) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Abbruchsignal für die Analyse aus ACancelled; sie endet dann mit EAbort.</summary>
function TokenOf(const ACancelled: TFunc<Boolean>): IJsonRpcCancellationToken;
var
  mCancelled: TFunc<Boolean>;
begin
  Result := nil;
  if not Assigned(ACancelled) then
  begin
    Exit;
  end;
  mCancelled := ACancelled;
  Result := TJsonRpcCancellations.WithReason(nil,
    function(out AClass: ExceptClass): string
    begin
      AClass := EAbort;
      Result := '';
      if mCancelled() then
      begin
        Result := 'cancelled';
      end;
    end);
end;

/// <summary>AClock oder, bei nil, eine Stoppuhr ab jetzt.</summary>
function ClockOf(const AClock: TFunc<Int64>): TFunc<Int64>;
var
  mWatch: TStopwatch;
begin
  Result := AClock;
  if Assigned(Result) then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  Result :=
    function: Int64
    begin
      Result := mWatch.ElapsedMilliseconds;
    end;
end;

/// <summary>Eingabe der Analyse für die Datei AIndex aus AFiles im Repository ARoot. Eine andere Kodierung und andere
/// Zeilenenden betreffen jede ihrer Zeilen.</summary>
function InputOf(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>; AIndex: Integer;
  const ABlocks: TArray<TBreakingChangeBlock>): TAffectedInput;
begin
  Result := Default(TAffectedInput);
  Result.FileName := TChangedFiles.FullPath(ARoot, AFiles[AIndex].Path);
  Result.HasLines := not (AFiles[AIndex].Whole or AFiles[AIndex].OwnFormat);
  if Result.HasLines then
  begin
    Result.Lines := ChangedLinesOf(AFiles[AIndex].Path, AIndex, ABlocks);
  end;
end;

/// <summary>Zeitlimit für die nächste Datei: AOwn der Analyse, aber höchstens die übrige Zeit ALeft.</summary>
function TimeoutOf(AOwn: Integer; ALeft: Int64): Integer;
begin
  Result := Integer(ALeft);
  if AOwn > 0 then
  begin
    Result := Min(AOwn, Result);
  end;
end;

{ TBreakingChangeReach }

class function TBreakingChangeReach.Find(const ASources: TBreakingChangeReachSources; const ARoot: string;
  const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const ATests: TArray<string>): TArray<string>;
var
  mRequest: TAffectedRequest;
  mToken: IJsonRpcCancellationToken;
  mClock: TFunc<Int64>;
  mEnd: Int64;
  mLeft: Int64;
  mIndex: Integer;
  mReached: Boolean;
begin
  mClock := ClockOf(ASources.Clock);
  mEnd := mClock() + cTotalMs;
  mToken := TokenOf(ASources.Cancelled);
  mRequest := ASources.Request;
  // Jeder ausgeschiedene Block spart Bauten. In großen Projekten dauert der weiteste Weg aber bis zu einer Minute je
  // Datei, deshalb das gemeinsame Zeitlimit.
  mRequest.Options.Depth := TImpactAnalysis.cMaxDepth;
  Result := nil;
  for mIndex := 0 to High(AFiles) do
  begin
    mLeft := 0;
    if (AFiles[mIndex].NewLines <> nil) and
      MatchText(ExtractFileExt(AFiles[mIndex].Path), cTracedExtensions) then
    begin
      mLeft := mEnd - mClock();
    end;
    if mLeft > 0 then
    begin
      mRequest.Options.TimeoutMs := TimeoutOf(ASources.Request.Options.TimeoutMs, mLeft);
      try
        mReached := MayReach(TAffectedTests.Determine(ASources.Current.Resolver, ASources.Current.Index,
          [InputOf(ARoot, AFiles, mIndex, ABlocks)], mRequest, ASources.Current.ReadText, mToken), ATests);
      except
        on EAbort do
        begin
          Exit(nil);
        end;
      end;
      if not mReached then
      begin
        Continue;
      end;
    end;
    Result := Result + [AFiles[mIndex].Path];
  end;
end;

end.
