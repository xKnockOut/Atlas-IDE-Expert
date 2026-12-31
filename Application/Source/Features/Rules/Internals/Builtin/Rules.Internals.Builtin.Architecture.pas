/// <summary>Architekturregeln: Schichtregeln, Rollenmatrix, Inhalt von Contract-Units und Zyklen zwischen
/// Features.</summary>
/// <remarks>
/// Architekturregeln (#183):
///   forbidden-uses                 uses-Eintrag verletzt eine Schichtregel aus atlas.json
///   architecture-role-import       uses-Eintrag verletzt die Rollenmatrix
///   architecture-contract-content  Contract- oder Foundation-Unit deklariert im interface eine Klasse
///   architecture-feature-cycle     Zyklus zwischen Features (Rules.Internals.Builtin.Architecture.FeatureCycles)
///
/// Konfiguration als Option der Regel:
///   "rules": { "forbidden-uses": { "severity": "error", "layers": [
///     { "from": "*.Common.*", "deny": ["Vcl.*", "Winapi.*"], "allow": ["Winapi.Windows"] } ] } }
/// "from" trifft den Namen der geprüften Unit, mit "/" stattdessen ihren Pfad
/// relativ zur Konfiguration (z. B. "Source/Common/**"). "deny" und "allow"
/// sind Globs auf die Namen in uses; "allow" hat Vorrang. Ohne "layers"
/// meldet die Regel nichts.
///
/// Rollenkonzept (architecture-role-import und architecture-contract-content, experimentell, nur mit Optionen aktiv):
///   "rules": { "architecture-role-import": { "severity": "warning",
///     "prefixes": ["Atlas.Common", "Atlas.Windows"],
///     "hostRoles": ["Foundation", "Core", "Shell", "Adapters"],
///     "hostedFeatures": ["Replay"],
///     "allow": ["Atlas.Common.Documents.Contract -> Atlas.Text.Lines"] } }
/// Units heißen Ausgabeartefakt.Feature.Rolle.Sache; "prefixes"
/// nennt die Ausgabeartefakte, ohne sie melden die Regeln nichts. Die Rolle ist
/// der erste Rollenbezeichner an beliebiger Stelle nach dem Feature
/// (Feature.Sache.Contract ist ein Contract); ein weiterer eröffnet eine
/// Verschachtelung mit dem Fragment davor als Träger. Units ohne
/// Präfix, deren erstes Segment in "hostRoles" steht, gehören zum Host der
/// Anwendung, die mit einem Namen aus "hostedFeatures" zu dessen Hosted-Features
/// (Feature.Rolle.Sache ohne Präfix, docs/Architektur.md, „Importregeln“); alle anderen (RTL,
/// VCL, Drittanbieter) prüft die Regel nicht. "Framework" (früherer Name "Platform") an erster Stelle ist keine Rolle,
/// sondern der Sammelordner der Framework-Features eines Hosts: Framework.&lt;Feature>.&lt;Rolle>.
/// Fachcode-Packages (docs/Architektur.md, „Fachcode-Packages des Plugins“): "domainPackages" nennt Präfixe, deren
/// Units wie eine Anwendung gegliedert sind: &lt;Package>.&lt;Host-Rolle>.Sache (Host-Rollen im Package) und
/// &lt;Package>.&lt;Feature>.&lt;Rolle>.Sache (Hosted-Features). "basePackage" ist das Package, das die
/// anderen aufnimmt: Beim Import aus einem anderen Fachcode-Package gilt es als Teil des Hosts, sonst
/// importieren sich Fachcode-Packages nie.
/// "frameworks" nennt host-spezifische Frameworks (Name oder Namensanfang vor einem Punkt, z. B.
/// "Vcl", "ToolsAPI"); sie binden nur Host-Rollen, die Rolle Hosting und eigene Framework-Packages ein.
/// "allow" sind genehmigte Ausnahmen: bei architecture-role-import
/// "Quelle -> Ziel" (beide Globs), bei architecture-contract-content
/// "Unit.Typ" als Glob. Dieselbe Matrix prüft Tools/Check-PackageDependencies.ps1;
/// beide testen gegen Tests/Data/Architecture/role-imports.json.
///
/// Grenze: Namen ohne Namespace-Präfix (Forms statt Vcl.Forms) werden so
/// verglichen, wie sie im Quelltext stehen.
/// </remarks>
unit Rules.Internals.Builtin.Architecture;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry,
  Rules.Internals.Builtin.Architecture.Matrix;

type
  TArchitectureLayer = record
    From: string;
    Deny: TArray<string>;
    Allow: TArray<string>;
  end;

  TForbiddenUsesRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Schichten aus den Optionen der Regel; ungültige Einträge werden übergangen.</summary>
    class function ParseLayers(const AOptions: string): TArray<TArchitectureLayer>; static;
    /// <summary>Die Schicht, die AUsedUnit für die geprüfte Datei verbietet; False, wenn erlaubt.</summary>
    class function Violates(const ALayers: TArray<TArchitectureLayer>; const AUnitName, ARelativePath,
      AUsedUnit: string; out ALayer: TArchitectureLayer): Boolean; static;
  end;

  TRoleImportRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Optionen der Regel; ohne "hostRoles" gilt TArchitectureMatrix.DefaultHostRoles.</summary>
    class function ParseOptions(const AOptions: string): TRoleImportOptions; static;
    /// <summary>True, wenn "Quelle -> Ziel" einen allow-Eintrag trifft.</summary>
    class function Approved(const AAllow: TArray<string>; const ASource, ATarget: string): Boolean; static;
  end;

  TContractContentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regeln TForbiddenUsesRule, TRoleImportRule, TContractContentRule und TFeatureCycleRule in
/// ARegistry ein.</summary>
procedure RegisterArchitectureRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Glob,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Architecture.FeatureCycles,
  Atlas.Text.Json,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TArchitectureText = (LayerTitle, LayerViolation, RoleTitle, RoleViolation, ContractTitle, ContractClass);

const
  cTexts: array[TArchitectureText] of TAtlasText = (
    (De: 'uses-Eintrag verletzt eine Schichtregel aus atlas.json';
     En: 'uses entry violates a layer rule from atlas.json'),
    (De: '%s darf %s nicht verwenden (Schicht "%s")'; En: '%s must not use %s (layer "%s")'),
    (De: 'uses-Eintrag verletzt die Rollenmatrix';
     En: 'uses entry violates the role matrix'),
    (De: '%s darf %s nicht importieren (%s)'; En: '%s must not import %s (%s)'),
    (De: 'Contract-Unit deklariert eine Klasse'; En: 'Contract unit declares a class'),
    (De: '%s ist eine Klasse in einer Contract-Unit; Contract enthält nur Records, Interfaces, Aufzählungen und ' +
      'Ausnahmen';
     En: '%s is a class in a contract unit; a contract contains only records, interfaces, enumerations and ' +
      'exceptions'));

{$SCOPEDENUMS OFF}

function MatchesAny(const APatterns: TArray<string>; const AName: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in APatterns do
  begin
    if TTextGlob.Matches(mPattern, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TForbiddenUsesRule }

function TForbiddenUsesRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('forbidden-uses', TRuleSeverity.Error,
    cTexts[TArchitectureText.LayerTitle].Text);
end;

procedure TForbiddenUsesRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLayers: TArray<TArchitectureLayer>;
  mLayer: TArchitectureLayer;
  mUsed: TUsesReference;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLayers := ParseLayers(AContext.Options);
  if mLayers = nil then
  begin
    Exit;
  end;
  for mUsed in TPascalUses.References(AContext.Tree.Tokens) do
  begin
    if Violates(mLayers, AContext.UnitName, AContext.RelativePath, mUsed.Name, mLayer) then
    begin
      AReport.Add(mUsed.Range, cTexts[TArchitectureText.LayerViolation].Fmt([AContext.UnitName, mUsed.Name,
        mLayer.From]));
    end;
  end;
end;

class function TForbiddenUsesRule.ParseLayers(const AOptions: string): TArray<TArchitectureLayer>;
var
  mValue: TJSONValue;
  mList: TJSONArray;
  mItem: TJSONValue;
  mLayer: TArchitectureLayer;
begin
  Result := nil;
  if Trim(AOptions) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AOptions);
  try
    if not ((mValue is TJSONObject) and TJSONObject(mValue).TryGetValue<TJSONArray>('layers', mList)) then
    begin
      Exit;
    end;
    for mItem in mList do
    begin
      if not ((mItem is TJSONObject) and TJSONObject(mItem).TryGetValue<string>('from', mLayer.From)) or
        (Trim(mLayer.From) = '') then
      begin
        Continue;
      end;
      mLayer.Deny := TJsonRead.Strings(TJSONObject(mItem), 'deny');
      mLayer.Allow := TJsonRead.Strings(TJSONObject(mItem), 'allow');
      if mLayer.Deny <> nil then
      begin
        Result := Result + [mLayer];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TForbiddenUsesRule.Violates(const ALayers: TArray<TArchitectureLayer>; const AUnitName,
  ARelativePath, AUsedUnit: string; out ALayer: TArchitectureLayer): Boolean;
var
  mLayer: TArchitectureLayer;
  mSubject: string;
begin
  for mLayer in ALayers do
  begin
    if Pos('/', mLayer.From) > 0 then
    begin
      mSubject := StringReplace(ARelativePath, '\', '/', [rfReplaceAll]);
    end
    else
    begin
      mSubject := AUnitName;
    end;
    if (mSubject = '') or not TTextGlob.Matches(mLayer.From, mSubject) then
    begin
      Continue;
    end;
    if MatchesAny(mLayer.Deny, AUsedUnit) and not MatchesAny(mLayer.Allow, AUsedUnit) then
    begin
      ALayer := mLayer;
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TRoleImportRule }

function TRoleImportRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('architecture-role-import', TRuleSeverity.Warning,
    cTexts[TArchitectureText.RoleTitle].Text);
end;

class function TRoleImportRule.ParseOptions(const AOptions: string): TRoleImportOptions;
var
  mValue: TJSONValue;
begin
  Result := Default(TRoleImportOptions);
  Result.HostRoles := TArchitectureMatrix.DefaultHostRoles;
  if Trim(AOptions) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AOptions);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    Result.Prefixes := TJsonRead.Strings(TJSONObject(mValue), 'prefixes');
    Result.Allow := TJsonRead.Strings(TJSONObject(mValue), 'allow');
    Result.HostedFeatures := TJsonRead.Strings(TJSONObject(mValue), 'hostedFeatures');
    Result.DomainPackages := TJsonRead.Strings(TJSONObject(mValue), 'domainPackages');
    Result.BasePackage := TJsonRead.Text(TJSONObject(mValue), 'basePackage');
    Result.Frameworks := TJsonRead.Strings(TJSONObject(mValue), 'frameworks');
    if TJSONObject(mValue).GetValue('hostRoles') <> nil then
    begin
      Result.HostRoles := TJsonRead.Strings(TJSONObject(mValue), 'hostRoles');
    end;
  finally
    mValue.Free;
  end;
end;

class function TRoleImportRule.Approved(const AAllow: TArray<string>; const ASource, ATarget: string): Boolean;
var
  mEntry: string;
  mSeparator: Integer;
begin
  for mEntry in AAllow do
  begin
    mSeparator := Pos('->', mEntry);
    if mSeparator = 0 then
    begin
      Continue;
    end;
    if TTextGlob.Matches(Trim(Copy(mEntry, 1, mSeparator - 1)), ASource) and
      TTextGlob.Matches(Trim(Copy(mEntry, mSeparator + 2, MaxInt)), ATarget) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function OwnUnitName(const AContext: TRuleContext): string;
begin
  Result := TPascalUses.OwnName(AContext.Tree.Tokens);
  if Result = '' then
  begin
    Result := AContext.UnitName;
  end;
end;

procedure TRoleImportRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TRoleImportOptions;
  mOwnName: string;
  mSource, mTarget: TArchitectureUnit;
  mUsed: TUsesReference;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mOptions := ParseOptions(AContext.Options);
  // Ohne Präfixe schweigt die Regel: Projekte ohne Rollenkonzept sehen nichts.
  if mOptions.Prefixes = nil then
  begin
    Exit;
  end;
  // Test-Units tragen den Namen der getesteten Unit (X.Contract.Tests), gehören aber zu keiner Rolle
  // (docs/Architektur.md: Tests werden nicht geprüft).
  if TPascalUses.IsTestUnit(AContext.Tree.Tokens) then
  begin
    Exit;
  end;
  mOwnName := OwnUnitName(AContext);
  mSource := TArchitectureMatrix.Classify(mOwnName, mOptions);
  if not mSource.Known then
  begin
    Exit;
  end;
  for mUsed in TPascalUses.References(AContext.Tree.Tokens) do
  begin
    // contains eines Packages nimmt Units auf, statt sie einzubinden (#1109): Das Package ist keine Rolle.
    if mUsed.List = TUsesListKind.ContainsList then
    begin
      Continue;
    end;
    mTarget := TArchitectureMatrix.Classify(mUsed.Name, mOptions);
    // Genehmigte Ausnahmen gelten nie für Internals: Ein Platzhalter wie Atlas.Core.* gibt sie nicht frei.
    if TArchitectureMatrix.Allowed(mSource, mTarget) or
      (Approved(mOptions.Allow, mOwnName, mUsed.Name) and not TArchitectureMatrix.IsInternals(mTarget)) then
    begin
      Continue;
    end;
    AReport.Add(mUsed.Range, cTexts[TArchitectureText.RoleViolation].Fmt(
      [mOwnName, mUsed.Name, TArchitectureMatrix.Describe(mSource, mTarget)]));
  end;
end;

{ TContractContentRule }

function TContractContentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('architecture-contract-content', TRuleSeverity.Warning,
    cTexts[TArchitectureText.ContractTitle].Text);
end;

function IsExceptionName(const AName: string): Boolean;
var
  mLast: string;
begin
  mLast := AName;
  if LastDelimiter('.', mLast) > 0 then
  begin
    mLast := Copy(mLast, LastDelimiter('.', mLast) + 1, MaxInt);
  end;
  Result := SameText(mLast, 'Exception') or
    ((Length(mLast) >= 2) and (mLast[1] = 'E') and CharInSet(mLast[2], ['A'..'Z']));
end;

/// <summary>True, wenn die Unit von AContext eine Contract-Unit ist, die die Regel prüft. Die Foundation der
/// Anwendung und der Fachcode-Packages ist vertragsförmig wie ein Contract (docs/Architektur.md,
/// „Importregeln“).</summary>
function IsCheckedContract(const AContext: TRuleContext; const AOptions: TRoleImportOptions;
  const AOwnName: string): Boolean;
var
  mUnit: TArchitectureUnit;
begin
  Result := (AOptions.Prefixes <> nil) and not TPascalUses.IsTestUnit(AContext.Tree.Tokens);
  if Result then
  begin
    mUnit := TArchitectureMatrix.Classify(AOwnName, AOptions);
    Result := mUnit.IsContract or mUnit.IsFoundation;
  end;
end;

/// <summary>True, wenn ATypeDecl eine Klasse ist, die keine Ausnahme ist und kein allow-Eintrag erlaubt.</summary>
function IsForbiddenContractClass(const ATypeDecl: TSyntaxNode; const AAllow: TArray<string>;
  const AOwnName: string): Boolean;
var
  mClassNode, mAncestor: TSyntaxNode;
  mIndex: Integer;
begin
  mClassNode := ATypeDecl.FindChild(TSyntaxKind.ClassType);
  Result := mClassNode <> nil;
  if Result then
  begin
    mAncestor := mClassNode.FindChild(TSyntaxKind.TypeReference);
    Result := (mAncestor = nil) or not IsExceptionName(mAncestor.Name);
  end;
  mIndex := 0;
  while Result and (mIndex <= High(AAllow)) do
  begin
    Result := not TTextGlob.Matches(AAllow[mIndex], AOwnName + '.' + ATypeDecl.Name);
    Inc(mIndex);
  end;
end;

procedure TContractContentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TRoleImportOptions;
  mOwnName: string;
  mInterfaceNode: TSyntaxNode;
  mReport: IRuleReport;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mOptions := TRoleImportRule.ParseOptions(AContext.Options);
  mOwnName := OwnUnitName(AContext);
  mInterfaceNode := AContext.Tree.Root.FindChild(TSyntaxKind.InterfaceSection);
  if (mInterfaceNode = nil) or not IsCheckedContract(AContext, mOptions, mOwnName) then
  begin
    Exit;
  end;
  mReport := AReport;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Konstanten im interface können lange Ausdrücke enthalten.
  mInterfaceNode.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.TypeDecl;
      if not Result and IsForbiddenContractClass(ANode, mOptions.Allow, mOwnName) then
      begin
        mReport.Add(TTextRange.Create(ANode.StartPos.Line, ANode.StartPos.Character, ANode.StartPos.Line,
          ANode.StartPos.Character + Length(ANode.Name)), cTexts[TArchitectureText.ContractClass].Fmt([ANode.Name]));
      end;
    end);
end;

procedure RegisterArchitectureRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TForbiddenUsesRule.Create);
  ARegistry.Register(TRoleImportRule.Create);
  ARegistry.Register(TContractContentRule.Create);
  ARegistry.Register(TFeatureCycleRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Architecture', cTexts);

end.
