/// <summary>Befehle des Fensters „Atlas-Lokaler Verlauf“ (#4005): vergleichen, Marke setzen, zurücknehmen.</summary>
/// <remarks>
/// Eine Rücknahme läuft in diesen Schritten:
/// 1. Im Hintergrund planen (IAtlasLocalHistoryPlan.Restore).
/// 2. Im Designer offene Formulare melden: Dort ändert Atlas keinen Text.
/// 3. Vorschau mit den Dateien, die bleiben, wie sie sind.
/// 4. Marke „vor Rücknahme“ setzen und ihr Ergebnis abwarten; scheitert sie, entscheidet der Benutzer.
/// 5. Prüfen, ob sich eine der Dateien seit dem Planen geändert hat; dann bleibt alles, wie es ist.
/// 6. Anwenden, ohne dass daraus eine Marke „vor Atlas-Umbau“ entsteht. Bricht das mittendrin ab, nennt die Meldung,
///    wie viele Dateien schon auf dem Stand sind und wie sie zurückgehen.
/// Dazwischen kann der Benutzer den Ordner wechseln oder das Modul entladen: Jeder Schritt prüft das vorher.
/// Nur im Hauptthread; ohne VCL und ohne IDE.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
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
  TAtlasLocalHistoryActions = class(TInterfacedObject, IAtlasLocalHistoryActions)
  private type
    /// <summary>Eine laufende Rücknahme.</summary>
    TRun = record
      /// <summary>Ordner, in dem sie begann.</summary>
      Root: string;
      /// <summary>Der Stand, wie ihn Meldungen nennen.</summary>
      Stand: string;
      /// <summary>Die geplanten Änderungen.</summary>
      Restore: TAtlasLocalHistoryRestore;
      /// <summary>Die Marke „vor Rücknahme“ ist gesetzt.</summary>
      Marked: Boolean;
    end;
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
    /// <summary>Gilt eine Rücknahme im Ordner ARoot noch?</summary>
    function Stays(const ARoot: string): Boolean;
    /// <summary>Beendet einen Befehl mit der Meldung AText.</summary>
    procedure Finish(const AText: string; AIsBad: Boolean);
    /// <summary>Der Plan ist da (AError: warum nicht): Vorschau, danach die Marke.</summary>
    procedure Planned(const ARun: TRun; const AError: string);
    /// <summary>Warum es nichts anzuwenden gibt; '' = es gibt etwas. AIsBad: Das ist ein Fehler.</summary>
    function Obstacle(const ARun: TRun; out AIsBad: Boolean): string;
    /// <summary>Setzt die Marke „vor Rücknahme“ und wendet nach ihrem Ergebnis an.</summary>
    procedure MarkAndApply(const ARun: TRun);
    /// <summary>Dateien, die jetzt einen anderen Text haben als beim Planen.</summary>
    function Changed(const ARun: TRun): TArray<string>;
    /// <summary>Wendet an, wenn sich seit dem Planen nichts geändert hat, und meldet das Ergebnis.</summary>
    procedure Apply(const ARun: TRun);
    /// <summary>Reicht die Änderungen an den Editor; auch nach einer Ausnahme stehen Fehler und Zahl der geänderten
    /// Dateien im Ergebnis.</summary>
    function Applied(const ARun: TRun): TAtlasWorkspaceEditResult;
    /// <summary>Meldung zum gescheiterten Anwenden AResult.</summary>
    function FailureText(const ARun: TRun; const AResult: TAtlasWorkspaceEditResult): string;
    /// <summary>Meldung zur gelungenen Rücknahme.</summary>
    function DoneText(const ARun: TRun): string;
    /// <summary>Betroffene Dateien, die ACondition erfüllen.</summary>
    function FilesWhere(const ARun: TRun; const ACondition: TPredicate<TAtlasLocalHistoryBase>): TArray<string>;
    /// <summary>Wie sich die Rücknahme ARun zurücknehmen lässt, wenn sie ACount Dateien geändert hat; '' ohne Weg.
    /// </summary>
    function UndoText(const ARun: TRun; ACount: Integer): string;
  public
    /// <summary>Befehle mit den Diensten AServices; AReader zeigt ihr Ergebnis.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryWindowServices; const AReader: IAtlasLocalHistoryReader);
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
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
  mKeep: IInterface;
  mPlan: IAtlasLocalHistoryPlan;
  mRequest: TAtlasLocalHistoryRestoreRequest;
  mRun: TRun;
  mError: string;
begin
  if FClosed or not TAtlasLocalHistoryCells.CanRestoreAll(FReader.View) then
  begin
    Exit;
  end;
  mRequest.EntryId := FReader.View.Selected;
  mRequest.FileName := AFileName;
  mRequest.Buffers := FServices.Buffers(FReader.View.Root, False);
  mRun := Default(TRun);
  mRun.Root := FReader.View.Root;
  mRun.Stand := TAtlasLocalHistoryCells.Stand(FReader.View.Entry.TimeUtc, FReader.View.NowUtc);
  mPlan := FServices.Plan;
  mKeep := Self;
  mError := '';
  // Der Stand bleibt gewählt, auch wenn die Marke dazukommt.
  FReader.Select(mRequest.EntryId);
  FReader.SetBusy(True);
  FReader.ShowMessage(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.Preparing), False);
  if not FServices.Access.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      try
        mRun.Restore := mPlan.Restore(AHistory, mRequest);
      except
        on E: Exception do
        begin
          mError := E.Message;
        end;
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and not FClosed then
      begin
        Planned(mRun, mError);
      end;
    end) then
  begin
    Finish('', False);
  end;
end;

function TAtlasLocalHistoryActions.Stays(const ARoot: string): Boolean;
begin
  Result := not FClosed and (FServices.Access.Availability = TAtlasLocalHistoryAvailability.Ready) and
    (FServices.Access.Root = ARoot);
end;

function TAtlasLocalHistoryActions.FilesWhere(const ARun: TRun;
  const ACondition: TPredicate<TAtlasLocalHistoryBase>): TArray<string>;
var
  mBase: TAtlasLocalHistoryBase;
begin
  Result := nil;
  for mBase in ARun.Restore.Bases do
  begin
    if ACondition(mBase) then
    begin
      Result := Result + [TTextNames.RelativeTo(ARun.Root, mBase.FileName)];
    end;
  end;
end;

function TAtlasLocalHistoryActions.Obstacle(const ARun: TRun; out AIsBad: Boolean): string;
var
  mForms: TArray<string>;
begin
  Result := '';
  mForms := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := FServices.InDesigner(ABase.FileName);
    end);
  AIsBad := (ARun.Restore.Entry.Id = 0) or (mForms <> nil);
  if ARun.Restore.Entry.Id = 0 then
  begin
    Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.EntryGone);
  end
  else if ARun.Restore.Bases = nil then
  begin
    Result := Below(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.NothingToRestore, [ARun.Stand]),
      SkippedText(ARun.Restore.Skipped));
  end
  else if mForms <> nil then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.FormsOpen, [NamesText(mForms)]);
  end;
end;

procedure TAtlasLocalHistoryActions.Planned(const ARun: TRun; const AError: string);
var
  mObstacle: string;
  mIsBad, mConfirmed: Boolean;
begin
  mIsBad := True;
  mObstacle := AError;
  if mObstacle = '' then
  begin
    mObstacle := Obstacle(ARun, mIsBad);
  end;
  if mObstacle <> '' then
  begin
    Finish(mObstacle, mIsBad);
    Exit;
  end;
  mConfirmed := FServices.Confirm(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.ConfirmTitle, [ARun.Stand]),
    PreviewHint(ARun.Restore.Skipped), TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ConfirmApply),
    ARun.Restore.Edit);
  // Nach einem Wechsel des Ordners hat der Leser schon neu begonnen.
  if Stays(ARun.Root) then
  begin
    if mConfirmed then
    begin
      MarkAndApply(ARun);
    end
    else
    begin
      Finish(SkippedText(ARun.Restore.Skipped), False);
    end;
  end;
end;

procedure TAtlasLocalHistoryActions.MarkAndApply(const ARun: TRun);
var
  mKeep: IInterface;
  mRun: TRun;
  mMark: TAtlasLocalHistoryMark;
begin
  mKeep := Self;
  mRun := ARun;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.BeforeRestore;
  mMark.Text := TAtlasLocalHistoryCells.LastingStand(ARun.Restore.Entry.TimeUtc);
  if not FServices.Access.SetMark(mMark,
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    var
      mGoOn: Boolean;
    begin
      if (mKeep <> nil) and not FClosed then
      begin
        mRun.Marked := AOutcome.Error = '';
        mGoOn := mRun.Marked or FServices.Ask(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.AskWithoutMark,
          [AOutcome.Error]));
        if Stays(mRun.Root) then
        begin
          if mGoOn then
          begin
            Apply(mRun);
          end
          else
          begin
            Finish(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.MarkFailed, [AOutcome.Error]), True);
          end;
        end;
      end;
    end) then
  begin
    Finish('', False);
  end;
end;

function TAtlasLocalHistoryActions.Changed(const ARun: TRun): TArray<string>;
begin
  Result := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := FServices.CurrentText(ABase.FileName) <> ABase.Text;
    end);
end;

function TAtlasLocalHistoryActions.Applied(const ARun: TRun): TAtlasWorkspaceEditResult;
var
  mRun: TRun;
  mPolicy: TAtlasUnopenedPolicy;
  mResult: TAtlasWorkspaceEditResult;
begin
  mRun := ARun;
  mPolicy := FServices.Plan.Policy(ARun.Restore, FServices.Unopened(), FServices.Journal());
  mResult := Default(TAtlasWorkspaceEditResult);
  FServices.Access.WithoutEditMark(
    procedure
    begin
      try
        mResult := FServices.Apply(mRun.Restore.Edit, mPolicy,
          TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoreAction, [mRun.Stand]));
      except
        on E: Exception do
        begin
          // Ohne Meldung blieben die Befehle gesperrt; wie weit es kam, zeigen die Texte.
          mResult.Error := E.Message;
          mResult.Files := Length(Changed(mRun));
        end;
      end;
    end);
  Result := mResult;
end;

function TAtlasLocalHistoryActions.FailureText(const ARun: TRun; const AResult: TAtlasWorkspaceEditResult): string;
begin
  if AResult.Files = 0 then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.NotApplied, [AResult.Error]);
  end
  else
  begin
    Result := Below(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.PartlyApplied,
      [AResult.Files, Length(ARun.Restore.Bases), AResult.Error]), UndoText(ARun, AResult.Files));
  end;
end;

function TAtlasLocalHistoryActions.DoneText(const ARun: TRun): string;
var
  mCount: Integer;
begin
  mCount := Length(ARun.Restore.Bases);
  Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoredFiles, [mCount, ARun.Stand]);
  if mCount = 1 then
  begin
    Result := TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.RestoredFile,
      [TTextNames.RelativeTo(ARun.Root, ARun.Restore.Bases[0].FileName), ARun.Stand]);
  end;
  Result := Below((Result + ' ' + UndoText(ARun, mCount)).Trim, SkippedText(ARun.Restore.Skipped));
end;

procedure TAtlasLocalHistoryActions.Apply(const ARun: TRun);
var
  mChanged: TArray<string>;
  mResult: TAtlasWorkspaceEditResult;
begin
  mChanged := Changed(ARun);
  if mChanged <> nil then
  begin
    Finish(TAtlasLocalHistoryTexts.Fmt(TAtlasLocalHistoryTextId.ChangedMeanwhile, [NamesText(mChanged)]), True);
    Exit;
  end;
  mResult := Applied(ARun);
  if mResult.Error = '' then
  begin
    Finish(DoneText(ARun), False);
  end
  else
  begin
    Finish(FailureText(ARun, mResult), True);
  end;
  FReader.Refresh;
end;

function TAtlasLocalHistoryActions.UndoText(const ARun: TRun; ACount: Integer): string;
var
  mInEditor: Boolean;
begin
  Result := '';
  mInEditor := (ARun.Restore.Edit.Operations = nil) and (FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := not FServices.InEditor(ABase.FileName);
    end) = nil);
  if FServices.Journal() and ((ACount > 1) or (ARun.Restore.Edit.Operations <> nil)) then
  begin
    // Eine einzelne Änderung nimmt das Protokoll nicht auf.
    Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInJournal);
  end
  else if mInEditor then
  begin
    Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInEditor);
  end
  else if ARun.Marked and (ARun.Restore.Edit.Operations = nil) then
  begin
    // Eine wieder angelegte Datei löscht auch die Marke nicht.
    Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.UndoInHistory);
  end;
end;

end.
