/// <summary>Fortschritt eines Werkzeugaufrufs an den Client (notifications/progress).</summary>
/// <remarks>
/// Hosted-Feature Mcp: Fragt der Client beim Aufruf nach Fortschritt (_meta.progressToken), meldet ein langes Werkzeug
/// wie find_breaking_commit (#3932) oder find_breaking_change (#4003) jeden begonnenen Schritt. Clients verlängern
/// damit ihr Zeitlimit, das Plugin zeigt den Stand in Atlas-Tests. Das Token gilt im Thread des Aufrufs; das Werkzeug
/// holt sich dort seinen Melder und darf ihn danach in jedem Thread rufen.</remarks>
unit Mcp.Internals.Progress;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Outgoing;

type
  /// <summary>Token des laufenden Aufrufs und Melder dazu.</summary>
  TMcpProgress = class
  public const
    /// <summary>Benachrichtigung des MCP-Protokolls.</summary>
    cMethod = 'notifications/progress';
  public
    /// <summary>Führt ACall aus; in diesem Thread gilt so lange das Token aus den Parametern AParams von tools/call,
    /// danach wieder das vorige.</summary>
    class procedure During(const AParams: TJSONValue; const ACall: TProc); static;
    /// <summary>Will der Client des laufenden Aufrufs Fortschritt hören? Dann rechnet er mit einem langen Aufruf.
    /// </summary>
    class function Wanted: Boolean; static;
    /// <summary>Melder für den laufenden Aufruf: Nummer des begonnenen Schritts ab 1 und geschätzte Zahl; nil ohne
    /// Token oder ohne AOutgoing.</summary>
    class function Reporter(const AOutgoing: IJsonRpcOutgoing): TProc<Integer, Integer>; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpProgressText = (Step);
{$SCOPEDENUMS OFF}

  /// <summary>Zeiger auf ein Token; eigener Typ, weil PString unter FPC auf einen AnsiString zeigt.</summary>
  PProgressToken = ^string;

const
  cTexts: array[TMcpProgressText] of TAtlasText = (
    (De: 'Schritt %d von etwa %d'; En: 'Step %d of about %d'));

  cTokenPath = '_meta.progressToken';

threadvar
  /// <summary>Token des laufenden Aufrufs; der Text liegt in During, solange der Aufruf läuft (threadvar gibt Strings
  /// beim Ende des Threads nicht frei); nil ohne Aufruf.</summary>
  GToken: PProgressToken;

/// <summary>Token aus den Parametern AParams von tools/call als JSON-Text (Zahl oder Zeichenkette); '' ohne.</summary>
function TokenOf(const AParams: TJSONValue): string;
var
  mToken: TJSONValue;
begin
  Result := '';
  if AParams is TJSONObject then
  begin
    mToken := TJSONObject(AParams).FindValue(cTokenPath);
    if (mToken is TJSONNumber) or (mToken is TJSONString) then
    begin
      Result := mToken.ToJSON;
    end;
  end;
end;

/// <summary>Token des laufenden Aufrufs in diesem Thread; '' ohne.</summary>
function CurrentToken: string;
begin
  Result := '';
  if GToken <> nil then
  begin
    Result := GToken^;
  end;
end;

class procedure TMcpProgress.During(const AParams: TJSONValue; const ACall: TProc);
var
  mToken: string;
  mPrevious: PProgressToken;
begin
  mToken := TokenOf(AParams);
  mPrevious := GToken;
  GToken := @mToken;
  try
    ACall();
  finally
    GToken := mPrevious;
  end;
end;

class function TMcpProgress.Wanted: Boolean;
begin
  Result := CurrentToken <> '';
end;

/// <summary>Parameter der Benachrichtigung für das Token AToken (JSON-Text).</summary>
function ParamsOf(const AToken: string; AStep, APlanned: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('progressToken', TJSONObject.ParseJSONValue(AToken));
  TJsonBuild.AddNumber(Result, 'progress', AStep);
  TJsonBuild.AddNumber(Result, 'total', APlanned);
  TJsonBuild.AddText(Result, 'message', cTexts[TMcpProgressText.Step].Fmt([AStep, APlanned]));
end;

class function TMcpProgress.Reporter(const AOutgoing: IJsonRpcOutgoing): TProc<Integer, Integer>;
var
  mToken: string;
  mOutgoing: IJsonRpcOutgoing;
begin
  Result := nil;
  mToken := CurrentToken;
  mOutgoing := AOutgoing;
  if (mToken = '') or (mOutgoing = nil) then
  begin
    Exit;
  end;
  Result :=
    procedure(AStep, APlanned: Integer)
    begin
      mOutgoing.Notify(cMethod, ParamsOf(mToken, AStep, APlanned));
    end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Progress', cTexts);

end.
