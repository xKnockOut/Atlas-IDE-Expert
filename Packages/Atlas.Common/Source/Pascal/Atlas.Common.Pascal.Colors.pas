/// <summary>Findet Farbwerte im Quelltext (TColor-Hex, RGB, benannte und Systemfarben) und liefert Schreibweisen für
/// eine neue Farbe.</summary>
/// <remarks>
/// Farbwerte im Quelltext (#26): TColor-Hex ($00BBGGRR, Blau zuerst),
/// RGB(r, g, b), benannte Farben (clRed) und Systemfarben (clBtnFace).
/// Find liefert Farbe und Ausgangsformat je Fundstelle, Presentations die
/// Schreibweisen für eine neue Farbe, die erste im Ausgangsformat.
/// Systemfarben hängen vom Rechner ab; ihren Wert liefert ein Provider
/// (Windows: GetSysColor), sonst gelten die Standardwerte von Windows 10.</remarks>
unit Atlas.Common.Pascal.Colors;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract;

type
  {$SCOPEDENUMS ON}
  TColorFormat = (Hex, Rgb, Named, SystemColor);
  {$SCOPEDENUMS OFF}

  TRgbColor = record
    R, G, B: Byte;
    /// <summary>Farbe aus Rot, Grün und Blau.</summary>
    constructor Create(AR, AG, AB: Byte);
    /// <summary>Aus einem TColor-Wert ($00BBGGRR).</summary>
    class function FromTColor(AValue: Cardinal): TRgbColor; static;
    /// <summary>Wert als TColor ($00BBGGRR, Rot im niedrigsten Byte).</summary>
    function ToTColor: Cardinal;
    /// <summary>Gleich, wenn Rot, Grün und Blau übereinstimmen.</summary>
    class operator Equal(const A, B: TRgbColor): Boolean;
    /// <summary>Gegenteil von Equal.</summary>
    class operator NotEqual(const A, B: TRgbColor): Boolean;
  end;

  /// <summary>Wert einer Systemfarbe über den Index von GetSysColor; False = unbekannt.</summary>
  TSystemColorProvider = reference to function(AIndex: Integer; out AColor: TRgbColor): Boolean;

  TColorMatch = record
    Range: TTextRange;
    Color: TRgbColor;
    Format: TColorFormat;
    /// <summary>Quelltext der Fundstelle.</summary>
    Text: string;
  end;

  TColorPresentation = record
    /// <summary>Text, der die Fundstelle ersetzt.</summary>
    Text: string;
    Format: TColorFormat;
  end;

  TSourceColors = class
  public
    /// <summary>Alle Farbwerte in AText.</summary>
    class function Find(const AText: string; const ASystemColors: TSystemColorProvider): TArray<TColorMatch>;
      overload; static;
    /// <summary>Wie oben mit ASystemColors = nil.</summary>
    class function Find(const AText: string): TArray<TColorMatch>; overload; static;
    /// <summary>Schreibweisen für AColor; die erste entspricht AFormat (Systemfarben werden zu Hex).</summary>
    class function Presentations(const AColor: TRgbColor; AFormat: TColorFormat): TArray<TColorPresentation>; static;
    /// <summary>TColor-Hex wie $00FF8000 (Großbuchstaben, 8 Stellen).</summary>
    class function HexText(const AColor: TRgbColor): string; static;
    /// <summary>Benannte Farbe mit genau diesem Wert, sonst ''.</summary>
    class function NameOf(const AColor: TRgbColor): string; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

type
  TNamedColor = record
    Name: string;
    /// <summary>RGB als $RRGGBB.</summary>
    Value: Cardinal;
  end;

  TSystemColor = record
    Name: string;
    Index: Integer;
    /// <summary>Standardwert unter Windows 10, $RRGGBB.</summary>
    DefaultValue: Cardinal;
  end;

const
  cNamedColors: array[0..21] of TNamedColor = (
    (Name: 'clBlack'; Value: $000000), (Name: 'clMaroon'; Value: $800000),
    (Name: 'clGreen'; Value: $008000), (Name: 'clOlive'; Value: $808000),
    (Name: 'clNavy'; Value: $000080), (Name: 'clPurple'; Value: $800080),
    (Name: 'clTeal'; Value: $008080), (Name: 'clGray'; Value: $808080),
    (Name: 'clSilver'; Value: $C0C0C0), (Name: 'clRed'; Value: $FF0000),
    (Name: 'clLime'; Value: $00FF00), (Name: 'clYellow'; Value: $FFFF00),
    (Name: 'clBlue'; Value: $0000FF), (Name: 'clFuchsia'; Value: $FF00FF),
    (Name: 'clAqua'; Value: $00FFFF), (Name: 'clWhite'; Value: $FFFFFF),
    (Name: 'clMoneyGreen'; Value: $C0DCC0), (Name: 'clSkyBlue'; Value: $A6CAF0),
    (Name: 'clCream'; Value: $FFFBF0), (Name: 'clMedGray'; Value: $A0A0A4),
    // Gleiche Werte wie clGray/clSilver; NameOf liefert den ersten Treffer.
    (Name: 'clDkGray'; Value: $808080), (Name: 'clLtGray'; Value: $C0C0C0));

  cSystemColors: array[0..29] of TSystemColor = (
    (Name: 'clScrollBar'; Index: 0; DefaultValue: $C8C8C8),
    (Name: 'clBackground'; Index: 1; DefaultValue: $000000),
    (Name: 'clActiveCaption'; Index: 2; DefaultValue: $99B4D1),
    (Name: 'clInactiveCaption'; Index: 3; DefaultValue: $BFCDDB),
    (Name: 'clMenu'; Index: 4; DefaultValue: $F0F0F0),
    (Name: 'clWindow'; Index: 5; DefaultValue: $FFFFFF),
    (Name: 'clWindowFrame'; Index: 6; DefaultValue: $646464),
    (Name: 'clMenuText'; Index: 7; DefaultValue: $000000),
    (Name: 'clWindowText'; Index: 8; DefaultValue: $000000),
    (Name: 'clCaptionText'; Index: 9; DefaultValue: $000000),
    (Name: 'clActiveBorder'; Index: 10; DefaultValue: $B4B4B4),
    (Name: 'clInactiveBorder'; Index: 11; DefaultValue: $F4F7FC),
    (Name: 'clAppWorkSpace'; Index: 12; DefaultValue: $ABABAB),
    (Name: 'clHighlight'; Index: 13; DefaultValue: $0078D7),
    (Name: 'clHighlightText'; Index: 14; DefaultValue: $FFFFFF),
    (Name: 'clBtnFace'; Index: 15; DefaultValue: $F0F0F0),
    (Name: 'clBtnShadow'; Index: 16; DefaultValue: $A0A0A0),
    (Name: 'clGrayText'; Index: 17; DefaultValue: $6D6D6D),
    (Name: 'clBtnText'; Index: 18; DefaultValue: $000000),
    (Name: 'clInactiveCaptionText'; Index: 19; DefaultValue: $000000),
    (Name: 'clBtnHighlight'; Index: 20; DefaultValue: $FFFFFF),
    (Name: 'cl3DDkShadow'; Index: 21; DefaultValue: $696969),
    (Name: 'cl3DLight'; Index: 22; DefaultValue: $E3E3E3),
    (Name: 'clInfoText'; Index: 23; DefaultValue: $000000),
    (Name: 'clInfoBk'; Index: 24; DefaultValue: $FFFFE1),
    (Name: 'clHotLight'; Index: 26; DefaultValue: $0066CC),
    (Name: 'clGradientActiveCaption'; Index: 27; DefaultValue: $B9D1EA),
    (Name: 'clGradientInactiveCaption'; Index: 28; DefaultValue: $D7E4F2),
    (Name: 'clMenuHighlight'; Index: 29; DefaultValue: $3399FF),
    (Name: 'clMenuBar'; Index: 30; DefaultValue: $F0F0F0));

function FromRgbValue(AValue: Cardinal): TRgbColor;
begin
  Result := TRgbColor.Create((AValue shr 16) and $FF, (AValue shr 8) and $FF, AValue and $FF);
end;

{ TRgbColor }

constructor TRgbColor.Create(AR, AG, AB: Byte);
begin
  R := AR;
  G := AG;
  B := AB;
end;

class function TRgbColor.FromTColor(AValue: Cardinal): TRgbColor;
begin
  Result := TRgbColor.Create(AValue and $FF, (AValue shr 8) and $FF, (AValue shr 16) and $FF);
end;

function TRgbColor.ToTColor: Cardinal;
begin
  Result := R or (Cardinal(G) shl 8) or (Cardinal(B) shl 16);
end;

class operator TRgbColor.Equal(const A, B: TRgbColor): Boolean;
begin
  Result := (A.R = B.R) and (A.G = B.G) and (A.B = B.B);
end;

class operator TRgbColor.NotEqual(const A, B: TRgbColor): Boolean;
begin
  Result := not (A = B);
end;

{ Suche }

function SignificantIndex(const ATokens: TArray<TPascalToken>; AFrom: Integer): Integer;
begin
  Result := AFrom;
  while (Result <= High(ATokens)) and (ATokens[Result].Kind in [TPascalTokenKind.Comment,
    TPascalTokenKind.Directive]) do
  begin
    Inc(Result);
  end;
end;

function TryByte(const AToken: TPascalToken; out AValue: Byte): Boolean;
var
  mValue: Integer;
begin
  Result := (AToken.Kind = TPascalTokenKind.Number) and TryStrToInt(AToken.Text, mValue) and
    (mValue >= 0) and (mValue <= 255);
  if Result then
  begin
    AValue := mValue;
  end;
end;

function TryRgbCall(const ATokens: TArray<TPascalToken>; AIndex: Integer; out AColor: TRgbColor;
  out ALast: Integer): Boolean;
var
  mParts: array[0..2] of Byte;
  I, mPart: Integer;
begin
  // RGB ( n , n , n )
  Result := False;
  I := SignificantIndex(ATokens, AIndex + 1);
  if (I > High(ATokens)) or (ATokens[I].Text <> '(') then
  begin
    Exit;
  end;
  for mPart := 0 to 2 do
  begin
    I := SignificantIndex(ATokens, I + 1);
    if (I > High(ATokens)) or not TryByte(ATokens[I], mParts[mPart]) then
    begin
      Exit;
    end;
    I := SignificantIndex(ATokens, I + 1);
    if I > High(ATokens) then
    begin
      Exit;
    end;
    if (mPart < 2) and (ATokens[I].Text <> ',') or (mPart = 2) and (ATokens[I].Text <> ')') then
    begin
      Exit;
    end;
  end;
  AColor := TRgbColor.Create(mParts[0], mParts[1], mParts[2]);
  ALast := I;
  Result := True;
end;

function TryHex(const AText: string; out AColor: TRgbColor): Boolean;
var
  mValue: Int64;
begin
  // Nur $00BBGGRR: acht Stellen mit 00 vorn. Kürzere Hexzahlen sind meist Masken oder Codes.
  Result := (Length(AText) = 9) and (AText[1] = '$') and (Copy(AText, 2, 2) = '00') and
    TryStrToInt64(AText, mValue);
  if Result then
  begin
    AColor := TRgbColor.FromTColor(Cardinal(mValue));
  end;
end;

function TryNamed(const AName: string; out AColor: TRgbColor): Boolean;
var
  mNamed: TNamedColor;
begin
  for mNamed in cNamedColors do
  begin
    if SameText(mNamed.Name, AName) then
    begin
      AColor := FromRgbValue(mNamed.Value);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TrySystem(const AName: string; const AProvider: TSystemColorProvider; out AColor: TRgbColor): Boolean;
var
  mEntry: TSystemColor;
begin
  for mEntry in cSystemColors do
  begin
    if SameText(mEntry.Name, AName) then
    begin
      if not (Assigned(AProvider) and AProvider(mEntry.Index, AColor)) then
      begin
        AColor := FromRgbValue(mEntry.DefaultValue);
      end;
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TSourceColors }

class function TSourceColors.Find(const AText: string; const ASystemColors: TSystemColorProvider): TArray<TColorMatch>;
var
  mTokens: TArray<TPascalToken>;
  I, mLast: Integer;
  mMatch: TColorMatch;
  mFound: Boolean;
begin
  Result := nil;
  mTokens := TPascalLexer.Tokenize(AText);
  I := 0;
  while I <= High(mTokens) do
  begin
    mFound := False;
    mLast := I;
    case mTokens[I].Kind of
      TPascalTokenKind.Number:
        if TryHex(mTokens[I].Text, mMatch.Color) then
        begin
          mMatch.Format := TColorFormat.Hex;
          mFound := True;
        end;
      TPascalTokenKind.Identifier:
        if SameText(mTokens[I].Text, 'RGB') and TryRgbCall(mTokens, I, mMatch.Color, mLast) then
        begin
          mMatch.Format := TColorFormat.Rgb;
          mFound := True;
        end
        else if TryNamed(mTokens[I].Text, mMatch.Color) then
        begin
          mMatch.Format := TColorFormat.Named;
          mFound := True;
        end
        else if TrySystem(mTokens[I].Text, ASystemColors, mMatch.Color) then
        begin
          mMatch.Format := TColorFormat.SystemColor;
          mFound := True;
        end;
    end;
    if mFound then
    begin
      mMatch.Range := TTextRange.Create(mTokens[I].StartPos, mTokens[mLast].EndPos);
      mMatch.Text := Copy(AText, mTokens[I].Offset + 1, mTokens[mLast].Offset + Length(mTokens[mLast].Text) -
        mTokens[I].Offset);
      Result := Result + [mMatch];
    end;
    I := mLast + 1;
  end;
end;

class function TSourceColors.Find(const AText: string): TArray<TColorMatch>;
begin
  Result := Find(AText, nil);
end;

class function TSourceColors.Presentations(const AColor: TRgbColor; AFormat: TColorFormat): TArray<TColorPresentation>;

  procedure Add(const AText: string; AKind: TColorFormat);
  var
    mPresentation: TColorPresentation;
  begin
    mPresentation.Text := AText;
    mPresentation.Format := AKind;
    Result := Result + [mPresentation];
  end;

var
  mName, mHex, mRgb: string;
begin
  Result := nil;
  mName := NameOf(AColor);
  mHex := HexText(AColor);
  mRgb := Format('RGB(%d, %d, %d)', [AColor.R, AColor.G, AColor.B]);
  // Ausgangsformat zuerst; eine benannte Farbe ohne passenden Namen wird zu Hex.
  case AFormat of
    TColorFormat.Rgb:
      Add(mRgb, TColorFormat.Rgb);
    TColorFormat.Named:
      if mName <> '' then
      begin
        Add(mName, TColorFormat.Named);
      end;
    TColorFormat.Hex: ;
    TColorFormat.SystemColor: ;
  end;
  Add(mHex, TColorFormat.Hex);
  if AFormat <> TColorFormat.Rgb then
  begin
    Add(mRgb, TColorFormat.Rgb);
  end;
  if (mName <> '') and (AFormat <> TColorFormat.Named) then
  begin
    Add(mName, TColorFormat.Named);
  end;
end;

class function TSourceColors.HexText(const AColor: TRgbColor): string;
begin
  Result := '$' + IntToHex(AColor.ToTColor, 8);
end;

class function TSourceColors.NameOf(const AColor: TRgbColor): string;
var
  mNamed: TNamedColor;
begin
  for mNamed in cNamedColors do
  begin
    if FromRgbValue(mNamed.Value) = AColor then
    begin
      Exit(mNamed.Name);
    end;
  end;
  Result := '';
end;

end.
