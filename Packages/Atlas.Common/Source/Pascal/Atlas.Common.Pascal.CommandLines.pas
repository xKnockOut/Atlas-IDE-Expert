/// <summary>Zerlegt Befehlszeilen "/name Argumente" im Quelltext und prüft, ob eine Zeile im Code steht.</summary>
/// <remarks>
/// Befehlszeilen im Quelltext (#293): "/name Argumente" zerlegen und prüfen, ob
/// eine Zeile im Code steht (nicht in Kommentar, String oder asm). Welche Befehle
/// es gibt und was sie tun, weiß Editing.Internals.SlashCommands.
/// IsCodeLineIn zerlegt dafür nur den Text bis zum Ende der Befehlszeile: Nach
/// Enter fragte der Server sonst die ganze Datei ab, bei 33.000 Zeilen ein
/// Fünftel der Zeit eines Schnellbefehls. Was hinter der Zeile steht, ändert
/// das Urteil nicht (IsCodeLine bricht dort ab).</remarks>
unit Atlas.Common.Pascal.CommandLines;

interface

uses
  Atlas.Common.Pascal.Contract;

type
  TPascalCommandLines = class
  public
    /// <summary>Ist ALine ein Befehl "/name Argumente"? Ohne Prüfung, ob der Name bekannt ist.</summary>
    class function Split(const ALine: string; out AName, AArguments: string): Boolean; static;
    /// <summary>Steht Zeile ALine im Code (nicht in Kommentar, String oder asm)?</summary>
    class function IsCodeLine(const ATokens: TArray<TPascalToken>; ALine: Integer): Boolean; static;
    /// <summary>Wie IsCodeLine über die Token von AText, zerlegt aber nur bis zum Ende von Zeile ALine.</summary>
    class function IsCodeLineIn(const AText: string; ALine: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Lexer;

/// <summary>Länge von AText bis einschließlich des Zeilenendes von Zeile ALine (gezählt an #10; ein
/// Zeilenende aus #13 allein verlängert den Ausschnitt nur); ganzer Text, wenn es so viele Zeilen nicht gibt.
/// </summary>
function LengthThroughLine(const AText: string; ALine: Integer): Integer;
var
  mBreaks, mIndex: Integer;
begin
  Result := Length(AText);
  mBreaks := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(mBreaks);
      if mBreaks > ALine then
      begin
        Exit(mIndex);
      end;
    end;
  end;
end;

{ TPascalCommandLines }

class function TPascalCommandLines.Split(const ALine: string; out AName, AArguments: string): Boolean;
var
  mText: string;
  mIndex: Integer;
begin
  AName := '';
  AArguments := '';
  mText := Trim(ALine);
  // "/name": Buchstabe direkt nach "/"; "//" ist ein Kommentar.
  if (Length(mText) < 2) or (mText[1] <> '/') or not CharInSet(mText[2], ['A'..'Z', 'a'..'z']) then
  begin
    Exit(False);
  end;
  mIndex := 2;
  while (mIndex <= Length(mText)) and CharInSet(mText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_', '!', '-']) do
  begin
    Inc(mIndex);
  end;
  if (mIndex <= Length(mText)) and (mText[mIndex] <> ' ') then
  begin
    Exit(False);
  end;
  AName := Copy(mText, 2, mIndex - 2);
  AArguments := Trim(Copy(mText, mIndex, MaxInt));
  Result := True;
end;

class function TPascalCommandLines.IsCodeLine(const ATokens: TArray<TPascalToken>; ALine: Integer): Boolean;
var
  mToken: TPascalToken;
  mInAsm: Boolean;
begin
  mInAsm := False;
  for mToken in ATokens do
  begin
    if mToken.StartPos.Line > ALine then
    begin
      Break;
    end;
    // Mehrzeiliger Kommentar oder String über der Zeile.
    if (mToken.StartPos.Line < ALine) and (mToken.EndPos.Line >= ALine) and
      (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.StringLiteral]) then
    begin
      Exit(False);
    end;
    if mToken.StartPos.Line < ALine then
    begin
      if mToken.IsKeyword('asm') then
      begin
        mInAsm := True;
      end
      else if mInAsm and mToken.IsKeyword('end') then
      begin
        mInAsm := False;
      end;
    end;
  end;
  Result := not mInAsm;
end;

class function TPascalCommandLines.IsCodeLineIn(const AText: string; ALine: Integer): Boolean;
begin
  Result := IsCodeLine(TPascalLexer.Tokenize(Copy(AText, 1, LengthThroughLine(AText, ALine))), ALine);
end;

end.
