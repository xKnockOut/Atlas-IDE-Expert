/// <summary>Einzelne Werte aus Antworten der YouTrack-API lesen, ohne Netz.</summary>
/// <remarks>
/// Einzelne Werte aus Antworten der YouTrack-API (#765) lesen, ohne Netz und
/// daher testbar. Gemeinsam für den Anbieter (Providers.YouTrack), sein Board
/// (YouTrackBoards), Adressen (YouTrackApi) und das Lesen der Antworten
/// (YouTrackParse).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

interface

uses
  System.JSON;

type
  TAtlasYouTrackJson = class
  public
    /// <summary>AText auf höchstens AMax Zeichen kürzen (eine Zeile).</summary>
    class function Shorten(const AText: string; AMax: Integer): string; static;
    /// <summary>Name eines Werts: "name", sonst "presentation"; bei einer Liste die Namen mit ", ".</summary>
    class function ValueText(AValue: TJSONValue): string; static;
    /// <summary>Anmeldename eines Benutzers ("login"); bei einer Liste die Namen mit ", ", '' ohne.</summary>
    class function LoginText(AValue: TJSONValue): string; static;
    /// <summary>Ist AName einer von ANames (ohne Groß- und Kleinschreibung)?</summary>
    class function IsOneOf(const AName: string; const ANames: array of string): Boolean; static;
    /// <summary>Besteht AKey nur aus Buchstaben, Ziffern, '-' und '_'?</summary>
    class function ValidKey(const AKey: string): Boolean; static;
    /// <summary>Millisekunden seit 1970 (YouTrack) als UTC; 0 ohne.</summary>
    class function TimeOf(AObject: TJSONObject; const AName: string): TDateTime; static;
    /// <summary>AText auf die Höchstlänge der Vorschau kürzen.</summary>
    class function Limited(const AText: string): string; static;
    /// <summary>Text des Feldes AName von AObject; AFallback, wenn er leer ist.</summary>
    class function FirstText(AObject: TJSONObject; const AName, AFallback: string): string; static;
    /// <summary>Besteht AId nur aus Buchstaben, Ziffern, '-', '_' und '.'?</summary>
    class function ValidId(const AId: string): Boolean; static;
    /// <summary>Millisekunden seit 1970 zu einer UTC-Zeit.</summary>
    class function MsOf(ATime: TDateTime): Int64; static;
    /// <summary>Urheber „author“ einer Aktivität AObject: Anmeldename und Anzeigename; '' ohne.</summary>
    class procedure ReadAuthor(AObject: TJSONObject; out ALogin, AName: string); static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Text.Chars,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  System.StrUtils;

{ TAtlasYouTrackJson }

class function TAtlasYouTrackJson.Shorten(const AText: string; AMax: Integer): string;
begin
  Result := TTextLines.ShortLine(AText, AMax);
end;

/// <summary>Erster nicht leerer Name eines Objekts: "name", "presentation",
/// bei Benutzern (Zuständig, #1264) "fullName", dann "login".</summary>
function ObjectName(AObject: TJSONObject): string;
var
  mName: string;
begin
  Result := '';
  for mName in TArray<string>.Create('name', 'presentation', 'fullName', 'login') do
  begin
    Result := TJsonRead.Text(AObject, mName);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Texte ATextOf der Einträge einer Liste mit ", "; leere fallen weg.</summary>
function ListText(AList: TJSONArray; const ATextOf: TFunc<TJSONValue, string>): string;
var
  mItem: TJSONValue;
  mPart: string;
begin
  Result := '';
  for mItem in AList do
  begin
    mPart := ATextOf(mItem);
    if (mPart <> '') and (Result <> '') then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mPart;
  end;
end;

/// <summary>Name eines Werts: "name", sonst "presentation"; bei einer Liste die Namen mit ", ".</summary>
class function TAtlasYouTrackJson.ValueText(AValue: TJSONValue): string;
begin
  Result := '';
  if AValue is TJSONObject then
  begin
    Result := ObjectName(TJSONObject(AValue));
  end
  else if AValue is TJSONString then
  begin
    Result := TJSONString(AValue).Value;
  end
  else if AValue is TJSONArray then
  begin
    Result := ListText(TJSONArray(AValue), ValueText);
  end;
  Result := Shorten(Result, TAtlasTrackerTextLimits.cName);
end;

class function TAtlasYouTrackJson.LoginText(AValue: TJSONValue): string;
begin
  Result := '';
  if AValue is TJSONObject then
  begin
    Result := TJsonRead.Text(TJSONObject(AValue), 'login');
  end
  else if AValue is TJSONArray then
  begin
    Result := ListText(TJSONArray(AValue), LoginText);
  end;
  Result := Shorten(Result, TAtlasTrackerTextLimits.cName);
end;

class function TAtlasYouTrackJson.IsOneOf(const AName: string; const ANames: array of string): Boolean;
begin
  Result := MatchText(AName, ANames);
end;

class function TAtlasYouTrackJson.ValidKey(const AKey: string): Boolean;
begin
  Result := (AKey <> '') and (TTextChars.RunEnd(AKey, 1, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) > Length(AKey));
end;

/// <summary>Millisekunden seit 1970 (YouTrack) als UTC; 0 ohne.</summary>
class function TAtlasYouTrackJson.TimeOf(AObject: TJSONObject; const AName: string): TDateTime;
var
  mMs: Int64;
begin
  Result := 0;
  // Millisekunden seit 1970 (UTC), kein ISO-Text.
  if (TJsonRead.Value(AObject, AName) is TJSONNumber) and TJsonRead.TryInt64(AObject, AName, mMs) and (mMs > 0) then
  begin
    Result := UnixToDateTime(mMs div 1000, True) + (mMs mod 1000) / MSecsPerDay;
  end;
end;

class function TAtlasYouTrackJson.Limited(const AText: string): string;
begin
  Result := Copy(AText, 1, TAtlasTrackerDetails.cMaxText);
end;

class function TAtlasYouTrackJson.FirstText(AObject: TJSONObject; const AName, AFallback: string): string;
begin
  Result := TJsonRead.Text(AObject, AName);
  if Result = '' then
  begin
    Result := TJsonRead.Text(AObject, AFallback);
  end;
end;


class function TAtlasYouTrackJson.ValidId(const AId: string): Boolean;
begin
  Result := (AId <> '') and (TTextChars.RunEnd(AId, 1, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']) > Length(AId));
end;

/// <summary>Millisekunden seit 1970 zu einer UTC-Zeit.</summary>
class function TAtlasYouTrackJson.MsOf(ATime: TDateTime): Int64;
begin
  Result := Round((ATime - UnixDateDelta) * MSecsPerDay);
end;

class procedure TAtlasYouTrackJson.ReadAuthor(AObject: TJSONObject; out ALogin, AName: string);
var
  mAuthor: TJSONValue;
begin
  ALogin := '';
  AName := '';
  mAuthor := TJsonRead.Value(AObject, 'author');
  if mAuthor is TJSONObject then
  begin
    ALogin := Trim(TJsonRead.Text(TJSONObject(mAuthor), 'login'));
    AName := Shorten(TJsonRead.Text(TJSONObject(mAuthor), 'fullName'), TAtlasTrackerTextLimits.cPerson);
  end;
end;

end.
