/// <summary>Rechnungen von „Einfügen als Delphi-Typen“ ohne Editor; Erkennen und Erzeugen macht der Server.</summary>
/// <remarks>
/// Rechnungen von „Einfügen als Delphi-Typen“ (#2558) ohne Editor: Argumente für atlas.server.pasteAs, Antwort lesen,
/// Code an den Anfang der Zeile der Einfügestelle setzen. Erkennen und Erzeugen macht der Server.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.PasteAs;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.PasteAs;

type
  TAtlasPasteAs = record
  public
    /// <summary>Einfügen als Delphi-Typen gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    class function Handles(const AFileName: string): Boolean; static;
    /// <summary>JSON-Argumente [uri, line, text, {rootName, objectKind}, {tabSize, insertSpaces}].</summary>
    class function Arguments(const ARequest: TAtlasPasteAsRequest): string; static;
    /// <summary>Antwort des Servers; Kind Invalid bei nil oder unbekannter Form.</summary>
    class function ReadAnswer(AValue: TJSONValue): TAtlasPasteAsAnswer; static;
    /// <summary>AText mit ACode am Anfang der Zeile ALine (0-basiert; dahinter angehängt); Zeilenenden wie in
    /// AText.</summary>
    class function Inserted(const AText: string; ALine: Integer; const ACode: string): string; static;
    /// <summary>Zeilen von ACode.</summary>
    class function LineCount(const ACode: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443)
  System.Generics.Collections;

const
  cKindNames: array[TAtlasPasteAsKind] of string = ('', 'none', 'json', 'table', 'tooLarge');

{ TAtlasPasteAs }

class function TAtlasPasteAs.Handles(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk', '.inc']);
end;

class function TAtlasPasteAs.Arguments(const ARequest: TAtlasPasteAsRequest): string;
var
  mValues: TJSONArray;
  mChoice, mOptions: TJSONObject;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(ARequest.Uri);
    mValues.Add(ARequest.Line);
    mValues.Add(ARequest.Text);
    mChoice := TJSONObject.Create;
    mChoice.AddPair('rootName', ARequest.RootName);
    mChoice.AddPair('objectKind', ARequest.ObjectKind);
    mValues.AddElement(mChoice);
    mOptions := TJSONObject.Create;
    mOptions.AddPair('tabSize', TJSONNumber.Create(ARequest.TabSize));
    mOptions.AddPair('insertSpaces', TJSONBool.Create(ARequest.InsertSpaces));
    mValues.AddElement(mOptions);
    Result := mValues.ToJSON([]);
  finally
    mValues.Free;
  end;
end;

class function TAtlasPasteAs.ReadAnswer(AValue: TJSONValue): TAtlasPasteAsAnswer;
var
  mKind: TAtlasPasteAsKind;
  mName, mCode: string;
begin
  Result := Default(TAtlasPasteAsAnswer);
  if not (AValue is TJSONObject) or not AValue.TryGetValue<string>('kind', mName) then
  begin
    Exit;
  end;
  for mKind := Succ(TAtlasPasteAsKind.Invalid) to High(TAtlasPasteAsKind) do
  begin
    if mName = cKindNames[mKind] then
    begin
      Result.Kind := mKind;
    end;
  end;
  if AValue.TryGetValue<string>('code', mCode) then
  begin
    Result.Code := mCode;
  end;
  // Erkannt, aber ohne Code: Das ist keine brauchbare Antwort.
  if (Result.Kind in [TAtlasPasteAsKind.Json, TAtlasPasteAsKind.Table]) and (Result.Code = '') then
  begin
    Result.Kind := TAtlasPasteAsKind.Invalid;
  end;
end;

class function TAtlasPasteAs.Inserted(const AText: string; ALine: Integer; const ACode: string): string;
var
  mLineBreak, mCode: string;
  mIndex, mLine: Integer;
begin
  mLineBreak := #10;
  if Pos(#13#10, AText) > 0 then
  begin
    mLineBreak := #13#10;
  end;
  mCode := StringReplace(StringReplace(ACode, #13#10, #10, [rfReplaceAll]), #10, mLineBreak, [rfReplaceAll]);
  if (mCode <> '') and not mCode.EndsWith(mLineBreak) then
  begin
    mCode := mCode + mLineBreak;
  end;
  // Anfang der Zeile ALine suchen; hinter dem Ende wird angehängt.
  mIndex := 1;
  mLine := 0;
  while (mLine < ALine) and (mIndex <= Length(AText)) do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(mLine);
    end;
    Inc(mIndex);
  end;
  if (mLine < ALine) and (AText <> '') and not AText.EndsWith(#10) then
  begin
    Result := AText + mLineBreak + mCode;
  end
  else
  begin
    Result := Copy(AText, 1, mIndex - 1) + mCode + Copy(AText, mIndex, MaxInt);
  end;
end;

class function TAtlasPasteAs.LineCount(const ACode: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to Length(ACode) do
  begin
    if ACode[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
  if (ACode <> '') and not ACode.EndsWith(#10) then
  begin
    Inc(Result);
  end;
end;

end.
