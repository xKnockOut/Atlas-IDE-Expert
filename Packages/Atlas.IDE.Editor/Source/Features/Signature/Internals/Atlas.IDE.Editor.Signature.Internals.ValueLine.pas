/// <summary>Wertezeile des Parameter-Hints ohne Fenster: welche erlaubten Werte in die Breite des Hints
/// passen.</summary>
/// <remarks>
/// Wertezeile des Parameter-Hints (#2584) ohne Fenster: Aus den erlaubten Werten des aktiven Parameters
/// (data.values des Servers) werden die Einträge, die in die Breite des Hints passen, in Deklarationsreihenfolge; der
/// Rest steht als „+n“ dahinter. Der Standardwert der Deklaration ist markiert, auch wenn der Wert mit Typpräfix
/// ({$SCOPEDENUMS ON}) und der Standardwert ohne steht. Ein Klick setzt bei Mengen [Wert] ein, sonst den Wert.
/// </remarks>
unit Atlas.IDE.Editor.Signature.Internals.ValueLine;

interface

uses
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureValueLine = class
  public
    /// <summary>Einträge für AParameter in AAvailable Bildpunkten; leer ohne Werte oder für einen anderen
    /// Parameter. Mindestens ein Wert, auch wenn schon er nicht passt.</summary>
    class function Chips(const AValues: TAtlasSignatureValues; AParameter, AAvailable, ASeparatorWidth: Integer;
      const AWidth: TAtlasSignatureTextWidth): TArray<TAtlasSignatureValueChip>; static;
    /// <summary>Text, den ein Klick auf AValue einsetzt: bei Mengen [AValue].</summary>
    class function InsertText(const AValues: TAtlasSignatureValues; const AValue: string): string; static;
    /// <summary>Ist AValue der Standardwert ADefault (auch mit Typpräfix)?</summary>
    class function IsDefault(const AValue, ADefault: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

function MoreText(ACount: Integer): string;
begin
  Result := '+' + IntToStr(ACount);
end;

function ValueChip(const AValues: TAtlasSignatureValues; const AValue: string): TAtlasSignatureValueChip;
begin
  Result.Text := AValue;
  Result.Insert := TAtlasSignatureValueLine.InsertText(AValues, AValue);
  Result.IsDefault := TAtlasSignatureValueLine.IsDefault(AValue, AValues.DefaultValue);
end;

function MoreChip(ACount: Integer): TAtlasSignatureValueChip;
begin
  Result := Default(TAtlasSignatureValueChip);
  Result.Text := MoreText(ACount);
end;

/// <summary>Wie viele Werte passen samt Trennern und „+n“ für den Rest in AAvailable?</summary>
function FittingCount(const AValues: TAtlasSignatureValues; AAvailable, ASeparatorWidth: Integer;
  const AWidth: TAtlasSignatureTextWidth): Integer;
var
  mIndex, mUsed, mRest, mNeeded: Integer;
begin
  Result := 0;
  mUsed := 0;
  for mIndex := 0 to High(AValues.Values) do
  begin
    if mIndex > 0 then
    begin
      Inc(mUsed, ASeparatorWidth);
    end;
    Inc(mUsed, AWidth(AValues.Values[mIndex]));
    mRest := Length(AValues.Values) - mIndex - 1 + AValues.More;
    mNeeded := mUsed;
    if mRest > 0 then
    begin
      Inc(mNeeded, ASeparatorWidth + AWidth(MoreText(mRest)));
    end;
    if (mNeeded > AAvailable) and (mIndex > 0) then
    begin
      Exit;
    end;
    Result := mIndex + 1;
  end;
end;

{ TAtlasSignatureValueLine }

class function TAtlasSignatureValueLine.Chips(const AValues: TAtlasSignatureValues; AParameter, AAvailable,
  ASeparatorWidth: Integer; const AWidth: TAtlasSignatureTextWidth): TArray<TAtlasSignatureValueChip>;
var
  mIndex, mCount, mRest: Integer;
begin
  Result := nil;
  if not AValues.Found or (AValues.Parameter <> AParameter) or (AParameter < 0) then
  begin
    Exit;
  end;
  mCount := FittingCount(AValues, AAvailable, ASeparatorWidth, AWidth);
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    Result[mIndex] := ValueChip(AValues, AValues.Values[mIndex]);
  end;
  mRest := Length(AValues.Values) - mCount + AValues.More;
  if mRest > 0 then
  begin
    SetLength(Result, mCount + 1);
    Result[mCount] := MoreChip(mRest);
  end;
end;

class function TAtlasSignatureValueLine.InsertText(const AValues: TAtlasSignatureValues; const AValue: string): string;
begin
  if AValues.IsSet then
  begin
    Result := '[' + AValue + ']';
  end
  else
  begin
    Result := AValue;
  end;
end;

class function TAtlasSignatureValueLine.IsDefault(const AValue, ADefault: string): Boolean;
begin
  Result := (ADefault <> '') and (SameText(AValue, ADefault) or EndsText('.' + ADefault, AValue) or
    EndsText('.' + AValue, ADefault));
end;

end.
