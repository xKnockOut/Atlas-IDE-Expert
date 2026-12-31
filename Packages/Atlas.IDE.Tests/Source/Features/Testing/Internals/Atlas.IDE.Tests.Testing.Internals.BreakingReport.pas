/// <summary>Meldungen, Statusfeld und Fensterinhalt der Suche nach dem verursachenden Commit bzw. der verursachenden
/// Änderung.</summary>
/// <remarks>
/// Bereitet Fortschritt und Ergebnis der Suchen (#3932, #4003) für Meldungen, Statusfeld und Fenster auf, ohne IDE:
/// - Statusfeld „Schritt 3 von etwa 5 · 4 min“.
/// - Fenster: Aussage des Servers, dazu die geänderten Routinen; Liste der gebauten Stände (Verursacher ausgewählt)
///   bzw. der verursachenden Blöcke; Zahlen; Knöpfe, die der Ausgang erlaubt.
/// - Unterschiede der verursachenden Blöcke für den Vergleich.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingReport;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

type
  /// <summary>Texte und Zeilen zu Fortschritt und Ergebnis.</summary>
  TAtlasBreakingReport = class
  public const
    /// <summary>So viele geänderte Routinen nennt die Aussage höchstens.</summary>
    cSummarySymbols = 5;
    /// <summary>Längste Zeile eines Blocks und eines Grunds in der Liste.</summary>
    cMaxLine = 80;
    /// <summary>So viele Blöcke nennt die Meldungsansicht höchstens.</summary>
    cMaxBlockLines = 20;
  private
    /// <summary>Zeilen der gebauten Stände.</summary>
    class function StepRows(const AResult: TAtlasBreakingResult): TArray<TAtlasBreakingRow>; static;
    /// <summary>Zeilen der verursachenden Blöcke.</summary>
    class function BlockRows(const ABlocks: TArray<TAtlasBreakingBlock>): TArray<TAtlasBreakingRow>; static;
    /// <summary>Knöpfe, die AResult erlaubt.</summary>
    class function ActionsOf(const AResult: TAtlasBreakingResult): TArray<TAtlasBreakingAction>; static;
  public
    /// <summary>Titel des Fensters zu AKind.</summary>
    class function Title(AKind: TAtlasBreakingKind): string; static;
    /// <summary>ASeconds als „45 s“, ab einer Minute gerundet als „7 min“ (wie der Server).</summary>
    class function TimeText(ASeconds: Integer): string; static;
    /// <summary>Statusfeld nach ASeconds: Lauf ADone von etwa ATotal; ADone 0 = noch keiner.</summary>
    class function StatusText(ADone, ATotal, ASeconds: Integer): string; static;
    /// <summary>Fenster zum Ergebnis AResult.</summary>
    class function Info(const AResult: TAtlasBreakingResult): TAtlasBreakingInfo; static;
    /// <summary>Fenster zu einem Fehler AText des Werkzeugs; AChooseGood mit „Guten Stand wählen …“ (kein Tag
    /// gefunden, unbekannter Stand).</summary>
    class function Refused(AKind: TAtlasBreakingKind; const AText: string; AChooseGood: Boolean):
      TAtlasBreakingInfo; static;
    /// <summary>Blöcke von AResult mit Stelle und Änderung für die Meldungsansicht, höchstens cMaxBlockLines; das
    /// Fenster ist nach dem Schließen weg.</summary>
    class function BlockLines(const AResult: TAtlasBreakingResult): TArray<string>; static;
    /// <summary>Unterschiede der Blöcke ABlocks: je Datei ein Kopf, je Block „@@“, alte Zeilen mit -, neue mit +.
    /// </summary>
    class function BlockDiff(const ABlocks: TArray<TAtlasBreakingBlock>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Internals.BreakingTexts;

const
  cSecondsPerMinute = 60;
  /// <summary>Ergebnis eines Laufs als Text.</summary>
  cOutcomes: array[TAtlasBreakingOutcome] of TAtlasBreakingTextId = (TAtlasBreakingTextId.Green,
    TAtlasBreakingTextId.Red, TAtlasBreakingTextId.Unresolved);

/// <summary>Text AId.</summary>
function T(AId: TAtlasBreakingTextId): string;
begin
  Result := TAtlasBreakingStrings.Text(AId);
end;

/// <summary>Knopf AId, der AChoice wählt.</summary>
function ActionOf(AId: TAtlasBreakingTextId; AChoice: TAtlasBreakingChoice): TAtlasBreakingAction;
begin
  Result.Caption := T(AId);
  Result.Choice := AChoice;
end;

/// <summary>Hängt den Satz ASentence an ATarget an. Der Satz des Servers endet auf „:“, wenn in seinem Text die Blöcke
/// folgen; hier stehen sie in der Liste.</summary>
procedure AddSentence(var ATarget: string; const ASentence: string);
begin
  ATarget := ATarget.TrimRight([':']);
  if not ATarget.EndsWith('.') then
  begin
    ATarget := ATarget + '.';
  end;
  ATarget := ATarget + ' ' + ASentence;
end;

/// <summary>Namen der Routinen ASymbols, höchstens cSummarySymbols.</summary>
function SymbolNames(const ASymbols: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(ASymbols, 0, TAtlasBreakingReport.cSummarySymbols));
  if Length(ASymbols) > TAtlasBreakingReport.cSummarySymbols then
  begin
    Result := Result + ', …';
  end;
end;

/// <summary>Ist die Suche vorzeitig zu Ende und die Ursache auf Blöcke eingegrenzt?</summary>
function IsNarrowed(const AResult: TAtlasBreakingResult): Boolean;
begin
  Result := (AResult.Blocks <> nil) and (AResult.Status <> TAtlasBreakingStatus.Found);
end;

/// <summary>Ist einer der Blöcke ABlocks das Format einer Datei?</summary>
function HasFormat(const ABlocks: TArray<TAtlasBreakingBlock>): Boolean;
var
  mBlock: TAtlasBreakingBlock;
begin
  Result := False;
  for mBlock in ABlocks do
  begin
    Result := Result or mBlock.IsFormat;
  end;
end;

/// <summary>Hat einer der Blöcke ABlocks nur als ganze Datei gezählt, mit AContent wegen ihres Inhalts, nicht nur wegen
/// ihres Formats?</summary>
function HasWholeFile(const ABlocks: TArray<TAtlasBreakingBlock>; AContent: Boolean): Boolean;
var
  mBlock: TAtlasBreakingBlock;
begin
  Result := False;
  for mBlock in ABlocks do
  begin
    Result := Result or (mBlock.WholeFile and not (AContent and mBlock.IsFormat));
  end;
end;

/// <summary>Aussage zu AResult: Satz des Servers, Abzweig, geänderte Routinen oder warum sie fehlen, Eingrenzung und
/// warum „zurücknehmen“ fehlt.</summary>
function SummaryOf(const AResult: TAtlasBreakingResult): string;
begin
  Result := AResult.Message;
  if AResult.Fork <> '' then
  begin
    AddSentence(Result, TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Fork,
      [TAtlasBreakingCommit.Shortened(AResult.Good), TAtlasBreakingCommit.Shortened(AResult.Bad),
      TAtlasBreakingCommit.Shortened(AResult.Fork)]));
  end;
  if AResult.Symbols <> nil then
  begin
    AddSentence(Result, TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Symbols, [SymbolNames(AResult.Symbols)]));
  end;
  if AResult.SymbolsError <> '' then
  begin
    AddSentence(Result, TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.SymbolsError, [AResult.SymbolsError]));
  end;
  if IsNarrowed(AResult) then
  begin
    AddSentence(Result, TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Narrowed, [AResult.CauseBlocks,
      AResult.Total]));
    Exit;
  end;
  if HasWholeFile(AResult.Blocks, True) then
  begin
    AddSentence(Result, T(TAtlasBreakingTextId.WholeFilesStay));
  end;
  if HasFormat(AResult.Blocks) then
  begin
    AddSentence(Result, T(TAtlasBreakingTextId.FormatStays));
  end;
end;

/// <summary>Zeile der Meldung für AOutcome mit dem Grund ADetail.</summary>
function OutcomeText(AOutcome: TAtlasBreakingOutcome; const ADetail: string): string;
begin
  Result := T(cOutcomes[AOutcome]);
  if ADetail <> '' then
  begin
    Result := Result + ' – ' + TTextLines.ShortLine(ADetail, TAtlasBreakingReport.cMaxLine);
  end;
end;

/// <summary>Erste nicht leere Zeile aus ALines; '' ohne.</summary>
function FirstLine(const ALines: TArray<string>): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in ALines do
  begin
    if mLine.Trim <> '' then
    begin
      Exit(mLine);
    end;
  end;
end;

/// <summary>Was mit der ganzen Datei von ABlock geschah; beim Format beide Stände.</summary>
function WholeFileText(const ABlock: TAtlasBreakingBlock): string;
begin
  if ABlock.IsFormat then
  begin
    Result := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.FileFormat, [ABlock.OldFormat, ABlock.NewFormat]);
  end
  else if (ABlock.OldLines = nil) and (ABlock.NewLines <> nil) then
  begin
    Result := T(TAtlasBreakingTextId.NewFile);
  end
  else if (ABlock.NewLines = nil) and (ABlock.OldLines <> nil) then
  begin
    Result := T(TAtlasBreakingTextId.DeletedFile);
  end
  else
  begin
    Result := T(TAtlasBreakingTextId.WholeFile);
  end;
end;

/// <summary>Inhalt des Blocks ABlock in einer Zeile: die neue Zeile mit +, ohne neue die alte mit -.</summary>
function BlockText(const ABlock: TAtlasBreakingBlock): string;
begin
  if ABlock.WholeFile then
  begin
    Result := WholeFileText(ABlock);
  end
  else if FirstLine(ABlock.NewLines) <> '' then
  begin
    Result := '+ ' + TTextLines.ShortLine(FirstLine(ABlock.NewLines), TAtlasBreakingReport.cMaxLine);
  end
  else
  begin
    Result := '- ' + TTextLines.ShortLine(FirstLine(ABlock.OldLines), TAtlasBreakingReport.cMaxLine);
  end;
end;

/// <summary>Stelle des Blocks ABlock.</summary>
function PlaceOf(const ABlock: TAtlasBreakingBlock): string;
begin
  Result := Format('%s:%d', [ABlock.FileName, ABlock.Line]);
end;

{ TAtlasBreakingReport }

class function TAtlasBreakingReport.Title(AKind: TAtlasBreakingKind): string;
const
  cTitles: array[TAtlasBreakingKind] of TAtlasBreakingTextId = (TAtlasBreakingTextId.TitleCommit,
    TAtlasBreakingTextId.TitleChange);
begin
  Result := T(cTitles[AKind]);
end;

class function TAtlasBreakingReport.TimeText(ASeconds: Integer): string;
begin
  if ASeconds < cSecondsPerMinute then
  begin
    Result := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Seconds, [ASeconds]);
  end
  else
  begin
    Result := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Minutes,
      [(ASeconds + cSecondsPerMinute div 2) div cSecondsPerMinute]);
  end;
end;

class function TAtlasBreakingReport.StatusText(ADone, ATotal, ASeconds: Integer): string;
begin
  if ADone = 0 then
  begin
    Result := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StatusPreparing, [TimeText(ASeconds)]);
  end
  else
  begin
    Result := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StatusStep, [ADone, ATotal, TimeText(ASeconds)]);
  end;
end;

class function TAtlasBreakingReport.StepRows(const AResult: TAtlasBreakingResult): TArray<TAtlasBreakingRow>;
var
  mIndex: Integer;
  mStep: TAtlasBreakingStep;
  mRow: TAtlasBreakingRow;
begin
  Result := nil;
  SetLength(Result, Length(AResult.Steps));
  for mIndex := 0 to High(AResult.Steps) do
  begin
    mStep := AResult.Steps[mIndex];
    mRow := Default(TAtlasBreakingRow);
    mRow.Step := IntToStr(mIndex + 1);
    if AResult.Kind = TAtlasBreakingKind.Commit then
    begin
      mRow.Subject := Trim(mStep.Commit.ShortId + ' ' + mStep.Commit.Title);
      mRow.Selected := (AResult.Status = TAtlasBreakingStatus.Found) and (mStep.Commit.Id = AResult.Culprit.Id);
    end
    else
    begin
      mRow.Subject := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.Reverted, [mStep.Reverted, AResult.Total]);
    end;
    mRow.Outcome := OutcomeText(mStep.Outcome, mStep.Detail);
    mRow.Failed := mStep.Outcome = TAtlasBreakingOutcome.Red;
    Result[mIndex] := mRow;
  end;
end;

class function TAtlasBreakingReport.BlockRows(const ABlocks: TArray<TAtlasBreakingBlock>):
  TArray<TAtlasBreakingRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    Result[mIndex].Step := IntToStr(mIndex + 1);
    Result[mIndex].Subject := PlaceOf(ABlocks[mIndex]);
    Result[mIndex].Outcome := BlockText(ABlocks[mIndex]);
    Result[mIndex].Failed := False;
    Result[mIndex].Selected := mIndex = 0;
  end;
end;

class function TAtlasBreakingReport.ActionsOf(const AResult: TAtlasBreakingResult): TArray<TAtlasBreakingAction>;
var
  mRevert: TAtlasBreakingTextId;
begin
  Result := nil;
  if AResult.Status = TAtlasBreakingStatus.GoodUnusable then
  begin
    Result := [ActionOf(TAtlasBreakingTextId.ChooseGood, TAtlasBreakingChoice.ChooseGood)];
    Exit;
  end;
  if AResult.Kind = TAtlasBreakingKind.Commit then
  begin
    if AResult.Status = TAtlasBreakingStatus.Found then
    begin
      Result := [ActionOf(TAtlasBreakingTextId.OpenCommit, TAtlasBreakingChoice.Open),
        ActionOf(TAtlasBreakingTextId.CompareCommit, TAtlasBreakingChoice.Compare)];
    end;
    Exit;
  end;
  if AResult.Blocks = nil then
  begin
    Exit;
  end;
  Result := [ActionOf(TAtlasBreakingTextId.CompareChange, TAtlasBreakingChoice.Compare)];
  // Vor dem Ende der Suche steht nicht fest, welcher der Blöcke die Ursache ist.
  if not IsNarrowed(AResult) and not HasWholeFile(AResult.Blocks, False) then
  begin
    mRevert := TAtlasBreakingTextId.RevertBlock;
    if Length(AResult.Blocks) > 1 then
    begin
      mRevert := TAtlasBreakingTextId.RevertBlocks;
    end;
    Result := Result + [ActionOf(mRevert, TAtlasBreakingChoice.Revert)];
  end;
end;

class function TAtlasBreakingReport.Info(const AResult: TAtlasBreakingResult): TAtlasBreakingInfo;
begin
  Result := Default(TAtlasBreakingInfo);
  Result.Title := Title(AResult.Kind);
  Result.Summary := SummaryOf(AResult);
  Result.IsError := not (AResult.Status in [TAtlasBreakingStatus.Found, TAtlasBreakingStatus.NoCandidates]);
  Result.Actions := ActionsOf(AResult);
  if AResult.Blocks <> nil then
  begin
    Result.Columns := [T(TAtlasBreakingTextId.ColumnStep), T(TAtlasBreakingTextId.ColumnPlace),
      T(TAtlasBreakingTextId.ColumnLines)];
    Result.Rows := BlockRows(AResult.Blocks);
  end
  else
  begin
    Result.Columns := [T(TAtlasBreakingTextId.ColumnStep), T(TAtlasBreakingTextId.ColumnCommit),
      T(TAtlasBreakingTextId.ColumnOutcome)];
    if AResult.Kind = TAtlasBreakingKind.Change then
    begin
      Result.Columns[1] := T(TAtlasBreakingTextId.ColumnReverted);
    end;
    Result.Rows := StepRows(AResult);
  end;
  if AResult.Steps = nil then
  begin
    Exit;
  end;
  if AResult.Kind = TAtlasBreakingKind.Commit then
  begin
    Result.Stats := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StatsCommit, [Length(AResult.Steps),
      AResult.Total, TimeText(AResult.Seconds)]);
  end
  else
  begin
    Result.Stats := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StatsChange, [Length(AResult.Steps),
      TimeText(AResult.Seconds)]);
  end;
end;

class function TAtlasBreakingReport.Refused(AKind: TAtlasBreakingKind; const AText: string; AChooseGood: Boolean):
  TAtlasBreakingInfo;
begin
  Result := Default(TAtlasBreakingInfo);
  Result.Title := Title(AKind);
  Result.Summary := AText.Trim;
  Result.IsError := True;
  if AChooseGood then
  begin
    Result.Actions := [ActionOf(TAtlasBreakingTextId.ChooseGood, TAtlasBreakingChoice.ChooseGood)];
  end;
end;

class function TAtlasBreakingReport.BlockLines(const AResult: TAtlasBreakingResult): TArray<string>;
var
  mIndex, mCount: Integer;
begin
  mCount := Min(Length(AResult.Blocks), cMaxBlockLines);
  Result := nil;
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    Result[mIndex] := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.BlockLine, [PlaceOf(AResult.Blocks[mIndex]),
      BlockText(AResult.Blocks[mIndex])]);
  end;
  if Length(AResult.Blocks) > mCount then
  begin
    Result := Result + [TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.BlocksMore,
      [Integer(Length(AResult.Blocks) - mCount)])];
  end;
end;

/// <summary>ALines mit APrefix davor.</summary>
function Prefixed(const APrefix: string; const ALines: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := APrefix + ALines[mIndex];
  end;
end;

class function TAtlasBreakingReport.BlockDiff(const ABlocks: TArray<TAtlasBreakingBlock>): TArray<string>;
var
  mBlock: TAtlasBreakingBlock;
  mFileName: string;
begin
  Result := nil;
  mFileName := '';
  for mBlock in ABlocks do
  begin
    if not TPathKeys.Same(mBlock.FileName, mFileName) then
    begin
      mFileName := mBlock.FileName;
      Result := Result + ['--- ' + mFileName, '+++ ' + mFileName];
    end;
    // Daten ohne lesbaren Text haben höchstens eine leere Zeile.
    if mBlock.WholeFile and (string.Join('', mBlock.OldLines + mBlock.NewLines) = '') then
    begin
      Result := Result + [WholeFileText(mBlock)];
      Continue;
    end;
    // Die alte Zeilennummer kennt nur der Server; der Kopf nennt beide Male die jetzige Stelle.
    Result := Result + [TTextDiff.HunkHeader(mBlock.Line - 1, Length(mBlock.OldLines), mBlock.Line - 1,
      Length(mBlock.NewLines))] + Prefixed('-', mBlock.OldLines) + Prefixed('+', mBlock.NewLines);
  end;
end;

end.
