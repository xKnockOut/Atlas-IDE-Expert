unit Rules.Builtin.Properties.Shared;

// Gemeinsame Teile der Regeln aus Rules.Builtin.Properties (#3096).

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TPropertiesText = (NotRecord, NoField, NotInstanceField, ArrayNeedsMethod, ClassNeedsStatic, ClassVar,
    ClassSelector, Overloaded, NotStatic, ClassInstanceMethod, StaticClassMethod, SetterParam, SetterMismatch,
    GetterMismatch, Undeclared, IsProperty, AccessorTitle, DefaultExists, DefaultSameIndex, DefaultArrayOnly,
    NoDefault, DefaultTitle, NoPropertyMeant, UseName, NoProperty, Unreachable, RedeclaredTitle, AddRead, NoRead,
    WriteOnlyTitle);

const
  cTexts: array[TPropertiesText] of TAtlasText = (
    (De: '%s ist vom Typ %s, keinem Record; ein Feldselektor wie %s.%s geht nur über ein Record-Feld (wie E2459).';
     En: '%s is of type %s, not a record; a field selector like %s.%s works only through a record field (like E2459).'),
    (De: '%s hat kein Feld %s (wie E2562).'; En: '%s has no field %s (like E2562).'),
    (De: '%s.%s ist kein Instanzfeld; hinter dem Punkt muss ein Feld des Records stehen (wie E2461).';
     En: '%s.%s is not an instance field; a field of the record must follow the dot (like E2461).'),
    (De: 'Die Array-Property %s braucht hinter %s eine Methode; %s ist ein Feld (wie E2008).';
     En: 'The array property %s needs a method after %s; %s is a field (like E2008).'),
    (De: 'Die Klassen-Property %s braucht hinter %s eine class var oder eine class-Methode mit static; %s ist ein ' +
      'Instanzfeld (wie E2355).';
     En: 'The class property %s needs a class var or a static class method after %s; %s is an instance field (like ' +
      'E2355).'),
    (De: '%s ist eine class var; die Property %s braucht ein Instanzfeld oder eine Instanzmethode (wie E2356).';
     En: '%s is a class var; the property %s needs an instance field or an instance method (like E2356).'),
    (De: 'Die Klassen-Property %s darf hinter %s keinen Feldselektor haben; %s.%s geht nur an Instanz-Properties ' +
      '(wie E2459).';
     En: 'The class property %s must not have a field selector after %s; %s.%s works only on instance properties ' +
      '(like E2459).'),
    (De: '%s ist überladen, und keine Überladung passt als %s von %s (wie E2250).';
     En: '%s is overloaded, and no overload fits as %s of %s (like E2250).'),
    (De: 'Die Klassen-Property %s braucht eine class-Methode mit static; %s ist nicht static (wie E2355).';
     En: 'The class property %s needs a static class method; %s is not static (like E2355).'),
    (De: 'Die Klassen-Property %s braucht hinter %s eine class var oder eine class-Methode mit static; %s ist eine ' +
      'Instanzmethode (wie E2355).';
     En: 'The class property %s needs a class var or a static class method after %s; %s is an instance method (like ' +
      'E2355).'),
    (De: '%s ist eine statische Klassenmethode; die Property %s braucht ein Instanzfeld oder eine Instanzmethode ' +
      '(wie E2356).';
     En: '%s is a static class method; the property %s needs an instance field or an instance method (like E2356).'),
    (De: 'Der Setter %s nimmt den Wert als %s-Parameter; ein Setter braucht einen Wert- oder const-Parameter (wie ' +
      'E2282).';
     En: 'The setter %s takes the value as %s parameter; a setter needs a value or const parameter (like E2282).'),
    (De: '%s passt nicht als Setter von %s; erwartet wird %s (wie E2008).';
     En: '%s does not fit as setter of %s; expected is %s (like E2008).'),
    (De: '%s passt nicht als Getter von %s; erwartet wird %s (wie E2008).';
     En: '%s does not fit as getter of %s; expected is %s (like E2008).'),
    (De: '%s ist in %s nicht deklariert (wie E2168).'; En: '%s is not declared in %s (like E2168).'),
    (De: '%s ist eine Property; hinter %s gehört ein Feld oder eine Methode (wie E2168).';
     En: '%s is a property; a field or a method belongs after %s (like E2168).'),
    (De: 'Getter oder Setter einer Property ungültig'; En: 'Getter or setter of a property invalid'),
    (De: '%s hat schon die default-Property %s; eine Klasse hat höchstens eine default-Property, überladen nur unter ' +
      'demselben Namen (wie E2131).';
     En: '%s already has the default property %s; a class has at most one default property, overloaded only under ' +
      'the same name (like E2131).'),
    (De: '%s hat schon die default-Property %s mit denselben Indextypen (wie E2131).';
     En: '%s already has the default property %s with the same index types (like E2131).'),
    (De: 'default ist nur an Array-Properties erlaubt (wie E2132).';
     En: 'default is only allowed on array properties (like E2132).'),
    (De: '%s hat keine default-Property; %s[…] braucht eine (wie E2149).';
     En: '%s has no default property; %s[…] needs one (like E2149).'),
    (De: 'default-Property falsch deklariert oder fehlt'; En: 'default property declared incorrectly or missing'),
    (De: '%s hat keine Property %s; gemeint ist %s (wie E2147).';
     En: '%s has no property %s; %s is meant (like E2147).'),
    (De: '%s verwenden'; En: 'Use %s'),
    (De: '%s hat keine Property %s (wie E2147).'; En: '%s has no property %s (like E2147).'),
    (De: 'Die Property %s von %s ist hier nicht erreichbar (wie E2233).';
     En: 'The property %s of %s is not reachable here (like E2233).'),
    (De: 'Neu deklarierte Property fehlt im Vorfahren'; En: 'Newly declared property missing in the ancestor'),
    (De: 'read F%s ergänzen'; En: 'Add read F%s'),
    (De: 'Property %s hat kein read.'; En: 'Property %s has no read.'),
    (De: 'Property mit write, aber ohne read'; En: 'Property with write but without read'));

{$SCOPEDENUMS OFF}

/// <summary>Property mit default-Angabe in einem Typ, aktiv?</summary>
function IsDefaultProperty(const ASymbol: TIndexSymbol): Boolean;

/// <summary>Zwei default-Properties desselben Typs mit Typ und ohne Bedingung: vergleichbar?</summary>
function Comparable(const AEarlier, ASymbol: TIndexSymbol): Boolean;

/// <summary>Nennt die Signatur des Helpers AHelper einen Typ der Kette AChain?</summary>
function HelperNames(const AHelper: TIndexSymbol; const AChain: TArray<TSymbolLocation>): Boolean;

/// <summary>Nimmt die sichtbare Property AMember von ALocation in ANames auf (Vorschläge für E2147).</summary>
procedure AddVisibleProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol;
  var ANames: TArray<string>);

/// <summary>Ist AMember (gleichen Namens) eine Property, die der Nachfahre nicht sieht? Merkt den ersten solchen
/// Vorfahren in AHidden. False, wenn sie sichtbar ist oder keine sichere Aussage möglich ist.</summary>
function HiddenProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol; var AHidden: string): Boolean;

/// <summary>Änderung der Klammertiefe rückwärts gelesen: +1 bei "]" und ")", -1 bei "[" und "(".</summary>
function BackwardDepthStep(const AToken: TPascalToken): Integer;

/// <summary>Text ohne Leerzeichen (Typvergleich).</summary>
function WithoutSpaces(const AText: string): string;

implementation

uses
  System.StrUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.ClassActions.Contract,
  Atlas.Common.Findings.Contract;

/// <summary>Property mit default-Angabe in einem Typ, aktiv?</summary>
function IsDefaultProperty(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Kind = TIndexSymbolKind.Property_) and ASymbol.IsDefault and (ASymbol.Container <> '') and
    not ASymbol.Unavailable;
end;

/// <summary>Zwei default-Properties desselben Typs mit Typ und ohne Bedingung: vergleichbar?</summary>
function Comparable(const AEarlier, ASymbol: TIndexSymbol): Boolean;
begin
  Result := SameText(AEarlier.Container, ASymbol.Container) and (ASymbol.TypeName <> '') and
    (AEarlier.TypeName <> '') and (AEarlier.Condition = '') and (ASymbol.Condition = '');
end;

/// <summary>Nennt die Signatur des Helpers AHelper einen Typ der Kette AChain?</summary>
function HelperNames(const AHelper: TIndexSymbol; const AChain: TArray<TSymbolLocation>): Boolean;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in AChain do
  begin
    if ContainsText(' ' + AHelper.Signature + ' ', ' ' + mLocation.Symbol.Name + ' ') or
      ContainsText(AHelper.Signature, ' ' + mLocation.Symbol.Name + ')') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Sieht der Nachfahre den Member ASymbol des Vorfahren auf AType?</summary>
function Visible(const AType: TSymbolLocation; const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Visibility <> TIndexVisibility.StrictPrivate) and
    ((ASymbol.Visibility <> TIndexVisibility.Private) or (AType.FileName = ''));
end;

/// <summary>Nimmt die sichtbare Property AMember von ALocation in ANames auf (Vorschläge für E2147).</summary>
procedure AddVisibleProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol;
  var ANames: TArray<string>);
begin
  if (AMember.Kind = TIndexSymbolKind.Property_) and Visible(ALocation, AMember) and
    not MatchText(AMember.Name, ANames) then
  begin
    ANames := ANames + [AMember.Name];
  end;
end;

/// <summary>Ist AMember (gleichen Namens) eine Property, die der Nachfahre nicht sieht? Merkt den ersten solchen
/// Vorfahren in AHidden. False, wenn sie sichtbar ist oder keine sichere Aussage möglich ist.</summary>
function HiddenProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol; var AHidden: string): Boolean;
begin
  // Nur in einem inaktiven Zweig oder kein Property (Feld, Methode): keine sichere Aussage.
  Result := not AMember.Unavailable and (AMember.Kind = TIndexSymbolKind.Property_) and
    not Visible(ALocation, AMember);
  if Result and (AHidden = '') then
  begin
    AHidden := ALocation.Symbol.Name;
  end;
end;

/// <summary>Änderung der Klammertiefe rückwärts gelesen: +1 bei "]" und ")", -1 bei "[" und "(".</summary>
function BackwardDepthStep(const AToken: TPascalToken): Integer;
begin
  Result := 0;
  if AToken.IsSymbol(']') or AToken.IsSymbol(')') then
  begin
    Result := 1;
  end
  else if AToken.IsSymbol('[') or AToken.IsSymbol('(') then
  begin
    Result := -1;
  end;
end;

/// <summary>Text ohne Leerzeichen (Typvergleich).</summary>
function WithoutSpaces(const AText: string): string;
begin
  Result := StringReplace(AText, ' ', '', [rfReplaceAll]);
end;

end.
