/// <summary>Schreibt und liest die Befunde einer Datei samt Korrekturen und Routinenbereichen als JSON für den
/// Befund-Cache (#3957).</summary>
/// <remarks>
/// Befunde einer Datei als JSON für den Befund-Cache (#3957): jedes Feld von TRuleFinding samt Korrekturen (mit
/// Edits weiterer Dateien), weiteren Stellen und Weg, dazu die Bereiche der Routinen (TFindingScopes) für die
/// Baseline. Bereiche stehen als Liste [Zeile, Spalte, Zeile, Spalte], Aufzählungen als Ordnungszahl; die
/// Formatversion des Caches trennt ältere Dateien. Differences vergleicht zwei Listen über ihr JSON
/// (--verify-findings-cache).</remarks>
unit Atlas.Common.Checks.FindingsJson;

interface

uses
  System.JSON,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes;

type
  TFindingsJson = record
  public
    /// <summary>AFindings als JSON-Liste; der Aufrufer gibt sie frei.</summary>
    class function FindingsToJson(const AFindings: TArray<TRuleFinding>): TJSONArray; static;
    /// <summary>Befunde aus einer Liste von FindingsToJson; nil ergibt nil.</summary>
    class function FindingsOf(AArray: TJSONArray): TArray<TRuleFinding>; static;
    /// <summary>Routinen und Abschnitte als JSON-Objekt; der Aufrufer gibt es frei.</summary>
    class function ScopesToJson(const AScopes: TFindingScopes): TJSONObject; static;
    /// <summary>Bereiche aus einem Objekt von ScopesToJson; nil ergibt eine leere Menge.</summary>
    class function ScopesOf(AObject: TJSONObject): TFindingScopes; static;
    /// <summary>Befunde, die nur in AExpected ("-Regel:Zeile") oder nur in AActual ("+Regel:Zeile") stehen, Zeile
    /// ab 1; leer, wenn beide Listen dieselben Befunde enthalten.</summary>
    class function Differences(const AExpected, AActual: TArray<TRuleFinding>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract;

const
  cRange = 'range';
  cFile = 'file';
  cEdits = 'edits';
  cMessage = 'message';
  /// <summary>Zahlen eines Bereichs: Zeile und Spalte von Anfang und Ende.</summary>
  cRangeValues = 4;

function RangeToJson(const ARange: TTextRange): TJSONArray;
begin
  Result := TJSONArray.Create;
  Result.Add(ARange.StartPos.Line);
  Result.Add(ARange.StartPos.Character);
  Result.Add(ARange.EndPos.Line);
  Result.Add(ARange.EndPos.Character);
end;

function RangeOf(AObject: TJSONObject): TTextRange;
var
  mValues: TArray<Integer>;
begin
  mValues := TJsonRead.Ints(AObject, cRange);
  SetLength(mValues, cRangeValues);
  Result := TTextRange.Create(mValues[0], mValues[1], mValues[2], mValues[3]);
end;

function EditsToJson(const AEdits: TArray<TTextEdit>): TJSONArray;
var
  mEdit: TTextEdit;
  mObject: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mEdit in AEdits do
  begin
    mObject := TJSONObject.Create;
    mObject.AddPair(cRange, RangeToJson(mEdit.Range));
    TJsonBuild.AddText(mObject, 'text', mEdit.NewText);
    Result.AddElement(mObject);
  end;
end;

function EditsOf(AObject: TJSONObject): TArray<TTextEdit>;
var
  mItem: TJSONObject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AObject, cEdits) do
  begin
    Result := Result + [TTextEdit.Create(RangeOf(mItem), TJsonRead.Text(mItem, 'text'))];
  end;
end;

function OtherFilesToJson(const AFiles: TArray<TRuleFileEdits>): TJSONArray;
var
  mFile: TRuleFileEdits;
  mObject: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mFile in AFiles do
  begin
    mObject := TJSONObject.Create;
    TJsonBuild.AddText(mObject, cFile, mFile.FileName);
    mObject.AddPair(cEdits, EditsToJson(mFile.Edits));
    TJsonBuild.AddText(mObject, 'base', mFile.BaseText);
    Result.AddElement(mObject);
  end;
end;

function OtherFilesOf(AObject: TJSONObject): TArray<TRuleFileEdits>;
var
  mItem: TJSONObject;
  mFile: TRuleFileEdits;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AObject, 'otherFiles') do
  begin
    mFile := Default(TRuleFileEdits);
    mFile.FileName := TJsonRead.Text(mItem, cFile);
    mFile.Edits := EditsOf(mItem);
    mFile.BaseText := TJsonRead.Text(mItem, 'base');
    Result := Result + [mFile];
  end;
end;

function FixToJson(const AFix: TRuleFix): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'title', AFix.Title);
  Result.AddPair(cEdits, EditsToJson(AFix.Edits));
  TJsonBuild.AddFlag(Result, 'safe', AFix.Safe);
  TJsonBuild.AddFlag(Result, 'alternative', AFix.Alternative);
  TJsonBuild.AddText(Result, cFile, AFix.FileName);
  TJsonBuild.AddFlag(Result, 'hasJump', AFix.HasJump);
  TJsonBuild.AddNumber(Result, 'jumpLine', AFix.JumpTo.Line);
  TJsonBuild.AddNumber(Result, 'jumpCharacter', AFix.JumpTo.Character);
  TJsonBuild.AddFlag(Result, 'signature', AFix.OpensSignature);
  Result.AddPair('otherFiles', OtherFilesToJson(AFix.OtherFiles));
  TJsonBuild.AddText(Result, 'fileBase', AFix.FileBaseText);
  TJsonBuild.AddFlag(Result, 'unitRelations', AFix.ShowsUnitRelations);
end;

function FixOf(AObject: TJSONObject): TRuleFix;
begin
  Result := Default(TRuleFix);
  Result.Title := TJsonRead.Text(AObject, 'title');
  Result.Edits := EditsOf(AObject);
  Result.Safe := TJsonRead.Flag(AObject, 'safe');
  Result.Alternative := TJsonRead.Flag(AObject, 'alternative');
  Result.FileName := TJsonRead.Text(AObject, cFile);
  Result.HasJump := TJsonRead.Flag(AObject, 'hasJump');
  Result.JumpTo := TTextPosition.Create(TJsonRead.Int(AObject, 'jumpLine'), TJsonRead.Int(AObject, 'jumpCharacter'));
  Result.OpensSignature := TJsonRead.Flag(AObject, 'signature');
  Result.OtherFiles := OtherFilesOf(AObject);
  Result.FileBaseText := TJsonRead.Text(AObject, 'fileBase');
  Result.ShowsUnitRelations := TJsonRead.Flag(AObject, 'unitRelations');
end;

/// <summary>Weitere Stelle bzw. Schritt: Datei, Bereich, Beschriftung und mit AKind >= 0 die Art.</summary>
function PlaceToJson(const AFileName: string; const ARange: TTextRange; const AMessage: string;
  AKind: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, cFile, AFileName);
  Result.AddPair(cRange, RangeToJson(ARange));
  TJsonBuild.AddText(Result, cMessage, AMessage);
  if AKind >= 0 then
  begin
    TJsonBuild.AddNumber(Result, 'kind', AKind);
  end;
end;

function PlacesToJson(const AFinding: TRuleFinding; out APath: TJSONArray): TJSONArray;
var
  mRelated: TRuleRelated;
  mStep: TRuleStep;
begin
  Result := TJSONArray.Create;
  for mRelated in AFinding.Related do
  begin
    Result.AddElement(PlaceToJson(mRelated.FileName, mRelated.Range, mRelated.Message, -1));
  end;
  APath := TJSONArray.Create;
  for mStep in AFinding.Path do
  begin
    APath.AddElement(PlaceToJson(mStep.FileName, mStep.Range, mStep.Message, Ord(mStep.Kind)));
  end;
end;

procedure ReadPlaces(AObject: TJSONObject; var AFinding: TRuleFinding);
var
  mItem: TJSONObject;
  mRelated: TRuleRelated;
  mStep: TRuleStep;
begin
  for mItem in TJsonRead.Objects(AObject, 'related') do
  begin
    mRelated := Default(TRuleRelated);
    mRelated.FileName := TJsonRead.Text(mItem, cFile);
    mRelated.Range := RangeOf(mItem);
    mRelated.Message := TJsonRead.Text(mItem, cMessage);
    AFinding.Related := AFinding.Related + [mRelated];
  end;
  for mItem in TJsonRead.Objects(AObject, 'path') do
  begin
    mStep := Default(TRuleStep);
    mStep.FileName := TJsonRead.Text(mItem, cFile);
    mStep.Range := RangeOf(mItem);
    mStep.Kind := TRuleStepKind(TJsonRead.Int(mItem, 'kind'));
    mStep.Message := TJsonRead.Text(mItem, cMessage);
    AFinding.Path := AFinding.Path + [mStep];
  end;
end;

function FindingToJson(const AFinding: TRuleFinding): TJSONObject;
var
  mFixes, mPath: TJSONArray;
  mFix: TRuleFix;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'rule', AFinding.RuleId);
  Result.AddPair(cRange, RangeToJson(AFinding.Range));
  TJsonBuild.AddText(Result, cMessage, AFinding.Message);
  TJsonBuild.AddNumber(Result, 'severity', Ord(AFinding.Severity));
  TJsonBuild.AddNumber(Result, 'confidence', Ord(AFinding.Confidence));
  TJsonBuild.AddText(Result, 'details', AFinding.Details);
  mFixes := TJSONArray.Create;
  for mFix in AFinding.Fixes do
  begin
    mFixes.AddElement(FixToJson(mFix));
  end;
  Result.AddPair('fixes', mFixes);
  Result.AddPair('related', PlacesToJson(AFinding, mPath));
  Result.AddPair('path', mPath);
end;

function FindingOf(AObject: TJSONObject): TRuleFinding;
var
  mItem: TJSONObject;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := TJsonRead.Text(AObject, 'rule');
  Result.Range := RangeOf(AObject);
  Result.Message := TJsonRead.Text(AObject, cMessage);
  Result.Severity := TRuleSeverity(TJsonRead.Int(AObject, 'severity'));
  Result.Confidence := TRuleConfidence(TJsonRead.Int(AObject, 'confidence'));
  Result.Details := TJsonRead.Text(AObject, 'details');
  for mItem in TJsonRead.Objects(AObject, 'fixes') do
  begin
    Result.Fixes := Result.Fixes + [FixOf(mItem)];
  end;
  ReadPlaces(AObject, Result);
end;

function ScopeListToJson(const AScopes: TArray<TFindingScope>): TJSONArray;
var
  mScope: TFindingScope;
  mObject: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mScope in AScopes do
  begin
    mObject := TJSONObject.Create;
    TJsonBuild.AddText(mObject, 'name', mScope.Name);
    TJsonBuild.AddNumber(mObject, 'first', mScope.FirstLine);
    TJsonBuild.AddNumber(mObject, 'last', mScope.LastLine);
    Result.AddElement(mObject);
  end;
end;

function ScopeListOf(AObject: TJSONObject; const AName: string): TArray<TFindingScope>;
var
  mItem: TJSONObject;
  mScope: TFindingScope;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AObject, AName) do
  begin
    mScope.Name := TJsonRead.Text(mItem, 'name');
    mScope.FirstLine := TJsonRead.Int(mItem, 'first');
    mScope.LastLine := TJsonRead.Int(mItem, 'last');
    Result := Result + [mScope];
  end;
end;

function FindingText(const AFinding: TRuleFinding): string;
begin
  Result := TJsonBuild.TextAndFree(FindingToJson(AFinding));
end;

function FindingLabel(const APrefix: string; const AFinding: TRuleFinding): string;
begin
  Result := Format('%s%s:%d', [APrefix, AFinding.RuleId, AFinding.Range.StartPos.Line + 1]);
end;

/// <summary>Befunde aus AFindings, deren JSON nicht (oft genug) in AOther steht, mit APrefix.</summary>
function OnlyIn(const AFindings, AOther: TArray<TRuleFinding>; const APrefix: string): TArray<string>;
var
  mCounts: TDictionary<string, Integer>;
  mFinding: TRuleFinding;
  mText: string;
  mCount: Integer;
begin
  Result := nil;
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mFinding in AOther do
    begin
      mText := FindingText(mFinding);
      mCounts.TryGetValue(mText, mCount);
      mCounts.AddOrSetValue(mText, mCount + 1);
    end;
    for mFinding in AFindings do
    begin
      mText := FindingText(mFinding);
      if mCounts.TryGetValue(mText, mCount) and (mCount > 0) then
      begin
        mCounts[mText] := mCount - 1;
      end
      else
      begin
        Result := Result + [FindingLabel(APrefix, mFinding)];
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

{ TFindingsJson }

class function TFindingsJson.FindingsToJson(const AFindings: TArray<TRuleFinding>): TJSONArray;
var
  mFinding: TRuleFinding;
begin
  Result := TJSONArray.Create;
  for mFinding in AFindings do
  begin
    Result.AddElement(FindingToJson(mFinding));
  end;
end;

class function TFindingsJson.FindingsOf(AArray: TJSONArray): TArray<TRuleFinding>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AArray = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AArray.Count - 1 do
  begin
    if AArray.Items[mIndex] is TJSONObject then
    begin
      Result := Result + [FindingOf(TJSONObject(AArray.Items[mIndex]))];
    end;
  end;
end;

class function TFindingsJson.ScopesToJson(const AScopes: TFindingScopes): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('routines', ScopeListToJson(AScopes.Routines));
  Result.AddPair('sections', ScopeListToJson(AScopes.Sections));
end;

class function TFindingsJson.ScopesOf(AObject: TJSONObject): TFindingScopes;
begin
  Result := TFindingScopes.Make(ScopeListOf(AObject, 'routines'), ScopeListOf(AObject, 'sections'));
end;

class function TFindingsJson.Differences(const AExpected, AActual: TArray<TRuleFinding>): TArray<string>;
begin
  Result := OnlyIn(AExpected, AActual, '-') + OnlyIn(AActual, AExpected, '+');
end;

end.
