/// <summary>Zeilen „Hinweise“ unter der Beschreibung im Dialog „Issue anlegen“, je Hinweis mit Knopf.</summary>
/// <remarks>
/// Zeilen „Hinweise“ unter der Beschreibung im Dialog „Issue anlegen“ (#2646): je Hinweis eine Zeile mit Zeichen
/// (⚠ bzw. ✓), Text und Knopf.
/// - Die Zeilen folgen der Eingabe verzögert: Restart startet eine Uhr neu, nach cDelayMs ohne weitere Eingabe kommt
///   OnDue, und der Dialog gibt die neuen Hinweise an ShowHints. Neu gebaut werden sie nur, wenn sich etwas ändert, und
///   nie aus dem Klick heraus (der gedrückte Knopf ginge sonst in seinem eigenen Ereignis).
/// - Ein Knopf meldet nur seinen Hinweis (OnFix); was er tut, entscheidet der Dialog.
/// - Ohne Hinweise ist die Zeile 0 hoch.
/// TAtlasUndoableText ersetzt den Text eines Eingabefelds so, dass Strg+Z ihn zurückholt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueHints;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints;

type
  /// <summary>Knopf zum Hinweis AHint gedrückt.</summary>
  TAtlasNewIssueHintEvent = procedure(const AHint: TAtlasNewIssueHint) of object;

  /// <summary>Die Zeilen „Hinweise“.</summary>
  TAtlasNewIssueHintRow = class(TPanel)
  public const
    /// <summary>Wartezeit nach der letzten Eingabe.</summary>
    cDelayMs = 400;
    /// <summary>Höchstens so viele Hinweise auf einmal; die übrigen rücken nach.</summary>
    cMaxLines = 5;
  private
    FHints: TArray<TAtlasNewIssueHint>;
    FLines: TArray<TLabel>;
    FButtons: TArray<TButton>;
    FTimer: TTimer;
    FOnFix: TAtlasNewIssueHintEvent;
    FOnDue: TNotifyEvent;
    /// <summary>Läuft die Uhr?</summary>
    function GetWaiting: Boolean;
    /// <summary>Uhr abgelaufen.</summary>
    procedure TimerDue(Sender: TObject);
    /// <summary>Hinweis des gedrückten Knopfs melden.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Knopf zum Hinweis AIndex am rechten Ende seiner Zeile; nil ohne Knopf.</summary>
    function NewButton(AIndex: Integer): TButton;
    /// <summary>Text zum Hinweis AIndex ab ALeft bis zum Knopf.</summary>
    function NewLine(AIndex, ALeft: Integer): TLabel;
  public
    /// <summary>Leere Zeile mit angehaltener Uhr.</summary>
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Uhr neu starten: Es wurde etwas eingegeben.</summary>
    procedure Restart;
    /// <summary>Wartezeit beenden: Uhr anhalten und OnDue.</summary>
    procedure Elapse;
    /// <summary>Hinweise AHints übernehmen; True, wenn sich die Zeilen ändern. Dann erst die Höhe (NeededHeight) setzen
    /// und danach Rebuild.</summary>
    function Accept(const AHints: TArray<TAtlasNewIssueHint>): Boolean;
    /// <summary>Steuerelemente zu den übernommenen Hinweisen neu bauen, Texte ab ALeft (skaliert). Die Zeile hat dabei
    /// schon ihre Höhe: Rechte Anker gelten nicht, solange sie 0 ist.</summary>
    procedure Rebuild(ALeft: Integer);
    /// <summary>Höhe für die übernommenen Hinweise; 0 ohne.</summary>
    function NeededHeight: Integer;
    /// <summary>Text der Zeile zu AHint, mit Zeichen.</summary>
    class function LineText(const AHint: TAtlasNewIssueHint): string; static;
    /// <summary>Beschriftung des Knopfs zu AHint; '' ohne Knopf.</summary>
    class function ButtonText(const AHint: TAtlasNewIssueHint): string; static;
    /// <summary>Texte, je Hinweis einer.</summary>
    property Lines: TArray<TLabel> read FLines;
    /// <summary>Knöpfe, je Hinweis einer; nil ohne.</summary>
    property Buttons: TArray<TButton> read FButtons;
    /// <summary>Läuft die Wartezeit nach einer Eingabe?</summary>
    property Waiting: Boolean read GetWaiting;
    /// <summary>Knopf eines Hinweises gedrückt.</summary>
    property OnFix: TAtlasNewIssueHintEvent read FOnFix write FOnFix;
    /// <summary>Seit cDelayMs keine Eingabe mehr: Hinweise neu berechnen.</summary>
    property OnDue: TNotifyEvent read FOnDue write FOnDue;
  end;

  /// <summary>Text eines Eingabefelds ersetzen und dabei „Rückgängig“ erhalten.</summary>
  TAtlasUndoableText = class
  public
    /// <summary>Ganzen Text von AEdit durch AText (Zeilen mit #10) ersetzen, Schreibmarke an der ersten Änderung;
    /// Strg+Z holt den alten zurück. Nichts, wenn er schon dasteht.</summary>
    class procedure Replace(AEdit: TCustomEdit; const AText: string); static;
    /// <summary>Text von AEdit mit #10 zwischen den Zeilen.</summary>
    class function Get(AEdit: TCustomEdit): string; static;
    /// <summary>Schreibmarke ans Ende der Zeile ALine (ab 0, höchstens die letzte) und AEdit fokussieren.</summary>
    class procedure GoToLine(AEdit: TCustomEdit; ALine: Integer); static;
    /// <summary>AEdit fokussieren, wenn sein Fenster gerade zu sehen ist.</summary>
    class procedure Focus(AEdit: TWinControl); static;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Winapi.Messages,
  Winapi.Windows,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Text.Lines,
  Atlas.Vcl.Theme.Service;

const
  cGap = 8;
  cTop = 2;
  cLineHeight = 26;
  cButtonHeight = 24;
  cButtonExtra = 32;
  cButtonMinWidth = 75;
  cLabelTop = 4;
  cLabelHeight = 18;
  cTextIds: array[TAtlasNewIssueHintKind] of TAtlasNewIssueTextId = (TAtlasNewIssueTextId.HintFieldEmpty,
    TAtlasNewIssueTextId.HintVersionMissing, TAtlasNewIssueTextId.HintStepsMissing,
    TAtlasNewIssueTextId.HintStepsUnnumbered, TAtlasNewIssueTextId.HintExpectedMissing,
    TAtlasNewIssueTextId.HintActualMissing, TAtlasNewIssueTextId.HintPrivateData,
    TAtlasNewIssueTextId.HintStepsNumbered);

{ TAtlasUndoableText }

class function TAtlasUndoableText.Get(AEdit: TCustomEdit): string;
begin
  Result := StringReplace(AEdit.Text, #13#10, #10, [rfReplaceAll]);
end;

class procedure TAtlasUndoableText.Replace(AEdit: TCustomEdit; const AText: string);
var
  mOld, mText: string;
  mSame: Integer;
begin
  if Get(AEdit) = AText then
  begin
    Exit;
  end;
  mOld := AEdit.Text;
  mText := StringReplace(AText, #10, #13#10, [rfReplaceAll]);
  mSame := 0;
  while (mSame < Min(Length(mOld), Length(mText))) and (mOld[mSame + 1] = mText[mSame + 1]) do
  begin
    Inc(mSame);
  end;
  AEdit.SelectAll;
  // Text und SelText der VCL löschen den Rückgängig-Puffer des Felds; EM_REPLACESEL mit 1 behält ihn.
  SendMessage(AEdit.Handle, EM_REPLACESEL, 1, LPARAM(PChar(mText)));
  AEdit.SelStart := mSame;
  SendMessage(AEdit.Handle, EM_SCROLLCARET, 0, 0);
end;

class procedure TAtlasUndoableText.GoToLine(AEdit: TCustomEdit; ALine: Integer);
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build(AEdit.Text);
  AEdit.SelStart := mTable.LineContentEnd(Min(ALine, mTable.LineCount - 1));
  SendMessage(AEdit.Handle, EM_SCROLLCARET, 0, 0);
  Focus(AEdit);
end;

class procedure TAtlasUndoableText.Focus(AEdit: TWinControl);
begin
  if AEdit.CanFocus and AEdit.Showing then
  begin
    AEdit.SetFocus;
  end;
end;

{ TAtlasNewIssueHintRow }

constructor TAtlasNewIssueHintRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerDue;
end;

destructor TAtlasNewIssueHintRow.Destroy;
begin
  FHints := nil;
  FLines := nil;
  FButtons := nil;
  inherited Destroy;
end;

procedure TAtlasNewIssueHintRow.Restart;
begin
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

function TAtlasNewIssueHintRow.GetWaiting: Boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TAtlasNewIssueHintRow.TimerDue(Sender: TObject);
begin
  Elapse;
end;

procedure TAtlasNewIssueHintRow.Elapse;
begin
  FTimer.Enabled := False;
  if Assigned(FOnDue) then
  begin
    FOnDue(Self);
  end;
end;

procedure TAtlasNewIssueHintRow.ButtonClick(Sender: TObject);
begin
  if Assigned(FOnFix) then
  begin
    FOnFix(FHints[(Sender as TButton).Tag]);
  end;
end;

class function TAtlasNewIssueHintRow.LineText(const AHint: TAtlasNewIssueHint): string;
begin
  if AHint.IsEmptySection then
  begin
    Exit(TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.HintSectionEmpty, [AHint.Detail]));
  end;
  Result := TAtlasNewIssueStrings.Text(cTextIds[AHint.Kind]);
  if AHint.Kind in [TAtlasNewIssueHintKind.FieldEmpty, TAtlasNewIssueHintKind.PrivateData] then
  begin
    Result := Format(Result, [AHint.Detail]);
  end;
end;

class function TAtlasNewIssueHintRow.ButtonText(const AHint: TAtlasNewIssueHint): string;
begin
  Result := '';
  if not AHint.Fixable then
  begin
    Exit;
  end;
  if AHint.IsEmptySection or (AHint.Kind = TAtlasNewIssueHintKind.FieldEmpty) then
  begin
    Exit(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.HintGoTo));
  end;
  case AHint.Kind of
    TAtlasNewIssueHintKind.VersionMissing:
      Result := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.HintInsertVersion, [AHint.Detail]);
    TAtlasNewIssueHintKind.StepsUnnumbered:
      Result := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.HintNumber);
    TAtlasNewIssueHintKind.PrivateData:
      Result := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.HintAnonymize);
  else
    Result := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.HintInsertSection);
  end;
end;

function TAtlasNewIssueHintRow.NewButton(AIndex: Integer): TButton;
var
  mMeasure: TLabel;
begin
  Result := nil;
  if not FHints[AIndex].Fixable then
  begin
    Exit;
  end;
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := ButtonText(FHints[AIndex]);
  Result.Tag := AIndex;
  Result.OnClick := ButtonClick;
  // Breite aus dem Text; ein Knopf misst ihn nicht selbst.
  mMeasure := TLabel.Create(Self);
  try
    mMeasure.Parent := Self;
    mMeasure.ShowAccelChar := False;
    mMeasure.Caption := Result.Caption;
    Result.Width := Max(mMeasure.Width + ScaleValue(cButtonExtra), ScaleValue(cButtonMinWidth));
  finally
    mMeasure.Free;
  end;
  Result.Height := ScaleValue(cButtonHeight);
  Result.Top := ScaleValue(cTop + AIndex * cLineHeight);
  Result.Left := Width - Result.Width - ScaleValue(cGap);
  Result.Anchors := [akTop, akRight];
end;

function TAtlasNewIssueHintRow.NewLine(AIndex, ALeft: Integer): TLabel;
var
  mRight: Integer;
  mKind: TAtlasSignalKind;
begin
  mRight := Width - ScaleValue(cGap);
  if FButtons[AIndex] <> nil then
  begin
    mRight := FButtons[AIndex].Left - ScaleValue(cGap);
  end;
  Result := TLabel.Create(Self);
  Result.AutoSize := False;
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
  Result.Parent := Self;
  Result.SetBounds(ALeft, ScaleValue(cTop + cLabelTop + AIndex * cLineHeight), Max(0, mRight - ALeft),
    ScaleValue(cLabelHeight));
  Result.Anchors := [akLeft, akTop, akRight];
  Result.Caption := LineText(FHints[AIndex]);
  Result.Hint := Result.Caption;
  Result.ShowHint := True;
  mKind := TAtlasSignalKind.Warn;
  if FHints[AIndex].Kind = TAtlasNewIssueHintKind.StepsNumbered then
  begin
    mKind := TAtlasSignalKind.Ok;
  end;
  TAtlasUiTheme.UseFontColor(Result, TAtlasUiTheme.TextColor(mKind));
end;

procedure TAtlasNewIssueHintRow.Rebuild(ALeft: Integer);
var
  mCaption: TLabel;
  mIndex: Integer;
begin
  while ControlCount > 0 do
  begin
    Controls[0].Free;
  end;
  FLines := nil;
  FButtons := nil;
  SetLength(FLines, Length(FHints));
  SetLength(FButtons, Length(FHints));
  if Length(FHints) = 0 then
  begin
    Exit;
  end;
  mCaption := TLabel.Create(Self);
  mCaption.Parent := Self;
  mCaption.Left := ScaleValue(cGap);
  mCaption.Top := ScaleValue(cTop + cLabelTop);
  mCaption.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueHints);
  for mIndex := 0 to High(FHints) do
  begin
    FButtons[mIndex] := NewButton(mIndex);
    FLines[mIndex] := NewLine(mIndex, ALeft);
  end;
end;

function TAtlasNewIssueHintRow.Accept(const AHints: TArray<TAtlasNewIssueHint>): Boolean;
var
  mHints: TArray<TAtlasNewIssueHint>;
  mIndex: Integer;
begin
  mHints := Copy(AHints, 0, cMaxLines);
  Result := Length(mHints) <> Length(FHints);
  for mIndex := 0 to Min(High(mHints), High(FHints)) do
  begin
    Result := Result or not mHints[mIndex].SameAs(FHints[mIndex]);
  end;
  // Auch ohne sichtbare Änderung: Die Zeilennummern der Abschnitte wandern beim Tippen.
  FHints := mHints;
end;

function TAtlasNewIssueHintRow.NeededHeight: Integer;
begin
  Result := 0;
  if Length(FHints) > 0 then
  begin
    Result := ScaleValue(cTop + Length(FHints) * cLineHeight);
  end;
end;

end.
