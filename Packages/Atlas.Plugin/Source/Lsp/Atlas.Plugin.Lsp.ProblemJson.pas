/// <summary>Liest Befunde (TAtlasProblem) aus den Diagnosen des Servers.</summary>
unit Atlas.Plugin.Lsp.ProblemJson;

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Übersetzt LSP-Diagnosen samt der Atlas-Angaben unter "data" in TAtlasProblem.</summary>
  TAtlasProblemJson = class
  public
    /// <summary>Problem aus einer LSP-Diagnose AItem.</summary>
    class function Problem(const AItem: TJSONObject): TAtlasProblem; static;
    /// <summary>Alle Diagnosen einer LSP-Liste; Nicht-Objekte werden übersprungen.</summary>
    class function Problems(const AItems: TJSONArray): TArray<TAtlasProblem>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Text.Json;

/// <summary>LSP-Schweregrad (1 Fehler … 4 Hinweis); Unbekanntes gilt als Fehler.</summary>
function ProblemSeverityOf(AValue: Integer): TAtlasProblemSeverity;
const
  cLspInformation = 3;
  cLspHint = 4;
begin
  case AValue of
    2:
      Result := TAtlasProblemSeverity.Warning;
    cLspInformation:
      Result := TAtlasProblemSeverity.Information;
    cLspHint:
      Result := TAtlasProblemSeverity.Hint;
  else
    Result := TAtlasProblemSeverity.Error;
  end;
end;

/// <summary>Code eines Befunds als Text oder Zahl, '' ohne.</summary>
function ProblemCodeOf(AValue: TJSONValue): string;
begin
  Result := '';
  if AValue is TJSONString then
  begin
    Result := TJSONString(AValue).Value;
  end
  else if AValue is TJSONNumber then
  begin
    Result := TJSONNumber(AValue).ToString;
  end;
end;

/// <summary>Liest data.inactive und data.uses eines Befunds.</summary>
procedure ReadProblemContext(var AProblem: TAtlasProblem; AData: TJSONObject);
var
  mInactive, mUsesData: TJSONValue;
begin
  mInactive := AData.GetValue('inactive');
  if mInactive is TJSONObject then
  begin
    AProblem.InactiveCondition := TJSONObject(mInactive).GetValue<string>('condition', '');
    AProblem.InactivePlatform := TJSONObject(mInactive).GetValue<string>('platform', '');
    AProblem.InactiveConfig := TJSONObject(mInactive).GetValue<string>('config', '');
  end;
  mUsesData := AData.GetValue('uses');
  if mUsesData is TJSONObject then
  begin
    AProblem.UsesUnit := TJSONObject(mUsesData).GetValue<string>('unit', '');
    AProblem.UsesState := TJSONObject(mUsesData).GetValue<string>('state', '');
  end;
end;

/// <summary>Art eines Schritts aus ihrem Namen in data.atlasPath; unbekannte Namen zählen als Zugriff.</summary>
function ProblemStepKindOf(const AName: string): TAtlasProblemStepKind;
const
  cNames: array[TAtlasProblemStepKind] of string = ('condition', 'freeing', 'loop', 'assignment', 'access');
var
  mKind: TAtlasProblemStepKind;
begin
  Result := TAtlasProblemStepKind.Access;
  for mKind := Low(TAtlasProblemStepKind) to High(TAtlasProblemStepKind) do
  begin
    if SameText(AName, cNames[mKind]) then
    begin
      Result := mKind;
    end;
  end;
end;

/// <summary>Schritte aus data.atlasPath (#2574) in der Reihenfolge des Ablaufs; Einträge ohne Bereich fallen weg.
/// </summary>
function ProblemPathOf(AItems: TJSONValue): TArray<TAtlasProblemStep>;
var
  mItem: TJSONValue;
  mStep: TAtlasProblemStep;
begin
  Result := nil;
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if (mItem is TJSONObject) and (TJSONObject(mItem).GetValue('range') <> nil) then
    begin
      mStep.Uri := TJSONObject(mItem).GetValue<string>('uri', '');
      mStep.Line := TJSONObject(mItem).GetValue<Integer>('range.start.line', 0);
      mStep.Character := TJSONObject(mItem).GetValue<Integer>('range.start.character', 0);
      mStep.EndLine := TJSONObject(mItem).GetValue<Integer>('range.end.line', mStep.Line);
      mStep.EndCharacter := TJSONObject(mItem).GetValue<Integer>('range.end.character', mStep.Character);
      mStep.Kind := ProblemStepKindOf(TJSONObject(mItem).GetValue<string>('kind', ''));
      mStep.Message := TJSONObject(mItem).GetValue<string>('message', '');
      Result := Result + [mStep];
    end;
  end;
end;

/// <summary>Liest das Feld data eines Befunds (Angaben von Atlas).</summary>
procedure ReadProblemData(var AProblem: TAtlasProblem; AData: TJSONValue);
var
  mData: TJSONObject;
begin
  if not (AData is TJSONObject) then
  begin
    Exit;
  end;
  mData := TJSONObject(AData);
  AProblem.Confidence := mData.GetValue<string>('confidence', '');
  AProblem.Category := mData.GetValue<string>('category', '');
  AProblem.Group := mData.GetValue<string>('group', '');
  AProblem.FixTitle := mData.GetValue<string>('fix', '');
  AProblem.CompilerCodes := TJsonRead.Strings(mData.GetValue('compilerCodes'));
  AProblem.Details := mData.GetValue<string>('details', '');
  AProblem.Path := ProblemPathOf(mData.GetValue('atlasPath'));
  ReadProblemContext(AProblem, mData);
end;

/// <summary>Verweise aus relatedInformation; Einträge ohne URI fallen weg.</summary>
function ProblemRelatedOf(AItems: TJSONValue): TArray<TAtlasProblemRelated>;
var
  mItem: TJSONValue;
  mRelated: TAtlasProblemRelated;
begin
  Result := nil;
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mRelated.Uri := TJSONObject(mItem).GetValue<string>('location.uri', '');
    mRelated.Line := TJSONObject(mItem).GetValue<Integer>('location.range.start.line', 0);
    mRelated.Character := TJSONObject(mItem).GetValue<Integer>('location.range.start.character', 0);
    mRelated.Message := TJSONObject(mItem).GetValue<string>('message', '');
    if mRelated.Uri <> '' then
    begin
      Result := Result + [mRelated];
    end;
  end;
end;

/// <summary>Liest tags (1 unnötig, 2 veraltet).</summary>
procedure ReadProblemTags(var AProblem: TAtlasProblem; ATags: TJSONValue);
var
  mTag: TJSONValue;
begin
  if not (ATags is TJSONArray) then
  begin
    Exit;
  end;
  for mTag in TJSONArray(ATags) do
  begin
    if mTag is TJSONNumber then
      case TJSONNumber(mTag).AsInt of
        1:
          AProblem.Unnecessary := True;
        2:
          AProblem.Deprecated := True;
      end;
  end;
end;

{ TAtlasProblemJson }

class function TAtlasProblemJson.Problem(const AItem: TJSONObject): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := AItem.GetValue<Integer>('range.start.line', 0);
  Result.StartCharacter := AItem.GetValue<Integer>('range.start.character', 0);
  Result.EndLine := AItem.GetValue<Integer>('range.end.line', Result.StartLine);
  Result.EndCharacter := AItem.GetValue<Integer>('range.end.character', Result.StartCharacter);
  Result.Severity := ProblemSeverityOf(AItem.GetValue<Integer>('severity', 1));
  Result.Code := ProblemCodeOf(AItem.GetValue('code'));
  Result.Source := AItem.GetValue<string>('source', '');
  Result.Message := AItem.GetValue<string>('message', '');
  ReadProblemData(Result, AItem.GetValue('data'));
  Result.Related := ProblemRelatedOf(AItem.GetValue('relatedInformation'));
  ReadProblemTags(Result, AItem.GetValue('tags'));
end;

class function TAtlasProblemJson.Problems(const AItems: TJSONArray): TArray<TAtlasProblem>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AItems = nil then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if mItem is TJSONObject then
    begin
      Result := Result + [Problem(TJSONObject(mItem))];
    end;
  end;
end;

end.
