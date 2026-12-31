/// <summary>Fundstellen in der Ausgabe eines Konsolenprogramms: erkennen und die Datei dazu suchen.</summary>
/// <remarks>
/// Fundstellen „Datei.pas(12)“, „Datei.pas(12,5)“, „Datei.pas:12“ oder „Datei.pas:12:5“ in einer Zeile (#581), damit
/// das Fenster sie anklickbar macht, und der volle Pfad zu einer Angabe ohne Ordner.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ConsoleLocations;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Console;

type
  /// <summary>Fundstellen in einer Zeile und ihre Dateien.</summary>
  TAtlasConsoleLocations = record
  public
    /// <summary>Erste Fundstelle in AText; False ohne.</summary>
    class function Find(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean; static;
    /// <summary>Datei zu AFileName: wie angegeben, sonst in den Ordnern AFolders der Reihe nach (leere übergangen);
    /// ohne Treffer AFileName mit den Trennzeichen des Systems.</summary>
    class function Resolve(const AFileName: string; const AFolders: TArray<string>): string; static;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  cMaxExtension = 8;

/// <summary>Ist AChar eine Ziffer 0 bis 9?</summary>
function IsDigit(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['0'..'9']);
end;

/// <summary>Ist AChar ein Buchstabe ohne Umlaute?</summary>
function IsLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'z', 'A'..'Z']);
end;

/// <summary>Zeichen, die einen Dateinamen in einer Zeile begrenzen.</summary>
function IsPathStop(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, [' ', #9, '"', '''', '<', '>', '|', '(', ')', '[', ']', ',', ';', '=']);
end;

/// <summary>Doppelpunkt bei AColon gehört zu einem Laufwerk: ein Buchstabe davor am Anfang eines Worts, danach
/// „\“ oder „/“.</summary>
function IsDriveColon(const AText: string; AColon: Integer): Boolean;
begin
  Result := (AColon >= 2) and (AColon < Length(AText)) and IsLetter(AText[AColon - 1]) and
    ((AColon = 2) or IsPathStop(AText[AColon - 2])) and CharInSet(AText[AColon + 1], ['\', '/']);
end;

/// <summary>Ziffern ab AIndex; AValue ihr Wert, Ergebnis der Index dahinter (AIndex, wenn keine).</summary>
function ReadNumber(const AText: string; AIndex: Integer; out AValue: Integer): Integer;
begin
  AValue := 0;
  Result := AIndex;
  while (Result <= Length(AText)) and IsDigit(AText[Result]) and (AValue < MaxInt div 10) do
  begin
    AValue := AValue * 10 + Ord(AText[Result]) - Ord('0');
    Inc(Result);
  end;
end;

/// <summary>Anfang des Dateinamens, der bei AEnd endet; 0, wenn davor keine Endung „.abc“ steht.</summary>
function PathStart(const AText: string; AEnd: Integer): Integer;
var
  mDot: Integer;
begin
  Result := 0;
  mDot := AEnd;
  while (mDot > 0) and IsLetter(AText[mDot]) and (AEnd - mDot < cMaxExtension) do
  begin
    Dec(mDot);
  end;
  if (mDot = AEnd) or (mDot < 2) or (AText[mDot] <> '.') then
  begin
    Exit;
  end;
  Result := mDot;
  // Doppelpunkt nur als Laufwerk („C:\“), sonst trennt er wie ein Leerzeichen.
  while (Result > 1) and not IsPathStop(AText[Result - 1]) and
    ((AText[Result - 1] <> ':') or IsDriveColon(AText, Result - 1)) do
  begin
    Dec(Result);
  end;
  // Kein Name vor der Endung, oder eine Adresse („http://host.de:8080“): keine Datei.
  if (Result = mDot) or ((Result > 1) and (AText[Result - 1] = ':')) then
  begin
    Result := 0;
  end;
end;

/// <summary>„(12)“, „(12,5)“ bzw. „(12:5)“ ab AIndex (auf der Klammer); Ende hinter der Klammer, 0 ohne.</summary>
function ReadParenthesized(const AText: string; AIndex: Integer; var ALocation: TAtlasConsoleLocation): Integer;
var
  mNext: Integer;
begin
  Result := 0;
  mNext := ReadNumber(AText, AIndex + 1, ALocation.Line);
  if mNext = AIndex + 1 then
  begin
    Exit;
  end;
  if (mNext <= Length(AText)) and CharInSet(AText[mNext], [',', ':']) then
  begin
    mNext := ReadNumber(AText, mNext + 1, ALocation.Column);
  end;
  if (mNext <= Length(AText)) and (AText[mNext] = ')') then
  begin
    Result := mNext + 1;
  end;
end;

/// <summary>„:12“ bzw. „:12:5“ ab AIndex (auf dem Doppelpunkt); Ende dahinter, 0 ohne.</summary>
function ReadColon(const AText: string; AIndex: Integer; var ALocation: TAtlasConsoleLocation): Integer;
var
  mNext, mColumnEnd: Integer;
begin
  Result := 0;
  mNext := ReadNumber(AText, AIndex + 1, ALocation.Line);
  if mNext = AIndex + 1 then
  begin
    Exit;
  end;
  if (mNext < Length(AText)) and (AText[mNext] = ':') then
  begin
    mColumnEnd := ReadNumber(AText, mNext + 1, ALocation.Column);
    if mColumnEnd > mNext + 1 then
    begin
      mNext := mColumnEnd;
    end;
  end;
  Result := mNext;
end;

{ TAtlasConsoleLocations }

class function TAtlasConsoleLocations.Find(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean;
var
  mIndex, mStart, mEnd: Integer;
begin
  for mIndex := 2 to Length(AText) - 1 do
  begin
    if not CharInSet(AText[mIndex], ['(', ':']) or not IsDigit(AText[mIndex + 1]) then
    begin
      Continue;
    end;
    mStart := PathStart(AText, mIndex - 1);
    if mStart = 0 then
    begin
      Continue;
    end;
    ALocation := Default(TAtlasConsoleLocation);
    if AText[mIndex] = '(' then
    begin
      mEnd := ReadParenthesized(AText, mIndex, ALocation);
    end
    else
    begin
      mEnd := ReadColon(AText, mIndex, ALocation);
    end;
    if (mEnd = 0) or (ALocation.Line < 1) then
    begin
      Continue;
    end;
    ALocation.FileName := Copy(AText, mStart, mIndex - mStart);
    ALocation.Start := mStart;
    ALocation.Length := mEnd - mStart;
    Exit(True);
  end;
  ALocation := Default(TAtlasConsoleLocation);
  Result := False;
end;

class function TAtlasConsoleLocations.Resolve(const AFileName: string; const AFolders: TArray<string>): string;
var
  mName, mFolder, mCandidate: string;
begin
  // Pfade mit „/“ trennt ExtractFilePath unter Windows nicht: erst angleichen.
  mName := StringReplace(AFileName, '/', PathDelim, [rfReplaceAll]);
  Result := mName;
  if (ExtractFileDrive(mName) <> '') or FileExists(mName) then
  begin
    Exit;
  end;
  for mFolder in AFolders do
  begin
    if mFolder = '' then
    begin
      Continue;
    end;
    mCandidate := TPath.Combine(mFolder, mName);
    if FileExists(mCandidate) then
    begin
      Result := mCandidate;
      Exit;
    end;
  end;
end;

end.
