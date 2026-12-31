/// <summary>Einstellungen der Vervollständigung: Abschnitt completion von atlas.json.</summary>
/// <remarks>
/// Rolle Root: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Completion.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Vervollständigung ("completion").</summary>
  TCompletionSettings = record
    Matching: TCompletionMatching;
    InterfaceSection: TCompletionInterfaceSection;
    SenderCast: TCompletionSenderCast;
    /// <summary>Nach Übernahme eines Konstruktors try…finally anbieten (#489).</summary>
    OfferTryFinally: Boolean;
    FreeStyle: TCompletionFreeStyle;
    /// <summary>Schlüsselwörter passend zur Stelle vorschlagen (#31).</summary>
    Keywords: Boolean;
    /// <summary>Postfix-Vorlagen (.for, .notnil …) hinter Ausdrücken anbieten (#188).</summary>
    PostfixTemplates: Boolean;
    /// <summary>Nach "TFoo&lt;" nur Typen, die die Constraints erfüllen, mit Überschrift und Fußzeile (#450).
    /// </summary>
    GenericConstraints: Boolean;
    /// <summary>Namensvorschläge aus dem Typ an Namenspositionen von Deklarationen (#452).</summary>
    NameSuggestions: Boolean;
    /// <summary>Nach read/write einer Eigenschaft Feld, Getter und Setter anlegen (#467).</summary>
    CreateAccessors: Boolean;
    AccessorSection: TCompletionAccessorSection;
    /// <summary>Im String-Literal mit Strg+Leer „Als resourcestring auslagern“ anbieten (#473).</summary>
    ResourceStrings: Boolean;
    /// <summary>Unit für ausgelagerte resourcestrings (interface-Teil); '' = implementation der eigenen Unit.
    /// </summary>
    ResourceStringUnit: string;
    /// <summary>Passt ein Eintrag nicht zum erwarteten Typ, die übliche Umwandlung als weiteren Eintrag (#490).
    /// </summary>
    TypeConversion: TCompletionTypeConversion;
    /// <summary>Hinter "Ausdruck." am Anweisungsanfang „Alle Felder zuweisen (n)“ für Records und Klassen
    /// (#491).</summary>
    AssignAllFields: Boolean;
    /// <summary>Im uses-Abschnitt Gruppen, Hinweise auf den anderen Abschnitt, Zirkelbezüge und Details;
    /// eingebundene Units fehlen (#469). Aus: alle Units des Index als schlichte Liste.</summary>
    UsesDetails: Boolean;
    /// <summary>Nach "inherited " zuerst der vollständige Aufruf der Vorfahrmethode mit den eigenen Parametern,
    /// in Konstruktoren und Destruktoren auch die übrigen; abstrakte fehlen (#482). Aus: nur die Namen.</summary>
    InheritedCall: Boolean;
    /// <summary>Nach "[" vor einer Deklaration nur Attributklassen ohne Endung Attribute, bekannte zuerst, dazu
    /// die Compiler-Attribute (#465). Aus: die gewöhnliche Liste.</summary>
    Attributes: Boolean;
    /// <summary>Erwartet ein Argument oder eine Zuweisung einen Methodenreferenztyp, oben ein Gerüst
    /// "procedure(…) begin end" bzw. "function(…): T" mit passender Signatur (#468). Aus: kein Gerüst.</summary>
    AnonymousMethods: Boolean;
    /// <summary>In with-Blöcken Mitglieder des with-Objekts mit „aus Ausdruck“ und der Warnung „verdeckt Self.Name“
    /// bzw. „verdeckt lokale Variable Name“ (#481). Aus: ohne Herkunft.</summary>
    WithOrigin: Boolean;
    /// <summary>Nach "raise " und "on E: " nur Exception-Klassen; nach raise mit Create('') bzw. CreateFmt, nach on
    /// zuerst die aus dem try-Block (XMLDoc), ohne schon behandelte, mit Warnung bei unerreichbaren Zweigen (#483).
    /// Aus: die gewöhnliche Liste.</summary>
    ExceptionClasses: Boolean;
    /// <summary>Hinweis bei unvollständigem Code (#457): Steht vor dem Cursor in der aktuellen Routine bzw.
    /// Klassendeklaration ein Syntaxfehler, meldet die Antwort „eingeschränkt“ samt Fehlerzeile (ohne Einträge
    /// „unbekannt“). Aus: kein Hinweis.</summary>
    SyntaxNotice: Boolean;
    /// <summary>Gleichnamige Bezeichner aus verschiedenen Units als Varianten mit ihrer Unit; die vom Compiler
    /// gewählte zuerst mit „aktiv“ (#475). Aus: nur die aktive.</summary>
    SameNameVariants: Boolean;
    SameNameInsert: TCompletionSameNameInsert;
    /// <summary>Varianten aus FireMonkey-Units (FMX.*) zeigen; aus: die Fußzeile nennt sie als ausgeblendet.
    /// </summary>
    ShowFmxUnits: Boolean;
    /// <summary>Nach "if X is T then" die Mitglieder von T mit Umwandlung oben in der Liste, nach "X is " die
    /// Nachfahren des Typs von X (#2107). Aus: wie ohne Prüfung.</summary>
    TypeGuards: Boolean;
    /// <summary>Nach "X.Pr" die Mitglieder nennen, die auf das Getippte passen, aber an der Stelle nicht sichtbar
    /// sind (private, strict, protected außerhalb von Nachfahren; #2108). Aus: wie bisher still weggelassen.
    /// </summary>
    HiddenMembers: Boolean;
    /// <summary>Mitglieder nach "X." zusätzlich danach ordnen, wie oft ihr Name in den Units des Projekts vorkommt
    /// (#2109); die eigene Gewichtung (#418) geht vor. Aus: wie bisher nur nach Treffer und Gelerntem.</summary>
    ProjectFrequency: Boolean;
    /// <summary>Vorgaben der Vervollständigung wie im Schema: unscharfer Vergleich, Sender-Cast mit as, try/finally
    /// anbieten, Accessoren private; Typumwandlung und Zuweisen aller Felder aus, FMX-Units ausgeblendet, sonst alle
    /// Zusätze an.</summary>
    class function Default: TCompletionSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TCompletionSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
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
  cSection = 'completion';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompletionSettingsText =
    (AllowedAreFuzzyAndPrefix, AllowedArePrivateProtectedAnd, AllowedAreAsAndCast, AllowedArePrivateAndProtected,
    AllowedArePrefixAndUses, AllowedAreOffHelperAnd, AllowedAreFreeAndFreeAndNil, ExpectedIsAUnitName);

const
  cTexts: array[TCompletionSettingsText] of TAtlasText = (
    (De: 'Erlaubt sind "fuzzy" und "prefix"'; En: 'Allowed are "fuzzy" and "prefix"'),
    (De: 'Erlaubt sind "private", "protected" und "public"'; En: 'Allowed are "private", "protected" and "public"'),
    (De: 'Erlaubt sind "as" und "cast"'; En: 'Allowed are "as" and "cast"'),
    (De: 'Erlaubt sind "private" und "protected"'; En: 'Allowed are "private" and "protected"'),
    (De: 'Erlaubt sind "prefix" und "uses"'; En: 'Allowed are "prefix" and "uses"'),
    (De: 'Erlaubt sind "off", "helper" und "function"'; En: 'Allowed are "off", "helper" and "function"'),
    (De: 'Erlaubt sind "free" und "freeAndNil"'; En: 'Allowed are "free" and "freeAndNil"'),
    (De: 'Erwartet wird ein Unit-Name wie "App.Texte" oder ""'; En: 'Expected is a unit name like "App.Texts" or ""'));

{$SCOPEDENUMS OFF}

{ TCompletionSettings }

class function TCompletionSettings.Default: TCompletionSettings;
begin
  Result.Matching := TCompletionMatching.Fuzzy;
  Result.InterfaceSection := TCompletionInterfaceSection.Public;
  Result.SenderCast := TCompletionSenderCast.AsOperator;
  Result.OfferTryFinally := True;
  Result.FreeStyle := TCompletionFreeStyle.Free;
  Result.Keywords := True;
  Result.PostfixTemplates := True;
  Result.GenericConstraints := True;
  Result.NameSuggestions := True;
  Result.CreateAccessors := True;
  Result.AccessorSection := TCompletionAccessorSection.Private;
  Result.ResourceStrings := True;
  Result.ResourceStringUnit := '';
  Result.TypeConversion := TCompletionTypeConversion.Off;
  Result.AssignAllFields := False;
  Result.UsesDetails := True;
  Result.InheritedCall := True;
  Result.Attributes := True;
  Result.AnonymousMethods := True;
  Result.WithOrigin := True;
  Result.ExceptionClasses := True;
  Result.SyntaxNotice := True;
  Result.SameNameVariants := True;
  Result.SameNameInsert := TCompletionSameNameInsert.Prefix;
  Result.ShowFmxUnits := False;
  Result.TypeGuards := True;
  Result.HiddenMembers := True;
  Result.ProjectFrequency := True;
end;

class function TCompletionSettings.From(const ASettings: TServerSettings): TCompletionSettings;
begin
  Result := TConfigurationPart<TCompletionSettings>.Get(ASettings, cSection, TCompletionSettings.Default);
end;

procedure TCompletionSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TCompletionSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "matching".</summary>
procedure ReadMatching(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..1] of string = ('fuzzy', 'prefix');
  cValues: array[0..1] of TCompletionMatching = (TCompletionMatching.Fuzzy, TCompletionMatching.Prefix);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedAreFuzzyAndPrefix].Text,
    mIndex) then
  begin
    AValues.Matching := cValues[mIndex];
  end;
end;

/// <summary>Glied "interfaceSection".</summary>
procedure ReadInterfaceSection(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..2] of string = ('private', 'protected', 'public');
  cValues: array[0..2] of TCompletionInterfaceSection = (TCompletionInterfaceSection.Private,
    TCompletionInterfaceSection.Protected, TCompletionInterfaceSection.Public);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedArePrivateProtectedAnd].Text,
    mIndex) then
  begin
    AValues.InterfaceSection := cValues[mIndex];
  end;
end;

/// <summary>Glied "senderCast".</summary>
procedure ReadSenderCast(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..1] of string = ('as', 'cast');
  cValues: array[0..1] of TCompletionSenderCast = (TCompletionSenderCast.AsOperator, TCompletionSenderCast.HardCast);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedAreAsAndCast].Text, mIndex) then
  begin
    AValues.SenderCast := cValues[mIndex];
  end;
end;

/// <summary>Glied "accessorSection".</summary>
procedure ReadAccessorSection(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..1] of string = ('private', 'protected');
  cValues: array[0..1] of TCompletionAccessorSection = (TCompletionAccessorSection.Private,
    TCompletionAccessorSection.Protected);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedArePrivateAndProtected].Text,
    mIndex) then
  begin
    AValues.AccessorSection := cValues[mIndex];
  end;
end;

/// <summary>Glied "sameNameInsert".</summary>
procedure ReadSameNameInsert(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..1] of string = ('prefix', 'uses');
  cValues: array[0..1] of TCompletionSameNameInsert = (TCompletionSameNameInsert.Prefix,
    TCompletionSameNameInsert.Uses_);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedArePrefixAndUses].Text,
    mIndex) then
  begin
    AValues.SameNameInsert := cValues[mIndex];
  end;
end;

/// <summary>Glied "typeConversion".</summary>
procedure ReadTypeConversion(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..2] of string = ('off', 'helper', 'function');
  cValues: array[0..2] of TCompletionTypeConversion = (TCompletionTypeConversion.Off,
    TCompletionTypeConversion.Helper, TCompletionTypeConversion.Function_);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedAreOffHelperAnd].Text,
    mIndex) then
  begin
    AValues.TypeConversion := cValues[mIndex];
  end;
end;

/// <summary>Glied "resourceStringUnit".</summary>
procedure ReadResourceStringUnit(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if (mText = '') or IsValidIdent(mText, True) then
  begin
    AValues.ResourceStringUnit := mText;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TCompletionSettingsText.ExpectedIsAUnitName].Text);
  end;
end;

/// <summary>Glied "freeStyle".</summary>
procedure ReadFreeStyle(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompletionSettings);
const
  cNames: array[0..1] of string = ('free', 'freeAndNil');
  cValues: array[0..1] of TCompletionFreeStyle = (TCompletionFreeStyle.Free, TCompletionFreeStyle.FreeAndNil);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TCompletionSettingsText.AllowedAreFreeAndFreeAndNil].Text,
    mIndex) then
  begin
    AValues.FreeStyle := cValues[mIndex];
  end;
end;

/// <summary>Schalter des Abschnitts, gebunden an ACompletion.</summary>
function CompletionFlags(var ACompletion: TCompletionSettings): TArray<TFlagOption>;
begin
  Result := [TFlagOption.Create('offerTryFinally', ACompletion.OfferTryFinally),
    TFlagOption.Create('keywords', ACompletion.Keywords),
    TFlagOption.Create('postfixTemplates', ACompletion.PostfixTemplates),
    TFlagOption.Create('genericConstraints', ACompletion.GenericConstraints),
    TFlagOption.Create('nameSuggestions', ACompletion.NameSuggestions),
    TFlagOption.Create('createAccessors', ACompletion.CreateAccessors),
    TFlagOption.Create('resourceStrings', ACompletion.ResourceStrings),
    TFlagOption.Create('assignAllFields', ACompletion.AssignAllFields),
    TFlagOption.Create('usesDetails', ACompletion.UsesDetails),
    TFlagOption.Create('inheritedCall', ACompletion.InheritedCall),
    TFlagOption.Create('attributes', ACompletion.Attributes),
    TFlagOption.Create('anonymousMethods', ACompletion.AnonymousMethods),
    TFlagOption.Create('withOrigin', ACompletion.WithOrigin),
    TFlagOption.Create('exceptionClasses', ACompletion.ExceptionClasses),
    TFlagOption.Create('syntaxNotice', ACompletion.SyntaxNotice),
    TFlagOption.Create('sameNameVariants', ACompletion.SameNameVariants),
    TFlagOption.Create('showFmxUnits', ACompletion.ShowFmxUnits),
    TFlagOption.Create('typeGuards', ACompletion.TypeGuards),
    TFlagOption.Create('hiddenMembers', ACompletion.HiddenMembers),
    TFlagOption.Create('projectFrequency', ACompletion.ProjectFrequency)];
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadCompletion(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TCompletionSettings;
begin
  mValues := TCompletionSettings.From(ASettings);
  TConfigurationPart<TCompletionSettings>.Read(AReader, ANode, cSection, CompletionFlags(mValues), [],
    [TConfigurationMember<TCompletionSettings>.Create('matching', ReadMatching),
    TConfigurationMember<TCompletionSettings>.Create('interfaceSection', ReadInterfaceSection),
    TConfigurationMember<TCompletionSettings>.Create('senderCast', ReadSenderCast),
    TConfigurationMember<TCompletionSettings>.Create('accessorSection', ReadAccessorSection),
    TConfigurationMember<TCompletionSettings>.Create('sameNameInsert', ReadSameNameInsert),
    TConfigurationMember<TCompletionSettings>.Create('typeConversion', ReadTypeConversion),
    TConfigurationMember<TCompletionSettings>.Create('resourceStringUnit', ReadResourceStringUnit),
    TConfigurationMember<TCompletionSettings>.Create('freeStyle', ReadFreeStyle)],
    mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeCompletion(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TCompletionSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'completion'; Read: ReadCompletion; Take: TakeCompletion);

initialization
  TAtlasTextTables.Add('Atlas.Common.Completion.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
