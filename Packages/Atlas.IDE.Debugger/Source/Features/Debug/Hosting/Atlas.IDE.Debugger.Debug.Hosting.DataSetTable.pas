/// <summary>Datenmenge als Tabelle in der IDE: liest Probe und Seiten im angehaltenen Programm und füllt das
/// Fenster.</summary>
/// <remarks>
/// Datenmenge als Tabelle (#3024) in der IDE: Knopf „Tabelle …“ im Fenster
/// „Auswerten“ öffnet TAtlasDebugDataSetForm für den gewählten Ausdruck.
/// - Lesen: Probe und Seiten über den Kern (Atlas.IDE.Debugger.Debug.Internals.DataSetTable) mit
///   den Auswertungen von TAtlasIdeInternalEvaluator; je Takt ein Schritt
///   (eine Zeile bzw. ein Block der Hilfs-Unit), die IDE bleibt bedienbar.
/// - Standardmäßig nur anzeigen: Ohne die Unit Atlas.Debug.DataSets im Programm
///   liest Atlas nur den aktuellen Datensatz; mehr nur, wenn der Cursor wandern
///   darf (debug.evaluateWindow.dataSetTable.moveCursor: never, ask = Hinweis
///   mit Knopf, always). Die Zustimmung gilt bis zum nächsten Halt.
/// - „Zum Datensatz springen“ und „Wert ändern …“ fragen immer nach; danach
///   wertet das Fenster „Auswerten“ neu aus (AOnChanged) und die Tabelle liest
///   neu.
/// - Bei jedem Halt liest die Tabelle im nächsten Takt neu; läuft das Programm,
///   bricht sie das Lesen ab und graut aus.
/// - Endet das Lesen früher, solange das Programm steht (Fenster zu, anderer
///   Ausdruck), stellt sie Cursor und Steuerelemente vorher zurück (#4571).
/// - Ein Fenster für alle: ShowFor legt die Tabelle beim ersten Mal an,
///   Release (Einstellung aus, Entladen) schließt sie und gibt sie frei.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DataSetTable;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.DataSetTable,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.DataSetTableView,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugDataSetTable = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugDataSetTable; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugDataSetTableView = class(TAtlasIdeDebugStopView)
  private
    FOwner: TAtlasIdeDebugDataSetTable;
  public const
    cTickMs = 10;
    /// <summary>Zeit je Schritt und für die Probe (Feldnamen, Hilfs-Unit).</summary>
    cStepBudgetMs = 3000;
    cProbeBudgetMs = 10000;
    /// <summary>Ändern: bis zu sieben Aufrufe (Bewegen, Edit, Setter, Zurücklesen, Post, zurück), jeder lässt das
    /// Programm kurz laufen; 3 s reichten nicht.</summary>
    cEditBudgetMs = 15000;
  private
    FOnChanged: TProc;
    FForm: TAtlasDebugDataSetForm;
    FExpression: string;
    FFileName: string;
    FLine: Integer;
    FInfo: TAtlasDataSetInfo;
    FReader: IAtlasDataSetReader;
    FRows: TArray<TAtlasDataSetRow>;
    FConsented: Boolean;
    FReloadPending: Boolean;
    /// <summary>Läuft gerade ein Schritt des Lesers?</summary>
    FStepping: Boolean;
    /// <summary>Während des laufenden Schritts hielt das Programm neu an.</summary>
    FStoppedInStep: Boolean;
    /// <summary>Fenster geschlossen: vergessen und Lesen beenden.</summary>
    procedure FormClosed;
    /// <summary>Verdrahtet die Ereignisse des Fensters.</summary>
    procedure WireForm;
    /// <summary>Liest die Datenmenge neu; läuft das Programm, wird das Fenster als nicht verfügbar markiert.</summary>
    procedure Reload;
    /// <summary>Zeigt Kopfzeile mit Ausdruck, Zustand und Position.</summary>
    procedure ShowInfo;
    /// <summary>Seite ab AFirst lesen (Weg nach Einstellung und Zustimmung).</summary>
    procedure Load(AFirst: Int64);
    /// <summary>Nächster Schritt des Lesers; er bleibt dabei bestehen, auch wenn das Lesen währenddessen endet.
    /// </summary>
    procedure StepReader;
    /// <summary>Leser fertig: übernimmt die Zeilen und zeigt sie.</summary>
    procedure ReaderDone;
    /// <summary>Beendet das Lesen; steht das Programm noch, erst nach dem Zurückstellen des Cursors.</summary>
    procedure StopReading;
    /// <summary>Zeigt die Frage nach der Erlaubnis, den Cursor zu bewegen, wenn der Weg AWay sie braucht.</summary>
    procedure ShowConsentFor(AWay: TAtlasDataSetWay);
    /// <summary>Statuszeile zum Weg AWay; AAtEnd sagt, ob das Ende erreicht ist.</summary>
    function StatusText(AWay: TAtlasDataSetWay; AAtEnd: Boolean): string;
    /// <summary>Setzt den Cursor nach Rückfrage auf den Datensatz ARecNo.</summary>
    procedure GoToRecord(ARecNo: Int64);
    /// <summary>Ändert nach Rückfrage den Wert des Felds AField im Datensatz ARecNo.</summary>
    procedure EditValue(ARecNo: Int64; AField: Integer);
    /// <summary>Rückfrage vor dem Ändern; im Bearbeiten (dsEdit) mit Hinweis auf den Puffer.</summary>
    function EditQuestion(ARecNo: Int64; AField: Integer; const AValue: string): string;
    /// <summary>Neuen Wert erfragen (vorbelegt mit dem gezeigten) und bestätigen lassen; False bei Abbruch.</summary>
    function AskValue(ARecNo: Int64; AField: Integer; out AValue: string): Boolean;
    /// <summary>Darf ARecNo geändert werden? Im Bearbeiten nur der aktuelle Datensatz; sonst Hinweis mit Grund.
    /// </summary>
    function EditAllowed(ARecNo: Int64): Boolean;
  protected
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    procedure Advance; override;
  public
    /// <summary>AOnChanged: nach Springen oder Ändern (Fenster „Auswerten“ neu auswerten).</summary>
    constructor Create(AOwner: TAtlasIdeDebugDataSetTable; const AOnChanged: TProc);
    destructor Destroy; override;
    /// <summary>Tabelle für AExpression am Ausführungspunkt AFileName, ALine (1-basiert) öffnen bzw. neu zeigen.
    /// </summary>
    procedure Show(const AExpression, AFileName: string; ALine: Integer);
    /// <summary>Fenster schließen (Einstellung aus, Entladen).</summary>
    procedure CloseForm;
    /// <summary>Fenster; nil, solange keins offen ist.</summary>
    property Form: TAtlasDebugDataSetForm read FForm;
  end;

  TAtlasIdeDebugDataSetTable = class
  private
    FDebug: TAtlasDebugContext;
    FCurrent: TAtlasIdeDebugDataSetTableView;
    /// <summary>Stellt für den abgebrochenen AReader Cursor und Steuerelemente zurück, solange das Programm steht.
    /// </summary>
    procedure Abandon(const AReader: IAtlasDataSetReader);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Die Tabelle für AExpression zeigen (legt sie beim ersten Mal an); AOnChanged wie bei Create.
    /// </summary>
    procedure ShowFor(const AExpression, AFileName: string; ALine: Integer; const AOnChanged: TProc);
    /// <summary>Fenster schließen und die Tabelle freigeben.</summary>
    procedure Release;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.UITypes,
  Vcl.Forms,
  Vcl.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.DataSetTableTexts;

function StillStopped: Boolean;
begin
  Result := TAtlasIdeDebugSession.StoppedThread <> nil;
end;

function Count(AValue: Int64): string;
begin
  Result := '?';
  if AValue >= 0 then
  begin
    Result := IntToStr(AValue);
  end;
end;

function Confirmed(const AQuestion: string): Boolean;
begin
  Result := MessageDlg(AQuestion, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function PageSize: Integer;
begin
  Result := TAtlasDebuggerSettings.Current.DebugEvaluateDataSetTablePageSize;
end;

function MoveCursor(ADebug: TAtlasDebugContext): TAtlasDataSetMoveCursor;
begin
  Result := ADebug.ValueLogic.DataSetTable.MoveCursorOf(
    TAtlasDebuggerSettings.Current.DebugEvaluateDataSetTableMoveCursor);
end;

{ TAtlasIdeDebugDataSetTableView }

constructor TAtlasIdeDebugDataSetTableView.Create(AOwner: TAtlasIdeDebugDataSetTable; const AOnChanged: TProc);
begin
  FOwner := AOwner;
  inherited Create(AOwner.FDebug);
  FOnChanged := AOnChanged;
  CreateTimer(cTickMs);
  Listen;
end;

destructor TAtlasIdeDebugDataSetTableView.Destroy;
begin
  CloseForm;
  FOnChanged := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugDataSetTableView.CloseForm;
var
  mForm: TAtlasDebugDataSetForm;
begin
  StopReading;
  mForm := FForm;
  FForm := nil;
  if mForm <> nil then
  begin
    // Sofort freigeben: Beim Entladen darf keine eingereihte Freigabe übrig bleiben.
    mForm.Connect(Default(TAtlasDataSetFormEvents));
    mForm.Free;
  end;
end;

procedure TAtlasIdeDebugDataSetTableView.FormClosed;
begin
  // Das Fenster gibt sich selbst frei (caFree).
  FForm := nil;
  StopReading;
end;

procedure TAtlasIdeDebugDataSetTableView.WireForm;
var
  mEvents: TAtlasDataSetFormEvents;
begin
  mEvents := Default(TAtlasDataSetFormEvents);
  mEvents.OnClosed :=
    procedure
    begin
      FormClosed;
    end;
  mEvents.OnLoadMore :=
    procedure
    begin
      if FRows <> nil then
      begin
        Load(FRows[High(FRows)].RecNo + 1);
      end;
    end;
  mEvents.OnConsent :=
    procedure(AMove: Boolean)
    begin
      FConsented := AMove;
      if AMove then
      begin
        FRows := nil;
        Load(1);
      end;
    end;
  mEvents.OnGoTo :=
    procedure(ARecNo: Int64)
    begin
      GoToRecord(ARecNo);
    end;
  mEvents.OnEdit :=
    procedure(ARecNo: Int64; AField: Integer)
    begin
      EditValue(ARecNo, AField);
    end;
  mEvents.OnRefresh :=
    procedure
    begin
      Reload;
    end;
  mEvents.OnCancel :=
    procedure
    begin
      if FReader <> nil then
      begin
        FReader.Cancel;
      end;
    end;
  FForm.Connect(mEvents);
end;

{ TAtlasIdeDebugDataSetTable }

constructor TAtlasIdeDebugDataSetTable.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugDataSetTable.ShowFor(const AExpression, AFileName: string; ALine: Integer;
  const AOnChanged: TProc);
begin
  if FCurrent = nil then
  begin
    FCurrent := TAtlasIdeDebugDataSetTableView.Create(Self, AOnChanged);
  end;
  FCurrent.FOnChanged := AOnChanged;
  FCurrent.Show(AExpression, AFileName, ALine);
end;

procedure TAtlasIdeDebugDataSetTable.Release;
begin
  FreeAndNil(FCurrent);
end;

{ TAtlasIdeDebugDataSetTableView }

procedure TAtlasIdeDebugDataSetTableView.Show(const AExpression, AFileName: string; ALine: Integer);
begin
  if Trim(AExpression) = '' then
  begin
    Exit;
  end;
  StopReading;
  FExpression := Trim(AExpression);
  FFileName := AFileName;
  FLine := ALine;
  FConsented := False;
  if FForm = nil then
  begin
    FForm := TAtlasDebugDataSetForm.CreateTable(FOwner.FDebug, Application);
    WireForm;
  end;
  FForm.SetPageSize(PageSize);
  FForm.ShowHeader(FExpression, TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.Reading));
  FForm.Show;
  Reload;
end;

{ TAtlasIdeDebugDataSetTable }

procedure TAtlasIdeDebugDataSetTable.Abandon(const AReader: IAtlasDataSetReader);
begin
  if StillStopped then
  begin
    AReader.Abandon(FDebug.ThreadEvaluator.Context(TAtlasIdeDebugDataSetTableView.cStepBudgetMs));
  end;
end;

{ TAtlasIdeDebugDataSetTableView }

procedure TAtlasIdeDebugDataSetTableView.StopReading;
var
  mReader: IAtlasDataSetReader;
begin
  FReloadPending := False;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  mReader := FReader;
  FReader := nil;
  // Mitten in einem Schritt stellt StepReader zurück, sobald der Schritt zu Ende ist.
  if (mReader <> nil) and not FStepping then
  begin
    FOwner.Abandon(mReader);
  end;
  if FForm <> nil then
  begin
    FForm.SetReading(False);
  end;
end;

procedure TAtlasIdeDebugDataSetTableView.ShowInfo;
var
  mHeader: string;
begin
  if FInfo.RecNo > 0 then
  begin
    mHeader := TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.Header, [FExpression, FInfo.State, FInfo.RecNo,
      Count(FInfo.RecordCount)]);
  end
  else
  begin
    mHeader := TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.HeaderUnknownPosition,
      [FExpression, FInfo.State]);
  end;
  FForm.ShowHeader(FExpression, mHeader);
  FForm.ShowHint(not FInfo.HasHelper);
end;

procedure TAtlasIdeDebugDataSetTableView.Reload;
begin
  StopReading;
  if FForm = nil then
  begin
    Exit;
  end;
  if not StillStopped then
  begin
    FForm.MarkUnavailable(TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.Running));
    Exit;
  end;
  FRows := nil;
  FInfo := FOwner.FDebug.ValueLogic.DataSetTable.Probe(FExpression,
    FOwner.FDebug.ThreadEvaluator.Context(cProbeBudgetMs));
  if not FInfo.Valid then
  begin
    FForm.SetColumns(nil);
    FForm.SetRows(nil, 0, False, False);
    FForm.ShowConsent('', 0);
    FForm.ShowHeader(FExpression, TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.NotADataSet,
      [FExpression, FInfo.Problem]));
    FForm.SetStatus('');
    Exit;
  end;
  ShowInfo;
  FForm.SetColumns(FInfo.Names);
  Load(1);
end;

procedure TAtlasIdeDebugDataSetTableView.ShowConsentFor(AWay: TAtlasDataSetWay);
var
  mReason: string;
begin
  FForm.ShowConsent('', 0);
  if AWay <> TAtlasDataSetWay.CurrentOnly then
  begin
    Exit;
  end;
  if FInfo.CanMoveCursor and (MoveCursor(FOwner.FDebug) = TAtlasDataSetMoveCursor.Ask) and not FConsented then
  begin
    FForm.ShowConsent(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.ConsentNote, [FExpression,
      FInfo.RecNo]), PageSize);
    Exit;
  end;
  if FInfo.CanMoveCursor then
  begin
    Exit;
  end;
  // Warum nicht mehr geht: Bearbeiten, unidirektional oder unbekannte Position.
  mReason := FInfo.State;
  if FInfo.Unidirectional then
  begin
    mReason := 'IsUniDirectional';
  end
  else if not FInfo.Editing then
  begin
    mReason := TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.UnknownPosition, [FInfo.RecNo]);
  end;
  FForm.SetStatus(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.NoMoveNote, [mReason]));
end;

procedure TAtlasIdeDebugDataSetTableView.Load(AFirst: Int64);
var
  mWay: TAtlasDataSetWay;
begin
  StopReading;
  if (FForm = nil) or not FInfo.Valid or not StillStopped then
  begin
    Exit;
  end;
  mWay := FOwner.FDebug.ValueLogic.DataSetTable.WayFor(FInfo, MoveCursor(FOwner.FDebug), FConsented);
  ShowConsentFor(mWay);
  if mWay = TAtlasDataSetWay.CurrentOnly then
  begin
    FRows := nil;
  end;
  FReader := FOwner.FDebug.ValueLogic.DataSetTable.NewReader(FExpression, FInfo, mWay, AFirst, PageSize);
  FForm.SetReading(True);
  if mWay <> TAtlasDataSetWay.CurrentOnly then
  begin
    FForm.SetStatus(TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.Reading));
  end;
  FTimer.Enabled := True;
end;

function TAtlasIdeDebugDataSetTableView.StatusText(AWay: TAtlasDataSetWay; AAtEnd: Boolean): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if FRows <> nil then
  begin
    mParts := mParts + [TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.StatusRows,
      [FRows[0].RecNo, FRows[High(FRows)].RecNo, Count(FInfo.RecordCount)])];
  end;
  case AWay of
    TAtlasDataSetWay.Helper:
      mParts := mParts + [TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.StatusHelper)];
    TAtlasDataSetWay.Cursor:
      mParts := mParts + [TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.StatusCursor, [FInfo.RecNo])];
  else
    mParts := mParts + [TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.StatusCurrentOnly)];
  end;
  if AAtEnd and (AWay <> TAtlasDataSetWay.CurrentOnly) then
  begin
    mParts := mParts + [TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.StatusAtEnd)];
  end;
  Result := string.Join(' · ', mParts);
end;

procedure TAtlasIdeDebugDataSetTableView.ReaderDone;
var
  mReader: IAtlasDataSetReader;
  mStatus: string;
begin
  mReader := FReader;
  FReader := nil;
  FTimer.Enabled := False;
  try
    FRows := FRows + mReader.Rows;
    if FForm = nil then
    begin
      Exit;
    end;
    FForm.SetReading(False);
    FForm.SetRows(FRows, FInfo.RecNo, (mReader.Way <> TAtlasDataSetWay.CurrentOnly) and not mReader.AtEnd,
      FInfo.CanMoveCursor);
    // Den Grund aus ShowConsentFor (kein Cursorweg möglich) stehen lassen, außer das Lesen ist gescheitert.
    if (mReader.Way = TAtlasDataSetWay.CurrentOnly) and not FInfo.CanMoveCursor and not FInfo.HasHelper and
      (mReader.Problem = '') then
    begin
      Exit;
    end;
    mStatus := StatusText(mReader.Way, mReader.AtEnd);
    if mReader.Problem <> '' then
    begin
      mStatus := mStatus + ' · ' + TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.ReadFailed,
        [mReader.Problem]);
    end;
    FForm.SetStatus(mStatus);
  finally
    mReader := nil;
  end;
end;

procedure TAtlasIdeDebugDataSetTableView.StepReader;
var
  mReader: IAtlasDataSetReader;
  mDone: Boolean;
begin
  mReader := FReader;
  FStepping := True;
  FStoppedInStep := False;
  try
    mDone := mReader.Step(FOwner.FDebug.ThreadEvaluator.Context(cStepBudgetMs));
  finally
    FStepping := False;
  end;
  if FReader <> mReader then
  begin
    // Am neuen Halt gilt der Ausdruck vielleicht nicht mehr: dann nicht zurückstellen.
    if not FStoppedInStep then
    begin
      FOwner.Abandon(mReader);
    end;
  end
  else if mDone then
  begin
    ReaderDone;
  end;
end;

procedure TAtlasIdeDebugDataSetTableView.Advance;
begin
  // Der Debugger verarbeitet beim Warten auf eine Antwort Ereignisse: keinen zweiten Schritt darin beginnen.
  if FStepping then
  begin
    Exit;
  end;
  if FReloadPending then
  begin
    FReloadPending := False;
    Reload;
    Exit;
  end;
  if FReader = nil then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  if not StillStopped then
  begin
    StopReading;
    Exit;
  end;
  StepReader;
end;

procedure TAtlasIdeDebugDataSetTableView.SessionStopped;
begin
  // Ein Leser des vorigen Halts: Am neuen gilt sein Ausdruck vielleicht nicht mehr, also nicht zurückstellen.
  FReader := nil;
  FStoppedInStep := True;
  StopReading;
  if FForm = nil then
  begin
    Exit;
  end;
  // Neuer Halt: Zustimmung gilt nur für den vorigen; gelesen wird im nächsten Takt (nicht im Notifier).
  FConsented := False;
  FReloadPending := True;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugDataSetTableView.SessionResumed;
begin
  StopReading;
  if FForm <> nil then
  begin
    FForm.MarkUnavailable(TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.Running));
  end;
end;

procedure TAtlasIdeDebugDataSetTableView.SessionEnded;
begin
  SessionResumed;
end;

procedure TAtlasIdeDebugDataSetTableView.GoToRecord(ARecNo: Int64);
var
  mMessage: string;
begin
  if (FForm = nil) or not StillStopped or (FReader <> nil) or
    not Confirmed(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.GoToConfirm, [FExpression, ARecNo])) then
  begin
    Exit;
  end;
  if not FOwner.FDebug.ValueLogic.DataSetTable.MoveTo(FExpression, FInfo, ARecNo,
    FOwner.FDebug.ThreadEvaluator.Context(cStepBudgetMs), mMessage) then
  begin
    MessageDlg(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.GoToFailed, [mMessage]), mtWarning, [mbOK], 0);
  end;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
  Reload;
end;

function TAtlasIdeDebugDataSetTableView.EditQuestion(ARecNo: Int64; AField: Integer; const AValue: string): string;
begin
  if FInfo.EditsInBuffer(ARecNo) then
  begin
    Result := TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.EditConfirmBuffer, [FExpression, FInfo.State,
      FInfo.Names[AField], ARecNo, AValue]);
  end
  else
  begin
    Result := TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.EditConfirm, [FExpression, FInfo.Names[AField],
      ARecNo, AValue]);
  end;
end;

function TAtlasIdeDebugDataSetTableView.EditAllowed(ARecNo: Int64): Boolean;
begin
  Result := not FInfo.Editing;
  if Result then
  begin
    Exit;
  end;
  Result := FInfo.EditsInBuffer(ARecNo);
  if not Result then
  begin
    MessageDlg(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.EditBlockedEditing, [FExpression, FInfo.State,
      FInfo.RecNo]), mtInformation, [mbOK], 0);
  end;
end;

function TAtlasIdeDebugDataSetTableView.AskValue(ARecNo: Int64; AField: Integer; out AValue: string): Boolean;
var
  mRow: TAtlasDataSetRow;
begin
  AValue := '';
  for mRow in FRows do
  begin
    if (mRow.RecNo = ARecNo) and (AField < Length(mRow.Cells)) then
    begin
      AValue := mRow.Cells[AField];
    end;
  end;
  Result := InputQuery(TAtlasDataSetTableStrings.Text(TAtlasDataSetTableTextId.EditTitle),
    TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.EditPrompt, [FInfo.Names[AField], ARecNo]), AValue) and
    Confirmed(EditQuestion(ARecNo, AField, AValue)) and StillStopped;
end;

procedure TAtlasIdeDebugDataSetTableView.EditValue(ARecNo: Int64; AField: Integer);
var
  mValue, mMessage: string;
  mModify: TAtlasDataSetModify;
begin
  if (FForm = nil) or not StillStopped or (FReader <> nil) or (AField < 0) or (AField >= FInfo.FieldCount) then
  begin
    Exit;
  end;
  if not EditAllowed(ARecNo) then
  begin
    Exit;
  end;
  if not AskValue(ARecNo, AField, mValue) then
  begin
    Exit;
  end;
  mModify :=
    function(const AExpression, ANewValue: string; out AResult: string): Boolean
    begin
      Result := FOwner.FDebug.Session.NewEvaluator.Modify(AExpression, FFileName, FLine, ANewValue, AResult);
    end;
  if not FOwner.FDebug.ValueLogic.DataSetTable.EditCell(FExpression, FInfo,
    TAtlasDataSetCell.Create(ARecNo, AField, mValue),
    FOwner.FDebug.ThreadEvaluator.Context(cEditBudgetMs), mModify, mMessage) then
  begin
    MessageDlg(TAtlasDataSetTableStrings.Fmt(TAtlasDataSetTableTextId.EditFailed, [mMessage]), mtWarning, [mbOK], 0);
  end;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
  Reload;
end;

end.
