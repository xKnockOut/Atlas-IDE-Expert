unit Atlas.IDE.Build.ProjectChanges.View.Tests;

// Fenster „Projektänderungen“ (#561), Kern: Antwort des Servers in die Änderungen, Argumente des Befehls, Text einer
// Projektdatei aus Bytes, Ebenen je Änderung und der neue Wert nach „Rückgängig“ (Eintrag entfernen oder wieder
// aufnehmen, alten Wert setzen).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectChangesViewTests = class
  public
    [Test]
    procedure ReadsChangesWithColumnsAndSites;
    [Test]
    procedure ReadsHiddenCount;
    [Test]
    procedure UnitChangeHasNoUndo;
    [Test]
    procedure NullAndBrokenAreNoSet;
    [Test]
    procedure ArgumentsCarryFileAndOldText;
    [Test]
    procedure TextOfBytesSkipsUtf8Bom;
    [Test]
    procedure TextOfBytesReadsPlainUtf8;
    [Test]
    procedure SitesAreListedOncePerLevel;
    [Test]
    procedure UnknownSiteBlocksUndo;
    [Test]
    procedure UndoAddedEntryRemovesIt;
    [Test]
    procedure UndoAddedEntryMissingFails;
    [Test]
    procedure UndoRemovedEntryRestoresItInFront;
    [Test]
    procedure UndoRemovedEntryOnEmptyLevelKeepsInheritance;
    [Test]
    procedure UndoRemovedEntryAlreadyThereChangesNothing;
    [Test]
    procedure UndoChangedValueSetsOldValue;
    [Test]
    procedure UndoSetValueClearsIt;
    [Test]
    procedure UndoOfOtherKindFails;
    /// <summary>Kern für die IDE-Seite: Lesen und Argumente über die Methodenreferenzen.</summary>
    [Test]
    procedure LogicReadsAndBuildsArguments;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectChanges.Contract,
  Atlas.IDE.Build.ProjectChanges.View;

const
  cAnswer =
    '{"changes":[' +
    '{"kind":"entryAdded","option":"DCC_UnitSearchPath","item":"..\\Common","oldValue":"","newValue":"",' +
    '"scope":"Debug, Win64","text":"Suchpfad `..\\Common` ergänzt (Debug, Win64)","list":true,"undo":true,' +
    '"columns":[{"config":"Debug","platform":"Win64","site":{"base":false,"config":"Debug","platform":"Win64"}}]},' +
    '{"kind":"entryRemoved","option":"DCC_Define","item":"TRACE","oldValue":"","newValue":"",' +
    '"scope":"Release, alle Plattformen","text":"Bedingtes Symbol `TRACE` entfernt (Release, alle Plattformen)",' +
    '"list":true,"undo":true,"columns":[' +
    '{"config":"Release","platform":"Win32","site":{"base":false,"config":"Release","platform":""}},' +
    '{"config":"Release","platform":"Win64","site":{"base":false,"config":"Release","platform":""}}]},' +
    '{"kind":"unitAdded","option":"","item":"Foo.pas","oldValue":"","newValue":"","scope":"",' +
    '"text":"Unit `Foo.pas` ins Projekt aufgenommen","list":false,"undo":false,"columns":[]}],' +
    '"hidden":3,"hiddenText":"3 Änderungen ohne Wirkung ausgeblendet"}';

function Sample: TAtlasProjectChangeSet;
begin
  Assert.IsTrue(TAtlasProjectChangesReader.FromText(cAnswer, Result), 'Antwort lesbar');
end;

function Change(AKind: TAtlasProjectChangeKind; const AOption, AItem, AOld: string): TAtlasProjectChange;
begin
  Result := Default(TAtlasProjectChange);
  Result.Kind := AKind;
  Result.Option := AOption;
  Result.Item := AItem;
  Result.OldValue := AOld;
  Result.CanUndo := True;
end;

function Column(AIsBase: Boolean; const AConfig, APlatform: string; AKnown: Boolean = True):
  TAtlasProjectChangeColumn;
begin
  Result := Default(TAtlasProjectChangeColumn);
  Result.Site.Known := AKnown;
  Result.Site.IsBase := AIsBase;
  Result.Site.Config := AConfig;
  Result.Site.Platform := APlatform;
end;

{ TAtlasProjectChangesViewTests }

procedure TAtlasProjectChangesViewTests.ReadsChangesWithColumnsAndSites;
var
  mSet: TAtlasProjectChangeSet;
begin
  mSet := Sample;
  Assert.AreEqual(3, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TAtlasProjectChangeKind.EntryAdded), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('DCC_UnitSearchPath', mSet.Changes[0].Option);
  Assert.AreEqual('..\Common', mSet.Changes[0].Item);
  Assert.AreEqual('Suchpfad `..\Common` ergänzt (Debug, Win64)', mSet.Changes[0].Text);
  Assert.IsTrue(mSet.Changes[0].CanUndo);
  Assert.AreEqual(1, Integer(Length(mSet.Changes[0].Columns)));
  Assert.AreEqual('Win64', mSet.Changes[0].Columns[0].Platform);
  Assert.IsTrue(mSet.Changes[0].Columns[0].Site.Known);
  Assert.AreEqual('Debug', mSet.Changes[0].Columns[0].Site.Config);
  Assert.AreEqual('Win64', mSet.Changes[0].Columns[0].Site.Platform);
  Assert.AreEqual(Ord(TAtlasProjectChangeKind.EntryRemoved), Ord(mSet.Changes[1].Kind));
  Assert.AreEqual(2, Integer(Length(mSet.Changes[1].Columns)));
end;

procedure TAtlasProjectChangesViewTests.ReadsHiddenCount;
var
  mSet: TAtlasProjectChangeSet;
begin
  mSet := Sample;
  Assert.AreEqual(3, mSet.Hidden);
  Assert.AreEqual('3 Änderungen ohne Wirkung ausgeblendet', mSet.HiddenText);
end;

procedure TAtlasProjectChangesViewTests.UnitChangeHasNoUndo;
var
  mSet: TAtlasProjectChangeSet;
begin
  mSet := Sample;
  Assert.AreEqual(Ord(TAtlasProjectChangeKind.Other), Ord(mSet.Changes[2].Kind));
  Assert.IsFalse(mSet.Changes[2].CanUndo);
  Assert.IsFalse(mSet.Changes[2].HasKnownSites);
end;

procedure TAtlasProjectChangesViewTests.NullAndBrokenAreNoSet;
var
  mSet: TAtlasProjectChangeSet;
begin
  Assert.IsFalse(TAtlasProjectChangesReader.FromText('', mSet));
  Assert.IsFalse(TAtlasProjectChangesReader.FromText('[1,2]', mSet));
  Assert.IsFalse(TAtlasProjectChangesReader.FromText('{"changes":3}', mSet));
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
end;

procedure TAtlasProjectChangesViewTests.ArgumentsCarryFileAndOldText;
var
  mArguments: string;
begin
  mArguments := TAtlasProjectChangesReader.Arguments('C:\P\App.dproj', '<Project/>');
  Assert.Contains(mArguments, '"file":"C:\\P\\App.dproj"');
  Assert.Contains(mArguments, '"oldText":"<Project/>"');
  Assert.IsTrue(mArguments.StartsWith('['));
end;

procedure TAtlasProjectChangesViewTests.TextOfBytesSkipsUtf8Bom;
var
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('<Project>ä</Project>');
  Assert.AreEqual('<Project>ä</Project>', TAtlasProjectChangesReader.TextOfBytes(mBytes));
end;

procedure TAtlasProjectChangesViewTests.TextOfBytesReadsPlainUtf8;
begin
  Assert.AreEqual('<Project>ö</Project>', TAtlasProjectChangesReader.TextOfBytes(
    TEncoding.UTF8.GetBytes('<Project>ö</Project>')));
end;

procedure TAtlasProjectChangesViewTests.SitesAreListedOncePerLevel;
var
  mSet: TAtlasProjectChangeSet;
begin
  mSet := Sample;
  // Beide Spalten der Release-Änderung setzen die Liste auf der Ebene der Konfiguration: eine Ebene.
  Assert.AreEqual(1, Integer(Length(mSet.Changes[1].Sites)));
  Assert.AreEqual('Release', mSet.Changes[1].Sites[0].Config);
  Assert.AreEqual('', mSet.Changes[1].Sites[0].Platform);
  Assert.IsTrue(mSet.Changes[1].HasKnownSites);
end;

procedure TAtlasProjectChangesViewTests.UnknownSiteBlocksUndo;
var
  mChange: TAtlasProjectChange;
begin
  mChange := Change(TAtlasProjectChangeKind.ValueSet, 'DCC_Optimize', '', '');
  mChange.Columns := [Column(False, 'Debug', '', False)];
  Assert.IsFalse(mChange.HasKnownSites);
  Assert.AreEqual(0, Integer(Length(mChange.Sites)));
end;

procedure TAtlasProjectChangesViewTests.UndoAddedEntryRemovesIt;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.EntryAdded, 'DCC_UnitSearchPath',
    '..\Common', ''), 'Source;..\Common;$(DCC_UnitSearchPath)', mNew));
  Assert.AreEqual('Source;$(DCC_UnitSearchPath)', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoAddedEntryMissingFails;
var
  mNew: string;
begin
  Assert.IsFalse(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.EntryAdded, 'DCC_Define', 'TRACE',
    ''), 'DEBUG;$(DCC_Define)', mNew));
end;

procedure TAtlasProjectChangesViewTests.UndoRemovedEntryRestoresItInFront;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.EntryRemoved, 'DCC_Define', 'TRACE',
    ''), 'RELEASE;$(DCC_Define)', mNew));
  Assert.AreEqual('TRACE;RELEASE;$(DCC_Define)', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoRemovedEntryOnEmptyLevelKeepsInheritance;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.EntryRemoved, 'DCC_Define', 'TRACE',
    ''), '', mNew));
  Assert.AreEqual('TRACE;$(DCC_Define)', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoRemovedEntryAlreadyThereChangesNothing;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.EntryRemoved, 'DCC_Define', 'trace',
    ''), 'RELEASE;TRACE', mNew));
  Assert.AreEqual('RELEASE;TRACE', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoChangedValueSetsOldValue;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.ValueChanged, 'DCC_ExeOutput', '',
    '.\bin'), '.\out', mNew));
  Assert.AreEqual('.\bin', mNew);
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.ValueRemoved, 'DCC_ExeOutput', '',
    '.\bin'), '', mNew));
  Assert.AreEqual('.\bin', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoSetValueClearsIt;
var
  mNew: string;
begin
  Assert.IsTrue(TAtlasProjectChangeUndo.NewValue(Change(TAtlasProjectChangeKind.ValueSet, 'DCC_RangeChecking', '',
    ''), 'true', mNew));
  Assert.AreEqual('', mNew);
end;

procedure TAtlasProjectChangesViewTests.UndoOfOtherKindFails;
var
  mChange: TAtlasProjectChange;
  mNew: string;
begin
  mChange := Change(TAtlasProjectChangeKind.Other, '', 'Foo.pas', '');
  Assert.IsFalse(TAtlasProjectChangeUndo.NewValue(mChange, '', mNew));
  mChange := Change(TAtlasProjectChangeKind.ValueChanged, 'DCC_Optimize', '', 'false');
  mChange.CanUndo := False;
  Assert.IsFalse(TAtlasProjectChangeUndo.NewValue(mChange, 'true', mNew));
end;

procedure TAtlasProjectChangesViewTests.LogicReadsAndBuildsArguments;
var
  mLogic: TAtlasProjectChangesLogic;
  mSet: TAtlasProjectChangeSet;
begin
  mLogic := TAtlasProjectChangesReader.Logic;
  Assert.IsTrue(mLogic.Read(cAnswer, mSet));
  Assert.AreEqual(3, Integer(Length(mSet.Changes)));
  Assert.Contains(mLogic.Arguments('C:\P\App.dproj', 'x'), 'C:\\P\\App.dproj');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectChangesViewTests);

end.
