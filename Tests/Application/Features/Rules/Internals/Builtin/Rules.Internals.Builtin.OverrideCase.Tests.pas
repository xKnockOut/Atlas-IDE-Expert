unit Rules.Internals.Builtin.OverrideCase.Tests;

// Tests der Regel override-case-mismatch (#1021) aus Rules.Internals.Builtin.Inheritance:
// Schreibweise überschriebener Methoden (H2365), geringere Sichtbarkeit
// (H2269), Schreibweise von Getter und Setter, inline-Methoden mit
// Zugriff auf weniger sichtbare Mitglieder (beide ohne Code, #1383), Korrekturen und
// Einstellungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOverrideCaseRulesTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure CaseOfLocalAncestor;
    [Test]
    procedure SilentOverrides;
    [Test]
    procedure LowerVisibility;
    [Test]
    procedure AccessorCase;
    [Test]
    procedure AccessorReferenceAndLowerCaseProperty;
    [Test]
    procedure InlineAccessesLowerVisibility;
    [Test]
    procedure InlineSilentCases;
    [Test]
    procedure Options;
    /// <summary>#4622: Die Semikolons zwischen den Indexparametern beenden die Property nicht.</summary>
    [Test]
    procedure AccessorOfPropertyWithSeveralIndexes;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.Inheritance,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Profiles,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract;

const
  /// <summary>Die Regel ist ohne Eintrag in atlas.json aus.</summary>
  cEnabled = '{"rules": {"override-case-mismatch": "hint"}}';

/// <summary>Unit mit TBasis (ABase) und TKunde = class(TBasis) (AOwn) im interface-Teil; ABodies danach.</summary>
function Kunden(const ABase, AOwn, ABodies: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'type'#10'  TBasis = class'#10 + ABase + '  end;'#10 +
    '  TKunde = class(TBasis)'#10 + AOwn + '  end;'#10'implementation'#10 + ABodies + 'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TOverrideCaseMismatchRule.Create, ASource, cEnabled, '');
end;

function Findings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TOverrideCaseMismatchRule.Create, ASource, AConfig, APath);
end;

function OnlyMessage(const ASource: string): string;
begin
  Result := TRuleAssert.OnlyMessage(Findings(ASource), ASource);
end;

procedure Silent(const ASource: string);
begin
  TRuleAssert.NoFindings(Findings(ASource), ASource);
end;

/// <summary>Wendet Edits an, die jeweils innerhalb einer Zeile liegen (Zeilen aus #10), von hinten nach vorn.</summary>
function ApplyFix(const AText: string; const AFix: TRuleFix): string;
var
  mLines: TArray<string>;
  mIndex, mLater: Integer;
  mEdit: TTextEdit;
  mEdits: TArray<TTextEdit>;
begin
  // Nach Position absteigend, damit frühere Edits die Spalten späterer nicht verschieben.
  mEdits := Copy(AFix.Edits);
  for mIndex := 0 to High(mEdits) do
  begin
    for mLater := mIndex + 1 to High(mEdits) do
    begin
      if (mEdits[mLater].Range.StartPos.Line > mEdits[mIndex].Range.StartPos.Line) or
        ((mEdits[mLater].Range.StartPos.Line = mEdits[mIndex].Range.StartPos.Line) and
        (mEdits[mLater].Range.StartPos.Character > mEdits[mIndex].Range.StartPos.Character)) then
      begin
        mEdit := mEdits[mIndex];
        mEdits[mIndex] := mEdits[mLater];
        mEdits[mLater] := mEdit;
      end;
    end;
  end;
  mLines := AText.Split([#10]);
  for mEdit in mEdits do
  begin
    mLines[mEdit.Range.StartPos.Line] := Copy(mLines[mEdit.Range.StartPos.Line], 1, mEdit.Range.StartPos.Character) +
      mEdit.NewText + Copy(mLines[mEdit.Range.StartPos.Line], mEdit.Range.EndPos.Character + 1, MaxInt);
  end;
  Result := string.Join(#10, mLines);
end;

{ TOverrideCaseRulesTests }

procedure TOverrideCaseRulesTests.IssueExample;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  public'#10 +
    '    destructor destroy; override;'#10'  end;'#10'implementation'#10'destructor TKunde.destroy;'#10'begin'#10 +
    '  inherited;'#10'end;'#10'end.';
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), TRuleAssert.Messages(mFound, ' | '));
  Assert.AreEqual('Schreibweise weicht von TObject.Destroy ab (wie H2365).', mFound[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  Assert.AreEqual(5, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(15, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Schreibweise vom Vorfahr übernehmen', mFound[0].Fixes[0].Title);
  mFixed := ApplyFix(mSource, mFound[0].Fixes[0]);
  Assert.AreEqual('unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  public'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'implementation'#10'destructor TKunde.Destroy;'#10'begin'#10 +
    '  inherited;'#10'end;'#10'end.', mFixed);
  Silent(mFixed);
end;

procedure TOverrideCaseRulesTests.CaseOfLocalAncestor;
begin
  Assert.AreEqual('Schreibweise weicht von TBasis.Zeichnen ab (wie H2365).',
    OnlyMessage(Kunden('    procedure Zeichnen(AFarbe: Integer); virtual;'#10,
    '    procedure zeichnen(AFarbe: Integer); override;'#10, '')));
end;

procedure TOverrideCaseRulesTests.SilentOverrides;
begin
  // Gleiche Schreibweise, Vorfahr unbekannt, keine override-Direktive, reintroduce.
  Silent(Kunden('    procedure Zeichnen; virtual;'#10'    procedure Laden; virtual;'#10,
    '    procedure Zeichnen; override;'#10'    procedure laden; reintroduce;'#10, ''));
  Silent('unit Kunden;'#10'interface'#10'type'#10'  TKunde = class(TFremd)'#10'    procedure zeichnen; override;'#10 +
    '  end;'#10'implementation'#10'end.');
  // Nur in einem inaktiven Zweig deklariert: keine Aussage.
  Silent(Kunden('  {$IFDEF ALT}'#10'    procedure Zeichnen; virtual;'#10'  {$ELSE}'#10 +
    '    procedure Zeichnen; dynamic;'#10'  {$ENDIF}'#10, '    procedure Zeichnen; override;'#10, ''));
end;

procedure TOverrideCaseRulesTests.LowerVisibility;
begin
  Assert.AreEqual('TKunde.Zeichnen ist protected und damit weniger sichtbar als TBasis.Zeichnen (public) ' +
    '(wie H2269).', OnlyMessage(Kunden('  public'#10'    procedure Zeichnen; virtual;'#10,
    '  protected'#10'    procedure Zeichnen; override;'#10, '')));
  Assert.AreEqual('TKunde.Destroy ist private und damit weniger sichtbar als TObject.Destroy (public) ' +
    '(wie H2269).', OnlyMessage('unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  private'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'implementation'#10'end.'));
  // Gleiche Stufe (protected und strict protected, public und published) und Klassen im implementation-Teil.
  Silent(Kunden('  protected'#10'    procedure Zeichnen; virtual;'#10'  public'#10'    procedure Laden; virtual;'#10,
    '  strict protected'#10'    procedure Zeichnen; override;'#10'  published'#10'    procedure Laden; override;'#10,
    ''));
  Silent('unit Kunden;'#10'interface'#10'implementation'#10'type'#10'  TKunde = class'#10'  private'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'end.');
end;

procedure TOverrideCaseRulesTests.AccessorCase;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Kunden('', '  private'#10'    function getName: string;'#10'    procedure SETNAME(const AWert: string);'#10 +
    '  public'#10'    property Name: string read getName write SETNAME;'#10,
    'function TKunde.getName: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'procedure TKunde.SETNAME(const AWert: string);'#10'begin'#10'end;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(2, Integer(Length(mFound)), TRuleAssert.Messages(mFound, ' | '));
  Assert.AreEqual('Die Zugriffsmethode TKunde.getName sollte TKunde.GetName geschrieben werden.',
    mFound[0].Message);
  Assert.AreEqual('Die Zugriffsmethode TKunde.SETNAME sollte TKunde.SetName geschrieben werden.',
    mFound[1].Message);
  Assert.AreEqual('In GetName umbenennen', mFound[0].Fixes[0].Title);
  mFixed := ApplyFix(mSource, mFound[0].Fixes[0]);
  Assert.AreEqual(Kunden('', '  private'#10'    function GetName: string;'#10 +
    '    procedure SETNAME(const AWert: string);'#10'  public'#10 +
    '    property Name: string read GetName write SETNAME;'#10,
    'function TKunde.GetName: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'procedure TKunde.SETNAME(const AWert: string);'#10'begin'#10'end;'#10), mFixed);
  // Felder, richtige Schreibweise und andere Namen bleiben still.
  Silent(Kunden('', '  private'#10'    fName: string;'#10'    function GetWert: Integer;'#10 +
    '    function LiesText: string;'#10'  public'#10'    property Name: string read fName;'#10 +
    '    property Wert: Integer read GetWert;'#10'    property Text: string read LiesText;'#10, ''));
end;

/// <summary>Verglichen wird die Deklaration des Getters, nicht die Schreibweise hinter read (FP mORMot2:
/// „GetPasswordPlain sollte GetPasswordPlain heißen“); eine Property mit kleinem Anfang (isVoid) erlaubt GetIsVoid und
/// schlägt bei getIsVoid die große Form vor.</summary>
procedure TOverrideCaseRulesTests.AccessorReferenceAndLowerCaseProperty;
begin
  Silent(Kunden('', '  private'#10'    function GetKennwort: string;'#10'  public'#10 +
    '    property Kennwort: string read GetKennWort;'#10,
    'function TKunde.GetKennwort: string;'#10'begin'#10'  Result := '''';'#10'end;'#10));
  Silent(Kunden('', '  private'#10'    function GetIstLeer: Boolean;'#10'  public'#10 +
    '    property istLeer: Boolean read GetIstLeer;'#10,
    'function TKunde.GetIstLeer: Boolean;'#10'begin'#10'  Result := False;'#10'end;'#10));
  Assert.AreEqual('Die Zugriffsmethode TKunde.getIstLeer sollte TKunde.GetIstLeer geschrieben werden.',
    OnlyMessage(Kunden('', '  private'#10'    function getIstLeer: Boolean;'#10'  public'#10 +
    '    property istLeer: Boolean read getIstLeer;'#10,
    'function TKunde.getIstLeer: Boolean;'#10'begin'#10'  Result := False;'#10'end;'#10)));
end;

procedure TOverrideCaseRulesTests.InlineAccessesLowerVisibility;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings('unit Zaehler;'#10'interface'#10'type'#10'  TZaehler = class'#10'  private'#10 +
    '    FAnzahl: Integer;'#10'    function Intern: Integer;'#10'  public'#10 +
    '    function Anzahl: Integer; inline;'#10'  end;'#10'implementation'#10 +
    'function TZaehler.Intern: Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10 +
    'function TZaehler.Anzahl: Integer;'#10'begin'#10'  Result := FAnzahl + Intern + Self.FAnzahl;'#10'end;'#10 +
    'end.');
  Assert.AreEqual(2, Integer(Length(mFound)), TRuleAssert.Messages(mFound, ' | '));
  Assert.AreEqual('Die inline-Methode TZaehler.Anzahl ist public, greift aber auf FAnzahl (private) zu.',
    mFound[0].Message);
  Assert.AreEqual(17, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(12, mFound[0].Range.StartPos.Character);
  Assert.AreEqual('Die inline-Methode TZaehler.Anzahl ist public, greift aber auf Intern (private) zu.',
    mFound[1].Message);
  // Auch in Records und für geerbte protected-Mitglieder.
  Assert.AreEqual('Die inline-Methode TPunkt.Summe ist public, greift aber auf FX (private) zu.',
    OnlyMessage('unit Punkte;'#10'interface'#10'type'#10 +
    '  TPunkt = record'#10'  private'#10'    FX: Integer;'#10'  public'#10'    function Summe: Integer; inline;'#10 +
    '  end;'#10'implementation'#10'function TPunkt.Summe: Integer;'#10'begin'#10'  Result := FX;'#10'end;'#10 +
    'end.'));
  Assert.AreEqual('Die inline-Methode TKunde.Lesen ist public, greift aber auf FWert (protected) zu.',
    OnlyMessage(Kunden('  protected'#10 +
    '    FWert: Integer;'#10, '  public'#10'    function Lesen: Integer; inline;'#10,
    'function TKunde.Lesen: Integer;'#10'begin'#10'  Result := FWert;'#10'end;'#10)));
end;

procedure TOverrideCaseRulesTests.InlineSilentCases;
begin
  // Gleiche Stufe, Parameter und lokale Variablen gleichen Namens, fremde Objekte, with, ohne inline.
  Silent('unit Zaehler;'#10'interface'#10'type'#10'  TZaehler = class'#10'  private'#10'    FAnzahl: Integer;'#10 +
    '    function Intern: Integer; inline;'#10'  public'#10'    Wert: Integer;'#10 +
    '    function Anzahl(FAnzahl: Integer): Integer; inline;'#10'    function Summe(AAnderer: TZaehler): Integer; ' +
    'inline;'#10'    function Mit: Integer; inline;'#10'    function Normal: Integer;'#10'    function Lokal: ' +
    'Integer; inline;'#10'  end;'#10'implementation'#10 +
    'function TZaehler.Intern: Integer;'#10'begin'#10'  Result := FAnzahl;'#10'end;'#10 +
    'function TZaehler.Anzahl(FAnzahl: Integer): Integer;'#10'begin'#10'  Result := FAnzahl + Wert;'#10'end;'#10 +
    'function TZaehler.Summe(AAnderer: TZaehler): Integer;'#10'begin'#10'  Result := AAnderer.FAnzahl;'#10'end;'#10 +
    'function TZaehler.Mit: Integer;'#10'begin'#10'  with Self do'#10'    Result := FAnzahl;'#10'end;'#10 +
    'function TZaehler.Normal: Integer;'#10'begin'#10'  Result := FAnzahl;'#10'end;'#10 +
    'function TZaehler.Lokal: Integer;'#10'var'#10'  Intern: Integer;'#10'begin'#10'  Intern := 1;'#10 +
    '  Result := Intern;'#10'end;'#10'end.');
end;

procedure TOverrideCaseRulesTests.Options;
var
  mSource: string;
begin
  mSource := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  public'#10 +
    '    destructor destroy; override;'#10'  end;'#10'implementation'#10'end.';
  // Standard aus (#1021).
  Assert.IsTrue(TRuleProfiles.IsExperimental((TOverrideCaseMismatchRule.Create as IRule).Descriptor.Id));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '', 'Source/Kunden.pas'))));
  Assert.AreEqual(1, Integer(Length(Findings(mSource, cEnabled, 'Source/Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource,
    '{"rules": {"override-case-mismatch": {"severity": "hint", "exclude": ["Source/*.pas"]}}}',
    'Source/Kunden.pas'))));
  Assert.AreEqual(1, Integer(Length(Findings(mSource,
    '{"rules": {"override-case-mismatch": {"severity": "hint", "exclude": ["Alt/*.pas"]}}}',
    'Source/Kunden.pas'))));
end;

procedure TOverrideCaseRulesTests.AccessorOfPropertyWithSeveralIndexes;
const
  cMembers = '  private'#10'    function %s(ASpalte: Integer; AZeile: Integer): string;'#10'  public'#10 +
    '    property Zelle[ASpalte: Integer; AZeile: Integer]: string read %0:s;'#10;
  cBody = 'function TKunde.%s(ASpalte: Integer; AZeile: Integer): string;'#10'begin'#10'  Result := '''';'#10'end;'#10;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Kunden('', Format(cMembers, ['getZelle']), Format(cBody, ['getZelle']));
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), TRuleAssert.Messages(mFound, ' | '));
  Assert.AreEqual('Die Zugriffsmethode TKunde.getZelle sollte TKunde.GetZelle geschrieben werden.',
    mFound[0].Message);
  Assert.AreEqual(Kunden('', Format(cMembers, ['GetZelle']), Format(cBody, ['GetZelle'])),
    ApplyFix(mSource, mFound[0].Fixes[0]));
end;

initialization
  TDUnitX.RegisterTestFixture(TOverrideCaseRulesTests);

end.
