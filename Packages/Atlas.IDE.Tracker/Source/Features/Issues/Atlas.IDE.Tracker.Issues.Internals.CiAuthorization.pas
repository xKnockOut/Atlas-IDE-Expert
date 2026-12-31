/// <summary>Anmeldekopf einer Anfrage an Build-Server und Tracker: Basic, Bearer oder PRIVATE-TOKEN.</summary>
/// <remarks>
/// Welcher Anbieter welchen Kopf verlangt, sagt IAtlasCiProvider.Login (#1435); ob die Adresse ihn überhaupt bekommt,
/// prüft TAtlasCiAddresses.MayAuthenticate. Ohne Netz, damit der Aufbau der Köpfe testbar ist.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiAuthorization;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art des Anmeldekopfs.</summary>
  TAtlasCiAuthScheme = (
    /// <summary>„Authorization: Basic“ mit Benutzer und Token.</summary>
    Basic,
    /// <summary>„Authorization: Bearer“ nur mit Token.</summary>
    Bearer,
    /// <summary>„PRIVATE-TOKEN“ nur mit Token (GitLab).</summary>
    PrivateToken);
{$SCOPEDENUMS OFF}

  /// <summary>Anmeldekopf aus Benutzer, Token und Art.</summary>
  TAtlasCiAuthorization = record
    /// <summary>Kopf AName mit dem Wert AValue zur Art AScheme; False ohne Token, bei Basic auch ohne Benutzer (dann
    /// geht die Anfrage ohne Anmeldung hinaus).</summary>
    class function Header(AScheme: TAtlasCiAuthScheme; const AUser, AToken: string; out AName, AValue: string):
      Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.NetEncoding;

const
  cAuthorization = 'Authorization';

/// <summary>AUser:AToken in Base64 ohne Zeilenumbruch.</summary>
function BasicValue(const AUser, AToken: string): string;
var
  mEncoding: TBase64Encoding;
begin
  mEncoding := TBase64Encoding.Create(0);
  try
    Result := 'Basic ' + mEncoding.EncodeBytesToString(TEncoding.UTF8.GetBytes(AUser + ':' + AToken));
  finally
    mEncoding.Free;
  end;
end;

{ TAtlasCiAuthorization }

class function TAtlasCiAuthorization.Header(AScheme: TAtlasCiAuthScheme; const AUser, AToken: string;
  out AName, AValue: string): Boolean;
begin
  AName := '';
  AValue := '';
  Result := (AToken <> '') and ((AScheme <> TAtlasCiAuthScheme.Basic) or (AUser <> ''));
  if not Result then
  begin
    Exit;
  end;
  AName := cAuthorization;
  case AScheme of
    TAtlasCiAuthScheme.Basic:
      AValue := BasicValue(AUser, AToken);
    TAtlasCiAuthScheme.Bearer:
      AValue := 'Bearer ' + AToken;
  else
    AName := 'PRIVATE-TOKEN';
    AValue := AToken;
  end;
end;

end.
