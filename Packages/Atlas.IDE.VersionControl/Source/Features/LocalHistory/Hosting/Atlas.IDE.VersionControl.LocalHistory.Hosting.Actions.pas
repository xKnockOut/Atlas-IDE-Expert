/// <summary>Befehle des Fensters „Atlas-Lokaler Verlauf“ (#4005): vergleichen, Marke setzen, zurücknehmen.</summary>
/// <remarks>
/// Fragt vor einer Rücknahme nach und sagt ihr Ergebnis; ihren Ablauf führt IAtlasLocalHistoryRestoreFlow. Nur im
/// Hauptthread; ohne VCL und ohne IDE.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services;

type
  /// <summary>Befehle des Fensters. Ergebnis und Fehler stehen in IAtlasLocalHistoryReader.View.</summary>
  IAtlasLocalHistoryActions = interface
    ['{5C6B9E53-2B0D-4B7E-A1F6-9C5C3C4D7A18}']
    /// <summary>Vergleicht die Datei ARow des gewählten Stands mit jetzt.</summary>
    procedure Compare(const ARow: TAtlasLocalHistoryFileRow);
    /// <summary>Fragt nach einem Namen und setzt die Marke.</summary>
    procedure SetMark;
    /// <summary>Nimmt die Datei AFileName auf den gewählten Stand zurück; '' = alle Dateien.</summary>
    procedure Restore(const AFileName: string);
    /// <summary>Danach zählt keine Antwort mehr.</summary>
    procedure Close;
  end;

  /// <summary>Befehle über den Diensten der Shell; lebt, bis die letzte Antwort da ist.</summary>
  TAtlasLocalHistoryActions = class(TInterfacedObject, IAtlasLocalHistoryActions,
    IAtlasLocalHistoryRestoreDisplay)
  private
    FServices: TAtlasLocalHistoryWindowServices;
    FReader: IAtlasLocalHistoryReader;
    FClosed: Boolean;
    /// <summary>Steigt mit jedem Vergleich; nur der letzte öffnet sich.</summary>
    FComparison: Integer;
    { IAtlasLocalHistoryActions }
    /// <inheritdoc/>
    procedure Compare(const ARow: TAtlasLocalHistoryFileRow);
    /// <inheritdoc/>
    procedure SetMark;
    /// <inheritdoc/>
    procedure Restore(const AFileName: string);
    /// <inheritdoc/>
    procedure Close;
    /// <summary>Zeigt AThen, den Text der Datei AName zum Stand AStand, neben ANow.</summary>
    procedure ShowComparison(const AName, AStand, AThen, ANow: string);
    /// <summary>Beendet einen Befehl mit der Meldung AText.</summary>
    procedure Finish(const AText: string; AIsBad: Boolean);
    /// <summary>Meldung zum Ergebnis AOutcome; '' ohne. AIsBad: Das ist ein Fehler.</summary>
    function OutcomeText(const AOutcome: TAtlasLocalHistoryRestoreOutcome; out AIsBad: Boolean): string;
    /// <summary>Meldung zum gescheiterten Anwenden.</summary>
    function FailureText(const AOutcome: TAtlasLocalHistoryRestoreOutcome): string;
    /// <summary>Meldung zur gelungenen Rücknahme.</summary>
    function DoneText(const AOutcome: TAtlasLocalHistoryRestoreOutcome): string;
    { IAtlasLocalHistoryRestoreDisplay }
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    function Confirm(const ARestore: TAtlasLocalHistoryRestore; const AStand: string): Boolean;
    /// <inheritdoc/>
    function GoOnWithoutMark(const AError: string): Boolean;
    /// <inheritdoc/>
    function MarkText(const ATimeUtc: TDateTime): string;
    /// <inheritdoc/>
    function ActionText(const AStand: string): string;
    /// <inheritdoc/>
    procedure Ended(const AOutcome: TAtlasLocalHistoryRestoreOutcome);
  public
    /// <summary>Befehle mit den Diensten AServices; AReader zeigt ihr Ergebnis.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryWindowServices; const AReader: IAtlasLocalHistoryReader);
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

const
  /// <summary>So viele Dateien nennt eine Meldung; der Rest wird gezählt.</summary>
  cNamesShown = 3;
  /// <summary>Überschrift ausgelassener Dateien je Grund.</summary>
  cSkips: array[TAtlasLocalHistorySkip] of TAtlasLocalHistoryTextId = (TAtlasLocalHistoryTextId.SkipCreated,
    TAtlasLocalHistoryTextId.SkipUnknown, TAtlasLocalHistoryTextId.SkipUnreadable,
    TAtlasLocalHistoryTextId.SkipUnsaved, TAtlasLocalHistoryTextId.SkipEncoding,
    TAtlasLocalHistoryTextId.SkipExcluded, TAtlasLocalHistoryTextId.SkipTooLarge);
  /// <summary>Danach zeigt das Fenster einen anderen Stand der Dateien.</summary>
  cTouched = [TAtlasLocalHistoryRestoreEnd.ApplyFailed, TAtlasLocalHistoryRestoreEnd.Restored];
  /// <summary>Kein Fehler: nicht gestartet, nichts zu tun, abgebrochen oder zurückgenommen.</summary>
  cQuiet = [TAtlasLocalHistoryRestoreEnd.NotStarted, TAtlasLocalHistoryRestoreEnd.NothingToDo,
    TAtlasLocalHistoryRestoreEnd.Cancelled, TAtlasLocalHistoryRestoreEnd.Restored];
  /// <summary>Der Text nennt nur die Dateien, an denen es lag.</summary>
  cNamesFiles = [TAtlasLocalHistoryRestoreEnd.FormsOpen, TAtlasLocalHistoryRestoreEnd.ChangedMeanwhile,
    TAtlasLocalHistoryRestoreEnd.NotKept];

/// <summary>ANames mit Komma, ab cNamesShown gezählt.</summary>
function NamesText(const ANames: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(ANames, 0, cNamesShown));
  if Length(ANames) > cNamesShown then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.AndMore, [Result, Length(ANames) - cNamesShown]);
  end;
end;

/// <summary>AFirst und ASecond untereinander; leere fehlen.</summary>
function Below(const AFirst, ASecond: string): string;
begin
  Result := AFirst;
  if (AFirst <> '') and (ASecond <> '') then
  begin
    Result := Result + sLineBreak;
  end;
  Result := Result + ASecond;
end;

/// <summary>Ausgelassene Dateien, je Grund eine Zeile.</summary>
function SkippedText(const ASkipped: TArray<TAtlasLocalHistorySkipped>): string;
var
  mReason: TAtlasLocalHistorySkip;
  mSkipped: TAtlasLocalHistorySkipped;
  mNames: TArray<string>;
begin
  Result := '';
  for mReason := Low(TAtlasLocalHistorySkip) to High(TAtlasLocalHistorySkip) do
  begin
    mNames := nil;
    for mSkipped in ASkipped do
    begin
      if mSkipped.Reason = mReason then
      begin
        mNames := mNames + [mSkipped.Relative];
      end;
    end;
    if mNames <> nil then
    begin
      Result := Below(Result, TAtlasLocalHistoryTexts.Fmt(cSkips[mReason], [NamesText(mNames)]));
    end;
  end;
end;

/// <summary>Wie sich eine Rücknahme zurücknehmen lässt; '' ohne Weg.</summary>
function UndoText(AWay: TAtlasLocalHistoryUndoWay): string;
begin
  case AWay of
    TAtlasLocalHistoryUndoWay.Journal:
      Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInJournal);
    TAtlasLocalHistoryUndoWay.Editor:
      Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInEditor);
    TAtlasLocalHistoryUndoWay.History:
      Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInHistory);
  else
    Result := '';
  end;
end;

/// <summary>Hinweis der Vorschau: eine Zeile.</summary>
function PreviewHint(const ASkipped: TArray<TAtlasLocalHistorySkipped>): string;
var
  mNames: TArray<string>;
  mAt: Integer;
begin
  Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ConfirmHint);
  if ASkipped <> nil then
  begin
    mNames := nil;
    SetLength(mNames, Length(ASkipped));
    for mAt := 0 to High(ASkipped) do
    begin
      mNames[mAt] := ASkipped[mAt].Relative;
    end;
    Result := Result + ' ' + TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.Kept,
      [Length(mNames), NamesText(mNames)]);
  end;
end;

/// <summary>Text zu einem Ende AEnding aus cNamesFiles.</summary>
function FilesTextId(AEnding: TAtlasLocalHistoryRestoreEnd): TAtlasLocalHistoryTextId;
begin
  case AEnding of
    TAtlasLocalHistoryRestoreEnd.FormsOpen:
      Result := TAtlasLocalHistoryTextId.FormsOpen;
    TAtlasLocalHistoryRestoreEnd.NotKept:
      Result := TAtlasLocalHistoryTextId.RestoreNotKept;
  else
    Result := TAtlasLocalHistoryTextId.ChangedMeanwhile;
  end;
end;

{ TAtlasLocalHistoryActions }

constructor TAtlasLocalHistoryActions.Create(const AServices: TAtlasLocalHistoryWindowServices;
  const AReader: IAtlasLocalHistoryReader);
begin
  inherited Create;
  FServices := AServices;
  FReader := AReader;
end;

procedure TAtlasLocalHistoryActions.Close;
begin
  FClosed := True;
  FServices := Default(TAtlasLocalHistoryWindowServices);
  FReader := nil;
end;

procedure TAtlasLocalHistoryActions.Finish(const AText: string; AIsBad: Boolean);
begin
  FReader.SetBusy(False);
  FReader.ShowMessage(AText, AIsBad);
end;

procedure TAtlasLocalHistoryActions.Compare(const ARow: TAtlasLocalHistoryFileRow);
var
  mKeep: IInterface;
  mRow: TAtlasLocalHistoryFileRow;
  mContent: TAtlasLocalHistoryContent;
  mStand: string;
  mComparison: Integer;
begin
  if FClosed or not TAtlasLocalHistoryCells.CanCompare(ARow) then
  begin
    Exit;
  end;
  Inc(FComparison);
  mComparison := FComparison;
  mKeep := Self;
  mRow := ARow;
  mContent := Default(TAtlasLocalHistoryContent);
  mStand := TAtlasLocalHistoryCells.Stand(FReader.View.Entry.TimeUtc, FReader.View.NowUtc);
  FServices.Access.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      // Ohne Version gab es die Datei zum Stand nicht: Der Vergleich beginnt leer.
      if mRow.Known and not mRow.Version.Deleted then
      begin
        mContent := AHistory.ReadContent(mRow.FileName, mRow.Version);
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and not FClosed and (mComparison = FComparison) then
      begin
        if mContent.Error <> '' then
        begin
          FReader.ShowMessage(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.CompareNotRead,
            [mRow.Relative, mContent.Error]), True);
        end
        else
        begin
          ShowComparison(mRow.Relative, mStand, mContent.Decoded.Text, FServices.CurrentText(mRow.FileName));
        end;
      end;
    end);
end;

procedure TAtlasLocalHistoryActions.ShowComparison(const AName, AStand, AThen, ANow: string);
begin
  if TTextLines.NormalizeLineBreaks(AThen, #10) = TTextLines.NormalizeLineBreaks(ANow, #10) then
  begin
    FReader.ShowMessage(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.CompareSame, [AName, AStand]), False);
  end
  else
  begin
    FReader.ShowMessage('', False);
    FServices.Compare(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.CompareTitle, [AName, AStand]), AThen,
      ANow);
  end;
end;

procedure TAtlasLocalHistoryActions.SetMark;
var
  mKeep: IInterface;
  mSet: TFunc<TProc<string, TAtlasLocalHistoryOutcome>, Boolean>;
begin
  if FClosed or not TAtlasLocalHistoryCells.CanMark(FReader.View) then
  begin
    Exit;
  end;
  mKeep := Self;
  // Eigene Referenz: Während der Frage kann Close die Dienste loslassen.
  mSet := FServices.SetOwnMark;
  if mSet(
    procedure(AName: string; AOutcome: TAtlasLocalHistoryOutcome)
    var
      mText: string;
    begin
      if (mKeep <> nil) and not FClosed then
      begin
        mText := '';
        if AOutcome.Error <> '' then
        begin
          mText := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.MarkFailed, [AOutcome.Error]);
        end;
        Finish(mText, True);
      end;
    end) and not FClosed then
  begin
    FReader.SetBusy(True);
  end;
end;

procedure TAtlasLocalHistoryActions.Restore(const AFileName: string);
var
  mRequest: TAtlasLocalHistoryRestoreRequest;
  mStand: string;
begin
  if FClosed or not TAtlasLocalHistoryCells.CanRestoreAll(FReader.View) then
  begin
    Exit;
  end;
  mRequest.EntryId := FReader.View.Selected;
  mRequest.FileName := AFileName;
  mRequest.Buffers := FServices.Buffers(FReader.View.Root, False);
  mStand := TAtlasLocalHistoryCells.Stand(FReader.View.Entry.TimeUtc, FReader.View.NowUtc);
  // Der Stand bleibt gewählt, auch wenn die Marke dazukommt.
  FReader.Select(mRequest.EntryId);
  FReader.SetBusy(True);
  FReader.ShowMessage(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.Preparing), False);
  FServices.Restore.Start(mRequest, FReader.View.Root, mStand, Self);
end;

function TAtlasLocalHistoryActions.IsOpen: Boolean;
begin
  Result := not FClosed;
end;

function TAtlasLocalHistoryActions.Confirm(const ARestore: TAtlasLocalHistoryRestore; const AStand: string): Boolean;
begin
  Result := FServices.Confirm(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.ConfirmTitle, [AStand]),
    PreviewHint(ARestore.Skipped), TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ConfirmApply),
    ARestore.Edit);
end;

function TAtlasLocalHistoryActions.GoOnWithoutMark(const AError: string): Boolean;
begin
  Result := FServices.Ask(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.AskWithoutMark, [AError]));
end;

function TAtlasLocalHistoryActions.MarkText(const ATimeUtc: TDateTime): string;
begin
  Result := TAtlasLocalHistoryCells.LastingStand(ATimeUtc);
end;

function TAtlasLocalHistoryActions.ActionText(const AStand: string): string;
begin
  Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoreAction, [AStand]);
end;

procedure TAtlasLocalHistoryActions.Ended(const AOutcome: TAtlasLocalHistoryRestoreOutcome);
var
  mText: string;
  mIsBad: Boolean;
begin
  mText := OutcomeText(AOutcome, mIsBad);
  Finish(mText, mIsBad);
  if AOutcome.Ending in cTouched then
  begin
    FReader.Refresh;
  end;
end;

function TAtlasLocalHistoryActions.OutcomeText(const AOutcome: TAtlasLocalHistoryRestoreOutcome;
  out AIsBad: Boolean): string;
begin
  AIsBad := not (AOutcome.Ending in cQuiet);
  if AOutcome.Ending in cNamesFiles then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(FilesTextId(AOutcome.Ending), [NamesText(AOutcome.Files)]);
    Exit;
  end;
  case AOutcome.Ending of
    TAtlasLocalHistoryRestoreEnd.NothingToDo:
      Result := Below(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.NothingToRestore, [AOutcome.Stand]),
        SkippedText(AOutcome.Restore.Skipped));
    TAtlasLocalHistoryRestoreEnd.Cancelled:
      Result := SkippedText(AOutcome.Restore.Skipped);
    TAtlasLocalHistoryRestoreEnd.Restored:
      Result := DoneText(AOutcome);
    TAtlasLocalHistoryRestoreEnd.PlanFailed:
      Result := AOutcome.Error;
    TAtlasLocalHistoryRestoreEnd.EntryGone:
      Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.EntryGone);
    TAtlasLocalHistoryRestoreEnd.MarkFailed:
      Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.MarkFailed, [AOutcome.Error]);
    TAtlasLocalHistoryRestoreEnd.ApplyFailed:
      Result := FailureText(AOutcome);
  else
    Result := '';
  end;
end;

function TAtlasLocalHistoryActions.FailureText(const AOutcome: TAtlasLocalHistoryRestoreOutcome): string;
begin
  if AOutcome.Count = 0 then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.NotApplied, [AOutcome.Error]);
  end
  else
  begin
    Result := Below(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.PartlyApplied,
      [AOutcome.Count, Length(AOutcome.Files), AOutcome.Error]), UndoText(AOutcome.Undo));
  end;
end;

function TAtlasLocalHistoryActions.DoneText(const AOutcome: TAtlasLocalHistoryRestoreOutcome): string;
begin
  Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoredFiles,
    [Length(AOutcome.Files), AOutcome.Stand]);
  if Length(AOutcome.Files) = 1 then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoredFile, [AOutcome.Files[0], AOutcome.Stand]);
  end;
  Result := Below((Result + ' ' + UndoText(AOutcome.Undo)).Trim, SkippedText(AOutcome.Restore.Skipped));
end;

end.
