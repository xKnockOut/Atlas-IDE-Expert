/// <summary>Eingabefeld für Abfragen eines Trackers mit Vorschlägen und Fehlerstellen (#2438).</summary>
/// <remarks>
/// Ein TEdit, das überall stehen kann (Dialog, Leiste, Einstellungsseite): Der
/// Besitzer setzt Assist und OnTarget. Ohne Assist verhält es sich wie jedes
/// andere Eingabefeld.
/// - Gefragt wird nur beim Tippen, nicht wenn der Besitzer den Text setzt.
/// - Die Liste schließt, wenn die Einfügemarke weggeht, das Feld den Fokus
///   verliert, sich bewegt oder verschwindet. Nach Esc und nach einem
///   übernommenen Wort bleibt sie zu, bis weitergetippt wird; Enter, Tab und
///   Esc gehören ihr nur, solange sie offen ist.
/// - Wechselt der Tracker unter dem Text, ruft der Besitzer Forget.
/// - Übernommen wird mit EM_REPLACESEL: Rückgängig bleibt möglich, und
///   Windows meldet die Änderung wie jede andere an OnChange.
/// - Wellenlinien zeichnet das Feld nach sich selbst. Windows malt beim Tippen und
///   Markieren an WM_PAINT vorbei; danach zeichnet das Feld sich deshalb neu.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit;

interface

uses
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.List,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Requests;

type
  /// <summary>Was in einem TAtlasQueryEdit gerade mit den Eingaben geschieht.</summary>
  TAtlasQueryEditInput = record
    /// <summary>Seit der letzten Eingabe darf die Liste aufgehen; Esc, Übernehmen und Verlassen beenden das.</summary>
    Typing: Boolean;
    /// <summary>Das Zeichen zur verbrauchten Taste nicht einfügen.</summary>
    SwallowChar: Boolean;
    /// <summary>Ein Vorschlag wird gerade eingefügt.</summary>
    Accepting: Boolean;
  end;

  /// <summary>Eingabefeld für Abfragen; schlägt beim Tippen vor und markiert, was der Tracker nicht versteht.</summary>
  TAtlasQueryEdit = class(TEdit)
  private
    /// <summary>Fragt und hält die Antwort zum angezeigten Text; nil beim Abbau.</summary>
    FRequests: TAtlasQueryEditRequests;
    /// <summary>Hält FRequests, solange das Feld lebt.</summary>
    FRequestsRef: IInterface;
    /// <summary>Vorschlagsliste; nil beim Abbau.</summary>
    FList: TAtlasQueryList;
    /// <summary>Liefert den Tracker.</summary>
    FOnTarget: TAtlasQueryTargetEvent;
    /// <summary>Wartezeit in Millisekunden.</summary>
    FRequestDelay: Integer;
    /// <summary>Was gerade mit den Eingaben geschieht.</summary>
    FInput: TAtlasQueryEditInput;
    /// <summary>Sind Vorschläge möglich (Assist gesetzt, Text änderbar)?</summary>
    function CanAssist: Boolean;
    /// <summary>Fragt zum jetzigen Text; ATyping: die Liste darf aufgehen; AOnDemand: mit Strg+Leertaste verlangt.
    /// </summary>
    procedure Ask(ATyping, AOnDemand: Boolean);
    /// <summary>Eine Antwort zum angezeigten Text ist da.</summary>
    procedure Answered(Sender: TObject);
    /// <summary>Zeigt die Liste zur Antwort oder schließt sie.</summary>
    procedure UpdateList;
    /// <summary>Schließt die Liste; auch während des Auf- und Abbaus erlaubt.</summary>
    procedure HideList;
    /// <summary>Zeichnet neu, wenn es Fehlerstellen gibt.</summary>
    procedure RepaintErrors;
    /// <summary>Die Einfügemarke kann sich bewegt haben.</summary>
    procedure CaretMoved;
    /// <summary>Übernimmt den Vorschlag AIndex.</summary>
    procedure AcceptItem(AIndex: Integer);
    /// <summary>Wert von Errors.</summary>
    function GetErrors: TArray<TAtlasQueryRange>;
    /// <summary>Wert von ListShown.</summary>
    function GetListShown: Boolean;
    /// <summary>Wert von Assist.</summary>
    function GetAssist: IAtlasQueryAssist;
    /// <summary>Setzt Assist und vergisst die letzte Antwort.</summary>
    procedure SetAssist(const AValue: IAtlasQueryAssist);
    /// <summary>Enter, Tab und Esc nur mit offener Liste verlangen, sonst gehören sie dem Dialog.</summary>
    procedure CMWantSpecialKey(var AMessage: TMessage); message CM_WANTSPECIALKEY;
    /// <summary>Schließt die Liste mit dem Feld (Formular zu, Seite gewechselt).</summary>
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
    /// <summary>Hinweis an einer Fehlerstelle; sonst bleibt der des Besitzers.</summary>
    procedure CMHintShow(var AMessage: TCMHintShow); message CM_HINTSHOW;
    /// <summary>Ohne Formular (Kachel der Willkommensseite, #3091) ruft die VCL DoExit nicht: hier nachholen.</summary>
    procedure WMKillFocus(var AMessage: TWMKillFocus); message WM_KILLFOCUS;
    /// <summary>Zeichnet die Wellenlinien nach dem Feld.</summary>
    procedure WMPaint(var AMessage: TWMPaint); message WM_PAINT;
  protected
    /// <inheritdoc/>
    procedure Change; override;
    /// <inheritdoc/>
    procedure Click; override;
    /// <inheritdoc/>
    procedure DoExit; override;
    /// <inheritdoc/>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <inheritdoc/>
    procedure KeyPress(var Key: Char); override;
    /// <inheritdoc/>
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    /// <inheritdoc/>
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Fragt zum jetzigen Text wie nach einem Tastendruck.</summary>
    procedure Check;
    /// <summary>Vergisst Vorschläge und Fehlerstellen: Der Text gehört jetzt zu einem anderen Tracker oder Projekt.
    /// Gefragt wird erst beim nächsten Tastendruck.</summary>
    procedure Forget;
    /// <summary>Nimmt den Fokus, auch in einer Kachel ohne Formular; verborgen nichts.</summary>
    procedure TakeFocus;
    /// <summary>Hilfe beim Tippen; nil = gewöhnliches Eingabefeld.</summary>
    property Assist: IAtlasQueryAssist read GetAssist write SetAssist;
    /// <summary>Fehlerstellen mit Wellenlinie.</summary>
    property Errors: TArray<TAtlasQueryRange> read GetErrors;
    /// <summary>Ist die Liste offen?</summary>
    property ListShown: Boolean read GetListShown;
    /// <summary>Liefert den Tracker, bei dem gefragt wird; ohne ihn oder mit False keine Hilfe.</summary>
    property OnTarget: TAtlasQueryTargetEvent read FOnTarget write FOnTarget;
    /// <summary>Wartezeit nach dem letzten Tastendruck in Millisekunden; 0 = sofort fragen.</summary>
    property RequestDelay: Integer read FRequestDelay write FRequestDelay;
  end;

implementation

uses
  System.Types,
  Winapi.Windows,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Drawing,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Texts;

const
  /// <summary>Nach so vielen Millisekunden fragt die VCL den Hinweis noch einmal ab: Der Ersatz kommt nach.</summary>
  cReshowMs = 400;

{ TAtlasQueryEdit }

constructor TAtlasQueryEdit.Create(AOwner: TComponent);
begin
  inherited;
  FRequests := TAtlasQueryEditRequests.Create(Answered);
  FRequestsRef := FRequests;
  FRequestDelay := FRequests.DelayMs;
  FList := TAtlasQueryList.Create(Self, AcceptItem);
  ShowHint := True;
end;

destructor TAtlasQueryEdit.Destroy;
var
  mList: TAtlasQueryList;
begin
  if FRequests <> nil then
  begin
    FRequests.Stop;
  end;
  // Vor dem Abbau der Steuerelemente: Danach meldet die VCL noch Änderungen.
  mList := FList;
  FList := nil;
  mList.Free;
  inherited;
  FRequests := nil;
  FRequestsRef := nil;
end;

function TAtlasQueryEdit.CanAssist: Boolean;
begin
  Result := (FList <> nil) and (FRequests.Assist <> nil) and not ReadOnly;
end;

procedure TAtlasQueryEdit.Ask(ATyping, AOnDemand: Boolean);
begin
  if not CanAssist then
  begin
    Exit;
  end;
  RepaintErrors;
  FInput.Typing := ATyping;
  FRequests.OnTarget := FOnTarget;
  FRequests.DelayMs := FRequestDelay;
  FRequests.Typed(Text, SelStart + SelLength, AOnDemand);
  UpdateList;
  RepaintErrors;
end;

procedure TAtlasQueryEdit.Check;
begin
  Ask(True, False);
end;

procedure TAtlasQueryEdit.Forget;
begin
  RepaintErrors;
  HideList;
  FRequests.Forget(Text);
end;

procedure TAtlasQueryEdit.TakeFocus;
begin
  if not Showing then
  begin
    Exit;
  end;
  if GetParentForm(Self) = nil then
  begin
    // CanFocus und SetFocus brauchen ein Formular; die Kachel hat nur ein Fenster.
    Winapi.Windows.SetFocus(Handle);
  end
  else if CanFocus then
  begin
    SetFocus;
  end;
end;

procedure TAtlasQueryEdit.Answered(Sender: TObject);
begin
  UpdateList;
  // Auch ohne Fehlerstellen: Die alten müssen weg.
  Invalidate;
end;

procedure TAtlasQueryEdit.UpdateList;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := FRequests.Answer;
  if FInput.Typing and (SelLength = 0) and (mAnswer.Caret = SelStart) and
    TAtlasQueryEditPlan.ShowsList(mAnswer, FRequests.OnDemand) then
  begin
    FList.Show(mAnswer.Suggestions,
      TAtlasQueryEditDrawing.CaretLeft(Self, mAnswer.Suggestions[0].Completion.Start));
  end
  else
  begin
    HideList;
  end;
end;

procedure TAtlasQueryEdit.HideList;
begin
  if FList <> nil then
  begin
    FList.Hide;
  end;
end;

procedure TAtlasQueryEdit.RepaintErrors;
begin
  if (FList <> nil) and (Length(FRequests.Answer.Errors) > 0) then
  begin
    Invalidate;
  end;
end;

procedure TAtlasQueryEdit.CaretMoved;
begin
  if (FList <> nil) and (FRequests.Answer.Caret <> SelStart) then
  begin
    HideList;
  end;
  RepaintErrors;
end;

procedure TAtlasQueryEdit.AcceptItem(AIndex: Integer);
var
  mAnswer: TAtlasQueryAnswer;
  mItem: TAtlasQuerySuggestion;
  mCaret: Integer;
begin
  mAnswer := FRequests.Answer;
  HideList;
  if (AIndex < 0) or (AIndex > High(mAnswer.Suggestions)) or
    not TAtlasQueryEditPlan.BelongsTo(mAnswer, Text) then
  begin
    Exit;
  end;
  mItem := mAnswer.Suggestions[AIndex];
  mItem.ApplyTo(mAnswer.Text, mCaret);
  FInput.Accepting := True;
  try
    // Nach einem Klick auf die Liste. Vor dem Markieren: Beim Betreten markiert die VCL den ganzen Text.
    if not Focused then
    begin
      TakeFocus;
    end;
    SelStart := mItem.Completion.Start;
    SelLength := mItem.Completion.Length;
    Perform(EM_REPLACESEL, 1, LPARAM(PChar(mItem.Inserted)));
    SelStart := mCaret;
  finally
    FInput.Accepting := False;
  end;
  // Auch ohne Liste neu fragen: Die Fehlerstellen haben sich geändert.
  Ask(TAtlasQueryEditPlan.GoesOn(mItem), False);
end;

function TAtlasQueryEdit.GetErrors: TArray<TAtlasQueryRange>;
var
  mCaret: Integer;
begin
  Result := nil;
  if (FList = nil) or not TAtlasQueryEditPlan.BelongsTo(FRequests.Answer, Text) then
  begin
    Exit;
  end;
  // Nur wo gerade getippt wird, bleibt eine Stelle ohne Wellenlinie.
  mCaret := -1;
  if FInput.Typing then
  begin
    mCaret := SelStart;
  end;
  Result := TAtlasQueryEditPlan.VisibleErrors(FRequests.Answer, mCaret);
end;

function TAtlasQueryEdit.GetListShown: Boolean;
begin
  Result := (FList <> nil) and FList.Shown;
end;

function TAtlasQueryEdit.GetAssist: IAtlasQueryAssist;
begin
  Result := FRequests.Assist;
end;

procedure TAtlasQueryEdit.SetAssist(const AValue: IAtlasQueryAssist);
begin
  Forget;
  FRequests.Assist := AValue;
end;

procedure TAtlasQueryEdit.Change;
begin
  inherited;
  if (FList = nil) or FInput.Accepting then
  begin
    Exit;
  end;
  if Focused and CanAssist then
  begin
    Check;
  end
  else
  begin
    Forget;
  end;
end;

procedure TAtlasQueryEdit.KeyDown(var Key: Word; Shift: TShiftState);
var
  mAction: TAtlasQueryKey;
begin
  mAction := TAtlasQueryKey.None;
  if CanAssist then
  begin
    mAction := TAtlasQueryEditPlan.KeyAction(Key, Shift, FList.Shown);
  end;
  FInput.SwallowChar := mAction <> TAtlasQueryKey.None;
  case mAction of
    TAtlasQueryKey.None:
      inherited;
    TAtlasQueryKey.Open:
      Ask(True, True);
    TAtlasQueryKey.Accept:
      AcceptItem(FList.Selected);
    TAtlasQueryKey.Close:
      begin
        FInput.Typing := False;
        HideList;
        RepaintErrors;
      end;
  else
    FList.Move(mAction);
  end;
  if FInput.SwallowChar then
  begin
    Key := 0;
  end;
end;

procedure TAtlasQueryEdit.KeyPress(var Key: Char);
begin
  if FInput.SwallowChar then
  begin
    FInput.SwallowChar := False;
    Key := #0;
  end
  else
  begin
    inherited;
  end;
end;

procedure TAtlasQueryEdit.KeyUp(var Key: Word; Shift: TShiftState);
begin
  inherited;
  CaretMoved;
end;

procedure TAtlasQueryEdit.Click;
begin
  inherited;
  CaretMoved;
end;

procedure TAtlasQueryEdit.DoExit;
begin
  inherited;
  // Der Klick auf die Liste nimmt dem Feld den Fokus: Dann übernimmt sie erst noch.
  if (FList <> nil) and not FList.HasFocus then
  begin
    FInput.Typing := False;
    HideList;
    RepaintErrors;
  end;
end;

procedure TAtlasQueryEdit.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (FList <> nil) then
  begin
    FList.Removed(AComponent);
  end;
end;

procedure TAtlasQueryEdit.CMWantSpecialKey(var AMessage: TMessage);
begin
  inherited;
  if ListShown and (TAtlasQueryEditPlan.KeyAction(Word(AMessage.WParam), KeyDataToShiftState(AMessage.LParam), True) in
    [TAtlasQueryKey.Accept, TAtlasQueryKey.Close]) then
  begin
    AMessage.Result := 1;
  end;
end;

procedure TAtlasQueryEdit.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  if not Showing then
  begin
    HideList;
  end;
end;

procedure TAtlasQueryEdit.WMKillFocus(var AMessage: TWMKillFocus);
begin
  inherited;
  if (GetParentForm(Self) = nil) and (FList <> nil) and not FList.IsBox(AMessage.FocusedWnd) then
  begin
    DoExit;
  end;
end;

procedure TAtlasQueryEdit.WMPaint(var AMessage: TWMPaint);
begin
  inherited;
  TAtlasQueryEditDrawing.DrawErrors(Self, Errors);
end;

procedure TAtlasQueryEdit.CMHintShow(var AMessage: TCMHintShow);
var
  mErrors: TArray<TAtlasQueryRange>;
  mRange: TAtlasQueryRange;
  mPoint: TPoint;
  mRect: TRect;
begin
  inherited;
  mErrors := Errors;
  if Length(mErrors) = 0 then
  begin
    Exit;
  end;
  mPoint := AMessage.HintInfo.CursorPos;
  // Neben den Fehlerstellen gilt der Hinweis nur für diese Spalte: Bewegt sich die Maus, fragt die VCL neu.
  AMessage.HintInfo.CursorRect := Rect(mPoint.X, 0, mPoint.X + 1, ClientHeight);
  if not TAtlasQueryEditPlan.ErrorAt(mErrors, TAtlasQueryEditDrawing.CharAt(Self, mPoint), mRange) then
  begin
    Exit;
  end;
  // Rechts vom Text nennt Windows das letzte Zeichen.
  mRect := TAtlasQueryEditDrawing.RangeRect(Self, mRange);
  if (mPoint.X >= mRect.Left) and (mPoint.X < mRect.Right) then
  begin
    AMessage.HintInfo.HintStr := TAtlasQueryEditStrings.ErrorHint(Copy(Text, mRange.Start + 1, mRange.Length),
      FRequests.Replacement(mRange));
    AMessage.HintInfo.CursorRect := Rect(mRect.Left, 0, mRect.Right, ClientHeight);
    if FRequests.Waiting then
    begin
      AMessage.HintInfo.ReshowTimeout := cReshowMs;
    end;
    AMessage.Result := 0;
  end;
end;

end.
