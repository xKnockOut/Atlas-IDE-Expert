/// <summary>Netzwerkfehler der Update-Prüfung als kurze Angabe mit dem WinHTTP-Code, ohne Adresse.</summary>
/// <remarks>
/// THTTPClient nennt den Code nur in der Meldung der Ausnahme, teils zusammen mit der Adresse. Ins Protokoll und in
/// den Zustand (updates.json) kommt deshalb nur „WinHTTP 12030“; den Text in der Sprache der Oberfläche bildet
/// TAtlasUpdateTexts.CheckFailureText erst beim Anzeigen.</remarks>
unit Atlas.Plugin.Updates.NetFailure;

interface

type
  TAtlasNetFailure = class
  public
    /// <summary>Angabe zur Meldung AMessage einer Ausnahme der RTL: „WinHTTP 12030“, ohne WinHTTP-Code
    /// AClassName.</summary>
    class function Describe(const AMessage, AClassName: string): string; static;
    /// <summary>Code aus einer Angabe von Describe; 0, wenn AError keinen enthält.</summary>
    class function CodeOf(const AError: string): Integer; static;
  end;

implementation

uses
  System.SysUtils;

const
  cPrefix = 'WinHTTP ';
  /// <summary>Bereich der WinHTTP-Codes (WINHTTP_ERROR_BASE bis WINHTTP_ERROR_LAST, mit Reserve).</summary>
  cFirstCode = 12000;
  cLastCode = 12999;

/// <summary>AText als WinHTTP-Code; 0, wenn es keiner ist.</summary>
function ToCode(const AText: string): Integer;
begin
  Result := StrToIntDef(AText, 0);
  if (Result < cFirstCode) or (Result > cLastCode) then
  begin
    Result := 0;
  end;
end;

/// <summary>Erster WinHTTP-Code in AText; 0 ohne. Eine Ziffernfolge zählt nur als Ganzes.</summary>
function FirstCode(const AText: string): Integer;
var
  mIndex, mStart: Integer;
begin
  Result := 0;
  mIndex := 1;
  while (Result = 0) and (mIndex <= Length(AText)) do
  begin
    mStart := mIndex;
    while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['0'..'9']) do
    begin
      Inc(mIndex);
    end;
    Result := ToCode(Copy(AText, mStart, mIndex - mStart));
    Inc(mIndex);
  end;
end;

{ TAtlasNetFailure }

class function TAtlasNetFailure.Describe(const AMessage, AClassName: string): string;
var
  mAddress, mCode: Integer;
begin
  // Der Code steht vor der Adresse; Ziffern in der Adresse sind keiner.
  mAddress := Pos('://', AMessage);
  if mAddress = 0 then
  begin
    mAddress := Length(AMessage) + 1;
  end;
  mCode := FirstCode(Copy(AMessage, 1, mAddress - 1));
  Result := AClassName;
  if mCode <> 0 then
  begin
    Result := cPrefix + IntToStr(mCode);
  end;
end;

class function TAtlasNetFailure.CodeOf(const AError: string): Integer;
begin
  Result := 0;
  if AError.StartsWith(cPrefix) then
  begin
    Result := ToCode(Copy(AError, Length(cPrefix) + 1, MaxInt));
  end;
end;

end.
