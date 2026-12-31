/// <summary>Entwurf einer Regel aus dem Code ohne VCL und Open Tools API: aus dem Vorschlag der Entwurf, daraus der
/// Eintrag für "rules".</summary>
/// <remarks>
/// Entwurf einer Regel aus dem Code (#2609), ohne VCL und Open Tools API: aus dem Vorschlag des Servers wird der
/// Entwurf
/// (FromExample), aus dem Entwurf der Eintrag für "rules" in atlas.json.
/// - Symbol: ein Eintrag in "symbols" von forbidden-symbol (name, kind, firstArgument, units, message, replacement,
///   severity).
/// - UsedUnit: eine Schicht in "layers" von forbidden-uses (from, deny, allow).
/// ProbeEntry ist der Eintrag der Regel für den Probelauf: nur der Entwurf, damit die Treffer ihm allein gehören.
/// Merge hängt den Entwurf an die vorhandene Regel (Schweregrad und übrige Optionen bleiben) und schaltet eine
/// abgeschaltete Regel ein; Pfad und JSON sind für TAtlasProjectSettings.WriteValue.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Internals.Draft;

interface

uses
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRuleDrafts = class
  public const
    cDefaultSeverity = 'warning';
  public
    /// <summary>Entwurf zum Vorschlag AExample; ANamespace ist das Muster für den Namensraum der Unit im Editor
    /// (Schicht einer uses-Klausel).</summary>
    class function FromExample(const AExample: TAtlasRuleExample; const ANamespace: string): TAtlasRuleDraft; static;
    /// <summary>Eintrag der Liste (symbols bzw. layers) als JSON-Objekt.</summary>
    class function ItemJson(const ADraft: TAtlasRuleDraft): string; static;
    /// <summary>Eintrag der Regel nur mit dem Entwurf, wie unter "rules" für den Probelauf.</summary>
    class function ProbeEntry(const ADraft: TAtlasRuleDraft): string; static;
    /// <summary>Entwurf hinter die vorhandenen Einträge der Regel in ARulesJson (Wert von "rules", '' = keiner).
    /// APath: Schlüssel der Regel ("rules.forbidden-symbol"), AJson: ihr neuer Wert; Schweregrad und übrige Optionen
    /// bleiben, eine abgeschaltete oder fehlende Schweregrad-Angabe wird der Schweregrad des Entwurfs. False, wenn
    /// der Entwurf nicht taugt oder die Regel kein Objekt und kein Schweregrad ist.</summary>
    class function Merge(const ARulesJson: string; const ADraft: TAtlasRuleDraft; out APath, AJson: string): Boolean;
      static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

const
  cListKeys: array[TAtlasRuleExampleKind] of string = ('', 'symbols', 'layers');

{ TAtlasRuleDrafts }

class function TAtlasRuleDrafts.FromExample(const AExample: TAtlasRuleExample;
  const ANamespace: string): TAtlasRuleDraft;
begin
  Result := Default(TAtlasRuleDraft);
  Result.Kind := AExample.Kind;
  Result.Name := AExample.Name;
  Result.Severity := cDefaultSeverity;
  if AExample.Kind = TAtlasRuleExampleKind.Symbol then
  begin
    Result.SymbolKind := AExample.SymbolKind;
    Result.FirstArgument := AExample.FirstArgument;
    Result.OnlyWithArgument := AExample.FirstArgument <> '';
  end
  else if AExample.Kind = TAtlasRuleExampleKind.UsedUnit then
  begin
    Result.Units := ANamespace;
  end;
end;

/// <summary>Eintrag des Symbols für "symbols"; der Aufrufer gibt es frei.</summary>
function SymbolItem(const ADraft: TAtlasRuleDraft): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', Trim(ADraft.Name));
  TJsonBuild.AddText(Result, 'kind', Trim(ADraft.SymbolKind));
  if ADraft.OnlyWithArgument and (Trim(ADraft.FirstArgument) <> '') then
  begin
    Result.AddPair('firstArgument', TJsonBuild.Strings([Trim(ADraft.FirstArgument)]));
  end;
  if Length(TAtlasRuleDraft.SplitList(ADraft.Units)) > 0 then
  begin
    Result.AddPair('units', TJsonBuild.Strings(TAtlasRuleDraft.SplitList(ADraft.Units)));
  end;
  TJsonBuild.AddText(Result, 'message', Trim(ADraft.Message));
  TJsonBuild.AddText(Result, 'replacement', Trim(ADraft.Replacement));
  TJsonBuild.AddText(Result, 'severity', Trim(ADraft.Severity));
end;

/// <summary>Schicht für "layers": in der Schicht ADraft.Units verbotene Units ADraft.Name; der Aufrufer gibt sie
/// frei.</summary>
function LayerItem(const ADraft: TAtlasRuleDraft): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('from', Trim(ADraft.Units));
  Result.AddPair('deny', TJsonBuild.Strings(TAtlasRuleDraft.SplitList(ADraft.Name)));
  Result.AddPair('allow', TJSONArray.Create);
end;

/// <summary>Eintrag der Liste zum Entwurf; der Aufrufer gibt ihn frei.</summary>
function ItemOf(const ADraft: TAtlasRuleDraft): TJSONObject;
begin
  if ADraft.Kind = TAtlasRuleExampleKind.UsedUnit then
  begin
    Result := LayerItem(ADraft);
  end
  else
  begin
    Result := SymbolItem(ADraft);
  end;
end;

/// <summary>Schweregrad des Entwurfs; ohne Angabe die Vorgabe.</summary>
function SeverityOf(const ADraft: TAtlasRuleDraft): string;
begin
  Result := Trim(ADraft.Severity);
  if Result = '' then
  begin
    Result := TAtlasRuleDrafts.cDefaultSeverity;
  end;
end;

class function TAtlasRuleDrafts.ItemJson(const ADraft: TAtlasRuleDraft): string;
begin
  Result := TJsonBuild.TextAndFree(ItemOf(ADraft));
end;

class function TAtlasRuleDrafts.ProbeEntry(const ADraft: TAtlasRuleDraft): string;
var
  mRule: TJSONObject;
  mList: TJSONArray;
begin
  mRule := TJSONObject.Create;
  mRule.AddPair('severity', SeverityOf(ADraft));
  mList := TJSONArray.Create;
  mList.AddElement(ItemOf(ADraft));
  mRule.AddPair(cListKeys[ADraft.Kind], mList);
  Result := TJsonBuild.TextAndFree(mRule);
end;

/// <summary>Objekt der Regel aus ARules (Text wird zu {"severity": Text}); neu, wenn sie fehlt. nil, wenn der Wert
/// weder Text noch Objekt ist. Der Aufrufer gibt es frei.</summary>
function RuleCopy(ARules: TJSONValue; const ARuleId: string): TJSONObject;
var
  mExisting: TJSONValue;
begin
  mExisting := nil;
  if ARules is TJSONObject then
  begin
    mExisting := TJSONObject(ARules).GetValue(ARuleId);
  end;
  Result := nil;
  if mExisting = nil then
  begin
    Result := TJSONObject.Create;
  end
  else if mExisting is TJSONObject then
  begin
    Result := TJSONObject(mExisting.Clone);
  end
  else if TJsonRead.IsString(mExisting) then
  begin
    Result := TJSONObject.Create;
    Result.AddPair('severity', TJSONString(mExisting).Value);
  end;
end;

/// <summary>Schweregrad der Regel ADraft.Severity, wenn die Regel keinen hat oder aus ist.</summary>
procedure EnableRule(ARule: TJSONObject; const ADraft: TAtlasRuleDraft);
var
  mCurrent: string;
begin
  mCurrent := TJsonRead.Text(ARule, 'severity');
  if (mCurrent = '') or SameText(mCurrent, 'off') then
  begin
    ARule.RemovePair('severity').Free;
    ARule.AddPair('severity', SeverityOf(ADraft));
  end;
end;

/// <summary>ADraft hinter die Liste der Regel ARule; eine Liste, die keine ist, ersetzt der Entwurf.</summary>
procedure AppendItem(ARule: TJSONObject; const ADraft: TAtlasRuleDraft);
var
  mKey: string;
  mList: TJSONValue;
begin
  mKey := cListKeys[ADraft.Kind];
  mList := ARule.GetValue(mKey);
  if not (mList is TJSONArray) then
  begin
    ARule.RemovePair(mKey).Free;
    mList := TJSONArray.Create;
    ARule.AddPair(mKey, mList);
  end;
  TJSONArray(mList).AddElement(ItemOf(ADraft));
end;

class function TAtlasRuleDrafts.Merge(const ARulesJson: string; const ADraft: TAtlasRuleDraft;
  out APath, AJson: string): Boolean;
var
  mRules: TJSONValue;
  mRule: TJSONObject;
begin
  APath := '';
  AJson := '';
  Result := ADraft.IsUsable;
  if not Result then
  begin
    Exit;
  end;
  mRules := TJsonRead.Parse(ARulesJson);
  try
    mRule := RuleCopy(mRules, ADraft.RuleId);
  finally
    mRules.Free;
  end;
  Result := mRule <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    AppendItem(mRule, ADraft);
    EnableRule(mRule, ADraft);
    APath := 'rules.' + ADraft.RuleId;
    AJson := mRule.ToJSON([]);
  finally
    mRule.Free;
  end;
end;

end.
