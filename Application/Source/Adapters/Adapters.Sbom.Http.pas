/// <summary>Netzzugriff des Abgleichs mit OSV.dev (ISbomHttp) über curl.</summary>
/// <remarks>
/// Host-Adapter für den Netzzugriff des Abgleichs mit OSV.dev (#3616): ISbomHttp über curl, gestartet mit dem
/// Prozessläufer der Versionsverwaltung. curl liegt unter Windows 10 und neuer in System32 und unter Linux fast immer
/// bereit, beachtet HTTPS_PROXY und die Zertifikate des Systems; der Server braucht so keinen eigenen HTTP-Stapel
/// (auch nicht unter Free Pascal). Mit --fail endet curl ab HTTP 400 mit Exit-Code 22 und nennt den Status auf stderr;
/// 429 und 5xx gelten als nicht erreichbar, die übrigen als Ablehnung dieser einen Anfrage. Erzeugt nur in Shell.* und
/// in Tests.</remarks>
unit Adapters.Sbom.Http;

interface

uses
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Netzzugriff über curl.</summary>
  TSbomCurlHttp = class(TInterfacedObject, ISbomHttp)
  private
    FRunner: IAtlasVcsRunner;
    FCurl: string;
  public
    /// <summary>ACurl: vollständiger Pfad von curl; '' = kein Netzzugriff.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner; const ACurl: string);
    /// <summary>Neuer Zugriff als Interface; curl aus PATH (unter Windows auch aus System32).</summary>
    class function New(const ARunner: IAtlasVcsRunner): ISbomHttp; static;
    /// <inheritdoc/>
    function Post(const AUrl, ABody: string; ATimeoutMs: Integer; out AResponse, AError: string): TSbomHttpOutcome;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.VersionControl.Repository.Tools;

{$SCOPEDENUMS ON}

type
  TSbomHttpText = (CurlMissing, TimedOut, NotStarted, ExitCode);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TSbomHttpText] of TAtlasText = (
    (De: 'curl nicht gefunden'; En: 'curl not found'),
    (De: 'Zeitüberschreitung nach %d ms'; En: 'timed out after %d ms'),
    (De: 'curl ließ sich nicht starten'; En: 'curl could not be started'),
    (De: 'curl endete mit Exit-Code %d'; En: 'curl ended with exit code %d'));

  /// <summary>Spielraum des Prozesses über dem Zeitlimit von curl in Millisekunden, damit curl selbst den Grund
  /// nennt.</summary>
  cGraceMs = 2000;
  cJsonHeader = 'Content-Type: application/json';
  /// <summary>Exit-Codes von curl: HTTP-Status ab 400 (--fail) und Zeitlimit (--max-time).</summary>
  cCurlHttpError = 22;
  cCurlTimeout = 28;
  /// <summary>Text von curl vor dem HTTP-Status.</summary>
  cStatusPrefix = 'returned error: ';
  cStatusLength = 3;
  cTooManyRequests = 429;
  cFirstServerError = 500;

function FirstLine(const AText: string): string;
var
  mEnd: Integer;
begin
  Result := StringReplace(AText, #13, '', [rfReplaceAll]);
  mEnd := Pos(#10, Result);
  if mEnd > 0 then
  begin
    Result := Copy(Result, 1, mEnd - 1);
  end;
  Result := Trim(Result);
end;

/// <summary>Ausgang zu einem HTTP-Fehler, dessen Status curl in AMessage nennt; ohne lesbaren Status Rejected.
/// </summary>
function HttpErrorOutcome(const AMessage: string): TSbomHttpOutcome;
var
  mStatus: Integer;
begin
  mStatus := StrToIntDef(Copy(AMessage, Pos(cStatusPrefix, AMessage) + Length(cStatusPrefix), cStatusLength), 0);
  Result := TSbomHttpOutcome.Rejected;
  if (mStatus = cTooManyRequests) or (mStatus >= cFirstServerError) then
  begin
    Result := TSbomHttpOutcome.Unreachable;
  end;
end;

/// <summary>Ausgang und Grund zu einem Lauf von curl, der mit einem Exit-Code über 0 endete.</summary>
function FailureOf(const ARun: TAtlasVcsRunResult; out AError: string): TSbomHttpOutcome;
begin
  AError := FirstLine(ARun.ErrorText);
  if AError = '' then
  begin
    AError := cTexts[TSbomHttpText.ExitCode].Fmt([ARun.ExitCode]);
  end;
  case ARun.ExitCode of
    cCurlTimeout:
      Result := TSbomHttpOutcome.TimedOut;
    cCurlHttpError:
      Result := HttpErrorOutcome(AError);
  else
    Result := TSbomHttpOutcome.Unreachable;
  end;
end;

/// <summary>Zeitlimit für curl in Sekunden mit drei Nachkommastellen: --max-time 1.500.</summary>
function CurlSeconds(ATimeoutMs: Integer): string;
begin
  Result := Format('%.3f', [ATimeoutMs / MSecsPerSec], TFormatSettings.Invariant);
end;

{ TSbomCurlHttp }

constructor TSbomCurlHttp.Create(const ARunner: IAtlasVcsRunner; const ACurl: string);
begin
  inherited Create;
  FRunner := ARunner;
  FCurl := ACurl;
end;

class function TSbomCurlHttp.New(const ARunner: IAtlasVcsRunner): ISbomHttp;
var
  mSystem: TArray<string>;
begin
  mSystem := nil;
  if GetEnvironmentVariable('SystemRoot') <> '' then
  begin
    mSystem := [IncludeTrailingPathDelimiter(GetEnvironmentVariable('SystemRoot')) + 'System32'];
  end;
  Result := TSbomCurlHttp.Create(ARunner, TAtlasVcsTools.Locate('curl', GetEnvironmentVariable('PATH'), mSystem,
    function(const APath: string): Boolean
    begin
      Result := FileExists(APath);
    end));
end;

function TSbomCurlHttp.Post(const AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse, AError: string): TSbomHttpOutcome;
var
  mResult: TAtlasVcsRunResult;
begin
  AResponse := '';
  AError := '';
  Result := TSbomHttpOutcome.Unreachable;
  if (FCurl = '') or (FRunner = nil) then
  begin
    AError := cTexts[TSbomHttpText.CurlMissing].Text;
    Exit;
  end;
  mResult := FRunner.Run(FCurl, ['--silent', '--show-error', '--fail', '--max-time', CurlSeconds(ATimeoutMs),
    '--header', cJsonHeader, '--data-binary', ABody, AUrl], '', Cardinal(ATimeoutMs + cGraceMs));
  if mResult.Outcome = TAtlasVcsOutcome.TimedOut then
  begin
    AError := cTexts[TSbomHttpText.TimedOut].Fmt([ATimeoutMs + cGraceMs]);
    Result := TSbomHttpOutcome.TimedOut;
  end
  else if mResult.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    AError := cTexts[TSbomHttpText.NotStarted].Text;
  end
  else if mResult.ExitCode = 0 then
  begin
    AResponse := TEncoding.UTF8.GetString(mResult.Output);
    Result := TSbomHttpOutcome.Answered;
  end
  else
  begin
    Result := FailureOf(mResult, AError);
  end;
end;

initialization
  TAtlasTextTables.Add('Adapters.Sbom.Http', cTexts);

end.
