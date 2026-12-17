/// <summary>Kontrollkästchen, dessen Text umbricht und dessen Höhe der Breite folgt (#3554).</summary>
/// <remarks>
/// Kontrollkästchen, dessen Text umbricht und dessen Höhe der Breite folgt (#3554).
/// Ein TCheckBox fester Höhe schneidet einen Text, der breiter ist als das Kästchen, rechts ab (Optionsseite,
/// angedockt oder in einem schmalen Optionsdialog). Mit WordWrap bricht Windows (und der Stil der IDE) den Text
/// zwar um, die Höhe bleibt aber bei einer Zeile. Wie TAtlasWrapLabel:
/// - Resize rechnet die Höhe neu, sobald sich die Breite geändert hat. Das geschieht im selben Durchgang des
///   Ausrichtens (alTop liest die Höhe nach dem SetBounds), daher keine verworfene Nachforderung.
/// - Neuer Text oder neue Schrift rechnen ebenfalls neu.
/// - Die neue Höhe ändert die Breite nicht, daher kein zweiter Durchlauf.</remarks>
unit Atlas.Vcl.Controls.WrapCheckBox;

interface

uses
  System.Classes,
  Winapi.Messages,
  // CM_TEXTCHANGED und CM_FONTCHANGED stehen in Delphi in Vcl.Controls (FPC/LCL anders).
  Vcl.Controls,
  Vcl.StdCtrls;

type
  TAtlasWrapCheckBox = class(TCheckBox)
  public const
    /// <summary>Platz links für das Kästchen und den Abstand zum Text (logische Pixel, 96 dpi).</summary>
    cBoxSpace = 20;
    /// <summary>Höhe eines einzeiligen Kästchens (wie die VCL-Vorgabe) und Rand um einen mehrzeiligen Text.</summary>
    cLineHeight = 17;
    cTextMargin = 2;
  private
    FFitWidth: Integer;
    FFitting: Boolean;
    /// <summary>Neuer Text: Höhe an die umbrochene Beschriftung anpassen.</summary>
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    /// <summary>Neue Schrift: Höhe an die umbrochene Beschriftung anpassen.</summary>
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    /// <summary>Höhe für den Text bei der aktuellen Breite.</summary>
    procedure FitHeight;
    /// <summary>Höhe, die der Text bei der Breite AWidth braucht (ohne sie zu setzen).</summary>
    function NeededHeight(AWidth: Integer): Integer;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math;

{ TAtlasWrapCheckBox }

constructor TAtlasWrapCheckBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  WordWrap := True;
  FFitWidth := -1;
end;

function TAtlasWrapCheckBox.NeededHeight(AWidth: Integer): Integer;
var
  mText: string;
  mRect: TRect;
  mLine: TRect;
  mDC: HDC;
  mOld: HGDIOBJ;
begin
  Result := ScaleValue(cLineHeight);
  mText := Caption;
  if mText = '' then
  begin
    Exit;
  end;
  mRect := TRect.Create(0, 0, Max(1, AWidth - ScaleValue(cBoxSpace)), 0);
  mDC := GetDC(0);
  try
    mOld := SelectObject(mDC, Font.Handle);
    try
      DrawText(mDC, PChar(mText), Length(mText), mRect, DT_CALCRECT or DT_WORDBREAK or DT_EXPANDTABS);
      // Höhe einer Textzeile: Passt der Text in eine Zeile, bleibt die Höhe des einzeiligen Kästchens (unter
      // Delphi ist die Zeile der IDE-Schrift 15 px hoch, mit Rand also höher als cLineHeight).
      mLine := TRect.Create(0, 0, 0, 0);
      DrawText(mDC, 'Wg', 2, mLine, DT_CALCRECT or DT_SINGLELINE);
    finally
      SelectObject(mDC, mOld);
    end;
  finally
    ReleaseDC(0, mDC);
  end;
  if mRect.Bottom > mLine.Bottom then
  begin
    Result := Max(Result, mRect.Bottom + 2 * ScaleValue(cTextMargin));
  end;
end;

procedure TAtlasWrapCheckBox.FitHeight;
var
  mHeight: Integer;
begin
  if FFitting or (Width <= 0) then
  begin
    Exit;
  end;
  mHeight := NeededHeight(Width);
  if mHeight = Height then
  begin
    Exit;
  end;
  FFitting := True;
  try
    Height := mHeight;
  finally
    FFitting := False;
  end;
end;

procedure TAtlasWrapCheckBox.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
  // Delphi ruft Resize nur mit Fenster (WM_SIZE); ohne Fenster hier nachrechnen.
  if not HandleAllocated and (Width <> FFitWidth) then
  begin
    FFitWidth := Width;
    FitHeight;
  end;
end;

procedure TAtlasWrapCheckBox.Resize;
begin
  inherited Resize;
  if Width <> FFitWidth then
  begin
    FFitWidth := Width;
    FitHeight;
  end;
end;

procedure TAtlasWrapCheckBox.CMTextChanged(var Message: TMessage);
begin
  inherited;
  FitHeight;
end;

procedure TAtlasWrapCheckBox.CMFontChanged(var Message: TMessage);
begin
  inherited;
  FitHeight;
end;

end.
