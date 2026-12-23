unit Atlas.Common.History.ComparedParts.Tests;

// Teile eines Stands für „Atlas (Struktur)“ (#3954): Bereich samt Attribut und Kommentar am Zeilenende, Schlüssel,
// Text hinter dem Namen, deklarierte Namen, Rest außerhalb der Teile, Programme.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.ComparedParts;

type
  [TestFixture]
  TComparedPartsTests = class
  private
    FStand: TComparedStand;
    /// <summary>Zerlegt ALines als Zeilen einer Unit.</summary>
    procedure Read(const ALines: array of string);
    /// <summary>Teil mit dem Namen AName; der letzte, wenn es mehrere gibt.</summary>
    function PartNamed(const AName: string): TComparedPart;
    /// <summary>Namen AName.Own bzw. mit AShared AName.Shared, mit Leerzeichen getrennt.</summary>
    function NamesBy(const AName: string; AShared: Boolean): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Attribut und Kommentar am Zeilenende gehören zum Teil, die Klassenmarke nicht.</summary>
    [Test]
    procedure RangeOfPart;
    /// <summary>Überladungen, Vorwärtsdeklaration und finalization haben eigene Schlüssel.</summary>
    [Test]
    procedure KeysAreUnique;
    /// <summary>Dieselbe Methode in zwei Klassen ist hinter dem Namen gleich, auch wenn sie wie die Klasse heißt.
    /// </summary>
    [Test]
    procedure TextAfterName;
    /// <summary>Mitglieder eines Typs gelten überall, Parameter und lokale Variablen nur im Teil.</summary>
    [Test]
    procedure DeclaredNames;
    /// <summary>uses, Direktiven und lose Kommentare stehen im Rest, Klassenmarken und Satzzeichen nicht.</summary>
    [Test]
    procedure OtherText;
    /// <summary>Ein Programm ist keine Unit, ein fehlerhafter Text auch nicht zerlegbar, ein leerer hat keine Teile.
    /// </summary>
    [Test]
    procedure TextsWithoutParts;
  end;

implementation

uses
  System.SysUtils;

{ TComparedPartsTests }

procedure TComparedPartsTests.TearDown;
begin
  FreeAndNil(FStand);
end;

procedure TComparedPartsTests.Read(const ALines: array of string);
begin
  FreeAndNil(FStand);
  FStand := TComparedStand.Create(string.Join(#10, ALines));
end;

function TComparedPartsTests.PartNamed(const AName: string): TComparedPart;
var
  mPart: TComparedPart;
begin
  Result := Default(TComparedPart);
  for mPart in FStand.Parts do
  begin
    if mPart.Side.Name = AName then
    begin
      Result := mPart;
    end;
  end;
  Assert.AreEqual(AName, Result.Side.Name, 'Teil fehlt');
end;

function TComparedPartsTests.NamesBy(const AName: string; AShared: Boolean): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(FStand.Parts) do
  begin
    if FStand.Parts[mIndex].Side.Name = AName then
    begin
      if AShared then
      begin
        Result := string.Join(' ', FStand.DeclaredBy(mIndex).Shared);
      end
      else
      begin
        Result := string.Join(' ', FStand.DeclaredBy(mIndex).Own);
      end;
    end;
  end;
end;

procedure TComparedPartsTests.RangeOfPart;
var
  mPart: TComparedPart;
begin
  Read(['unit A;', 'interface', 'type', '  // Kasse', '  [Stored(True)]', '  TKasse = class', '    procedure Run;',
    '  end; // Ende', 'const', '  cMax = 3; // Stück', 'implementation', '{ TKasse }', '', '// Lauf',
    'procedure TKasse.Run;', 'begin', 'end;', 'end.']);
  mPart := PartNamed('TKasse');
  Assert.AreEqual(3, mPart.Side.StartLine);
  Assert.AreEqual(7, mPart.Side.EndLine);
  Assert.IsTrue(mPart.Side.Text.StartsWith('// Kasse'#10'  [Stored(True)]'), mPart.Side.Text);
  Assert.IsTrue(mPart.Side.Text.EndsWith('// Ende'), mPart.Side.Text);
  Assert.AreEqual('cMax = 3; // Stück', PartNamed('cMax').Side.Text);
  mPart := PartNamed('TKasse.Run');
  Assert.AreEqual(13, mPart.Side.StartLine);
  Assert.IsTrue(mPart.Side.Text.StartsWith('// Lauf'), mPart.Side.Text);
end;

procedure TComparedPartsTests.KeysAreUnique;
var
  mPart: TComparedPart;
  mSeen: TArray<string>;
  mKey: string;
begin
  Read(['unit A;', 'interface', 'type', '  TKasse = class;', '  TKasse = class', '  end;',
    'procedure Run(A: Integer); overload;', 'procedure Run(A: string); overload;', 'implementation',
    'procedure Run(A: Integer);', 'begin', 'end;', 'procedure Run(A: string);', 'begin', 'end;',
    'initialization', '  Run(1);', 'finalization', '  Run(2);', 'end.']);
  Assert.AreEqual(8, Integer(Length(FStand.Parts)));
  mSeen := nil;
  for mPart in FStand.Parts do
  begin
    for mKey in mSeen do
    begin
      Assert.AreNotEqual(mKey, mPart.Key);
    end;
    SetLength(mSeen, Length(mSeen) + 1);
    mSeen[High(mSeen)] := mPart.Key;
  end;
  Assert.AreEqual<TStructuredRole>(TStructuredRole.ForwardType, PartNamed('TKasse.forward').Role);
  Assert.AreEqual<TStructuredRole>(TStructuredRole.Declaration, PartNamed('TKasse').Role);
  Assert.IsTrue(PartNamed('initialization').Side.Text.Contains('Run(1)'));
  Assert.IsTrue(PartNamed('finalization').Side.Text.Contains('Run(2)'));
end;

procedure TComparedPartsTests.TextAfterName;
begin
  Read(['unit A;', 'interface', 'type', '  TLesen = class', '    procedure Lesen(A: Integer);', '  end;',
    '  TBon<T> = class', '    procedure Lesen(A: Integer);', '  end;', 'implementation', '// Lesen in TLesen',
    'procedure TLesen.Lesen(A: Integer);', 'begin', 'end;', 'procedure TBon<T>.Lesen(A: Integer);', 'begin', 'end;',
    'end.']);
  Assert.AreEqual('(A: Integer);'#10'begin'#10'end;', PartNamed('TLesen.Lesen').Side.AfterName);
  Assert.AreEqual('(A: Integer);'#10'begin'#10'end;', PartNamed('TBon.Lesen').Side.AfterName);
end;

procedure TComparedPartsTests.DeclaredNames;
begin
  Read(['unit A;', 'interface', 'type', '  TKasse<T> = class', '  private', '    FA, FB: Integer;', '  public',
    '    procedure Run(AWert: Integer);', '    property Wert: Integer read FA;', '  end;', '  TArt = (Bar, Karte);',
    'implementation', 'procedure TKasse<T>.Run(AWert: Integer);', 'var', '  mSumme: Integer;', 'begin',
    '  for var mIndex := 0 to AWert do', '    mSumme := mIndex;', 'end;', 'end.']);
  Assert.AreEqual('tkasse t fa fb run wert', NamesBy('TKasse', True));
  Assert.AreEqual('tkasse t fa fb run awert wert', NamesBy('TKasse', False));
  Assert.AreEqual('tart bar karte', NamesBy('TArt', True));
  Assert.AreEqual('run', NamesBy('TKasse.Run', True).Replace('run run', 'run'));
  Assert.IsTrue(NamesBy('TKasse.Run', False).EndsWith('awert msumme mindex'), NamesBy('TKasse.Run', False));
end;

procedure TComparedPartsTests.OtherText;
begin
  Read(['unit A;', 'interface', 'uses', '  System.SysUtils, B;', '{$R A.res}', 'const', '  cMax = 3;',
    'implementation', '', '// lose', '', '', '', '{ TKasse }', '', 'procedure TKasse.Run;', 'begin', 'end;', 'end.']);
  Assert.AreEqual('A'#10'System'#10'SysUtils'#10'B'#10'{$R A.res}'#10'// lose', FStand.OtherText);
end;

procedure TComparedPartsTests.TextsWithoutParts;
begin
  Read(['program A;', 'begin', 'end.']);
  Assert.IsFalse(FStand.Parsed);
  Assert.IsTrue(FStand.NoUnit);
  Read(['unit A;', 'interface', 'implementation', 'procedure Run(;', 'end.']);
  Assert.IsFalse(FStand.Parsed);
  Assert.IsFalse(FStand.NoUnit, 'ein Fehler, kein Programm');
  Read(['']);
  Assert.IsTrue(FStand.Parsed);
  Assert.IsTrue(FStand.IsBlank);
  Assert.AreEqual(0, Integer(Length(FStand.Parts)));
end;

initialization
  TDUnitX.RegisterTestFixture(TComparedPartsTests);

end.
