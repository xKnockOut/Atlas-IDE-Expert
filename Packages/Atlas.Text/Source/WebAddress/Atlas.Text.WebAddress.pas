/// <summary>Prüft, ob ein Text eine Webadresse ist, die Atlas dem Browser übergeben darf.</summary>
/// <remarks>
/// Webadressen aus Einstellungen und Projektdateien (#766, #3807): Vor dem Öffnen steht immer diese Prüfung, damit
/// über eine Einstellung nie ein Programm, eine Datei oder ein Skript startet.</remarks>
unit Atlas.Text.WebAddress;

interface

type
  /// <summary>Prüfung von Webadressen.</summary>
  TWebAddress = class
  public
    /// <summary>Nur http:// und https:// mit Host, ohne Leer- und Steuerzeichen und ohne Zeichen, die in einer Adresse
    /// nicht unverschlüsselt stehen dürfen.</summary>
    class function IsValid(const AUrl: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

/// <summary>AUrl ohne http:// bzw. https://; '' bei einem anderen Schema.</summary>
function WithoutScheme(const AUrl: string): string;
const
  cHttps = 'https://';
  cHttp = 'http://';
begin
  Result := '';
  if StartsText(cHttps, AUrl) then
  begin
    Result := Copy(AUrl, Length(cHttps) + 1, MaxInt);
  end
  else if StartsText(cHttp, AUrl) then
  begin
    Result := Copy(AUrl, Length(cHttp) + 1, MaxInt);
  end;
end;

{ TWebAddress }

class function TWebAddress.IsValid(const AUrl: string): Boolean;
var
  mRest: string;
  mCh: Char;
begin
  mRest := WithoutScheme(AUrl);
  // Ein Host muss folgen.
  Result := (mRest <> '') and (not CharInSet(mRest[1], ['/', '?', '#', ':']));
  for mCh in AUrl do
  begin
    Result := Result and (mCh > ' ') and
      (not CharInSet(mCh, ['"', '<', '>', '\', '`', '^', '{', '}', '|']));
  end;
end;

end.
