unit Lsp.Internals.VersionTree.Tests;

// Vergleichsbaum einer Unit als JSON für den Atlas-Vergleich (#2055).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspVersionTreeTests = class
  public
    /// <summary>Eine umgezogene und geänderte Methode: Zustand, Richtung, Orte und Zeilen ab 1.</summary>
    [Test]
    procedure EntriesNameStateAndLines;
    /// <summary>Leere Angaben fehlen in der Antwort.</summary>
    [Test]
    procedure EmptyValuesAreLeftOut;
    [Test]
    procedure BrokenSideAndLine;
    /// <summary>Ein umbenanntes Feld nennt, wie oft der neue Name den alten ersetzt (#4305).</summary>
    [Test]
    procedure RenamedFieldCountsPlaces;
    /// <summary>Eine neue Unit hat keinen alten Stand: Alles darin ist neu, eine Klasse steht als Ganzes da; bei
    /// einer entfernten umgekehrt.</summary>
    [Test]
    procedure MissingSideIsAllAddedOrRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Lsp.Internals.VersionTree;

/// <summary>Unit mit der Klasse TFoo und den Mitgliedern AMembers.</summary>
function UnitOf(const AMembers: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10 + AMembers
    + #10'  end;'#10'implementation'#10'end.'#10;
end;

/// <summary>Antwort zum Vergleich der Mitglieder AOld mit ANew als Text.</summary>
function Answer(const AOld, ANew: string): string;
begin
  Result := TJsonBuild.TextAndFree(TLspVersionTree.Compare(UnitOf(AOld), UnitOf(ANew)));
end;

{ TLspVersionTreeTests }

procedure TLspVersionTreeTests.EntriesNameStateAndLines;
var
  mAnswer: string;
begin
  mAnswer := Answer('    FA: Integer;'#10'    FB: Integer;'#10'    FC: Integer;',
    '    FB: Integer;'#10'    FC: Integer;'#10'  public'#10'    FA: string;');
  Assert.Contains(mAnswer, '{"parsed":true,"entries":[{"state":"same","kind":"type","owner":"TFoo","place":"interface",'
    + '"old":[4,4],"new":[4,4]}');
  Assert.Contains(mAnswer, '{"state":"changed","move":"down","kind":"field","owner":"TFoo","name":"FA",'
    + '"place":"public","old":[5,5],"new":[8,8]}');
end;

procedure TLspVersionTreeTests.EmptyValuesAreLeftOut;
var
  mAnswer: string;
begin
  mAnswer := Answer('    FA: Integer;', '    FA: Integer;'#10'    FB: Integer;');
  Assert.Contains(mAnswer, '{"state":"added","kind":"field","owner":"TFoo","name":"FB","new":[6,6]}');
  Assert.DoesNotContain(mAnswer, 'oldName');
  Assert.DoesNotContain(mAnswer, 'move');
end;

procedure TLspVersionTreeTests.RenamedFieldCountsPlaces;
const
  cUnit = 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'    FOld: Integer;'#10'    procedure Run;'#10 +
    '  end;'#10'implementation'#10'procedure TFoo.Run;'#10'begin'#10'  FOld := FOld + 1;'#10'end;'#10'end.'#10;
var
  mAnswer: string;
begin
  mAnswer := TJsonBuild.TextAndFree(TLspVersionTree.Compare(cUnit, cUnit.Replace('FOld', 'FNew')));
  Assert.Contains(mAnswer, '"name":"FNew","oldName":"FOld"');
  Assert.Contains(mAnswer, '"places":3');
  Assert.DoesNotContain(Answer('    FA: Integer;', '    FA: string;'), 'places');
end;

procedure TLspVersionTreeTests.BrokenSideAndLine;
begin
  Assert.AreEqual('{"parsed":false,"side":"new","line":5}', Answer('    FA: Integer;', '    FA Integer;'));
  Assert.AreEqual('{"parsed":false,"side":"old","line":5}', Answer('    FA Integer;', '    FA: Integer;'));
end;

procedure TLspVersionTreeTests.MissingSideIsAllAddedOrRemoved;
var
  mAnswer: string;
begin
  mAnswer := TJsonBuild.TextAndFree(TLspVersionTree.Compare('', UnitOf('    FA: Integer;')));
  Assert.Contains(mAnswer, '{"state":"added","kind":"type","owner":"TFoo","place":"interface","new":[4,6]}');
  Assert.DoesNotContain(mAnswer, '"state":"same"');
  mAnswer := TJsonBuild.TextAndFree(TLspVersionTree.Compare(UnitOf('    FA: Integer;'), ''));
  Assert.Contains(mAnswer, '{"state":"removed","kind":"type","owner":"TFoo","place":"interface","old":[4,6]}');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspVersionTreeTests);

end.
