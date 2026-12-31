/// <summary>Abfrage der Code-Vorlagen beim Server: Argumente und das Übernehmen der Antwort.</summary>
/// <remarks>
/// Abfrage der Code-Vorlagen beim Server (#2656), ohne Fenster und Open Tools API: Argumente für
/// atlas.server.templateContext [uri, position] und das Übernehmen der Antwort
///   {"unitName", "className", "methodName", "testedClass", "prefixes": {"local", "field", "parameter", "constant"},
///    "user"}
/// in TAtlasTemplateValues. Dazu die Kennung des begonnenen Issues ohne führendes # und das Datum.</remarks>
unit Atlas.IDE.Editor.Templates.Internals.Answer;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateAnswer = record
  public
    /// <summary>[uri, {line, character}] (0-basiert).</summary>
    class function Arguments(const AUri: string; ALine, ACharacter: Integer): string; static;
    /// <summary>Antwort in AValues übernehmen; False bei fremder Antwort (AValues bleibt).</summary>
    class function Read(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean; static;
    /// <summary>"#2434" → "2434"; andere Kennungen ("ATL-12") bleiben.</summary>
    class function IssueKey(const AKey: string): string; static;
    /// <summary>Datum als JJJJ-MM-TT.</summary>
    class function DateText(ADate: TDateTime): string; static;
  end;

implementation

uses
  Atlas.Text.Json;

const
  cPrefixKeys: array[TAtlasTemplateNameKind] of string = ('local', 'field', 'parameter', 'constant');

{ TAtlasTemplateAnswer }

class function TAtlasTemplateAnswer.Arguments(const AUri: string; ALine, ACharacter: Integer): string;
var
  mList: TJSONArray;
  mPosition: TJSONObject;
begin
  mList := TJSONArray.Create;
  try
    mList.Add(AUri);
    mPosition := TJSONObject.Create;
    mPosition.AddPair('line', TJSONNumber.Create(ALine));
    mPosition.AddPair('character', TJSONNumber.Create(ACharacter));
    mList.AddElement(mPosition);
    Result := mList.ToJSON([]);
  finally
    mList.Free;
  end;
end;

class function TAtlasTemplateAnswer.Read(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean;
var
  mAnswer, mPrefixes: TJSONObject;
  mKind: TAtlasTemplateNameKind;
begin
  Result := AAnswer is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  mAnswer := TJSONObject(AAnswer);
  AValues.UnitName := TJsonRead.Text(mAnswer, 'unitName');
  AValues.ClassName := TJsonRead.Text(mAnswer, 'className');
  AValues.MethodName := TJsonRead.Text(mAnswer, 'methodName');
  AValues.TestedClass := TJsonRead.Text(mAnswer, 'testedClass');
  AValues.User := TJsonRead.Text(mAnswer, 'user');
  if mAnswer.GetValue('prefixes') is TJSONObject then
  begin
    mPrefixes := TJSONObject(mAnswer.GetValue('prefixes'));
    for mKind := Low(TAtlasTemplateNameKind) to High(TAtlasTemplateNameKind) do
    begin
      AValues.Prefixes[mKind] := TJsonRead.Text(mPrefixes, cPrefixKeys[mKind]);
    end;
  end;
end;

class function TAtlasTemplateAnswer.IssueKey(const AKey: string): string;
begin
  Result := Trim(AKey);
  if Result.StartsWith('#') then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
end;

class function TAtlasTemplateAnswer.DateText(ADate: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', ADate);
end;

end.
