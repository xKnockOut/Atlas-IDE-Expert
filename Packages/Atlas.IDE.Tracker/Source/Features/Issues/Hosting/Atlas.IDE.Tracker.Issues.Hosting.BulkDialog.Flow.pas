/// <summary>Ablauf des Dialogs „Befehl auf mehrere Issues“ (#3804) zwischen Fenster und Sitzung.</summary>
/// <remarks>
/// Reicht Fragen des Eingabefelds an die Sitzung weiter und ihre Antworten an
/// das Feld und den Stand (Plan). Das Fenster zeichnet nur, was OnChanged und
/// OnRow melden.
/// Wartende Antworten halten das Objekt am Leben, nicht das Fenster: Nach Detach
/// meldet es nichts mehr und fragt nichts mehr.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Flow;

interface

uses
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Plan;

type
  /// <summary>Die Zeile ARow der Auswahl hat ein neues Ergebnis.</summary>
  TAtlasBulkRowEvent = procedure(ARow: Integer) of object;

  /// <summary>Prüft beim Tippen und führt den Lauf; Hilfe des Eingabefelds.</summary>
  TAtlasBulkDialogFlow = class(TInterfacedObject, IAtlasQueryAssist)
  private
    /// <summary>Stand des Dialogs.</summary>
    FPlan: TAtlasBulkDialogPlan;
    /// <summary>Prüft und schreibt; nil nach Detach.</summary>
    FSession: IAtlasBulkSession;
    /// <summary>Prüfung oder Lauf haben sich geändert.</summary>
    FOnChanged: TNotifyEvent;
    /// <summary>Ein Ergebnis ist da.</summary>
    FOnRow: TAtlasBulkRowEvent;
    /// <summary>Empfänger der Prüfung; gibt die Antwort auch an ADone.</summary>
    function CheckProc(const ADone: TAtlasQueryAnswerProc): TAtlasCommandCheckProc;
    /// <summary>Empfänger der Schritte eines Laufs.</summary>
    function StepProc: TAtlasBulkStepProc;
    /// <summary>Empfänger des Ergebnisses eines Laufs.</summary>
    function DoneProc: TAtlasBulkDoneProc;
    /// <summary>Übernimmt ACheck und meldet sie.</summary>
    procedure Checked(const ACheck: TAtlasCommandCheck; const ADone: TAtlasQueryAnswerProc);
    /// <summary>Übernimmt das Ergebnis des Issues an der Stelle AIndex.</summary>
    procedure Stepped(AIndex: Integer; const AItem: TAtlasBulkItem);
    /// <summary>Übernimmt das Ergebnis des Laufs.</summary>
    procedure Finished(const AItems: TArray<TAtlasBulkItem>);
    /// <summary>Prüft den Befehl nach einem Lauf neu: Der nächste nimmt andere Issues.</summary>
    procedure CheckRest;
    /// <summary>Meldet OnChanged.</summary>
    procedure Changed;
  public
    /// <summary>Ablauf zu ARequest über ASession.</summary>
    constructor Create(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession);
    /// <summary>Gibt den Stand frei.</summary>
    destructor Destroy; override;
    { IAtlasQueryAssist }
    /// <inheritdoc/>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
      const ADone: TAtlasQueryAnswerProc);
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>Beginnt den Lauf mit ACommand; die Rückfrage hat der Aufrufer gestellt. Ohne Wirkung, wenn der Stand
    /// das nicht erlaubt.</summary>
    procedure Apply(const ACommand: string);
    /// <summary>Hält den Lauf nach dem jetzigen Issue an; ohne Lauf nichts.</summary>
    procedure StopRun;
    /// <summary>Das Fenster geht: Prüfung verwerfen, Lauf anhalten, nichts mehr melden.</summary>
    procedure Detach;
    /// <summary>Warum die Zeile ARow nicht geändert ist; '' ohne Grund.</summary>
    function ReasonOf(ARow: Integer): string;
    /// <summary>Stand des Dialogs.</summary>
    property Plan: TAtlasBulkDialogPlan read FPlan;
    /// <summary>Prüfung oder Lauf haben sich geändert.</summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    /// <summary>Eine Zeile hat ein neues Ergebnis.</summary>
    property OnRow: TAtlasBulkRowEvent read FOnRow write FOnRow;
  end;

implementation

{ TAtlasBulkDialogFlow }

constructor TAtlasBulkDialogFlow.Create(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession);
begin
  inherited Create;
  FPlan := TAtlasBulkDialogPlan.Create(ARequest);
  FSession := ASession;
end;

destructor TAtlasBulkDialogFlow.Destroy;
begin
  FPlan.Free;
  inherited;
end;

procedure TAtlasBulkDialogFlow.Changed;
begin
  if Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end;
end;

function TAtlasBulkDialogFlow.CheckProc(const ADone: TAtlasQueryAnswerProc): TAtlasCommandCheckProc;
var
  mKeep: IInterface;
  mDone: TAtlasQueryAnswerProc;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mKeep := Self;
  mDone := ADone;
  Result :=
    procedure(const ACheck: TAtlasCommandCheck)
    begin
      if mKeep <> nil then
      begin
        Checked(ACheck, mDone);
      end;
    end;
end;

function TAtlasBulkDialogFlow.StepProc: TAtlasBulkStepProc;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Result :=
    procedure(AIndex: Integer; const AItem: TAtlasBulkItem)
    begin
      if mKeep <> nil then
      begin
        Stepped(AIndex, AItem);
      end;
    end;
end;

function TAtlasBulkDialogFlow.DoneProc: TAtlasBulkDoneProc;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Result :=
    procedure(const AItems: TArray<TAtlasBulkItem>)
    begin
      if mKeep <> nil then
      begin
        Finished(AItems);
      end;
    end;
end;

procedure TAtlasBulkDialogFlow.Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
  const ADone: TAtlasQueryAnswerProc);
begin
  // ATarget ist immer der Tracker der Auswahl.
  if (FSession <> nil) and not FPlan.Running then
  begin
    FSession.Check(FPlan.Keys, AText, ACaret, CheckProc(ADone));
  end;
end;

procedure TAtlasBulkDialogFlow.Cancel;
begin
  if FSession <> nil then
  begin
    FSession.CancelCheck;
  end;
end;

procedure TAtlasBulkDialogFlow.Checked(const ACheck: TAtlasCommandCheck; const ADone: TAtlasQueryAnswerProc);
begin
  if FSession = nil then
  begin
    Exit;
  end;
  FPlan.TakeCheck(ACheck);
  if Assigned(ADone) then
  begin
    ADone(ACheck.Answer);
  end;
  Changed;
end;

procedure TAtlasBulkDialogFlow.Apply(const ACommand: string);
begin
  if (FSession = nil) or not FPlan.CanApply(ACommand) then
  begin
    Exit;
  end;
  FSession.CancelCheck;
  FSession.Run(FPlan.Start, FPlan.Check, StepProc(), DoneProc());
  Changed;
end;

procedure TAtlasBulkDialogFlow.Stepped(AIndex: Integer; const AItem: TAtlasBulkItem);
var
  mRow: Integer;
begin
  mRow := FPlan.TakeStep(AIndex, AItem);
  if (mRow >= 0) and Assigned(FOnRow) then
  begin
    FOnRow(mRow);
  end;
  Changed;
end;

procedure TAtlasBulkDialogFlow.Finished(const AItems: TArray<TAtlasBulkItem>);
begin
  FPlan.Finish(AItems);
  CheckRest;
  Changed;
end;

procedure TAtlasBulkDialogFlow.CheckRest;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := FPlan.Check.Answer;
  FPlan.TakeCheck(TAtlasCommandCheck.None('', 0));
  if (FSession <> nil) and FPlan.HasPending then
  begin
    FSession.Check(FPlan.Keys, mAnswer.Text, mAnswer.Caret, CheckProc(nil));
  end;
end;

procedure TAtlasBulkDialogFlow.StopRun;
begin
  if (FSession <> nil) and FPlan.Running and not FPlan.Halting then
  begin
    FPlan.Halt;
    FSession.Halt;
    Changed;
  end;
end;

procedure TAtlasBulkDialogFlow.Detach;
begin
  FOnChanged := nil;
  FOnRow := nil;
  Cancel;
  StopRun;
  FSession := nil;
end;

function TAtlasBulkDialogFlow.ReasonOf(ARow: Integer): string;
begin
  Result := '';
  if FSession <> nil then
  begin
    Result := FSession.Reason(FPlan.Items[ARow]);
  end;
end;

end.
