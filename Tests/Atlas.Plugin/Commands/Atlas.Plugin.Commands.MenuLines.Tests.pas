unit Atlas.Plugin.Commands.MenuLines.Tests;

// Tests der Hilfen für Menüs: Zahl am Namen, Trennlinien nur zwischen sichtbaren Einträgen (#2102).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasMenuLinesTests = class
  public
    [Test]
    procedure CountedCaption;
    /// <summary>Keine Linie am Anfang, am Ende oder doppelt; Befehle behalten ihre Sichtbarkeit.</summary>
    [Test]
    procedure SeparatorsOnlyBetweenVisibleEntries;
    /// <summary>Nur der Eintrag mit einem sichtbaren Befehl darunter zählt; oberste Ebene und leere Liste nicht.
    /// </summary>
    [Test]
    procedure GroupNeedsAShownChild;
  end;

implementation

uses
  Atlas.Plugin.Commands.MenuLines;

/// <summary>Sichtbarkeit als Text: x = sichtbar, - = aus.</summary>
function Shape(const AVisible: TArray<Boolean>): string;
var
  mVisible: Boolean;
begin
  Result := '';
  for mVisible in AVisible do
  begin
    Result := Result + 'x';
    if not mVisible then
    begin
      Result[Length(Result)] := '-';
    end;
  end;
end;

{ TAtlasMenuLinesTests }

procedure TAtlasMenuLinesTests.CountedCaption;
begin
  Assert.AreEqual('Befunde (3)', TAtlasMenuLines.CountedCaption('Befunde', 3));
  Assert.AreEqual('Findings', TAtlasMenuLines.CountedCaption('Findings', 0));
end;

procedure TAtlasMenuLinesTests.SeparatorsOnlyBetweenVisibleEntries;
var
  mIsLine, mVisible: TArray<Boolean>;
begin
  // Linie, Befehl, Linie, Linie, ausgeblendeter Befehl, Befehl, Linie
  mIsLine := TArray<Boolean>.Create(True, False, True, True, False, False, True);
  mVisible := TArray<Boolean>.Create(True, True, True, True, False, True, True);
  Assert.AreEqual('-x-x-x-', Shape(TAtlasMenuLines.Separators(mIsLine, mVisible)));
  // Alles zwischen zwei Linien ausgeblendet: nur die zweite Linie bleibt.
  mIsLine := TArray<Boolean>.Create(False, True, False, True, False);
  mVisible := TArray<Boolean>.Create(True, True, False, True, True);
  Assert.AreEqual('x--xx', Shape(TAtlasMenuLines.Separators(mIsLine, mVisible)));
  Assert.AreEqual('', Shape(TAtlasMenuLines.Separators(nil, nil)));
end;

procedure TAtlasMenuLinesTests.GroupNeedsAShownChild;
var
  mUsed: TArray<Boolean>;
begin
  // 0 Gruppe mit sichtbarem Befehl, 3 Gruppe mit verstecktem, 5 Befehl ohne Gruppe.
  mUsed := TAtlasMenuLines.HasShownChild(TArray<Integer>.Create(-1, 0, 0, -1, 3, -1),
    TArray<Boolean>.Create(False, False, True, False, False, True));
  Assert.AreEqual(6, Integer(Length(mUsed)));
  Assert.IsTrue(mUsed[0]);
  Assert.IsFalse(mUsed[3]);
  Assert.IsFalse(mUsed[5]);
  Assert.AreEqual(0, Integer(Length(TAtlasMenuLines.HasShownChild(nil, nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMenuLinesTests);

end.
