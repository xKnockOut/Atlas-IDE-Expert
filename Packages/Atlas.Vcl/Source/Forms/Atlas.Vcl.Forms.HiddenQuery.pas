/// <summary>Verdeckte Abfrage eines geheimen Wertes (API-Schlüssel, Token) ohne Vorbelegung (#3988).</summary>
/// <remarks>
/// Verdeckte Abfrage eines geheimen Wertes (API-Schlüssel, Token) über InputQuery (#3988): Der Wert wird nie
/// vorbelegt (er steht nur im Anmeldespeicher von Windows), nach dem Lesen getrimmt und im Feld überschrieben.
/// Gemeinsam für die Schlüssel der Assistenten und die Zugänge zu Build-Server und Issue-Tracker.</remarks>
unit Atlas.Vcl.Forms.HiddenQuery;

interface

type
  TAtlasHiddenQuery = class
  public
    /// <summary>Beschriftung, bei der InputQuery das Feld verdeckt: ein Steuerzeichen (#31) vor ALabel.</summary>
    class function Prompt(const ALabel: string): string; static;
    /// <summary>Fragt einen Wert verdeckt ab (leeres Feld). True mit dem getrimmten Wert in AValue, False bei
    /// Abbruch (AValue bleibt).</summary>
    class function Ask(const ATitle, ALabel: string; var AValue: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Dialogs;

const
  // Ein Steuerzeichen am Anfang der Beschriftung lässt InputQuery das Feld verdecken.
  cHidden = #31;

{ TAtlasHiddenQuery }

class function TAtlasHiddenQuery.Prompt(const ALabel: string): string;
begin
  Result := cHidden + ALabel;
end;

class function TAtlasHiddenQuery.Ask(const ATitle, ALabel: string; var AValue: string): Boolean;
var
  mValues: array of string;
begin
  SetLength(mValues, 1);
  mValues[0] := '';
  Result := InputQuery(ATitle, [Prompt(ALabel)], mValues);
  if Result then
  begin
    AValue := Trim(mValues[0]);
  end;
  mValues[0] := '';
end;

end.
