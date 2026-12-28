/// <summary>Tests zum Abschnitt refactoring von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Semantics.Refactoring.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "refactoring".</summary>
  [TestFixture]
  TSemanticsRefactoringSettingsTests = class
  public
    /// <summary>Schalter der Umbauten (refactoring).</summary>
    [Test]
    procedure ReadsRefactorings;
    /// <summary>Einstellungen ab „Warnung gezielt abschalten (#531)“.</summary>
    [Test]
    procedure ReadsWarningsAndCodeActions;
    /// <summary>Methode aus Aufruf anlegen (#472) und Property aus Getter und Setter (#682).</summary>
    [Test]
    procedure ReadsCreateMethodAndAccessors;
    /// <summary>Einstellungen ab „#666: Felder im Destruktor freigeben“.</summary>
    [Test]
    procedure ReadsFreeFieldsAndConditions;
    /// <summary>Einstellungen ab „#686: Methode ohne Self“.</summary>
    [Test]
    procedure ReadsMethodWithoutSelfAndTypes;
    /// <summary>Einstellungen der Umbauten an Mitgliedern: verschieben (#675), Zugriffsmethode durch Feld ersetzen
    /// (#717), Sichtbarkeit anheben (#2108).</summary>
    [Test]
    procedure ReadsMemberRefactorings;
    /// <summary>Einstellungen ab „#713: Basisklasse herauslösen“.</summary>
    [Test]
    procedure ReadsExtractBaseClassAndDelete;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene; nennt sie ihn, ersetzt sie
    /// ihn ganz.</summary>
    [Test]
    procedure LayersWholeSection;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.Refactoring.Settings;

{ TSemanticsRefactoringSettingsTests }

procedure TSemanticsRefactoringSettingsTests.ReadsRefactorings;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).InlineVar);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"inlineVar": false}}', mIssues)).InlineVar);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"refactoring": {"inlineVars": false}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Signatur ändern (#100)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ChangeSignature);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).NewParameterOverload);
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).VirtualOverload);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).SyncSignatures);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"changeSignature": false}}', mIssues)).ChangeSignature);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"newParameter": "updateCallers"}}',
      mIssues)).NewParameterOverload);
  Assert.IsTrue(TRefactoringSection.From(Parse('{"refactoring": {"virtualOverload": true}}', mIssues)).VirtualOverload);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"syncSignatures": false}}', mIssues)).SyncSignatures);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ForwardDeclaration);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"forwardDeclaration": false}}', mIssues)).ForwardDeclaration);
  // try/finally und Klassen-Aktionen (#42)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).TryFinally);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ClassActions);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"tryFinally": false}}', mIssues)).TryFinally);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"classActions": false}}', mIssues)).ClassActions);
  // Typ ausschreiben (#453)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ExplicitType);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"explicitType": false}}', mIssues)).ExplicitType);
  // Schnellkorrekturen an Compilermeldungen (#549)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).CompilerFixes);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"compilerFixes": false}}', mIssues)).CompilerFixes);
  // Unit nicht gefunden: Suchpfad ergänzen (#550)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).MissingUnit);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"missingUnit": false}}', mIssues)).MissingUnit);
end;

procedure TSemanticsRefactoringSettingsTests.ReadsWarningsAndCodeActions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Warnung gezielt abschalten (#531)
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).DisableWarning);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).DisableWarningReason);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"disableWarning": false}}', mIssues)).DisableWarning);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"disableWarningReason": false}}', mIssues)).DisableWarningReason);
  // #50: Extrahieren, case vervollständigen und with auflösen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).Extract);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).CompleteCase);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ResolveWith);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"extract": false}}', mIssues)).Extract);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"completeCase": false}}', mIssues)).CompleteCase);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"resolveWith": false}}', mIssues)).ResolveWith);
  // #103: Einbetten, experimentell und daher aus.
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).InlineCode);
  Assert.IsTrue(TRefactoringSection.From(Parse('{"refactoring": {"inline": true}}', mIssues)).InlineCode);
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).MoveClass);
  Assert.IsTrue(TRefactoringSection.From(Parse('{"refactoring": {"moveClass": true}}', mIssues)).MoveClass);
  // #2154: Unit aufteilen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).SplitUnit);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"splitUnit": false}}', mIssues)).SplitUnit);
  // #512: uses nachziehen, experimentell und daher "off".
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).UnitRenameFollowUp);
  Assert.IsTrue(
    TRefactoringSection.From(Parse('{"refactoring": {"unitRenameFollowUp": "ask"}}', mIssues)).UnitRenameFollowUp);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"unitRenameFollowUp": "off"}}', mIssues)).UnitRenameFollowUp);
  Parse('{"refactoring": {"unitRenameFollowUp": "yes"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSemanticsRefactoringSettingsTests.ReadsCreateMethodAndAccessors;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // #472: Methode aus Aufruf anlegen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).CreateMethod);
  Assert.AreEqual('private', TRefactoringSection.From(Parse('{}', mIssues)).CreateMethodSection);
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).CreateMethodCaretInBody);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ConstParameters);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"createMethod": false}}', mIssues)).CreateMethod);
  Assert.AreEqual('protected', TRefactoringSection.From(Parse('{"refactoring": {"createMethodSection": "Protected"}}',
    mIssues)).CreateMethodSection);
  Assert.IsTrue(
    TRefactoringSection.From(Parse('{"refactoring": {"createMethodCaret": "body"}}', mIssues)).CreateMethodCaretInBody);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"constParameters": false}}', mIssues)).ConstParameters);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"refactoring": {"newParameter": "default"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"refactoring": {"createMethodSection": "published", "createMethodCaret": "ende"}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  // #682: Property aus Getter und Setter.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).PropertyFromAccessors);
  Assert.AreEqual('Get|Set|Is|Has',
    string.Join('|', TRefactoringSection.From(Parse('{}', mIssues)).PropertyFromAccessorsPrefixes));
  Assert.AreEqual('ask', TRefactoringSection.From(Parse('{}', mIssues)).PropertyFromAccessorsReplaceCalls);
  Assert.AreEqual('accessor', TRefactoringSection.From(Parse('{}', mIssues)).PropertyFromAccessorsSection);
  Assert.AreEqual('off', TRefactoringSection.From(Parse('{}', mIssues)).PropertyFromAccessorsHideAccessors);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"propertyFromAccessors": false}}',
      mIssues)).PropertyFromAccessors);
  Assert.AreEqual('Read|Write',
    string.Join('|', TRefactoringSection.From(Parse('{"refactoring": {"propertyFromAccessorsPrefixes": ' +
    '["Read", " Write ", ""]}}', mIssues)).PropertyFromAccessorsPrefixes));
  Assert.AreEqual('always',
    TRefactoringSection.From(Parse('{"refactoring": {"propertyFromAccessorsReplaceCalls": "Always"}}',
    mIssues)).PropertyFromAccessorsReplaceCalls);
  Assert.AreEqual('published',
    TRefactoringSection.From(Parse('{"refactoring": {"propertyFromAccessorsSection": "published"}}',
    mIssues)).PropertyFromAccessorsSection);
  Assert.AreEqual('protected',
    TRefactoringSection.From(Parse('{"refactoring": {"propertyFromAccessorsHideAccessors": "protected"}}',
    mIssues)).PropertyFromAccessorsHideAccessors);
end;

procedure TSemanticsRefactoringSettingsTests.ReadsFreeFieldsAndConditions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // #666: Felder im Destruktor freigeben.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).FreeFields);
  Assert.AreEqual('free', TRefactoringSection.From(Parse('{}', mIssues)).FreeFieldsStyle);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"freeFields": false}}', mIssues)).FreeFields);
  Assert.AreEqual('freeAndNil', TRefactoringSection.From(Parse('{"refactoring": {"freeFieldsStyle": "FreeAndNil"}}',
    mIssues)).FreeFieldsStyle);
  // #712: Als Konstante deklarieren.
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).SuggestConst);
  Assert.IsTrue(TRefactoringSection.From(Parse('{"refactoring": {"suggestConst": true}}', mIssues)).SuggestConst);
  // #644: var-Block pflegen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).VarBlock);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).VarBlockMerge);
  Assert.AreEqual('usage', TRefactoringSection.From(Parse('{}', mIssues)).VarBlockSort);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"varBlock": false}}', mIssues)).VarBlock);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"varBlockMerge": false}}', mIssues)).VarBlockMerge);
  Assert.AreEqual('alpha',
    TRefactoringSection.From(Parse('{"refactoring": {"varBlockSort": "Alpha"}}', mIssues)).VarBlockSort);
  Assert.AreEqual('usage',
    TRefactoringSection.From(Parse('{"refactoring": {"varBlockSort": "quer"}}', mIssues)).VarBlockSort);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // #715: Boolean umkehren.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).InvertBoolean);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).InvertBooleanIncludeDfm);
  Assert.AreEqual('Not', TRefactoringSection.From(Parse('{}', mIssues)).InvertBooleanFallbackPrefix);
  Assert.AreEqual(0, Integer(Length(TRefactoringSection.From(Parse('{}', mIssues)).InvertBooleanAntonyms)));
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"invertBoolean": false}}', mIssues)).InvertBoolean);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"invertBooleanIncludeDfm": false}}',
    mIssues)).InvertBooleanIncludeDfm);
  Assert.AreEqual('No', TRefactoringSection.From(Parse('{"refactoring": {"invertBooleanFallbackPrefix": "No"}}',
    mIssues)).InvertBooleanFallbackPrefix);
  Assert.AreEqual('Verbose=Silent',
    string.Join(',', TRefactoringSection.From(Parse('{"refactoring": {"invertBooleanAntonyms": ' +
    '{"Verbose": "Silent"}}}', mIssues)).InvertBooleanAntonyms));
  // #646: if-Kette und case.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).IfCase);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"ifCase": false}}', mIssues)).IfCase);
  // #656: Bedingungen umformen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).Conditions);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"conditions": false}}', mIssues)).Conditions);
  // #684: if-Anweisung und Bedingungsausdruck.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ConditionalExpression);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"conditionalExpression": false}}',
      mIssues)).ConditionalExpression);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).NestedRoutine);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"nestedRoutine": false}}', mIssues)).NestedRoutine);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).PromoteVariable);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"promoteVariable": false}}', mIssues)).PromoteVariable);
  // #680: anonyme Methode und Methode.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).AnonymousMethod);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"anonymousMethod": false}}', mIssues)).AnonymousMethod);
  Assert.AreEqual('forward', TRefactoringSection.From(Parse('{}', mIssues)).AnonymousMethodDeferredCapture);
  Assert.AreEqual('fields',
    TRefactoringSection.From(Parse('{"refactoring": {"anonymousMethodDeferredCapture": "Fields"}}',
    mIssues)).AnonymousMethodDeferredCapture);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('forward',
    TRefactoringSection.From(Parse('{"refactoring": {"anonymousMethodDeferredCapture": "felder"}}',
    mIssues)).AnonymousMethodDeferredCapture);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSemanticsRefactoringSettingsTests.ReadsMethodWithoutSelfAndTypes;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // #686: Methode ohne Self.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).MethodKind);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).MethodKindMarker);
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).MethodKindStatic);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"methodKind": false}}', mIssues)).MethodKind);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"methodKindMarker": false}}', mIssues)).MethodKindMarker);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"methodKindStatic": false}}', mIssues)).MethodKindStatic);
  // #2152: out-Parameter zum Rückgabewert machen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).OutToResult);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"outToResult": false}}', mIssues)).OutToResult);
  // #2151: Klasse herauslösen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ExtractClass);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"extractClass": false}}', mIssues)).ExtractClass);
  // #2153: Typ ändern über den Datenfluss.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ChangeType);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"changeType": false}}', mIssues)).ChangeType);

  // #681: Typ-Alias.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).TypeAlias);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"typeAlias": false}}', mIssues)).TypeAlias);
  Assert.AreEqual('unit', TRefactoringSection.From(Parse('{}', mIssues)).TypeAliasScope);
  Assert.AreEqual('project',
    TRefactoringSection.From(Parse('{"refactoring": {"typeAliasScope": "Project"}}', mIssues)).TypeAliasScope);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('unit',
    TRefactoringSection.From(Parse('{"refactoring": {"typeAliasScope": "datei"}}', mIssues)).TypeAliasScope);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // #667: Aufzählung mit Namenstabelle.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).EnumTables);
  Assert.IsFalse(TRefactoringSection.From(Parse('{}', mIssues)).EnumTablesResourceStrings);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"enumTables": false}}', mIssues)).EnumTables);
  Assert.IsTrue(TRefactoringSection.From(Parse('{"refactoring": {"enumTablesResourceStrings": true}}',
    mIssues)).EnumTablesResourceStrings);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // #674: Überladung anlegen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).Overloads);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"overloads": false}}', mIssues)).Overloads);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"refactoring": {"propertyFromAccessorsPrefixes": "Get", "propertyFromAccessorsReplaceCalls": "ja", ' +
    '"propertyFromAccessorsSection": "private", "propertyFromAccessorsHideAccessors": "public"}}', mIssues);
  Assert.AreEqual(4, Integer(Length(mIssues)));
  Parse('{"refactoring": {"invertBooleanAntonyms": ["Hidden"], "invertBooleanFallbackPrefix": "nicht gut"}}',
    mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Parse('{"refactoring": {"invertBooleanAntonyms": {"Hidden": "1x"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // #664: Interface aus Klasse herauslösen.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).ExtractInterface);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"extractInterface": false}}', mIssues)).ExtractInterface);
  Parse('{"refactoring": {"extractInterface": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSemanticsRefactoringSettingsTests.ReadsMemberRefactorings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // #675: Mitglied verschieben.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).MoveMember);
  Assert.IsFalse(TRefactoringSection.From(Parse('{"refactoring": {"moveMember": false}}', mIssues)).MoveMember);
  Parse('{"refactoring": {"moveMember": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // #717: Zugriffsmethode durch Feld ersetzen.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TRefactoringSection.From(mSettings).InlineAccessor);
  Assert.IsTrue(TRefactoringSection.From(mSettings).InlineAccessorEqualityCheck);
  Assert.IsTrue(TRefactoringSection.From(mSettings).InlineAccessorBulk);
  Assert.IsFalse(TRefactoringSection.From(mSettings).InlineAccessorDiagnostic);
  mSettings := Parse('{"refactoring": {"inlineAccessor": false, "inlineAccessorEqualityCheck": false, ' +
    '"inlineAccessorBulk": false, "inlineAccessorDiagnostic": true}}', mIssues);
  Assert.IsFalse(TRefactoringSection.From(mSettings).InlineAccessor);
  Assert.IsFalse(TRefactoringSection.From(mSettings).InlineAccessorEqualityCheck);
  Assert.IsFalse(TRefactoringSection.From(mSettings).InlineAccessorBulk);
  Assert.IsTrue(TRefactoringSection.From(mSettings).InlineAccessorDiagnostic);
  Parse('{"refactoring": {"inlineAccessorBulk": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // #2108: Sichtbarkeit anheben.
  Assert.IsTrue(TRefactoringSection.From(Parse('{}', mIssues)).RaiseVisibility);
  Assert.IsFalse(
    TRefactoringSection.From(Parse('{"refactoring": {"raiseVisibility": false}}', mIssues)).RaiseVisibility);
  Parse('{"refactoring": {"raiseVisibility": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSemanticsRefactoringSettingsTests.ReadsExtractBaseClassAndDelete;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // #713: Basisklasse herauslösen.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TRefactoringSection.From(mSettings).ExtractSuperclass);
  Assert.AreEqual('sameUnit', TRefactoringSection.From(mSettings).ExtractSuperclassTarget);
  Assert.AreEqual('Base', TRefactoringSection.From(mSettings).ExtractSuperclassNameSuffix);
  Assert.AreEqual('move', TRefactoringSection.From(mSettings).ExtractSuperclassMethodMode);
  Assert.AreEqual('protected', TRefactoringSection.From(mSettings).ExtractSuperclassRaiseVisibility);
  mSettings := Parse('{"refactoring": {"extractSuperclass": false, "extractSuperclassTarget": "newunit", ' +
    '"extractSuperclassNameSuffix": "Custom", "extractSuperclassMethodMode": "Abstract", ' +
    '"extractSuperclassRaiseVisibility": "strictprotected"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TRefactoringSection.From(mSettings).ExtractSuperclass);
  Assert.AreEqual('newUnit', TRefactoringSection.From(mSettings).ExtractSuperclassTarget);
  Assert.AreEqual('Custom', TRefactoringSection.From(mSettings).ExtractSuperclassNameSuffix);
  Assert.AreEqual('abstract', TRefactoringSection.From(mSettings).ExtractSuperclassMethodMode);
  Assert.AreEqual('strictProtected', TRefactoringSection.From(mSettings).ExtractSuperclassRaiseVisibility);
  Parse('{"refactoring": {"extractSuperclassTarget": "otherUnit", "extractSuperclassNameSuffix": "1x", ' +
    '"extractSuperclassMethodMode": "copy", "extractSuperclassRaiseVisibility": "public"}}', mIssues);
  Assert.AreEqual(4, Integer(Length(mIssues)));
  // #716: Sicher löschen.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TRefactoringSection.From(mSettings).SafeDelete);
  Assert.IsFalse(TRefactoringSection.From(mSettings).SafeDeletePreviewWhenUnused);
  Assert.AreEqual('ask', TRefactoringSection.From(mSettings).SafeDeleteCascade);
  Assert.AreEqual('ask', TRefactoringSection.From(mSettings).SafeDeleteIncludeOverrides);
  mSettings := Parse('{"refactoring": {"safeDelete": false, "safeDeletePreviewWhenUnused": true, ' +
    '"safeDeleteCascade": "Always", "safeDeleteIncludeOverrides": "never"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TRefactoringSection.From(mSettings).SafeDelete);
  Assert.IsTrue(TRefactoringSection.From(mSettings).SafeDeletePreviewWhenUnused);
  Assert.AreEqual('always', TRefactoringSection.From(mSettings).SafeDeleteCascade);
  Assert.AreEqual('never', TRefactoringSection.From(mSettings).SafeDeleteIncludeOverrides);
  mSettings := Parse('{"refactoring": {"safeDeleteCascade": "manchmal"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('ask', TRefactoringSection.From(mSettings).SafeDeleteCascade);
  // #2054: Methode extrahieren mit gleichen Stellen.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TRefactoringSection.From(mSettings).ExtractMethodDuplicates);
  mSettings := Parse('{"refactoring": {"extractMethodDuplicates": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TRefactoringSection.From(mSettings).ExtractMethodDuplicates);
  Parse('{"refactoring": {"extractMethodDuplicates": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSemanticsRefactoringSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"refactoring": {"extract": false}}', '{}',
    mIssues);
  Assert.IsFalse(TRefactoringSection.From(mSettings).Extract, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"refactoring": {"extract": false}}',
    '{"refactoring": {}}', mIssues);
  Assert.IsTrue(TRefactoringSection.From(mSettings).Extract, 'Datei ersetzt den Abschnitt');
end;

procedure TSemanticsRefactoringSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"refactoring": {"extract": false}}', mIssues);
  mCopy := mSettings;
  TRefactoringSection.StoreIn(mSettings, TRefactoringSettings.Default);
  Assert.IsFalse(TRefactoringSection.From(mCopy).Extract, 'Kopie');
  Assert.IsTrue(TRefactoringSection.From(mSettings).Extract, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSemanticsRefactoringSettingsTests);

end.
