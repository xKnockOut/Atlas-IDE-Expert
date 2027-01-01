/// <summary>Dialog der Haltepunkte, die nicht greifen werden: Liste, Sprung zur Stelle und Wahl Verschieben, Starten
/// oder Abbrechen.</summary>
/// <remarks>
/// Haltepunkte, die nicht greifen werden (#577), Fensterteil (nur VCL):
///   Haltepunkte, die nicht greifen werden
///   3 Haltepunkte werden voraussichtlich nicht halten. Doppelklick springt …
///   ┌───────────────────────────────────────────────────────────────┐
///   │ Kunden.pas:42  Zeile ohne Code, nächste Codezeile 44          │
///   │ Kunden.pas:88  Inaktiver Zweig der bedingten Kompilierung (…) │
///   │ Werkzeug.pas:7 Unit gehört nicht zum gestarteten Projekt      │
///   └───────────────────────────────────────────────────────────────┘
///   [Auf nächste Codezeile verschieben (1)] [Trotzdem starten] [Abbrechen]
/// Vor dem Start (Launch) entscheidet der Dialog über den Start: Trotzdem
/// starten, Verschieben und starten, Abbrechen (Start unterbleibt). Aus dem
/// Befehl „Haltepunkte prüfen“ (Command) gibt es nur Verschieben und Schließen.
/// Doppelklick bzw. Eingabe auf einem Eintrag ruft AJump; der Dialog bleibt
/// offen. Zeilen zeigt er ab 1 wie der Editor.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheckView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  {$SCOPEDENUMS ON}
  TAtlasBreakpointCheckMode = (Launch, Command);
  /// <summary>Start: trotzdem starten bzw. schließen; Move: verschieben (und starten); Cancel: Start abbrechen.
  /// </summary>
  TAtlasBreakpointCheckChoice = (Start, Move, Cancel);
  {$SCOPEDENUMS OFF}

  TAtlasBreakpointJump = reference to procedure(const AProblem: TAtlasBreakpointProblem);

  TAtlasBreakpointCheckDialog = class(TAtlasDialog)
  private
    FDebug: TAtlasDebugLogic;
    FProblems: TAtlasBreakpointProblems;
    FMode: TAtlasBreakpointCheckMode;
    FJump: TAtlasBreakpointJump;
    FSummary: TLabel;
    FList: TListBox;
    FMove: TButton;
    FStart: TButton;
    FCancel: TButton;
    FChoice: TAtlasBreakpointCheckChoice;
    /// <summary>Legt die Zeile mit der Zusammenfassung an.</summary>
    procedure CreateSummary;
    /// <summary>Legt die Liste der Befunde an.</summary>
    procedure CreateList;
    /// <summary>Legt die Knöpfe „Verschieben“, „Trotzdem starten“ und „Abbrechen“ an.</summary>
    procedure CreateButtons;
    /// <summary>Doppelklick: springt zum Haltepunkt des Eintrags.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Eingabetaste: springt zum Haltepunkt des Eintrags.</summary>
    procedure ListKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Wahl „Verschieben“.</summary>
    procedure MoveClick(Sender: TObject);
    /// <summary>Wahl „Starten“.</summary>
    procedure StartClick(Sender: TObject);
    /// <summary>Wahl „Abbrechen“.</summary>
    procedure CancelClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Legt den Dialog für die Befunde AProblems an; AJump springt zu einem Eintrag.</summary>
    constructor CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent; const AProblems: TAtlasBreakpointProblems;
      AMode: TAtlasBreakpointCheckMode; const AJump: TAtlasBreakpointJump);
    /// <summary>Liste füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded). Einmal.</summary>
    procedure Fill;
    /// <summary>Eintrag AIndex anspringen (wie Doppelklick).</summary>
    procedure JumpTo(AIndex: Integer);
    /// <summary>Text eines Eintrags: „Kunden.pas:42  Zeile ohne Code, nächste Codezeile 44“.</summary>
    class function ProblemText(const AProblem: TAtlasBreakpointProblem): string; static;
    /// <summary>Grund allein, Zeilen ab 1.</summary>
    class function ReasonText(const AProblem: TAtlasBreakpointProblem): string; static;
    /// <summary>Zeigt den Dialog modal.</summary>
    class function Execute(ADebug: TAtlasDebugLogic; const AProblems: TAtlasBreakpointProblems;
      AMode: TAtlasBreakpointCheckMode;
      const AJump: TAtlasBreakpointJump): TAtlasBreakpointCheckChoice; static;
    /// <summary>Gewählte Antwort.</summary>
    property Choice: TAtlasBreakpointCheckChoice read FChoice;
    /// <summary>Zeile mit der Zusammenfassung.</summary>
    property SummaryLabel: TLabel read FSummary;
    /// <summary>Liste der Befunde.</summary>
    property ProblemList: TListBox read FList;
    /// <summary>Knopf „Verschieben“.</summary>
    property MoveButton: TButton read FMove;
    /// <summary>Knopf „Starten“.</summary>
    property StartButton: TButton read FStart;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts;

const
  cDialogWidth = 620;
  cSummaryHeight = 22;
  cListHeight = 220;

{ TAtlasBreakpointCheckDialog }

constructor TAtlasBreakpointCheckDialog.CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent;
  const AProblems: TAtlasBreakpointProblems;
  AMode: TAtlasBreakpointCheckMode; const AJump: TAtlasBreakpointJump);
begin
  FDebug := ADebug;
  inherited CreateDialog(AOwner, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckTitle),
    cDialogWidth);
  FProblems := AProblems;
  FMode := AMode;
  FJump := AJump;
  FChoice := TAtlasBreakpointCheckChoice.Cancel;
  if FMode = TAtlasBreakpointCheckMode.Command then
  begin
    // Schließen ohne Verschieben ist im Befehl „nichts tun“.
    FChoice := TAtlasBreakpointCheckChoice.Start;
  end;
  CreateSummary;
  CreateList;
  CreateButtons;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
  ActiveControl := FList;
end;

procedure TAtlasBreakpointCheckDialog.DoShow;
begin
  inherited;
  // Die Liste braucht ein Fenster: erst hier füllen.
  Fill;
end;

procedure TAtlasBreakpointCheckDialog.CreateSummary;
var
  mRow: TPanel;
begin
  mRow := AddRow(cSummaryHeight);
  FSummary := AddLabel(mRow, TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckSummary,
    [Length(FProblems)]));
  FSummary.ShowAccelChar := False;
end;

procedure TAtlasBreakpointCheckDialog.CreateList;
begin
  FList := AddList(cListHeight, 0);
  FList.OnDblClick := ListDblClick;
  FList.OnKeyPress := ListKeyPress;
end;

procedure TAtlasBreakpointCheckDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
  mMovable: Integer;
begin
  mButtons := AddButtonRow;
  mMovable := FDebug.BreakpointLogic.BreakpointCheck.Movable(FProblems);
  FMove := mButtons.AddButton(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckMove, [mMovable]));
  FMove.Enabled := mMovable > 0;
  FMove.OnClick := MoveClick;
  if FMode = TAtlasBreakpointCheckMode.Launch then
  begin
    FStart := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckStart),
      TAtlasButtonKind.Default);
    FStart.OnClick := StartClick;
    FCancel := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckCancel),
      TAtlasButtonKind.Cancel);
    FCancel.OnClick := CancelClick;
  end
  else
  begin
    FStart := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckClose),
      TAtlasButtonKind.Cancel);
    FStart.OnClick := StartClick;
  end;
end;

procedure TAtlasBreakpointCheckDialog.ListDblClick(Sender: TObject);
begin
  JumpTo(FList.ItemIndex);
end;

procedure TAtlasBreakpointCheckDialog.ListKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    JumpTo(FList.ItemIndex);
  end;
end;

procedure TAtlasBreakpointCheckDialog.MoveClick(Sender: TObject);
begin
  FChoice := TAtlasBreakpointCheckChoice.Move;
  ModalResult := mrRetry;
end;

procedure TAtlasBreakpointCheckDialog.StartClick(Sender: TObject);
begin
  FChoice := TAtlasBreakpointCheckChoice.Start;
  ModalResult := mrOk;
end;

procedure TAtlasBreakpointCheckDialog.CancelClick(Sender: TObject);
begin
  FChoice := TAtlasBreakpointCheckChoice.Cancel;
  ModalResult := mrCancel;
end;

procedure TAtlasBreakpointCheckDialog.Fill;
var
  mProblem: TAtlasBreakpointProblem;
begin
  if FList.Items.Count > 0 then
  begin
    Exit;
  end;
  FList.Items.BeginUpdate;
  try
    for mProblem in FProblems do
    begin
      FList.Items.Add(ProblemText(mProblem));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.ItemIndex := 0;
  end;
end;

procedure TAtlasBreakpointCheckDialog.JumpTo(AIndex: Integer);
begin
  if Assigned(FJump) and (AIndex >= 0) and (AIndex <= High(FProblems)) then
  begin
    FJump(FProblems[AIndex]);
  end;
end;

class function TAtlasBreakpointCheckDialog.ProblemText(const AProblem: TAtlasBreakpointProblem): string;
begin
  Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckProblemLine,
    [ExtractFileName(AProblem.FileName.Replace('/', PathDelim)), AProblem.Line + 1, ReasonText(AProblem)]);
end;

class function TAtlasBreakpointCheckDialog.ReasonText(const AProblem: TAtlasBreakpointProblem): string;
begin
  case AProblem.Reason of
    TAtlasBreakpointReason.NoCode:
      if AProblem.CanMove then
      begin
        Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckNoCodeNext,
          [AProblem.NextLine + 1]);
      end
      else
      begin
        Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckNoCode);
      end;
    TAtlasBreakpointReason.Inactive:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckInactive, [AProblem.Detail]);
    TAtlasBreakpointReason.NoDebugInfo:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckNoDebugInfo, [AProblem.Detail]);
    TAtlasBreakpointReason.NotInProject:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckNotInProject);
  else
    Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckUnreadable);
  end;
end;

class function TAtlasBreakpointCheckDialog.Execute(ADebug: TAtlasDebugLogic;
  const AProblems: TAtlasBreakpointProblems;
  AMode: TAtlasBreakpointCheckMode; const AJump: TAtlasBreakpointJump): TAtlasBreakpointCheckChoice;
var
  mDialog: TAtlasBreakpointCheckDialog;
begin
  mDialog := TAtlasBreakpointCheckDialog.CreateDialog(ADebug, nil, AProblems, AMode, AJump);
  try
    mDialog.ShowModal;
    Result := mDialog.Choice;
  finally
    mDialog.Free;
  end;
end;

end.
