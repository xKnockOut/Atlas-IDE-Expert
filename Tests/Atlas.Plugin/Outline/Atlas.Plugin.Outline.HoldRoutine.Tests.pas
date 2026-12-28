unit Atlas.Plugin.Outline.HoldRoutine.Tests;

// Die getippte Routine aus der Gliederung (#2573): Rumpf der innersten Routine, umgerechnet vom Text, den der Server
// zuletzt ausgewertet hat, auf den aktuellen; außerhalb von Routinen und ohne Gliederung unbekannt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHoldRoutineTests = class
  public
    [Test]
    procedure TheBodyOfTheInnermostRoutine;
    [Test]
    procedure LocalRoutineBeatsItsOwner;
    [Test]
    procedure OutsideOfRoutinesIsUnknown;
    [Test]
    procedure NoOutlineIsUnknown;
    [Test]
    procedure TypingInsideStretchesTheEnd;
    [Test]
    procedure LinesInsertedAboveMoveTheRange;
    [Test]
    procedure LinesRemovedInsideShrinkTheRange;
    [Test]
    procedure TypedLineBeyondTheOutlineStillBelongs;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Outline.HoldRoutine,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit uLokal;'#13#10 +                    // 0
    'interface'#13#10 +                       // 1
    'type'#13#10 +                            // 2
    '  TFoo = class'#13#10 +                  // 3
    '    procedure Bar;'#13#10 +              // 4
    '  end;'#13#10 +                          // 5
    'implementation'#13#10 +                  // 6
    'procedure TFoo.Bar;'#13#10 +             // 7
    '  procedure Aussen;'#13#10 +             // 8
    '    function Innen: Integer;'#13#10 +    // 9
    '    begin'#13#10 +                       // 10
    '      Result := 1;'#13#10 +              // 11
    '    end;'#13#10 +                        // 12
    '  begin'#13#10 +                         // 13
    '    Innen;'#13#10 +                      // 14
    '  end;'#13#10 +                          // 15
    'begin'#13#10 +                           // 16
    '  Aussen;'#13#10 +                       // 17
    'end;'#13#10 +                            // 18
    'procedure Frei;'#13#10 +                 // 19
    'begin'#13#10 +                           // 20
    '  Bar;'#13#10 +                          // 21
    'end;'#13#10 +                            // 22
    'end.';                                   // 23

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(cCode);
end;

function Locate(const ACurrent: string; ALine: Integer): TAtlasLineRange;
begin
  Result := TAtlasHoldRoutine.Locate(Nodes, cCode, ACurrent, ALine);
end;

function Describe(const ARange: TAtlasLineRange): string;
begin
  Result := '?';
  if ARange.Known then
  begin
    Result := IntToStr(ARange.First) + '-' + IntToStr(ARange.Last);
  end;
end;

{ TAtlasHoldRoutineTests }

procedure TAtlasHoldRoutineTests.TheBodyOfTheInnermostRoutine;
begin
  Assert.AreEqual('7-18', Describe(Locate(cCode, 17)), 'Bar: Kopfzeile bis end;');
  Assert.AreEqual('19-22', Describe(Locate(cCode, 21)), 'Frei');
end;

procedure TAtlasHoldRoutineTests.LocalRoutineBeatsItsOwner;
begin
  Assert.AreEqual('9-12', Describe(Locate(cCode, 11)), 'Innen im Rumpf von Aussen');
  Assert.AreEqual('8-15', Describe(Locate(cCode, 14)), 'Aussen');
end;

procedure TAtlasHoldRoutineTests.OutsideOfRoutinesIsUnknown;
begin
  Assert.AreEqual('?', Describe(Locate(cCode, 2)), 'Typdeklaration');
  Assert.AreEqual('?', Describe(Locate(cCode, 0)), 'Unit-Kopf');
end;

procedure TAtlasHoldRoutineTests.NoOutlineIsUnknown;
begin
  Assert.AreEqual('?', Describe(TAtlasHoldRoutine.Locate(nil, cCode, cCode, 17)));
end;

procedure TAtlasHoldRoutineTests.TypingInsideStretchesTheEnd;
var
  mCurrent: string;
begin
  // Zwei Zeilen nach Zeile 16 eingefügt (im Rumpf von Bar).
  mCurrent := cCode.Replace('begin'#13#10'  Aussen;',
    'begin'#13#10'  var X: Integer;'#13#10'  X := 1;'#13#10'  Aussen;');
  Assert.AreEqual('7-20', Describe(Locate(mCurrent, 17)), 'Bar ist zwei Zeilen länger');
  Assert.AreEqual('21-24', Describe(Locate(mCurrent, 23)), 'Frei rutscht um zwei');
end;

procedure TAtlasHoldRoutineTests.LinesInsertedAboveMoveTheRange;
var
  mCurrent: string;
begin
  mCurrent := 'uses A;'#13#10'uses B;'#13#10'uses C;'#13#10 + cCode;
  Assert.AreEqual('10-21', Describe(Locate(mCurrent, 20)), 'drei Zeilen oben: alles um drei weiter');
end;

procedure TAtlasHoldRoutineTests.LinesRemovedInsideShrinkTheRange;
var
  mCurrent: string;
begin
  mCurrent := cCode.Replace('      Result := 1;'#13#10, '');
  Assert.AreEqual('7-17', Describe(Locate(mCurrent, 16)), 'eine Zeile weniger');
end;

procedure TAtlasHoldRoutineTests.TypedLineBeyondTheOutlineStillBelongs;
var
  mCurrent: string;
begin
  // Hinter dem letzten Rumpf kommt eine Zeile dazu, die die Gliederung nicht kennt: unbekannt, nicht falsch.
  mCurrent := cCode.Replace('end.', 'var mCount: Integer;'#13#10'end.');
  Assert.AreEqual('?', Describe(Locate(mCurrent, 23)));
  // In einer Routine bleibt die getippte Zeile im Bereich, auch wenn der Snapshot kürzer ist.
  mCurrent := cCode.Replace('  Bar;'#13#10, '  Bar;'#13#10'  Bar;'#13#10'  Bar;'#13#10);
  Assert.AreEqual('19-24', Describe(Locate(mCurrent, 23)));
end;

end.
