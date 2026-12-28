/// <summary>Tests zum Abschnitt completion von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Atlas.Common.Completion.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "completion".</summary>
  [TestFixture]
  TCompletionSettingsTests = class
  public
    /// <summary>Vergleich beim Filtern, Vorgabe und Meldungen (#229).</summary>
    [Test]
    procedure ReadsMatching;
    /// <summary>Abschnitt für Interface-Methoden, Umwandlungen und Zusätze der Liste (#466, #490).</summary>
    [Test]
    procedure ReadsInterfaceSectionAndConversions;
    /// <summary>Freigabe-Stil, Schlüsselwörter, Postfix-Vorlagen und Constraints.</summary>
    [Test]
    procedure ReadsFreeStyleAndTemplates;
    /// <summary>Anonyme Methoden und die übrigen Schalter der Liste (#468).</summary>
    [Test]
    procedure ReadsAnonymousMethodsAndKeywords;
    /// <summary>Namensvorschläge, Zugriffsmethoden und ausgelagerte Texte (#452, #467, #473).</summary>
    [Test]
    procedure ReadsNamesAndAccessors;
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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Completion.Settings;

{ TCompletionSettingsTests }

procedure TCompletionSettingsTests.ReadsMatching;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Vervollständigung (#229)
  Assert.AreEqual<TCompletionMatching>(TCompletionMatching.Fuzzy,
    TCompletionSettings.From(Parse('{}', mIssues)).Matching);
  Assert.AreEqual<TCompletionMatching>(TCompletionMatching.Prefix,
    TCompletionSettings.From(Parse('{"completion": {"matching": "prefix"}}', mIssues)).Matching);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual<TCompletionMatching>(TCompletionMatching.Fuzzy,
    TCompletionSettings.From(Parse('{"completion": {"matching": "egal", "x": 1}}', mIssues)).Matching);
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;

procedure TCompletionSettingsTests.ReadsInterfaceSectionAndConversions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Abschnitt für Interface-Methoden (#466)
  Assert.AreEqual<TCompletionInterfaceSection>(TCompletionInterfaceSection.Public,
    TCompletionSettings.From(Parse('{}', mIssues)).InterfaceSection);
  Assert.AreEqual<TCompletionInterfaceSection>(TCompletionInterfaceSection.Protected,
    TCompletionSettings.From(Parse('{"completion": {"interfaceSection": "protected"}}', mIssues)).InterfaceSection);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual<TCompletionInterfaceSection>(TCompletionInterfaceSection.Public,
    TCompletionSettings.From(Parse('{"completion": {"interfaceSection": "strict"}}', mIssues)).InterfaceSection);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Typumwandlung von Sender (#480)
  Assert.AreEqual<TCompletionSenderCast>(TCompletionSenderCast.AsOperator,
    TCompletionSettings.From(Parse('{}', mIssues)).SenderCast);
  Assert.AreEqual<TCompletionSenderCast>(TCompletionSenderCast.HardCast,
    TCompletionSettings.From(Parse('{"completion": {"senderCast": "cast"}}', mIssues)).SenderCast);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual<TCompletionSenderCast>(TCompletionSenderCast.AsOperator,
    TCompletionSettings.From(Parse('{"completion": {"senderCast": "hart"}}', mIssues)).SenderCast);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Typkonvertierung vorschlagen (#490, experimentell)
  Assert.AreEqual<TCompletionTypeConversion>(TCompletionTypeConversion.Off,
    TCompletionSettings.From(Parse('{}', mIssues)).TypeConversion);
  Assert.AreEqual<TCompletionTypeConversion>(TCompletionTypeConversion.Helper,
    TCompletionSettings.From(Parse('{"completion": {"typeConversion": "helper"}}', mIssues)).TypeConversion);
  Assert.AreEqual<TCompletionTypeConversion>(TCompletionTypeConversion.Function_,
    TCompletionSettings.From(Parse('{"completion": {"typeConversion": "function"}}', mIssues)).TypeConversion);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual<TCompletionTypeConversion>(TCompletionTypeConversion.Off,
    TCompletionSettings.From(Parse('{"completion": {"typeConversion": "immer"}}', mIssues)).TypeConversion);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Alle Felder zuweisen (#491, experimentell)
  Assert.IsFalse(TCompletionSettings.From(Parse('{}', mIssues)).AssignAllFields);
  Assert.IsTrue(TCompletionSettings.From(Parse('{"completion": {"assignAllFields": true}}', mIssues)).AssignAllFields);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"assignAllFields": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // uses-Vervollständigung mit Gruppen und Hinweisen (#469)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).UsesDetails);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"usesDetails": false}}', mIssues)).UsesDetails);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"usesDetails": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Vollständiger inherited-Aufruf (#482)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).InheritedCall);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"inheritedCall": false}}', mIssues)).InheritedCall);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"inheritedCall": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Attribute nach "[" (#465)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).Attributes);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"attributes": false}}', mIssues)).Attributes);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"attributes": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TCompletionSettingsTests.ReadsFreeStyleAndTemplates;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Freigabe absichern (#489)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).OfferTryFinally);
  Assert.AreEqual<TCompletionFreeStyle>(TCompletionFreeStyle.Free,
    TCompletionSettings.From(Parse('{}', mIssues)).FreeStyle);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"offerTryFinally": false}}', mIssues)).OfferTryFinally);
  Assert.AreEqual<TCompletionFreeStyle>(TCompletionFreeStyle.FreeAndNil,
    TCompletionSettings.From(Parse('{"completion": {"freeStyle": "freeAndNil"}}', mIssues)).FreeStyle);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"freeStyle": "nil"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Schlüsselwörter (#31)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).Keywords);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"keywords": false}}', mIssues)).Keywords);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Postfix-Vorlagen und Inline-Variablen (#188)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).PostfixTemplates);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"postfixTemplates": false}}', mIssues)).PostfixTemplates);
  // Typargumente nach den Constraints (#450)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).GenericConstraints);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"genericConstraints": false}}', mIssues)).GenericConstraints);
end;

procedure TCompletionSettingsTests.ReadsAnonymousMethodsAndKeywords;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Anonyme Methoden (#468)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).AnonymousMethods);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"anonymousMethods": false}}', mIssues)).AnonymousMethods);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"anonymousMethods": 0}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Herkunft in with-Blöcken (#481)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).WithOrigin);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"withOrigin": false}}', mIssues)).WithOrigin);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"withOrigin": "nein"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Exception-Klassen (#483)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).ExceptionClasses);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"exceptionClasses": false}}', mIssues)).ExceptionClasses);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"exceptionClasses": []}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Hinweis bei unvollständigem Code (#457)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).SyntaxNotice);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"syntaxNotice": false}}', mIssues)).SyntaxNotice);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"syntaxNotice": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Gleiche Namen aus verschiedenen Units (#475)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).SameNameVariants);
  Assert.AreEqual<TCompletionSameNameInsert>(TCompletionSameNameInsert.Prefix,
    TCompletionSettings.From(Parse('{}', mIssues)).SameNameInsert);
  Assert.IsFalse(TCompletionSettings.From(Parse('{}', mIssues)).ShowFmxUnits);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"sameNameVariants": false}}', mIssues)).SameNameVariants);
  Assert.AreEqual<TCompletionSameNameInsert>(TCompletionSameNameInsert.Uses_,
    TCompletionSettings.From(Parse('{"completion": {"sameNameInsert": "uses"}}', mIssues)).SameNameInsert);
  Assert.IsTrue(TCompletionSettings.From(Parse('{"completion": {"showFmxUnits": true}}', mIssues)).ShowFmxUnits);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"sameNameInsert": "move"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Typprüfungen (#2107)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).TypeGuards);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"typeGuards": false}}', mIssues)).TypeGuards);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"completion": {"typeGuards": "aus"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Nicht sichtbare Mitglieder (#2108)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).HiddenMembers);
  Assert.IsFalse(TCompletionSettings.From(Parse('{"completion": {"hiddenMembers": false}}', mIssues)).HiddenMembers);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Rangfolge aus der Verwendung im Projekt (#2109)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).ProjectFrequency);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"projectFrequency": false}}', mIssues)).ProjectFrequency);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TCompletionSettingsTests.ReadsNamesAndAccessors;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // Namensvorschläge (#452)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).NameSuggestions);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"nameSuggestions": false}}', mIssues)).NameSuggestions);
  // Feld und Zugriffsmethoden nach read/write (#467)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).CreateAccessors);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"createAccessors": false}}', mIssues)).CreateAccessors);
  Assert.AreEqual<TCompletionAccessorSection>(TCompletionAccessorSection.Private,
    TCompletionSettings.From(Parse('{}', mIssues)).AccessorSection);
  Assert.AreEqual<TCompletionAccessorSection>(TCompletionAccessorSection.Protected,
    TCompletionSettings.From(Parse('{"completion": {"accessorSection": "protected"}}', mIssues)).AccessorSection);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual<TCompletionAccessorSection>(TCompletionAccessorSection.Private,
    TCompletionSettings.From(Parse('{"completion": {"accessorSection": "public"}}', mIssues)).AccessorSection);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // String als resourcestring auslagern (#473)
  Assert.IsTrue(TCompletionSettings.From(Parse('{}', mIssues)).ResourceStrings);
  Assert.IsFalse(
    TCompletionSettings.From(Parse('{"completion": {"resourceStrings": false}}', mIssues)).ResourceStrings);
  Assert.AreEqual('', TCompletionSettings.From(Parse('{}', mIssues)).ResourceStringUnit);
  Assert.AreEqual('App.Texte', TCompletionSettings.From(
    Parse('{"completion": {"resourceStringUnit": "App.Texte"}}', mIssues)).ResourceStringUnit);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('', TCompletionSettings.From(
    Parse('{"completion": {"resourceStringUnit": "App Texte"}}', mIssues)).ResourceStringUnit);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TCompletionSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"completion": {"keywords": false}}', '{}',
    mIssues);
  Assert.IsFalse(TCompletionSettings.From(mSettings).Keywords, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"completion": {"keywords": false}}',
    '{"completion": {}}', mIssues);
  Assert.IsTrue(TCompletionSettings.From(mSettings).Keywords, 'Datei ersetzt den Abschnitt');
end;

procedure TCompletionSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"completion": {"keywords": false}}', mIssues);
  mCopy := mSettings;
  TCompletionSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TCompletionSettings.From(mCopy).Keywords, 'Kopie');
  Assert.IsTrue(TCompletionSettings.From(mSettings).Keywords, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TCompletionSettingsTests);

end.
