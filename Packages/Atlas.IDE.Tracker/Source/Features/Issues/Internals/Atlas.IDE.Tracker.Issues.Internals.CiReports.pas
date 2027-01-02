/// <summary>Bausteine aller CI-Anbieter ohne VCL und Netz: Kodieren, Fehlermeldungen, Fehlerarten, Tests,
/// Dauer.</summary>
/// <remarks>
/// Bausteine aller CI-Anbieter (#763, #1435) ohne VCL und Netz: Teile einer
/// Adresse kodieren, die erste Zeile einer Fehlermeldung, die Fehlerart zu
/// einem HTTP-Status, fehlgeschlagene Tests mit Obergrenze sammeln, die Dauer
/// zwischen zwei Zeitpunkten, Ergebnis zu einer Kennung, das erste Element einer
/// Liste und der Ablauf einer Abfrage (nur 200 zählt; ein zweiter Aufruf in der
/// restlichen Zeit).
/// Genutzt von Jenkins, GitHub Actions, GitLab CI und TeamCity
/// (Atlas.IDE.Tracker.Issues.Providers.*).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiReports;

interface

uses
  System.SysUtils,
  System.Diagnostics,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasCiReports = record
  public const
    /// <summary>Höchstens so viele Zeichen einer Fehlermeldung werden gespeichert.</summary>
    cMaxMessage = 300;
  public
    /// <summary>Teil einer Adresse: UTF-8, alles außer A–Z, a–z, 0–9 und -._~ als %XX.</summary>
    class function Encode(const AText: string): string; static;
    /// <summary>Erste nicht leere Zeile ohne Leerraum, gekürzt auf cMaxMessage Zeichen.</summary>
    class function FirstLine(const AText: string): string; static;
    /// <summary>Fehler zu einem HTTP-Status außer 200: 401/403 Unauthorized, 404 NotFound, 429 RateLimited, sonst
    /// Server.</summary>
    class function ErrorOfStatus(AStatus: Integer): TAtlasCiFetchError; static;
    /// <summary>Meldet der Status AStatus mit dem Text AText ein überschrittenes Abfragelimit? Immer bei 429, bei 403
    /// nur mit dem Hinweis darauf: GitHub antwortet so auch mit gültigem Token.</summary>
    class function IsRateLimited(AStatus: Integer; const AText: string): Boolean; static;
    /// <summary>Fehlschlag ATest (ohne Leerraum) mit der ersten Zeile von AMessage anhängen; nichts ohne Namen oder
    /// ab TAtlasCiBuild.cMaxFailures.</summary>
    class procedure AddFailure(var ABuild: TAtlasCiBuild; const ATest, AMessage: string); static;
    /// <summary>Millisekunden von AStartUtc bis AEndUtc; 0, wenn einer fehlt oder das Ende vor dem Anfang liegt.
    /// </summary>
    class function DurationMs(AStartUtc, AEndUtc: TDateTime): Int64; static;
    /// <summary>GET auf AUrl; True nur bei Status 200 (AText ist dann der Inhalt). Sonst AText leer und AError die
    /// Fehlerart des Status bzw. des Transports; 403 mit „rate limit“ im Text ist RateLimited.</summary>
    class function GetJson(const ATransport: IAtlasCiTransport; const AUrl: string; ATimeoutMs: Integer;
      out AText: string; out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Was von ATimeoutMs nach der Laufzeit von AWatch bleibt, nie unter 0.</summary>
    class function RestMs(ATimeoutMs: Integer; const AWatch: TStopwatch): Integer; static;
    /// <summary>Ergebnis zur Kennung AKey (ohne Groß-/Kleinschreibung) aus den gleich langen Listen AKeys und
    /// AOutcomes; Unknown für andere.</summary>
    class function OutcomeOf(const AKey: string; const AKeys: array of string;
      const AOutcomes: array of TAtlasCiOutcome): TAtlasCiOutcome; static;
    /// <summary>Erstes Element der Liste AItems als Objekt (gehört weiter AItems). False mit Invalid ohne Liste oder
    /// wenn es kein Objekt ist, mit NoBuild bei leerer Liste.</summary>
    class function FirstItem(AItems: TJSONArray; out AItem: TJSONObject; out AError: TAtlasCiFetchError): Boolean;
      static;
    /// <summary>Anfang jeder Abfrage: ABuild leer; False mit NotConfigured ohne vollständigen Job oder Transport.
    /// </summary>
    class function CanFetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; out ABuild: TAtlasCiBuild;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Zweiter Aufruf einer Abfrage in der Zeit, die von ATimeoutMs nach AWatch bleibt: True nur mit
    /// Restzeit und Status 200. Fehler zählen nicht (der erste Aufruf hat den Build schon gebracht).</summary>
    class function GetInRest(const ATransport: IAtlasCiTransport; const AUrl: string; ATimeoutMs: Integer;
      const AWatch: TStopwatch; out AText: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.DateUtils,
  System.Generics.Collections;

const
  // Steht bei GitHub in der Meldung zu 403, wenn das Limit erschöpft ist (ohne Token 60 Anfragen je Stunde).
  cRateLimitText = 'rate limit';

/// <summary>Zeichen, die in einer Adresse unverändert bleiben (RFC 3986, „unreserved“).</summary>
function IsUnreserved(AValue: Byte): Boolean;
begin
  Result := CharInSet(Char(AValue), ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~']);
end;

{ TAtlasCiReports }

class function TAtlasCiReports.Encode(const AText: string): string;
var
  mBytes: TBytes;
  mValue: Byte;
begin
  Result := '';
  mBytes := TEncoding.UTF8.GetBytes(AText);
  for mValue in mBytes do
  begin
    if IsUnreserved(mValue) then
    begin
      Result := Result + Char(mValue);
    end
    else
    begin
      Result := Result + '%' + IntToHex(mValue, 2);
    end;
  end;
end;

class function TAtlasCiReports.FirstLine(const AText: string): string;
var
  mLines: TArray<string>;
  mLine: string;
begin
  Result := '';
  mLines := AText.Replace(#13, #10).Split([#10]);
  for mLine in mLines do
  begin
    if Trim(mLine) <> '' then
    begin
      Result := Trim(mLine);
      Break;
    end;
  end;
  if Length(Result) > cMaxMessage then
  begin
    Result := Copy(Result, 1, cMaxMessage - 1) + #$2026;
  end;
end;

class function TAtlasCiReports.ErrorOfStatus(AStatus: Integer): TAtlasCiFetchError;
begin
  case AStatus of
    TAtlasHttpStatus.cUnauthorized, TAtlasHttpStatus.cForbidden:
      Result := TAtlasCiFetchError.Unauthorized;
    TAtlasHttpStatus.cNotFound:
      Result := TAtlasCiFetchError.NotFound;
    TAtlasHttpStatus.cTooManyRequests:
      Result := TAtlasCiFetchError.RateLimited;
  else
    Result := TAtlasCiFetchError.Server;
  end;
end;

class procedure TAtlasCiReports.AddFailure(var ABuild: TAtlasCiBuild; const ATest, AMessage: string);
var
  mFailure: TAtlasCiFailure;
begin
  mFailure.Test := Trim(ATest);
  if (mFailure.Test = '') or (Length(ABuild.Failures) >= TAtlasCiBuild.cMaxFailures) then
  begin
    Exit;
  end;
  mFailure.Message := FirstLine(AMessage);
  ABuild.Failures := ABuild.Failures + [mFailure];
end;

class function TAtlasCiReports.DurationMs(AStartUtc, AEndUtc: TDateTime): Int64;
begin
  Result := 0;
  if (AStartUtc > 0) and (AEndUtc > AStartUtc) then
  begin
    Result := MilliSecondsBetween(AEndUtc, AStartUtc);
  end;
end;

class function TAtlasCiReports.IsRateLimited(AStatus: Integer; const AText: string): Boolean;
begin
  Result := (ErrorOfStatus(AStatus) = TAtlasCiFetchError.RateLimited) or
    ((AStatus = TAtlasHttpStatus.cForbidden) and ContainsText(AText, cRateLimitText));
end;

class function TAtlasCiReports.GetJson(const ATransport: IAtlasCiTransport; const AUrl: string; ATimeoutMs: Integer;
  out AText: string; out AError: TAtlasCiFetchError): Boolean;
var
  mStatus: Integer;
begin
  Result := False;
  if not ATransport.Get(AUrl, ATimeoutMs, mStatus, AText, AError) then
  begin
    AText := '';
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := ErrorOfStatus(mStatus);
    if IsRateLimited(mStatus, AText) then
    begin
      AError := TAtlasCiFetchError.RateLimited;
    end;
    AText := '';
    Exit;
  end;
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

class function TAtlasCiReports.RestMs(ATimeoutMs: Integer; const AWatch: TStopwatch): Integer;
var
  mRest: Int64;
begin
  mRest := Int64(ATimeoutMs) - AWatch.ElapsedMilliseconds;
  if mRest < 0 then
  begin
    mRest := 0;
  end;
  Result := Integer(mRest);
end;

class function TAtlasCiReports.OutcomeOf(const AKey: string; const AKeys: array of string;
  const AOutcomes: array of TAtlasCiOutcome): TAtlasCiOutcome;
var
  mIndex: Integer;
begin
  Result := TAtlasCiOutcome.Unknown;
  for mIndex := 0 to High(AKeys) do
  begin
    if SameText(AKeys[mIndex], AKey) and (mIndex <= High(AOutcomes)) then
    begin
      Exit(AOutcomes[mIndex]);
    end;
  end;
end;

class function TAtlasCiReports.FirstItem(AItems: TJSONArray; out AItem: TJSONObject;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AItem := nil;
  AError := TAtlasCiFetchError.Invalid;
  if (AItems <> nil) and (AItems.Count = 0) then
  begin
    AError := TAtlasCiFetchError.NoBuild;
  end
  else if (AItems <> nil) and (AItems.Items[0] is TJSONObject) then
  begin
    AItem := TJSONObject(AItems.Items[0]);
    AError := TAtlasCiFetchError.None;
  end;
  Result := AItem <> nil;
end;

class function TAtlasCiReports.CanFetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
begin
  ABuild := TAtlasCiBuild.Empty;
  AError := TAtlasCiFetchError.None;
  Result := AJob.Configured and (ATransport <> nil);
  if not Result then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
  end;
end;

class function TAtlasCiReports.GetInRest(const ATransport: IAtlasCiTransport; const AUrl: string;
  ATimeoutMs: Integer; const AWatch: TStopwatch; out AText: string): Boolean;
var
  mError: TAtlasCiFetchError;
begin
  AText := '';
  Result := (RestMs(ATimeoutMs, AWatch) > 0) and GetJson(ATransport, AUrl, RestMs(ATimeoutMs, AWatch), AText, mError);
end;

end.
