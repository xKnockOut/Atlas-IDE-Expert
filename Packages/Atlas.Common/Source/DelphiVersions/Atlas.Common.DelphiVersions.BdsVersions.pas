/// <summary>BDS-Version der Registry zu einer Delphi-Version, wie sie in delphiVersion steht (#109).</summary>
unit Atlas.Common.DelphiVersions.BdsVersions;

interface

/// <summary>
/// "delphiVersion" als BDS-Version der Registry: Produktnummern ("10.3", "11", "12", "13")
/// werden umgerechnet ("12" -> "23.0"), BDS-Versionen ab 14 bleiben. '' für ungültige Angaben.
/// </summary>
function BdsVersionOf(const AText: string): string;

implementation

uses
  System.SysUtils;

function BdsVersionOf(const AText: string): string;
const
  // Produktnummer -> BDS-Version; 10.x über die Nachkommastelle.
  cProducts: array[0..7] of array[0..1] of string = (
    ('10', '17.0'), ('10.1', '18.0'), ('10.2', '19.0'), ('10.3', '20.0'), ('10.4', '21.0'),
    ('11', '22.0'), ('12', '23.0'), ('13', '37.0'));
var
  mText: string;
  mValue: Double;
  mIndex: Integer;
begin
  Result := '';
  mText := Trim(AText);
  if not TryStrToFloat(mText, mValue, TFormatSettings.Invariant) or (mValue <= 0) then
  begin
    Exit;
  end;
  // BDS-Nummern nur bekannter Versionen: 14.0 (XE6) bis 23.0 (Delphi 12) und 37.0 (Delphi 13).
  // Andere Werte wie "99" sind ein Tippfehler und erzeugen eine Konfigurationswarnung (#109).
  if mValue >= 14 then
  begin
    if ((Trunc(mValue) >= 14) and (Trunc(mValue) <= 23)) or (Trunc(mValue) = 37) then
    begin
      Result := mText;
    end;
    Exit;
  end;
  // "12.0", "12.3" usw. meinen Delphi 12; nur bei 10 zählt die Nachkommastelle.
  if Trunc(mValue) <> 10 then
  begin
    mText := IntToStr(Trunc(mValue));
  end
  else if Pos('.', mText) > 0 then
  begin
    mText := '10.' + Copy(mText, Pos('.', mText) + 1, 1);
  end;
  if mText = '10.0' then
  begin
    mText := '10';
  end;
  for mIndex := Low(cProducts) to High(cProducts) do
  begin
    if cProducts[mIndex][0] = mText then
    begin
      Exit(cProducts[mIndex][1]);
    end;
  end;
end;

end.
