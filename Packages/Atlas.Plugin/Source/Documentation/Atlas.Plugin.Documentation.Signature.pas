/// <summary>Signatur aus dem Text einer Deklaration: Parameter mit Art und Typ, Ergebnistyp.</summary>
/// <remarks>
/// Signatur (#770) aus dem Text einer Deklaration, wie ihn der Server in Hover und Vervollständigung schickt: Name,
/// Art und Typ je Parameter, dazu der Ergebnistyp. Ohne Parser des Servers, nur Klammern, Trenner und Schlüsselwörter.
/// </remarks>
unit Atlas.Plugin.Documentation.Signature;

interface

uses
  Atlas.Plugin.Documentation.Contract;

type
  /// <summary>Liest TAtlasDocSignature aus dem Text einer Deklaration.</summary>
  TAtlasDocSignatures = record
    /// <summary>Liest "function TX.Name(const A, B: string; out C: TFoo = nil): Boolean; overload;",
    /// Properties mit [..]-Parametern und Generics; Unbekanntes ergibt Known = False.</summary>
    class function Parse(const ADeclaration: string): TAtlasDocSignature; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Stelle von AChar ab AFrom außerhalb von Klammern, spitzen Klammern und Strings; 0 ohne.</summary>
function FindTop(const AText: string; AChar: Char; AFrom: Integer): Integer;
var
  mIndex, mDepth: Integer;
  mInString: Boolean;
begin
  mDepth := 0;
  mInString := False;
  for mIndex := AFrom to Length(AText) do
  begin
    if AText[mIndex] = '''' then
    begin
      mInString := not mInString;
    end;
    if mInString then
    begin
      Continue;
    end;
    if (mDepth = 0) and (AText[mIndex] = AChar) then
    begin
      Exit(mIndex);
    end;
    if CharInSet(AText[mIndex], ['(', '[', '<']) then
    begin
      Inc(mDepth);
    end
    else if CharInSet(AText[mIndex], [')', ']', '>']) and (mDepth > 0) then
    begin
      Dec(mDepth);
    end;
  end;
  Result := 0;
end;

/// <summary>Teile von AText an ASeparator außerhalb von Klammern.</summary>
function SplitTop(const AText: string; ASeparator: Char): TArray<string>;
var
  mStart, mStop: Integer;
begin
  Result := nil;
  mStart := 1;
  repeat
    mStop := FindTop(AText, ASeparator, mStart);
    if mStop = 0 then
    begin
      Result := Result + [Trim(Copy(AText, mStart, MaxInt))];
      Break;
    end;
    Result := Result + [Trim(Copy(AText, mStart, mStop - mStart))];
    mStart := mStop + 1;
  until False;
end;

/// <summary>Erstes Wort nach "class": function, procedure, constructor, destructor, operator oder property;
/// '' bei anderem.</summary>
function SignatureWord(const AText: string): string;
const
  cWords: array[0..5] of string = ('function', 'procedure', 'constructor', 'destructor', 'operator', 'property');
  cClassPrefix = 'class ';
var
  mHead, mWord: string;
begin
  Result := '';
  mHead := LowerCase(AText);
  if mHead.StartsWith(cClassPrefix) then
  begin
    mHead := Trim(Copy(mHead, Length(cClassPrefix) + 1, MaxInt));
  end;
  mWord := Copy(mHead, 1, Pos(' ', mHead + ' ') - 1);
  for mHead in cWords do
  begin
    if mWord = mHead then
    begin
      Exit(mWord);
    end;
  end;
end;

/// <summary>Position der öffnenden Klammer AOpenChar nach dem Namen, außerhalb von Generics; 0 ohne. AIndex steht
/// danach auf der Klammer bzw. dem ersten Zeichen hinter dem Namen.</summary>
function FindParamOpen(const AText: string; AOpenChar: Char; out AIndex: Integer): Integer;
var
  mClose: Integer;
begin
  Result := 0;
  AIndex := 1;
  while AIndex <= Length(AText) do
  begin
    if AText[AIndex] = '<' then
    begin
      mClose := FindTop(AText, '>', AIndex + 1);
      if mClose = 0 then
      begin
        Exit;
      end;
      AIndex := mClose + 1;
      Continue;
    end;
    if CharInSet(AText[AIndex], [':', ';', '=']) then
    begin
      Exit;
    end;
    if AText[AIndex] = AOpenChar then
    begin
      Exit(AIndex);
    end;
    Inc(AIndex);
  end;
end;

/// <summary>[Ref] und andere Attribute vorn weglassen.</summary>
function StripAttributes(const ANames: string): string;
begin
  Result := ANames;
  while Result.StartsWith('[') and (Pos(']', Result) > 0) do
  begin
    Result := Trim(Copy(Result, Pos(']', Result) + 1, MaxInt));
  end;
end;

/// <summary>Art (const/var/out/constref) vorn abtrennen; '' ohne.</summary>
function TakeModifier(var ANames: string): string;
const
  cModifiers: array[0..3] of string = ('const', 'var', 'out', 'constref');
var
  mWord: string;
begin
  Result := '';
  for mWord in cModifiers do
  begin
    if LowerCase(ANames).StartsWith(mWord + ' ') then
    begin
      ANames := Trim(Copy(ANames, Length(mWord) + 1, MaxInt));
      Exit(mWord);
    end;
  end;
end;

/// <summary>Namen und Typ einer Gruppe "const A, B: string = ''".</summary>
procedure SplitGroup(const AGroup: string; out ANames, ATypeName: string);
var
  mColon, mEqual: Integer;
begin
  mColon := FindTop(AGroup, ':', 1);
  if mColon = 0 then
  begin
    ANames := AGroup;
    ATypeName := '';
    Exit;
  end;
  ANames := Trim(Copy(AGroup, 1, mColon - 1));
  ATypeName := Trim(Copy(AGroup, mColon + 1, MaxInt));
  mEqual := FindTop(ATypeName, '=', 1);
  if mEqual > 0 then
  begin
    ATypeName := Trim(Copy(ATypeName, 1, mEqual - 1));
  end;
end;

/// <summary>Parameter einer Gruppe; Attribute stehen vor oder nach der Art.</summary>
function GroupParams(const AGroup: string): TArray<TAtlasDocParam>;
var
  mNames, mTypeName, mModifier, mName: string;
  mParam: TAtlasDocParam;
begin
  Result := nil;
  SplitGroup(AGroup, mNames, mTypeName);
  mNames := StripAttributes(mNames);
  mModifier := TakeModifier(mNames);
  mNames := StripAttributes(mNames);
  for mName in SplitTop(mNames, ',') do
  begin
    if mName <> '' then
    begin
      mParam.Name := mName;
      mParam.Modifier := mModifier;
      mParam.TypeName := mTypeName;
      Result := Result + [mParam];
    end;
  end;
end;

/// <summary>Ergebnis- bzw. Property-Typ: nach ":" bis ";" oder bis zum ersten Wort von read/write/index/default;
/// '' ohne Doppelpunkt.</summary>
function ResultTypeOf(const ARest: string): string;
const
  cDirectives: array[0..6] of string = ('read', 'write', 'index', 'default', 'stored', 'nodefault', 'implements');
var
  mWord: string;
  mStop: Integer;
begin
  Result := Trim(ARest);
  if not Result.StartsWith(':') then
  begin
    Exit('');
  end;
  Result := Trim(Copy(Result, 2, MaxInt));
  mStop := FindTop(Result, ';', 1);
  if mStop > 0 then
  begin
    Result := Copy(Result, 1, mStop - 1);
  end;
  for mWord in cDirectives do
  begin
    mStop := Pos(' ' + mWord + ' ', LowerCase(Result) + ' ');
    if mStop > 0 then
    begin
      Result := Copy(Result, 1, mStop - 1);
    end;
  end;
  Result := Trim(Result);
end;

{ TAtlasDocSignatures }

class function TAtlasDocSignatures.Parse(const ADeclaration: string): TAtlasDocSignature;
var
  mText, mGroup, mWord, mRest: string;
  mOpen, mClose, mIndex: Integer;
  mOpenChar, mCloseChar: Char;
begin
  Result := Default(TAtlasDocSignature);
  mText := Trim(StringReplace(StringReplace(StringReplace(ADeclaration, #13#10, ' ', [rfReplaceAll]), #13, ' ',
    [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  mWord := SignatureWord(mText);
  if mWord = '' then
  begin
    Exit;
  end;
  // Parameterliste: erste runde (bzw. bei Properties eckige) Klammer nach dem Namen, außerhalb von Generics.
  Result.IsProperty := mWord = 'property';
  mOpenChar := '(';
  mCloseChar := ')';
  if Result.IsProperty then
  begin
    mOpenChar := '[';
    mCloseChar := ']';
  end;
  mOpen := FindParamOpen(mText, mOpenChar, mIndex);
  mRest := Copy(mText, mIndex, MaxInt);
  if mOpen > 0 then
  begin
    mClose := FindTop(mText, mCloseChar, mOpen + 1);
    if mClose = 0 then
    begin
      Exit;
    end;
    for mGroup in SplitTop(Copy(mText, mOpen + 1, mClose - mOpen - 1), ';') do
    begin
      if mGroup <> '' then
      begin
        Result.Params := Result.Params + GroupParams(mGroup);
      end;
    end;
    mRest := Copy(mText, mClose + 1, MaxInt);
  end;
  Result.Known := True;
  Result.ResultType := ResultTypeOf(mRest);
end;

end.
