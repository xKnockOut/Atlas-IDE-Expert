/// <summary>Einzelne Werte aus Antworten der GitHub-API lesen, ohne Netz.</summary>
/// <remarks>
/// Einzelne Werte aus Antworten der GitHub-API (#765) lesen, ohne Netz und
/// daher testbar. Gemeinsam für den Anbieter (Providers.GitHub), sein Board
/// (GitHubBoards) und das Lesen der Antworten (GitHubParse).
/// Personen mit Bild liest GitHubParse; Verlauf und Felder bekommen das als TAtlasGitHubUserReader.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Benutzer aus AValue mit Bildadresse, geprüft für den eingetragenen Server AServer (#2455); leer ohne.
  /// </summary>
  TAtlasGitHubUserReader = function(AValue: TJSONValue; const AServer: string): TAtlasTrackerUser;

  TAtlasGitHubJson = class
  public
    /// <summary>Positive ganze Zahl des Felds AName; 0 ohne, bei anderem Typ oder außerhalb von Integer.</summary>
    class function IntOf(AObject: TJSONObject; const AName: string): Integer; static;
    /// <summary>Eine Zeile (Umbrüche als Leerzeichen), höchstens AMax Zeichen mit „…“.</summary>
    class function Shorten(const AText: string; AMax: Integer): string; static;
    /// <summary>Logins aus "assignees" mit ", ", ersatzweise "assignee"; '' ohne.</summary>
    class function AssigneesOf(AObject: TJSONObject): string; static;
    /// <summary>"login" eines Benutzerobjekts, gekürzt; '' ohne.</summary>
    class function LoginOf(AValue: TJSONValue): string; static;
    /// <summary>AText, höchstens TAtlasTrackerDetails.cMaxText Zeichen.</summary>
    class function Limited(const AText: string): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.DateUtils,
  System.Math,
  Atlas.Text.Json,
  Atlas.Text.Lines;

{ TAtlasGitHubJson }

class function TAtlasGitHubJson.IntOf(AObject: TJSONObject; const AName: string): Integer;
begin
  Result := Max(0, TJsonRead.Int(AObject, AName));
end;

class function TAtlasGitHubJson.Shorten(const AText: string; AMax: Integer): string;
begin
  Result := TTextLines.ShortLine(AText, AMax);
end;

/// <summary>Logins aus "assignees" mit ", ", ersatzweise "assignee"; '' ohne.</summary>
class function TAtlasGitHubJson.AssigneesOf(AObject: TJSONObject): string;
var
  mItem, mEntry: TJSONValue;
  mText: string;
begin
  Result := '';
  mItem := AObject.Values['assignees'];
  if mItem is TJSONArray then
  begin
    for mEntry in TJSONArray(mItem) do
    begin
      mText := '';
      if mEntry is TJSONObject then
      begin
        mText := Shorten(TJsonRead.Text(TJSONObject(mEntry), 'login'), TAtlasTrackerTextLimits.cName);
      end;
      if mText = '' then
      begin
        Continue;
      end;
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + mText;
    end;
  end;
  mItem := AObject.Values['assignee'];
  if (Result = '') and (mItem is TJSONObject) then
  begin
    Result := Shorten(TJsonRead.Text(TJSONObject(mItem), 'login'), TAtlasTrackerTextLimits.cName);
  end;
end;

class function TAtlasGitHubJson.LoginOf(AValue: TJSONValue): string;
begin
  Result := '';
  if AValue is TJSONObject then
  begin
    Result := Shorten(TJsonRead.Text(TJSONObject(AValue), 'login'), TAtlasTrackerTextLimits.cName);
  end;
end;

class function TAtlasGitHubJson.Limited(const AText: string): string;
begin
  Result := Copy(AText, 1, TAtlasTrackerDetails.cMaxText);
end;

end.
