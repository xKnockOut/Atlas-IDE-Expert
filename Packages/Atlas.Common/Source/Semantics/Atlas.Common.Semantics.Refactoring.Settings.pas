/// <summary>Einstellungen der Umbauten: Abschnitt refactoring von atlas.json (#50).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage; der Typ steht im Vertrag. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Semantics.Refactoring.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Abschnitt "refactoring": liest und legt TRefactoringSettings ab.</summary>
  TRefactoringSection = record
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TRefactoringSettings; static;
    /// <summary>Legt AValues in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    class procedure StoreIn(var ASettings: TServerSettings; const AValues: TRefactoringSettings); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'refactoring';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRefactoringSettingsText =
    (RefactoringMustBe, OrText, RefactoringPropertyFromAccessorsPrefixesMustBeA,
    RefactoringInvertBooleanAntonymsMustBeAn, RefactoringInvertBooleanAntonymsAndMustBe,
    RefactoringInvertBooleanFallbackPrefixMustBeAn, RefactoringExtractSuperclassNameSuffixMustBeAn);

const
  cTexts: array[TRefactoringSettingsText] of TAtlasText = (
    (De: '"refactoring.%s" muss %s sein'; En: '"refactoring.%s" must be %s'),
    (De: 'oder'; En: 'or'),
    (De: '"refactoring.propertyFromAccessorsPrefixes" muss eine Liste von Präfixen sein';
     En: '"refactoring.propertyFromAccessorsPrefixes" must be a list of prefixes'),
    (De: '"refactoring.invertBooleanAntonyms" muss ein Objekt wie {"Hidden": "Visible"} sein';
     En: '"refactoring.invertBooleanAntonyms" must be an object like {"Hidden": "Visible"}'),
    (De: '"refactoring.invertBooleanAntonyms": "%s" und "%s" müssen Bezeichner sein';
     En: '"refactoring.invertBooleanAntonyms": "%s" and "%s" must be identifiers'),
    (De: '"refactoring.invertBooleanFallbackPrefix" muss ein Bezeichner wie "Not" sein';
     En: '"refactoring.invertBooleanFallbackPrefix" must be an identifier like "Not"'),
    (De: '"refactoring.extractSuperclassNameSuffix" muss ein Bezeichner wie "Base" sein';
     En: '"refactoring.extractSuperclassNameSuffix" must be an identifier like "Base"'));

{$SCOPEDENUMS OFF}

{ TRefactoringSection }

class function TRefactoringSection.From(const ASettings: TServerSettings): TRefactoringSettings;
begin
  Result := TConfigurationPart<TRefactoringSettings>.Get(ASettings, cSection, TRefactoringSettings.Default);
end;

class procedure TRefactoringSection.StoreIn(var ASettings: TServerSettings; const AValues: TRefactoringSettings);
begin
  TConfigurationPart<TRefactoringSettings>.Put(ASettings, cSection, AValues);
end;

/// <summary>Die Schalter des Abschnitts mit dem Feld, in das jeder schreibt.</summary>
function RefactoringFlags(var ARefactoring: TRefactoringSettings): TArray<TFlagOption>;
begin
  Result := [TFlagOption.Create('inlineVar', ARefactoring.InlineVar),
    TFlagOption.Create('changeSignature', ARefactoring.ChangeSignature),
    TFlagOption.Create('virtualOverload', ARefactoring.VirtualOverload),
    TFlagOption.Create('syncSignatures', ARefactoring.SyncSignatures),
    TFlagOption.Create('forwardDeclaration', ARefactoring.ForwardDeclaration),
    TFlagOption.Create('tryFinally', ARefactoring.TryFinally),
    TFlagOption.Create('classActions', ARefactoring.ClassActions),
    TFlagOption.Create('explicitType', ARefactoring.ExplicitType),
    TFlagOption.Create('compilerFixes', ARefactoring.CompilerFixes),
    TFlagOption.Create('missingUnit', ARefactoring.MissingUnit),
    TFlagOption.Create('disableWarning', ARefactoring.DisableWarning),
    TFlagOption.Create('disableWarningReason', ARefactoring.DisableWarningReason),
    TFlagOption.Create('extract', ARefactoring.Extract),
    TFlagOption.Create('extractMethodDuplicates', ARefactoring.ExtractMethodDuplicates),
    TFlagOption.Create('completeCase', ARefactoring.CompleteCase),
    TFlagOption.Create('resolveWith', ARefactoring.ResolveWith),
    TFlagOption.Create('inline', ARefactoring.InlineCode),
    TFlagOption.Create('moveClass', ARefactoring.MoveClass),
    TFlagOption.Create('splitUnit', ARefactoring.SplitUnit),
    TFlagOption.Create('createMethod', ARefactoring.CreateMethod),
    TFlagOption.Create('constParameters', ARefactoring.ConstParameters),
    TFlagOption.Create('propertyFromAccessors', ARefactoring.PropertyFromAccessors),
    TFlagOption.Create('freeFields', ARefactoring.FreeFields),
    TFlagOption.Create('suggestConst', ARefactoring.SuggestConst),
    TFlagOption.Create('invertBoolean', ARefactoring.InvertBoolean),
    TFlagOption.Create('varBlock', ARefactoring.VarBlock),
    TFlagOption.Create('varBlockMerge', ARefactoring.VarBlockMerge),
    TFlagOption.Create('invertBooleanIncludeDfm', ARefactoring.InvertBooleanIncludeDfm),
    TFlagOption.Create('ifCase', ARefactoring.IfCase),
    TFlagOption.Create('conditions', ARefactoring.Conditions),
    TFlagOption.Create('conditionalExpression', ARefactoring.ConditionalExpression),
    TFlagOption.Create('nestedRoutine', ARefactoring.NestedRoutine),
    TFlagOption.Create('promoteVariable', ARefactoring.PromoteVariable),
    TFlagOption.Create('anonymousMethod', ARefactoring.AnonymousMethod),
    TFlagOption.Create('methodKind', ARefactoring.MethodKind),
    TFlagOption.Create('methodKindMarker', ARefactoring.MethodKindMarker),
    TFlagOption.Create('methodKindStatic', ARefactoring.MethodKindStatic),
    TFlagOption.Create('outToResult', ARefactoring.OutToResult),
    TFlagOption.Create('typeAlias', ARefactoring.TypeAlias),
    TFlagOption.Create('enumTables', ARefactoring.EnumTables),
    TFlagOption.Create('enumTablesResourceStrings', ARefactoring.EnumTablesResourceStrings),
    TFlagOption.Create('overloads', ARefactoring.Overloads),
    TFlagOption.Create('extractInterface', ARefactoring.ExtractInterface),
    TFlagOption.Create('extractSuperclass', ARefactoring.ExtractSuperclass),
    TFlagOption.Create('extractClass', ARefactoring.ExtractClass),
    TFlagOption.Create('changeType', ARefactoring.ChangeType),
    TFlagOption.Create('moveMember', ARefactoring.MoveMember),
    TFlagOption.Create('inlineAccessor', ARefactoring.InlineAccessor),
    TFlagOption.Create('inlineAccessorEqualityCheck', ARefactoring.InlineAccessorEqualityCheck),
    TFlagOption.Create('inlineAccessorBulk', ARefactoring.InlineAccessorBulk),
    TFlagOption.Create('inlineAccessorDiagnostic', ARefactoring.InlineAccessorDiagnostic),
    TFlagOption.Create('raiseVisibility', ARefactoring.RaiseVisibility),
    TFlagOption.Create('safeDelete', ARefactoring.SafeDelete),
    TFlagOption.Create('safeDeletePreviewWhenUnused', ARefactoring.SafeDeletePreviewWhenUnused)];
end;

/// <summary>Die Glieder des Abschnitts mit festen Werten.</summary>
function RefactoringChoices(var ARefactoring: TRefactoringSettings): TArray<TChoiceOption>;
begin
  Result := [TChoiceOption.Create('createMethodSection', ['private', 'protected', 'public'],
    ARefactoring.CreateMethodSection),
    TChoiceOption.Create('propertyFromAccessorsReplaceCalls', ['ask', 'always', 'never'],
    ARefactoring.PropertyFromAccessorsReplaceCalls),
    TChoiceOption.Create('propertyFromAccessorsSection', ['accessor', 'public', 'published'],
    ARefactoring.PropertyFromAccessorsSection),
    TChoiceOption.Create('propertyFromAccessorsHideAccessors', ['off', 'private', 'protected'],
    ARefactoring.PropertyFromAccessorsHideAccessors),
    TChoiceOption.Create('freeFieldsStyle', ['free', 'freeAndNil'], ARefactoring.FreeFieldsStyle),
    TChoiceOption.Create('varBlockSort', ['usage', 'alpha', 'none'], ARefactoring.VarBlockSort),
    TChoiceOption.Create('anonymousMethodDeferredCapture', ['forward', 'fields'],
    ARefactoring.AnonymousMethodDeferredCapture),
    TChoiceOption.Create('typeAliasScope', ['here', 'unit', 'project'], ARefactoring.TypeAliasScope),
    TChoiceOption.Create('extractSuperclassTarget', ['sameUnit', 'newUnit'], ARefactoring.ExtractSuperclassTarget),
    TChoiceOption.Create('extractSuperclassMethodMode', ['move', 'abstract'],
    ARefactoring.ExtractSuperclassMethodMode),
    TChoiceOption.Create('extractSuperclassRaiseVisibility', ['protected', 'strictProtected'],
    ARefactoring.ExtractSuperclassRaiseVisibility),
    TChoiceOption.Create('safeDeleteCascade', ['ask', 'always', 'never'], ARefactoring.SafeDeleteCascade),
    TChoiceOption.Create('safeDeleteIncludeOverrides', ['ask', 'always', 'never'],
    ARefactoring.SafeDeleteIncludeOverrides)];
end;

/// <summary>Einer von zwei Werten AValues (Groß-/Kleinschreibung egal); AFlag wird True beim Wert
/// AValues[ATrueIndex].</summary>
procedure ReadTwoWay(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  const AValues: array of string; ATrueIndex: Integer; var AFlag: Boolean);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoiceText(AValue, AKey, AValues, cTexts[TRefactoringSettingsText.RefactoringMustBe].Fmt([AKey,
    ChoiceText(AValues, cTexts[TRefactoringSettingsText.OrText].Text)]), mIndex) then
  begin
    AFlag := mIndex = ATrueIndex;
  end;
end;

/// <summary>Glied "newParameter".</summary>
procedure ReadNewParameter(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
begin
  ReadTwoWay(AReader, AValue, AKey, ['overload', 'updateCallers'], 0, AValues.NewParameterOverload);
end;

/// <summary>Glied "unitRenameFollowUp".</summary>
procedure ReadUnitRenameFollowUp(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
begin
  ReadTwoWay(AReader, AValue, AKey, ['ask', 'off'], 0, AValues.UnitRenameFollowUp);
end;

/// <summary>Glied "createMethodCaret".</summary>
procedure ReadCreateMethodCaret(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
begin
  ReadTwoWay(AReader, AValue, AKey, ['call', 'body'], 1, AValues.CreateMethodCaretInBody);
end;

/// <summary>Glied "propertyFromAccessorsPrefixes".</summary>
procedure ReadAccessorPrefixes(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
var
  mItem: Integer;
  mText: string;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TRefactoringSettingsText.RefactoringPropertyFromAccessorsPrefixesMustBeA].Text);
    Exit;
  end;
  AValues.PropertyFromAccessorsPrefixes := nil;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if AReader.ExpectString(AValue[mItem], AKey, mText) and (Trim(mText) <> '') then
    begin
      AValues.PropertyFromAccessorsPrefixes := AValues.PropertyFromAccessorsPrefixes +
        [Trim(mText)];
    end;
  end;
end;

/// <summary>{"Hidden": "Visible"}: Name → Gegenteil, beide Richtungen.</summary>
procedure ReadAntonyms(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
var
  mItem: Integer;
  mText: string;
begin
  if AValue.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(AValue, cTexts[TRefactoringSettingsText.RefactoringInvertBooleanAntonymsMustBeAn].Text);
    Exit;
  end;
  AValues.InvertBooleanAntonyms := nil;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if not AReader.ExpectString(AValue[mItem], AKey, mText) then
    begin
      Continue;
    end;
    if IsValidIdent(AValue.Keys[mItem]) and IsValidIdent(Trim(mText)) then
    begin
      AValues.InvertBooleanAntonyms := AValues.InvertBooleanAntonyms +
        [AValue.Keys[mItem] + '=' + Trim(mText)];
    end
    else
    begin
      AReader.ReportNode(AValue[mItem], cTexts[TRefactoringSettingsText.RefactoringInvertBooleanAntonymsAndMustBe].Fmt([
        AValue.Keys[mItem], mText]));
    end;
  end;
end;

/// <summary>Bezeichner (ohne Leerraum am Rand) in AIdent; sonst Fehler AMessage.</summary>
procedure ReadIdent(AReader: TConfigurationReader; AValue: TJsonNode; const AKey, AMessage: string;
  var AIdent: string);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if IsValidIdent(Trim(mText)) then
  begin
    AIdent := Trim(mText);
  end
  else
  begin
    AReader.ReportNode(AValue, AMessage);
  end;
end;

/// <summary>Glied "invertBooleanFallbackPrefix".</summary>
procedure ReadFallbackPrefix(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
begin
  ReadIdent(AReader, AValue, AKey, cTexts[TRefactoringSettingsText.RefactoringInvertBooleanFallbackPrefixMustBeAn].Text,
    AValues.InvertBooleanFallbackPrefix);
end;

/// <summary>Glied "extractSuperclassNameSuffix".</summary>
procedure ReadSuperclassSuffix(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TRefactoringSettings);
begin
  ReadIdent(AReader, AValue, AKey, cTexts[TRefactoringSettingsText.RefactoringExtractSuperclassNameSuffixMustBeAn].Text,
    AValues.ExtractSuperclassNameSuffix);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadRefactoring(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TRefactoringSettings;
begin
  mValues := TRefactoringSection.From(ASettings);
  TConfigurationPart<TRefactoringSettings>.Read(AReader, ANode, cSection, RefactoringFlags(mValues),
    RefactoringChoices(mValues),
    [TConfigurationMember<TRefactoringSettings>.Create('newParameter', ReadNewParameter),
    TConfigurationMember<TRefactoringSettings>.Create('unitRenameFollowUp', ReadUnitRenameFollowUp),
    TConfigurationMember<TRefactoringSettings>.Create('createMethodCaret', ReadCreateMethodCaret),
    TConfigurationMember<TRefactoringSettings>.Create('propertyFromAccessorsPrefixes', ReadAccessorPrefixes),
    TConfigurationMember<TRefactoringSettings>.Create('invertBooleanAntonyms', ReadAntonyms),
    TConfigurationMember<TRefactoringSettings>.Create('invertBooleanFallbackPrefix', ReadFallbackPrefix),
    TConfigurationMember<TRefactoringSettings>.Create('extractSuperclassNameSuffix', ReadSuperclassSuffix)], mValues);
  TRefactoringSection.StoreIn(ASettings, mValues);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeRefactoring(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TRefactoringSection.StoreIn(ATarget, TRefactoringSection.From(ASource));
end;

const
  cRegistration: TConfigurationSection = (Section: 'refactoring'; Read: ReadRefactoring; Take: TakeRefactoring);

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.Refactoring.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
