/// <summary>Netzzugriff des Abgleichs mit OSV.dev (ISbomHttp) über curl.</summary>
/// <remarks>
/// Host-Adapter für den Netzzugriff des Abgleichs mit OSV.dev (#3616): ISbomHttp über curl, gestartet mit dem
/// Prozessläufer der Versionsverwaltung. curl liegt unter Windows 10 und neuer in System32 und unter Linux fast immer
/// bereit, beachtet HTTPS_PROXY und die Zertifikate des Systems; der Server braucht so keinen eigenen HTTP-Stapel
/// (auch nicht unter Free Pascal). Erzeugt nur in Shell.* und in Tests.</remarks>
unit Adapters.Sbom.Http;

interface

uses
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  TSbomCurlHttp = class(TInterfacedObject, ISbomHttp)
  private
    FRunner: IAtlasVcsRunner;
    FCurl: string;
    FTimeoutSeconds: Integer;
  public
    /// <summary>ACurl: vollständiger Pfad von curl; '' = kein Netzzugriff. ATimeoutSeconds je Anfrage.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner; const ACurl: string; ATimeoutSeconds: Integer);
    /// <summary>Neuer Zugriff als Interface; curl aus PATH (unter Windows auch aus System32).</summary>
    class function New(const ARunner: IAtlasVcsRunner; ATimeoutSeconds: Integer): ISbomHttp; static;
    /// <inheritdoc/>
    function Post(const AUrl, ABody: string; out AResponse, AError: string): Boolean;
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
    (De: 'Zeitüberschreitung nach %d s'; En: 'timed out after %d s'),
    (De: 'curl ließ sich nicht starten'; En: 'curl could not be started'),
    (De: 'curl endete mit Exit-Code %d'; En: 'curl ended with exit code %d'));

  /// <summary>Spielraum des Prozesses über dem Zeitlimit von curl, damit curl selbst den Grund nennt.</summary>
  cGraceSeconds = 5;
  cMillisecondsPerSecond = 1000;
  cJsonHeader = 'Content-Type: application/json';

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

{ TSbomCurlHttp }

constructor TSbomCurlHttp.Create(const ARunner: IAtlasVcsRunner; const ACurl: string; ATimeoutSeconds: Integer);
begin
  inherited Create;
  FRunner := ARunner;
  FCurl := ACurl;
  FTimeoutSeconds := ATimeoutSeconds;
end;

class function TSbomCurlHttp.New(const ARunner: IAtlasVcsRunner; ATimeoutSeconds: Integer): ISbomHttp;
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
    end), ATimeoutSeconds);
end;

function TSbomCurlHttp.Post(const AUrl, ABody: string; out AResponse, AError: string): Boolean;
var
  mResult: TAtlasVcsRunResult;
begin
  AResponse := '';
  AError := '';
  if (FCurl = '') or (FRunner = nil) then
  begin
    AError := cTexts[TSbomHttpText.CurlMissing].Text;
    Exit(False);
  end;
  mResult := FRunner.Run(FCurl, ['--silent', '--show-error', '--fail', '--max-time', IntToStr(FTimeoutSeconds),
    '--header', cJsonHeader, '--data-binary', ABody, AUrl], '',
    Cardinal(FTimeoutSeconds + cGraceSeconds) * cMillisecondsPerSecond);
  Result := (mResult.Outcome = TAtlasVcsOutcome.Ok) and (mResult.ExitCode = 0);
  if Result then
  begin
    AResponse := TEncoding.UTF8.GetString(mResult.Output);
  end
  else if mResult.Outcome = TAtlasVcsOutcome.TimedOut then
  begin
    AError := cTexts[TSbomHttpText.TimedOut].Fmt([FTimeoutSeconds + cGraceSeconds]);
  end
  else if mResult.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    AError := cTexts[TSbomHttpText.NotStarted].Text;
  end
  else
  begin
    AError := FirstLine(mResult.ErrorText);
    if AError = '' then
    begin
      AError := cTexts[TSbomHttpText.ExitCode].Fmt([mResult.ExitCode]);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Adapters.Sbom.Http', cTexts);

end.
