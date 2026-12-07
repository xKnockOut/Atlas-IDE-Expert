unit Atlas.Common.Http.Messages;

// Platform-Feature Http (#2429): Anfrage und Antwort des kleinen HTTP-Servers für den Doku-Browser. Gelesen wird nur
// der Kopf einer Anfrage (GET und HEAD haben keinen Rumpf), geschrieben eine Antwort mit Länge und
// "Connection: close". Pfad und Abfrage sind %-kodiertes UTF-8.

interface

uses
  System.SysUtils;

type
  /// <summary>Kopf einer HTTP-Anfrage.</summary>
  THttpRequest = record
    /// <summary>Methode in Großbuchstaben (GET, HEAD …).</summary>
    Method: string;
    /// <summary>Pfad ohne Abfrage, dekodiert; beginnt mit /.</summary>
    Path: string;
    /// <summary>Abfrage hinter ?, noch kodiert.</summary>
    Query: string;
    /// <summary>Wert der Kopfzeile Host (ohne Leerraum); '' ohne.</summary>
    Host: string;
    /// <summary>Wert des Abfrageparameters AName (dekodiert, + als Leerzeichen); '' wenn er fehlt.</summary>
    function QueryValue(const AName: string): string;
  end;

  /// <summary>Antwort des Servers.</summary>
  THttpResponse = record
    Status: Integer;
    ContentType: string;
    Body: TBytes;
    /// <summary>Antwort mit Text AText als UTF-8; AContentType ohne charset.</summary>
    class function Text(AStatus: Integer; const AContentType, AText: string): THttpResponse; static;
  end;

  THttpWire = record
  public
    /// <summary>Liest den Kopf AHead (bis zur Leerzeile): Anfragezeile und Host. False bei kaputter Anfragezeile oder
    /// Pfad ohne /.</summary>
    class function TryParse(const AHead: string; out ARequest: THttpRequest): Boolean; static;
    /// <summary>Position hinter der Leerzeile (CR LF CR LF) in ABuffer; -1 wenn der Kopf noch nicht vollständig ist.
    /// </summary>
    class function HeadEnd(const ABuffer: TBytes): Integer; static;
    /// <summary>Antwort als Bytes; AHeadOnly (HEAD) lässt den Rumpf weg, nennt aber seine Länge.</summary>
    class function Encode(const AResponse: THttpResponse; AHeadOnly: Boolean): TBytes; static;
    /// <summary>%-Kodierung als UTF-8 auflösen; APlusIsSpace für Abfragewerte.</summary>
    class function Decode(const AText: string; APlusIsSpace: Boolean): string; static;
    /// <summary>Text eines Statuscodes (200 → OK).</summary>
    class function Reason(AStatus: Integer): string; static;
  end;

implementation

uses
  System.StrUtils;

function HexValue(AChar: Char): Integer;
begin
  case AChar of
    '0'..'9':
      Result := Ord(AChar) - Ord('0');
    'a'..'f':
      Result := Ord(AChar) - Ord('a') + 10;
    'A'..'F':
      Result := Ord(AChar) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

class function THttpWire.Decode(const AText: string; APlusIsSpace: Boolean): string;
var
  mBytes, mChar: TBytes;
  mCount, mIndex, mHigh, mLow, mWidth: Integer;
begin
  SetLength(mBytes, Length(AText) * 4);
  mCount := 0;
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mHigh := -1;
    mLow := -1;
    if (AText[mIndex] = '%') and (mIndex + 2 <= Length(AText)) then
    begin
      mHigh := HexValue(AText[mIndex + 1]);
      mLow := HexValue(AText[mIndex + 2]);
    end;
    if (mHigh >= 0) and (mLow >= 0) then
    begin
      mBytes[mCount] := Byte(mHigh * 16 + mLow);
      Inc(mCount);
      Inc(mIndex, 3);
      Continue;
    end;
    if APlusIsSpace and (AText[mIndex] = '+') then
    begin
      mBytes[mCount] := Ord(' ');
      Inc(mCount);
    end
    else
    begin
      mWidth := 1;
      if (AText[mIndex] >= #$D800) and (AText[mIndex] <= #$DBFF) and (mIndex < Length(AText)) then
      begin
        mWidth := 2;
      end;
      mChar := TEncoding.UTF8.GetBytes(Copy(AText, mIndex, mWidth));
      Move(mChar[0], mBytes[mCount], Length(mChar));
      Inc(mCount, Length(mChar));
      Inc(mIndex, mWidth - 1);
    end;
    Inc(mIndex);
  end;
  SetLength(mBytes, mCount);
  try
    Result := TEncoding.UTF8.GetString(mBytes);
  except
    on EEncodingError do
    begin
      Result := TEncoding.ANSI.GetString(mBytes);
    end;
  end;
end;

function THttpRequest.QueryValue(const AName: string): string;
var
  mPart: string;
  mEqual: Integer;
begin
  for mPart in Query.Split(['&']) do
  begin
    mEqual := Pos('=', mPart);
    if (mEqual > 0) and (THttpWire.Decode(Copy(mPart, 1, mEqual - 1), True) = AName) then
    begin
      Exit(THttpWire.Decode(Copy(mPart, mEqual + 1, MaxInt), True));
    end;
  end;
  Result := '';
end;

class function THttpResponse.Text(AStatus: Integer; const AContentType, AText: string): THttpResponse;
begin
  Result := Default(THttpResponse);
  Result.Status := AStatus;
  Result.ContentType := AContentType + '; charset=utf-8';
  Result.Body := TEncoding.UTF8.GetBytes(AText);
end;

class function THttpWire.TryParse(const AHead: string; out ARequest: THttpRequest): Boolean;
var
  mLine: string;
  mLines, mParts: TArray<string>;
  mTarget: string;
  mQuestion, mIndex: Integer;
begin
  ARequest := Default(THttpRequest);
  mLines := AHead.Split([#13#10]);
  mLine := '';
  if mLines <> nil then
  begin
    mLine := mLines[0];
  end;
  mParts := mLine.Split([' ']);
  Result := (Length(mParts) = 3) and mParts[2].StartsWith('HTTP/') and mParts[1].StartsWith('/');
  if not Result then
  begin
    Exit;
  end;
  ARequest.Method := UpperCase(mParts[0]);
  mTarget := mParts[1];
  mQuestion := Pos('?', mTarget);
  if mQuestion > 0 then
  begin
    ARequest.Query := Copy(mTarget, mQuestion + 1, MaxInt);
    mTarget := Copy(mTarget, 1, mQuestion - 1);
  end;
  ARequest.Path := Decode(mTarget, False);
  for mIndex := 1 to High(mLines) do
  begin
    if StartsText('Host:', mLines[mIndex]) then
    begin
      ARequest.Host := Trim(Copy(mLines[mIndex], Length('Host:') + 1, MaxInt));
    end;
  end;
end;

class function THttpWire.HeadEnd(const ABuffer: TBytes): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to Length(ABuffer) - 4 do
  begin
    if (ABuffer[mIndex] = 13) and (ABuffer[mIndex + 1] = 10) and (ABuffer[mIndex + 2] = 13) and
      (ABuffer[mIndex + 3] = 10) then
    begin
      Exit(mIndex + 4);
    end;
  end;
  Result := -1;
end;

class function THttpWire.Reason(AStatus: Integer): string;
begin
  case AStatus of
    200:
      Result := 'OK';
    400:
      Result := 'Bad Request';
    403:
      Result := 'Forbidden';
    404:
      Result := 'Not Found';
    405:
      Result := 'Method Not Allowed';
    408:
      Result := 'Request Timeout';
    431:
      Result := 'Request Header Fields Too Large';
    500:
      Result := 'Internal Server Error';
  else
    Result := 'Status';
  end;
end;

class function THttpWire.Encode(const AResponse: THttpResponse; AHeadOnly: Boolean): TBytes;
var
  mHead: string;
begin
  mHead := 'HTTP/1.1 ' + IntToStr(AResponse.Status) + ' ' + Reason(AResponse.Status) + #13#10 +
    'Content-Type: ' + AResponse.ContentType + #13#10 +
    'Content-Length: ' + IntToStr(Length(AResponse.Body)) + #13#10 +
    'Connection: close'#13#10 +
    'Cache-Control: no-store'#13#10#13#10;
  Result := TEncoding.ASCII.GetBytes(mHead);
  if not AHeadOnly then
  begin
    Result := Result + AResponse.Body;
  end;
end;

end.
