/// <summary>Leiste „Fortlaufende Werte“ über dem Editor: Start, Schritt, Format, „umgekehrt“, Vorschau und
/// „Übernehmen“.</summary>
/// <remarks>
/// Leiste „Fortlaufende Werte“ über dem Editor (#2559): Start, Schritt, Format, „umgekehrt“, die Vorschau der Werte
/// und „Übernehmen“. Enter in einem Feld übernimmt, Esc schließt. Beschriftungen und Vorschau zeichnet die Leiste
/// selbst (TAtlasEditorBar); was geschieht, entscheidet Atlas.IDE.Editor.MultiCursor.Hosting.Sequence über die
/// Ereignisse.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.SequenceBar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.EditorBar;

type
  TAtlasCaretSequenceBar = class(TAtlasEditorBar)
  private const
    cBarHeight = 30;
    cPad = 8;
    cGap = 6;
    cStartWidth = 70;
    cStepWidth = 50;
    cFormatWidth = 100;
    cReverseWidth = 100;
    cApplyWidth = 100;
  private type
    {$SCOPEDENUMS ON}
    TCaptionId = (Title, Start, Step, Format);
    {$SCOPEDENUMS OFF}
  private
    FStart: TEdit;
    FStep: TEdit;
    FFormat: TComboBox;
    FReverse: TCheckBox;
    FApply: TButton;
    FCaptionX: array[TCaptionId] of Integer;
    FPreviewLeft: Integer;
    FPreview: string;
    FValid: Boolean;
    FOnChanged: TProc;
    FOnApply: TProc;
    FOnCancel: TProc;
    /// <summary>Felder und Knopf nach der Breite der Beschriftungen anordnen; braucht ein Fenster.</summary>
    procedure Layout;
    /// <summary>Beschriftung AId in der Sprache von Atlas.</summary>
    function CaptionText(AId: TCaptionId): string;
    /// <summary>Eine Eingabe hat sich geändert: OnChanged auslösen.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>„Übernehmen“: OnApply auslösen.</summary>
    procedure ApplyClicked(Sender: TObject);
    /// <summary>Enter in einem Feld übernimmt die Werte, wenn die Eingaben gültig sind.</summary>
    procedure FieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  protected
    class function BaseHeight: Integer; override;
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Felder vorbelegen: Startwert, Schritt 1, Format 0, nicht umgekehrt.</summary>
    procedure Reset(AStart: Int64);
    /// <summary>Vorschau der Werte bzw. Grund, warum es keine gibt (AValid = False).</summary>
    procedure SetPreview(const AText: string; AValid: Boolean);
    /// <summary>Fokus in das Startfeld (nach dem Anzeigen).</summary>
    procedure FocusStart;
    /// <summary>Eingegebener Startwert.</summary>
    function StartText: string;
    /// <summary>Eingegebener Schritt.</summary>
    function StepText: string;
    /// <summary>Gewähltes Format.</summary>
    function FormatText: string;
    /// <summary>Werte vom letzten zum ersten?</summary>
    function Reverse: Boolean;
    /// <summary>Ein Feld hat sich geändert: Vorschau neu.</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
    /// <summary>Enter oder „Übernehmen“.</summary>
    property OnApply: TProc read FOnApply write FOnApply;
    /// <summary>Esc.</summary>
    property OnCancel: TProc read FOnCancel write FOnCancel;
  end;

implementation

uses
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.IDE.Editor.MultiCursor.Hosting.Texts;

const
  cFormats: array[0..7] of string = ('0', '00', '000', '$0', '$00', 'A', 'a', 'Item#');

{ TAtlasCaretSequenceBar }

constructor TAtlasCaretSequenceBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FStart := TEdit.Create(Self);
  FStart.Parent := Self;
  FStart.OnChange := Changed;
  FStart.OnKeyDown := FieldKeyDown;
  FStep := TEdit.Create(Self);
  FStep.Parent := Self;
  FStep.OnChange := Changed;
  FStep.OnKeyDown := FieldKeyDown;
  FFormat := TComboBox.Create(Self);
  FFormat.Parent := Self;
  FFormat.Style := csDropDown;
  FFormat.Hint := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceFormatHint);
  FFormat.ShowHint := True;
  FFormat.OnChange := Changed;
  FFormat.OnKeyDown := FieldKeyDown;
  FReverse := TCheckBox.Create(Self);
  FReverse.Parent := Self;
  FReverse.Caption := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceReverse);
  FReverse.OnClick := Changed;
  FReverse.OnKeyDown := FieldKeyDown;
  FApply := TButton.Create(Self);
  FApply.Parent := Self;
  FApply.Caption := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceApply);
  FApply.Hint := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceApplyHint);
  FApply.ShowHint := True;
  FApply.OnClick := ApplyClicked;
  FApply.OnKeyDown := FieldKeyDown;
  FValid := True;
end;

class function TAtlasCaretSequenceBar.BaseHeight: Integer;
begin
  Result := cBarHeight;
end;

procedure TAtlasCaretSequenceBar.CreateWnd;
var
  mFormat: string;
  mText: string;
begin
  inherited CreateWnd;
  // Einträge einer Auswahlliste brauchen ein Fenster.
  mText := FFormat.Text;
  if FFormat.Items.Count = 0 then
  begin
    for mFormat in cFormats do
    begin
      FFormat.Items.Add(mFormat);
    end;
  end;
  FFormat.Text := mText;
  Layout;
end;

function TAtlasCaretSequenceBar.CaptionText(AId: TCaptionId): string;
begin
  case AId of
    TCaptionId.Title:
      Result := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceTitle);
    TCaptionId.Start:
      Result := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceStart);
    TCaptionId.Step:
      Result := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceStep);
  else
    Result := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceFormat);
  end;
end;

/// <summary>AControl ab ALeft mit AWidth, senkrecht mittig in ABarHeight; liefert die Kante dahinter.</summary>
function PlaceControl(AControl: TControl; ALeft, AWidth, ABarHeight: Integer): Integer;
begin
  AControl.SetBounds(ALeft, (ABarHeight - AControl.Height) div 2, AWidth, AControl.Height);
  Result := ALeft + AWidth;
end;

procedure TAtlasCaretSequenceBar.Layout;
var
  mX: Integer;
begin
  // Text messen braucht ein Fenster; CreateWnd und Resize holen es nach.
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mX := Scale(cPad);
  FCaptionX[TCaptionId.Title] := mX;
  Inc(mX, Canvas.TextWidth(CaptionText(TCaptionId.Title)) + Scale(cGap) * 2);
  FCaptionX[TCaptionId.Start] := mX;
  Inc(mX, Canvas.TextWidth(CaptionText(TCaptionId.Start)) + Scale(cGap));
  mX := PlaceControl(FStart, mX, Scale(cStartWidth), ClientHeight) + Scale(cGap);
  FCaptionX[TCaptionId.Step] := mX;
  Inc(mX, Canvas.TextWidth(CaptionText(TCaptionId.Step)) + Scale(cGap));
  mX := PlaceControl(FStep, mX, Scale(cStepWidth), ClientHeight) + Scale(cGap);
  FCaptionX[TCaptionId.Format] := mX;
  Inc(mX, Canvas.TextWidth(CaptionText(TCaptionId.Format)) + Scale(cGap));
  mX := PlaceControl(FFormat, mX, Scale(cFormatWidth), ClientHeight) + Scale(cGap);
  mX := PlaceControl(FReverse, mX, Scale(cReverseWidth), ClientHeight) + Scale(cGap);
  FPreviewLeft := mX;
  PlaceControl(FApply, Max(mX, ClientWidth - Scale(cPad) - Scale(cApplyWidth)), Scale(cApplyWidth), ClientHeight);
end;

procedure TAtlasCaretSequenceBar.Resize;
begin
  inherited Resize;
  Layout;
end;

procedure TAtlasCaretSequenceBar.Paint;
var
  mId: TCaptionId;
  mRect: TRect;
  mText: string;
begin
  PaintChrome(False);
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  for mId := Low(TCaptionId) to High(TCaptionId) do
  begin
    Canvas.Font.Color := TColor(Colors.Text);
    if mId = TCaptionId.Title then
    begin
      Canvas.Font.Color := TColor(Colors.Accent);
    end;
    mText := CaptionText(mId);
    mRect := Rect(FCaptionX[mId], 0, FCaptionX[mId] + Canvas.TextWidth(mText), ClientHeight);
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfNoPrefix]);
  end;
  // Vorschau zwischen „umgekehrt“ und „Übernehmen“, abgeschnitten.
  mRect := Rect(FPreviewLeft, 0, FApply.Left - Scale(cGap), ClientHeight);
  if mRect.Right > mRect.Left then
  begin
    Canvas.Font.Color := TColor(Colors.Muted);
    if not FValid then
    begin
      Canvas.Font.Color := TColor(Colors.Error);
    end;
    mText := FPreview;
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  end;
end;

procedure TAtlasCaretSequenceBar.Reset(AStart: Int64);
begin
  FStart.Text := IntToStr(AStart);
  FStep.Text := '1';
  FFormat.Text := cFormats[0];
  FReverse.Checked := False;
end;

procedure TAtlasCaretSequenceBar.SetPreview(const AText: string; AValid: Boolean);
begin
  FPreview := AText;
  FValid := AValid;
  FApply.Enabled := AValid;
  Invalidate;
end;

procedure TAtlasCaretSequenceBar.FocusStart;
begin
  if FStart.CanFocus and Showing then
  begin
    FStart.SetFocus;
    FStart.SelectAll;
  end;
end;

function TAtlasCaretSequenceBar.StartText: string;
begin
  Result := FStart.Text;
end;

function TAtlasCaretSequenceBar.StepText: string;
begin
  Result := FStep.Text;
end;

function TAtlasCaretSequenceBar.FormatText: string;
begin
  Result := FFormat.Text;
end;

function TAtlasCaretSequenceBar.Reverse: Boolean;
begin
  Result := FReverse.Checked;
end;

/// <summary>AEvent rufen, wenn gesetzt.</summary>
procedure Fire(const AEvent: TProc);
begin
  if Assigned(AEvent) then
  begin
    AEvent();
  end;
end;

procedure TAtlasCaretSequenceBar.Changed(Sender: TObject);
begin
  Fire(FOnChanged);
end;

procedure TAtlasCaretSequenceBar.ApplyClicked(Sender: TObject);
begin
  Fire(FOnApply);
end;

procedure TAtlasCaretSequenceBar.FieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) and not FFormat.DroppedDown then
  begin
    Key := 0;
    if FValid then
    begin
      ApplyClicked(Sender);
    end;
  end
  else if (Key = VK_ESCAPE) and not FFormat.DroppedDown then
  begin
    Key := 0;
    Fire(FOnCancel);
  end;
end;

end.
