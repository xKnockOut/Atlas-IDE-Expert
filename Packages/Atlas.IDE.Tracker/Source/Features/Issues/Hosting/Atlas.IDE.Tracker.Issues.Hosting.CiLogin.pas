/// <summary>Abfrage des Zugangs zum Build-Server und zum Issue-Tracker: Benutzer und verdeckt eingegebenes
/// Token.</summary>
/// <remarks>
/// Abfrage des Zugangs zum Build-Server (#763) und zum Issue-Tracker (#765):
/// Benutzer und API-Token, das Token verdeckt eingegeben. Das Token wird nie
/// vorbelegt (es steht nur im Anmeldespeicher von Windows) und nach dem Lesen
/// im Feld überschrieben. Eigene Unit des Moduls Tracker (#1455). Nur ein
/// Token fragt TAtlasHiddenQuery ab (Atlas.Vcl.Forms.HiddenQuery, #3988).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CiLogin;

interface

type
  /// <summary>Abfrage von Benutzer und API-Token für „Zugang zum Build-Server hinterlegen …“ (#763); das Token
  /// wird verdeckt eingegeben.</summary>
  TAtlasCiLoginPrompt = class
  public
    /// <summary>AUser vorbelegt; das Token nie (es steht nur im Anmeldespeicher). Mit AUserOptional sagt die
    /// Beschriftung, dass der Benutzer bei einem Zugriffstoken leer bleibt (TeamCity, #1435). False bei Abbruch.
    /// Beide leer = Zugang entfernen.</summary>
    class function Ask(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  Atlas.Vcl.Forms.HiddenQuery,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasCiLoginPrompt }

class function TAtlasCiLoginPrompt.Ask(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string):
  Boolean;
const
  cUserTexts: array[Boolean] of TAtlasTestResultsTextId = (TAtlasTestResultsTextId.CiLoginUser,
    TAtlasTestResultsTextId.CiLoginUserOptional);
var
  mValues: array of string;
begin
  SetLength(mValues, 2);
  mValues[0] := AUser;
  mValues[1] := '';
  Result := InputQuery(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.CiLoginTitle, [AServer]),
    [TAtlasTestResultsStrings.Text(cUserTexts[AUserOptional]),
    TAtlasHiddenQuery.Prompt(TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.CiLoginToken))], mValues);
  if Result then
  begin
    AUser := Trim(mValues[0]);
    AToken := Trim(mValues[1]);
  end;
  mValues[1] := '';
end;

end.
