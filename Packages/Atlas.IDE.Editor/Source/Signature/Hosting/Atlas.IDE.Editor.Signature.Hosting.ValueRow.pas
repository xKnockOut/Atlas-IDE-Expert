/// <summary>Wertezeile des Parameter-Hints auf der Zeichenfläche: erlaubte Werte, gekürzt auf die Breite des
/// Hints.</summary>
/// <remarks>
/// Wertezeile des Parameter-Hints (#2584) auf der Zeichenfläche: „Werte: a · b · c · +4“ unter den Überladungen,
/// gekürzt auf die Breite des Hints (Auswahl über IAtlasSignatureRules.ValueChips), Standardwert halbfett in
/// Akzentfarbe, „+n“ gedämpft. Ein Klick auf einen Wert meldet OnValue mit dem einzusetzenden Text ([Wert] bei
/// Mengen). Der Hint setzt vor jedem Aufruf die UI-Schrift auf die Zeichenfläche.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.ValueRow;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureValueRow = class(TComponent)
  private
    FEnabled: Boolean;
    FChips: TArray<TAtlasSignatureValueChip>;
    FRects: TArray<TRect>;
    FOnValue: TProc<string>;
    /// <summary>Einträge in ABounds zeichnen, den Standardwert halbfett, und ihre Flächen merken.</summary>
    procedure PaintChips(ACanvas: TCanvas; const ABounds: TRect; const AColors: TAtlasColors);
  public
    /// <summary>Einträge für AParameter in AAvailable Bildpunkten neu bestimmen; leer, wenn abgeschaltet.</summary>
    procedure Prepare(ACanvas: TCanvas; const AValues: TAtlasSignatureValues; AParameter, AAvailable: Integer;
      const ARules: IAtlasSignatureRules);
    /// <summary>Einträge vergessen.</summary>
    procedure Clear;
    /// <summary>Gibt es Einträge?</summary>
    function Visible: Boolean;
    /// <summary>Höhe der Zeile: ARowHeight mit Einträgen, sonst 0.</summary>
    function Height(ARowHeight: Integer): Integer;
    /// <summary>Breite der ganzen Zeile in der Schrift von ACanvas.</summary>
    function Width(ACanvas: TCanvas): Integer;
    /// <summary>Zeile in ABounds (links beginnend, senkrecht mittig) in der Schrift AFont zeichnen und die Flächen
    /// der Einträge merken; die Schrift von ACanvas bleibt.</summary>
    procedure Paint(ACanvas: TCanvas; AFont: TFont; const ABounds: TRect; const AColors: TAtlasColors);
    /// <summary>Eintrag unter APoint; -1 ohne.</summary>
    function IndexAt(const APoint: TPoint): Integer;
    /// <summary>Fläche des Eintrags AIndex; leer ohne.</summary>
    function ChipRect(AIndex: Integer): TRect;
    /// <summary>Klick auf den Eintrag AIndex: OnValue mit seinem Text; False bei „+n“ oder ohne Eintrag.</summary>
    function Pick(AIndex: Integer): Boolean;
    /// <summary>Zeile für die Sprachausgabe; '' ohne Einträge.</summary>
    function Spoken: string;
    /// <summary>Wertezeile zeigen (completion.parameterValues).</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Klick auf einen Eintrag liefert seinen Text.</summary>
    property OnValue: TProc<string> read FOnValue write FOnValue;
    /// <summary>Gezeigte Einträge.</summary>
    property Chips: TArray<TAtlasSignatureValueChip> read FChips;
  end;

implementation

uses
  System.UITypes,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Editor.Signature.Hosting.Texts;

const
  cSeparator = ' · ';

function PrefixText: string;
begin
  Result := TAtlasSignatureUiTexts.Text(TAtlasSignatureUiTextId.ValuesPrefix) + ' ';
end;

/// <summary>Farbe eines Eintrags: Standardwert Akzent, „+n“ gedämpft, sonst Text.</summary>
function ChipColor(const AChip: TAtlasSignatureValueChip; const AColors: TAtlasColors): TColor;
begin
  if AChip.IsDefault then
  begin
    Result := ToColor(AColors.Accent);
  end
  else if AChip.Insert = '' then
  begin
    Result := ToColor(AColors.Muted);
  end
  else
  begin
    Result := ToColor(AColors.Text);
  end;
end;

{ TAtlasSignatureValueRow }

procedure TAtlasSignatureValueRow.Prepare(ACanvas: TCanvas; const AValues: TAtlasSignatureValues;
  AParameter, AAvailable: Integer; const ARules: IAtlasSignatureRules);
begin
  Clear;
  if not FEnabled or (ARules = nil) then
  begin
    Exit;
  end;
  FChips := ARules.ValueChips(AValues, AParameter, AAvailable - ACanvas.TextWidth(PrefixText),
    ACanvas.TextWidth(cSeparator),
    function(const AText: string): Integer
    begin
      Result := ACanvas.TextWidth(AText);
    end);
  SetLength(FRects, Length(FChips));
end;

procedure TAtlasSignatureValueRow.Clear;
begin
  FChips := nil;
  FRects := nil;
end;

function TAtlasSignatureValueRow.Visible: Boolean;
begin
  Result := Length(FChips) > 0;
end;

function TAtlasSignatureValueRow.Height(ARowHeight: Integer): Integer;
begin
  Result := 0;
  if Visible then
  begin
    Result := ARowHeight;
  end;
end;

function TAtlasSignatureValueRow.Width(ACanvas: TCanvas): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if not Visible then
  begin
    Exit;
  end;
  Result := ACanvas.TextWidth(PrefixText);
  for mIndex := 0 to High(FChips) do
  begin
    if mIndex > 0 then
    begin
      Inc(Result, ACanvas.TextWidth(cSeparator));
    end;
    Inc(Result, ACanvas.TextWidth(FChips[mIndex].Text));
  end;
end;

procedure TAtlasSignatureValueRow.Paint(ACanvas: TCanvas; AFont: TFont; const ABounds: TRect;
  const AColors: TAtlasColors);
var
  mSaved: TFont;
begin
  if not Visible then
  begin
    Exit;
  end;
  mSaved := TFont.Create;
  try
    mSaved.Assign(ACanvas.Font);
    ACanvas.Font := AFont;
    PaintChips(ACanvas, ABounds, AColors);
  finally
    ACanvas.Font := mSaved;
    mSaved.Free;
  end;
end;

procedure TAtlasSignatureValueRow.PaintChips(ACanvas: TCanvas; const ABounds: TRect; const AColors: TAtlasColors);
var
  mX, mY, mIndex: Integer;
  mStyle: TFontStyles;
begin
  mStyle := ACanvas.Font.Style;
  mX := ABounds.Left;
  mY := ABounds.Top + (ABounds.Height - ACanvas.TextHeight('Wg')) div 2;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Color := ToColor(AColors.Muted);
  ACanvas.TextOut(mX, mY, PrefixText);
  Inc(mX, ACanvas.TextWidth(PrefixText));
  for mIndex := 0 to High(FChips) do
  begin
    if mIndex > 0 then
    begin
      ACanvas.Font.Style := mStyle;
      ACanvas.Font.Color := ToColor(AColors.Muted);
      ACanvas.TextOut(mX, mY, cSeparator);
      Inc(mX, ACanvas.TextWidth(cSeparator));
    end;
    ACanvas.Font.Style := mStyle;
    if FChips[mIndex].IsDefault then
    begin
      ACanvas.Font.Style := mStyle + [TFontStyle.fsBold];
    end;
    ACanvas.Font.Color := ChipColor(FChips[mIndex], AColors);
    FRects[mIndex] := TRect.Create(mX, ABounds.Top, mX + ACanvas.TextWidth(FChips[mIndex].Text), ABounds.Bottom);
    ACanvas.TextOut(mX, mY, FChips[mIndex].Text);
    Inc(mX, ACanvas.TextWidth(FChips[mIndex].Text));
  end;
  ACanvas.Font.Style := mStyle;
  ACanvas.Brush.Style := bsSolid;
end;

function TAtlasSignatureValueRow.IndexAt(const APoint: TPoint): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FRects) do
  begin
    if FRects[mIndex].Contains(APoint) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

function TAtlasSignatureValueRow.ChipRect(AIndex: Integer): TRect;
begin
  Result := RectAt(FRects, AIndex);
end;

function TAtlasSignatureValueRow.Pick(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FChips)) and (FChips[AIndex].Insert <> '');
  if Result and Assigned(FOnValue) then
  begin
    FOnValue(FChips[AIndex].Insert);
  end;
end;

function TAtlasSignatureValueRow.Spoken: string;
var
  mChip: TAtlasSignatureValueChip;
begin
  Result := '';
  for mChip in FChips do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mChip.Text;
  end;
  if Result <> '' then
  begin
    Result := TAtlasSignatureUiTexts.Fmt(TAtlasSignatureUiTextId.ValuesAccess, [Result]);
  end;
end;

end.
