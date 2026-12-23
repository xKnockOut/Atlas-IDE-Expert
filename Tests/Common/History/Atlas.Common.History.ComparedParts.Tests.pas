unit Atlas.Common.History.ComparedParts.Tests;

// Ein Stand für den Vergleich nach Klassen und Methoden: gelesen aus allen oder den aktiven Zweigen, Zeile des
// Fehlers, Namen, die ein Teil deklariert.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.StructuredParts;

type
  [TestFixture]
  TComparedPartsTests = class
  private
    FStand: TComparedStand;
    /// <summary>Liest ALines als Zeilen einer Unit.</summary>
    procedure Read(const ALines: array of string; AActive: Boolean = False);
    /// <summary>Namen, die der Teil AName deklariert, mit Leerzeichen getrennt; mit AShared nur die, die auch andere
    /// verwenden.</summary>
    function NamesBy(const AName: string; AShared: Boolean): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Werte einer Aufzählung gelten überall, Parameter und lokale Variablen nur in der Routine.</summary>
    [Test]
    procedure DeclaredNames;
    /// <summary>Mitglieder sind eigene Teile: Der Typ deklariert sie nicht mit.</summary>
    [Test]
    procedure TypeDeclaresOnlyItself;
    /// <summary>Ein leerer Text ist ein Stand ohne Teile, ein fehlerhafter nennt seine Zeile.</summary>
    [Test]
    procedure TextsWithoutParts;
    /// <summary>Aus allen Zweigen gelesen ist die geteilte uses-Klausel ein Fehler, aus den aktiven nicht.</summary>
    [Test]
    procedure ActiveBranches;
  end;

implementation

uses
  System.SysUtils;

{ TComparedPartsTests }

procedure TComparedPartsTests.TearDown;
begin
  FreeAndNil(FStand);
end;

procedure TComparedPartsTests.Read(const ALines: array of string; AActive: Boolean);
begin
  FreeAndNil(FStand);
  FStand := TComparedStand.Create(string.Join(#10, ALines), AActive);
end;

function TComparedPartsTests.NamesBy(const AName: string; AShared: Boolean): string;
var
  mPart: TStructuredPart;
begin
  Result := 'fehlt';
  for mPart in FStand.Parts do
  begin
    if mPart.FullName = AName then
    begin
      Result := string.Join(' ', FStand.DeclaredBy(mPart).Own);
      if AShared then
      begin
        Result := string.Join(' ', FStand.DeclaredBy(mPart).Shared);
      end;
    end;
  end;
end;

procedure TComparedPartsTests.DeclaredNames;
begin
  Read(['unit A;', 'interface', 'type', '  TArt = (Bar, Karte);', 'procedure Run(AWert: Integer);', 'implementation',
    'procedure Run(AWert: Integer);', 'var', '  mSumme: Integer;', 'begin', '  for var mIndex := 0 to AWert do',
    '    mSumme := mIndex;', 'end;', 'end.']);
  Assert.AreEqual('tart bar karte', NamesBy('TArt', True));
  Assert.IsTrue(NamesBy('Run(Integer)', False).EndsWith('awert msumme mindex'), NamesBy('Run(Integer)', False));
  Assert.AreEqual('run', NamesBy('Run(Integer)', True).Replace(' run', ''));
end;

procedure TComparedPartsTests.TypeDeclaresOnlyItself;
begin
  Read(['unit A;', 'interface', 'type', '  TKasse<T> = class', '    FA, FB: Integer;',
    '    procedure Run(AWert: Integer);', '  end;', 'implementation', 'end.']);
  Assert.AreEqual('tkasse t', NamesBy('TKasse<T>', True));
  Assert.AreEqual('fa fb', NamesBy('TKasse<T>.FA, FB', True));
  Assert.AreEqual('run', NamesBy('TKasse<T>.Run(Integer)', True));
end;

procedure TComparedPartsTests.TextsWithoutParts;
begin
  Read(['']);
  Assert.IsTrue(FStand.Parsed);
  Assert.AreEqual(0, Integer(Length(FStand.Parts)));
  Read(['unit A;', 'interface', 'implementation', 'procedure Run(;', 'end.']);
  Assert.IsFalse(FStand.Parsed);
  Assert.AreEqual(3, FStand.FailedLine);
  Assert.AreEqual(0, Integer(Length(FStand.Parts)));
end;

procedure TComparedPartsTests.ActiveBranches;
const
  cUses = 'uses A, {$IFDEF NIE} B; {$ELSE} C; {$ENDIF}';
begin
  Read(['unit A;', 'interface', cUses, 'implementation', 'end.']);
  Assert.IsFalse(FStand.Parsed, 'alle Zweige');
  Read(['unit A;', 'interface', cUses, 'implementation', 'end.'], True);
  Assert.IsTrue(FStand.Parsed, 'aktive Zweige');
end;

initialization
  TDUnitX.RegisterTestFixture(TComparedPartsTests);

end.
