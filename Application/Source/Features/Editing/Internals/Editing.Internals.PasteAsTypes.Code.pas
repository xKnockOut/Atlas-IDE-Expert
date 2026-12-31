/// <summary>Einfügen als Delphi-Typen: gemeinsame Bausteine ohne Protokollbezug – Optionen, Namen und Art eines
/// Werts.</summary>
/// <remarks>
/// Einfügen als Delphi-Typen (#2558), gemeinsame Bausteine ohne Protokollbezug: Optionen, Namen (Pascal-Schreibweise,
/// Einzahl, reservierte Wörter), Art eines Werts aus Text, String-Literale und die Einrückung des erzeugten Codes.
/// Typen tragen das T der Delphi-Konvention; Konstanten und Felder von Klassen das Präfix aus naming-prefix.</remarks>
unit Editing.Internals.PasteAsTypes.Code;

interface

uses
  Atlas.Common.Pascal.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>JSON-Objekte als Record oder als Klasse (editor.pasteAs.objectKind).</summary>
  TPasteAsObjectKind = (RecordType, ClassType);

  /// <summary>Art eines einfachen Werts; Unknown für null, Mixed für unvereinbare Werte.</summary>
  TPasteAsScalar = (Unknown, Bool, Int, Int64, Float, Str, Date, Mixed);

  TPasteAsOptions = record
    /// <summary>Name des Wurzeltyps (Vorgabe TRoot).</summary>
    RootName: string;
    ObjectKind: TPasteAsObjectKind;
    Prefixes: TPascalNamePrefixes;
    IndentSize: Integer;
    UseTabs: Boolean;
    LineBreak: string;
    /// <summary>Die Einfügestelle liegt in einem type-Abschnitt: ohne das Wort type.</summary>
    InTypeSection: Boolean;
    /// <summary>Vorgaben: Wurzeltyp TRoot, Records statt Klassen, Standardpräfixe für Namen.</summary>
    class function Default: TPasteAsOptions; static;
  end;

  TPasteAsCode = record
  public const
    cDefaultRoot = 'TRoot';
    /// <summary>Höchstens so viele Zeichen eines Literals am Stück (Delphi erlaubt 255).</summary>
    cLiteralChunk = 200;
  public
    /// <summary>Gültiger Bezeichner in Pascal-Schreibweise (created_at → CreatedAt, 2fa → Field2fa); reservierte
    /// Wörter mit &amp; (&amp;Type).</summary>
    class function FieldName(const AKey: string): string; static;
    /// <summary>Wie FieldName ohne &amp;, für Teile von Typnamen.</summary>
    class function PascalName(const AKey: string): string; static;
    /// <summary>Einzahl eines englischen Plurals (labels → label, entries → entry); sonst unverändert.</summary>
    class function Singular(const AName: string): string; static;
    /// <summary>Erstes Wort des Wurzelnamens ohne T (TPullRequest → Pull, TRoot → Root).</summary>
    class function Stem(const ARootName: string): string; static;
    /// <summary>Gültiger Typname aus ARootName (leer oder ungültig: TRoot; ohne T: mit T).</summary>
    class function RootTypeName(const ARootName: string): string; static;
    /// <summary>Art des Textwerts eines Tabellenfelds ('' = Unknown).</summary>
    class function ScalarOfText(const AText: string): TPasteAsScalar; static;
    /// <summary>Art einer Zahl aus ihrem JSON-Text.</summary>
    class function ScalarOfNumber(const AText: string): TPasteAsScalar; static;
    /// <summary>Sieht der Text wie ein ISO-8601-Datum aus (2026-12-03, 2026-12-03T10:00:00Z)?</summary>
    class function IsIsoDate(const AText: string): Boolean; static;
    /// <summary>Gemeinsame Art zweier Werte (Int + Float → Float, Str + Date → Str, sonst Mixed).</summary>
    class function Merge(ALeft, ARight: TPasteAsScalar): TPasteAsScalar; static;
    /// <summary>Delphi-Typ einer Art (Unknown, Mixed und Date als string).</summary>
    class function TypeText(AScalar: TPasteAsScalar): string; static;
    /// <summary>Delphi-Literal von AText: Hochkommas verdoppelt, Steuerzeichen als #n, lange Texte mit +.</summary>
    class function Quoted(const AText: string): string; static;
    /// <summary>Einrückung für ALevel Ebenen.</summary>
    class function Indent(const AOptions: TPasteAsOptions; ALevel: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Names;

{ TPasteAsOptions }

class function TPasteAsOptions.Default: TPasteAsOptions;
begin
  Result.RootName := TPasteAsCode.cDefaultRoot;
  Result.ObjectKind := TPasteAsObjectKind.RecordType;
  Result.Prefixes := TPascalNamePrefixes.None;
  Result.IndentSize := 2;
  Result.UseTabs := False;
  Result.LineBreak := #13#10;
  Result.InTypeSection := False;
end;

{ TPasteAsCode }

function IsLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '_']) or (Ord(AChar) > 127);
end;

function IsDigit(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['0'..'9']);
end;

class function TPasteAsCode.PascalName(const AKey: string): string;
var
  mIndex: Integer;
  mUpper: Boolean;
  mChar: Char;
begin
  Result := '';
  mUpper := True;
  for mIndex := 1 to Length(AKey) do
  begin
    mChar := AKey[mIndex];
    if (IsLetter(mChar) and (mChar <> '_')) or IsDigit(mChar) then
    begin
      if mUpper then
      begin
        mChar := UpCase(mChar);
      end;
      Result := Result + mChar;
      mUpper := False;
    end
    else
    begin
      // Trenner (_ - Leerzeichen .): Das nächste Wort beginnt groß.
      mUpper := True;
    end;
  end;
  if (Result = '') or IsDigit(Result[1]) then
  begin
    Result := 'Field' + Result;
  end;
end;

class function TPasteAsCode.FieldName(const AKey: string): string;
begin
  Result := PascalName(AKey);
  if TTextNames.IsReservedWord(Result) then
  begin
    Result := '&' + Result;
  end;
end;

class function TPasteAsCode.Singular(const AName: string): string;
var
  mLower: string;
begin
  Result := AName;
  mLower := LowerCase(AName);
  if (Length(mLower) > 3) and mLower.EndsWith('ies') then
  begin
    Result := Copy(AName, 1, Length(AName) - 3) + 'y';
  end
  else if (Length(mLower) > 3) and (mLower.EndsWith('ses') or mLower.EndsWith('xes') or mLower.EndsWith('ches') or
    mLower.EndsWith('shes')) then
  begin
    Result := Copy(AName, 1, Length(AName) - 2);
  end
  else if (Length(mLower) > 1) and mLower.EndsWith('s') and not mLower.EndsWith('ss') and
    not mLower.EndsWith('us') and not mLower.EndsWith('is') then
  begin
    Result := Copy(AName, 1, Length(AName) - 1);
  end;
end;

class function TPasteAsCode.RootTypeName(const ARootName: string): string;
begin
  Result := Trim(ARootName);
  if (Result = '') or not (IsLetter(Result[1])) then
  begin
    Exit(cDefaultRoot);
  end;
  Result := PascalName(Result);
  if TTextNames.WithoutTypePrefix(Result) = Result then
  begin
    Result := 'T' + Result;
  end;
end;

class function TPasteAsCode.Stem(const ARootName: string): string;
var
  mName: string;
  mIndex: Integer;
begin
  mName := TTextNames.WithoutTypePrefix(RootTypeName(ARootName));
  mIndex := 2;
  while (mIndex <= Length(mName)) and not CharInSet(mName[mIndex], ['A'..'Z']) do
  begin
    Inc(mIndex);
  end;
  Result := Copy(mName, 1, mIndex - 1);
end;

class function TPasteAsCode.IsIsoDate(const AText: string): Boolean;
const
  cDigits: array[0..7] of Integer = (1, 2, 3, 4, 6, 7, 9, 10);
var
  mIndex: Integer;
begin
  Result := (Length(AText) >= 10) and (AText[5] = '-') and (AText[8] = '-');
  for mIndex := Low(cDigits) to High(cDigits) do
  begin
    Result := Result and IsDigit(AText[cDigits[mIndex]]);
  end;
  Result := Result and ((Length(AText) = 10) or CharInSet(AText[11], ['T', ' ']));
end;

class function TPasteAsCode.ScalarOfNumber(const AText: string): TPasteAsScalar;
var
  mValue: Int64;
begin
  if (Pos('.', AText) > 0) or (Pos('e', LowerCase(AText)) > 0) or not TryStrToInt64(AText, mValue) then
  begin
    Exit(TPasteAsScalar.Float);
  end;
  if (mValue >= Low(Integer)) and (mValue <= High(Integer)) then
  begin
    Result := TPasteAsScalar.Int;
  end
  else
  begin
    Result := TPasteAsScalar.Int64;
  end;
end;

/// <summary>Zahl in Delphi-Schreibweise ohne führende Null und ohne +?</summary>
function LooksNumeric(const AText: string): Boolean;
var
  mValue: Double;
  mFormat: TFormatSettings;
  mDigits: string;
begin
  mDigits := AText;
  if mDigits.StartsWith('-') then
  begin
    mDigits := Copy(mDigits, 2, MaxInt);
  end;
  if (mDigits = '') or not IsDigit(mDigits[1]) or ((Length(mDigits) > 1) and (mDigits[1] = '0') and
    (mDigits[2] <> '.')) then
  begin
    Exit(False);
  end;
  mFormat := TFormatSettings.Invariant;
  Result := TryStrToFloat(AText, mValue, mFormat) and (Pos(',', AText) = 0);
end;

class function TPasteAsCode.ScalarOfText(const AText: string): TPasteAsScalar;
var
  mText: string;
begin
  mText := Trim(AText);
  if mText = '' then
  begin
    Result := TPasteAsScalar.Unknown;
  end
  else if SameText(mText, 'true') or SameText(mText, 'false') then
  begin
    Result := TPasteAsScalar.Bool;
  end
  else if LooksNumeric(mText) then
  begin
    Result := ScalarOfNumber(mText);
  end
  else if IsIsoDate(mText) then
  begin
    Result := TPasteAsScalar.Date;
  end
  else
  begin
    Result := TPasteAsScalar.Str;
  end;
end;

class function TPasteAsCode.Merge(ALeft, ARight: TPasteAsScalar): TPasteAsScalar;
const
  cNumbers = [TPasteAsScalar.Int, TPasteAsScalar.Int64, TPasteAsScalar.Float];
  cTexts = [TPasteAsScalar.Str, TPasteAsScalar.Date];
begin
  if ALeft = TPasteAsScalar.Unknown then
  begin
    Result := ARight;
  end
  else if (ARight = TPasteAsScalar.Unknown) or (ALeft = ARight) then
  begin
    Result := ALeft;
  end
  else if (ALeft in cNumbers) and (ARight in cNumbers) then
  begin
    // Die Reihenfolge der Aufzählung ist die Rangfolge: Int < Int64 < Float.
    Result := ALeft;
    if Ord(ARight) > Ord(ALeft) then
    begin
      Result := ARight;
    end;
  end
  else if (ALeft in cTexts) and (ARight in cTexts) then
  begin
    Result := TPasteAsScalar.Str;
  end
  else
  begin
    Result := TPasteAsScalar.Mixed;
  end;
end;

class function TPasteAsCode.TypeText(AScalar: TPasteAsScalar): string;
const
  cNames: array[TPasteAsScalar] of string = ('string', 'Boolean', 'Integer', 'Int64', 'Double', 'string', 'string',
    'string');
begin
  Result := cNames[AScalar];
end;

/// <summary>Teil ohne Steuerzeichen als Literal, in Stücken zu höchstens TPasteAsCode.cLiteralChunk Zeichen.</summary>
procedure AddPlain(var AParts: TArray<string>; const APlain: string);
var
  mStart: Integer;
begin
  mStart := 1;
  while mStart <= Length(APlain) do
  begin
    AParts := AParts + ['''' + StringReplace(Copy(APlain, mStart, TPasteAsCode.cLiteralChunk), '''', '''''',
      [rfReplaceAll]) + ''''];
    Inc(mStart, TPasteAsCode.cLiteralChunk);
  end;
end;

class function TPasteAsCode.Quoted(const AText: string): string;
var
  mParts: TArray<string>;
  mPlain: string;
  mIndex: Integer;
begin
  mParts := nil;
  mPlain := '';
  for mIndex := 1 to Length(AText) do
  begin
    if Ord(AText[mIndex]) < 32 then
    begin
      AddPlain(mParts, mPlain);
      mPlain := '';
      mParts := mParts + ['#' + IntToStr(Ord(AText[mIndex]))];
    end
    else
    begin
      mPlain := mPlain + AText[mIndex];
    end;
  end;
  AddPlain(mParts, mPlain);
  if mParts = nil then
  begin
    Exit('''''');
  end;
  // Steuerzeichen hängen ohne + am Literal ('a'#9'b'); lange Stücke mit +.
  Result := mParts[0];
  for mIndex := 1 to High(mParts) do
  begin
    if mParts[mIndex].StartsWith('#') or mParts[mIndex - 1].StartsWith('#') then
    begin
      Result := Result + mParts[mIndex];
    end
    else
    begin
      Result := Result + ' + ' + mParts[mIndex];
    end;
  end;
end;

class function TPasteAsCode.Indent(const AOptions: TPasteAsOptions; ALevel: Integer): string;
begin
  if AOptions.UseTabs then
  begin
    Result := StringOfChar(#9, ALevel);
  end
  else
  begin
    Result := StringOfChar(' ', ALevel * AOptions.IndentSize);
  end;
end;

end.
