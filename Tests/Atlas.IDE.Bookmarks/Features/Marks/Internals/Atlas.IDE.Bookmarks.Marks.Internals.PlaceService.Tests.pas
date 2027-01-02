unit Atlas.IDE.Bookmarks.Marks.Internals.PlaceService.Tests;

// Ortsstapel (#2563), Ablauf: Stelle merken, zurückspringen, Liste und Feld im Statusfeld. IDE und Dienste von Base
// kommen aus dem Prüfstand (Atlas.Tests.MarksBench).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.MarksBench,
  Atlas.IDE.Bookmarks.Marks.Internals.PlaceService;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasPlaceServiceTests = class
  private
    FBench: TTestMarksBench;
    /// <summary>Geprüfter Dienst.</summary>
    FPlaces: TAtlasIdePlaceStack;
    /// <summary>Hält FPlaces am Leben.</summary>
    FKeep: IInterface;
    /// <summary>Startet mit der Taste „Strg+Alt+Pos1“.</summary>
    procedure Start;
    /// <summary>Merkt die Stelle ALine/AColumn von AFileName.</summary>
    procedure Push(const AFileName: string; ALine, AColumn: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Das Statusfeld zählt die Stellen und nennt die Taste zum Zurückspringen.</summary>
    [Test]
    procedure PushCountsInStatusField;
    /// <summary>Zurück geht zur obersten Stelle, auch wenn sich ihre Zeile verschoben hat.</summary>
    [Test]
    procedure PopJumpsToTopAndFollowsText;
    /// <summary>Eine gelöschte Datei fällt mit Meldung weg; der Sprung geht zur Stelle darunter.</summary>
    [Test]
    procedure PopSkipsMissingFile;
    /// <summary>Eine leere, aber vorhandene Datei ist ein gültiges Ziel an der gemerkten Zeile.</summary>
    [Test]
    procedure PopOpensEmptyFileOnDisk;
    [Test]
    procedure EmptyStackSaysSo;
    /// <summary>Oberste zuerst, mit Methode bzw. Dateiname; die Wahl nimmt alles darüber vom Stapel.</summary>
    [Test]
    procedure ListShowsTopFirstAndTakesChoice;
    [Test]
    procedure ClickOnStatusFieldShowsList;
    [Test]
    procedure PushWithoutEditorSaysSo;
    [Test]
    procedure ReleaseClearsStatusField;
    /// <summary>Vor dem Start und nach dem Abmelden tut kein Befehl etwas.</summary>
    [Test]
    procedure NothingHappensWhenNotRunning;
    /// <summary>Ohne Statusfeld und ohne Tastenbelegung läuft der Stapel trotzdem.</summary>
    [Test]
    procedure WorksWithoutStatusField;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.IOUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

const
  cCheckLine = 8;
  cSaveLine = 9;
  cKey = 'Strg+Alt+Pos1';

{ TAtlasPlaceServiceTests }

procedure TAtlasPlaceServiceTests.Setup;
begin
  FBench := TTestMarksBench.Create;
  FPlaces := TAtlasIdePlaceStack.Create;
  FKeep := FPlaces;
end;

procedure TAtlasPlaceServiceTests.TearDown;
begin
  if FPlaces <> nil then
  begin
    FPlaces.Release;
  end;
  FPlaces := nil;
  FKeep := nil;
  FreeAndNil(FBench);
end;

procedure TAtlasPlaceServiceTests.Start;
begin
  FPlaces.Start(FBench.Base, FBench.Ide,
    function: string
    begin
      Result := cKey;
    end);
end;

procedure TAtlasPlaceServiceTests.Push(const AFileName: string; ALine, AColumn: Integer);
begin
  FBench.Fake.Active(AFileName, ALine);
  FBench.Fake.Column := AColumn;
  FPlaces.Push;
end;

procedure TAtlasPlaceServiceTests.PushCountsInStatusField;
begin
  Start;
  Push(FBench.UnitFile, cCheckLine, 2);
  Push(FBench.UnitFile, cSaveLine, 2);
  Push(FBench.UnitFile, cSaveLine, 5);
  Assert.AreEqual(2, FPlaces.Count, 'dieselbe Zeile zählt einmal');
  Assert.AreEqual(TAtlasIdePlaceStack.cStatusId, FBench.Item.Id);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackStatus, [2]), FBench.Item.Text);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackHint, [cKey]), FBench.Item.Hint);
end;

procedure TAtlasPlaceServiceTests.PopJumpsToTopAndFollowsText;
begin
  Start;
  Push(FBench.UnitFile, 0, 3);
  Push(FBench.UnitFile, cCheckLine, 2);
  FBench.Put(FBench.UnitFile, '// neu'#13#10 + TTestMarksBench.Code);
  FPlaces.Pop;
  Assert.AreEqual('Kunde.pas:9:2;', FBench.Opened);
  Assert.AreEqual(1, FPlaces.Count);
  FPlaces.Pop;
  Assert.AreEqual('Kunde.pas:9:2;Kunde.pas:1:3;', FBench.Opened);
  Assert.AreEqual('', FBench.Item.Text, 'leerer Stapel: Feld weg');
end;

procedure TAtlasPlaceServiceTests.PopSkipsMissingFile;
var
  mGone: string;
begin
  mGone := FBench.FileOf('Weg.pas');
  Start;
  Push(FBench.UnitFile, cCheckLine, 0);
  FBench.Put(mGone, 'unit Weg;');
  Push(mGone, 0, 0);
  FBench.Put(mGone, '');
  FPlaces.Pop;
  Assert.AreEqual('Kunde.pas:8:0;', FBench.Opened);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackMissing, ['Weg.pas']) + sLineBreak,
    FBench.Messages);
  Assert.AreEqual(0, FPlaces.Count);
end;

procedure TAtlasPlaceServiceTests.PopOpensEmptyFileOnDisk;
var
  mEmpty: string;
begin
  mEmpty := FBench.FileOf('Leer.pas');
  TFile.WriteAllText(mEmpty, '');
  Start;
  Push(mEmpty, 0, 0);
  FPlaces.Pop;
  Assert.AreEqual('Leer.pas:0:0;', FBench.Opened);
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasPlaceServiceTests.EmptyStackSaysSo;
begin
  Start;
  FPlaces.Pop;
  FPlaces.ShowList;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty) + sLineBreak +
    TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty) + sLineBreak, FBench.Messages);
  Assert.AreEqual(0, Integer(Length(FBench.Fake.Picks)));
end;

procedure TAtlasPlaceServiceTests.ListShowsTopFirstAndTakesChoice;
begin
  Start;
  Push(FBench.UnitFile, 0, 0);
  Push(FBench.UnitFile, cCheckLine, 4);
  Push(FBench.UnitFile, cSaveLine, 0);
  FPlaces.ShowList;
  Assert.AreEqual(3, Integer(Length(FBench.Fake.Picks)));
  Assert.AreEqual('3 · Laden', FBench.Fake.Picks[0].Caption);
  Assert.AreEqual('Kunde.pas:10', FBench.Fake.Picks[0].Path);
  Assert.AreEqual('1 · Kunde.pas', FBench.Fake.Picks[2].Caption, 'außerhalb einer Methode der Dateiname');
  FBench.Fake.Choose(1);
  Assert.AreEqual('Kunde.pas:8:4;', FBench.Opened);
  Assert.AreEqual(1, FPlaces.Count, 'die Stelle und alles darüber ist genommen');
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackStatus, [1]), FBench.Item.Text);
  FBench.Fake.Choose(0);
  Assert.AreEqual('Kunde.pas:8:4;', FBench.Opened, 'ein veralteter Eintrag springt nicht');
end;

procedure TAtlasPlaceServiceTests.ClickOnStatusFieldShowsList;
begin
  Start;
  Push(FBench.UnitFile, cCheckLine, 0);
  FBench.Item.OnClick(Point(0, 0));
  Assert.AreEqual(1, Integer(Length(FBench.Fake.Picks)));
  Assert.AreEqual('1 · Laden', FBench.Fake.Picks[0].Caption);
end;

procedure TAtlasPlaceServiceTests.PushWithoutEditorSaysSo;
begin
  Start;
  Push('', 0, 0);
  Assert.AreEqual(0, FPlaces.Count);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackNoEditor) + sLineBreak, FBench.Messages);
end;

procedure TAtlasPlaceServiceTests.ReleaseClearsStatusField;
begin
  Start;
  Push(FBench.UnitFile, cCheckLine, 0);
  Assert.AreNotEqual('', FBench.Item.Text);
  FPlaces.Release;
  Assert.AreEqual(TAtlasIdePlaceStack.cStatusId, FBench.Item.Id);
  Assert.AreEqual('', FBench.Item.Text);
  Assert.IsFalse(FPlaces.Running);
  Assert.AreEqual(0, FPlaces.Count);
end;

procedure TAtlasPlaceServiceTests.NothingHappensWhenNotRunning;
begin
  Assert.IsFalse(FPlaces.Running);
  Push(FBench.UnitFile, cCheckLine, 0);
  FPlaces.Pop;
  FPlaces.ShowList;
  Start;
  Assert.IsTrue(FPlaces.Running);
  Push(FBench.UnitFile, cCheckLine, 0);
  FPlaces.Release;
  Push(FBench.UnitFile, cCheckLine, 0);
  FPlaces.Pop;
  FPlaces.ShowList;
  Assert.AreEqual(0, FPlaces.Count);
  Assert.AreEqual('', FBench.Messages);
  Assert.AreEqual('', FBench.Opened);
end;

procedure TAtlasPlaceServiceTests.WorksWithoutStatusField;
var
  mBase: TAtlasMarksBase;
begin
  mBase := FBench.Base;
  mBase.StatusItem := nil;
  FPlaces.Start(mBase, FBench.Ide, nil);
  Push(FBench.UnitFile, cCheckLine, 1);
  FPlaces.Pop;
  Assert.AreEqual('Kunde.pas:8:1;', FBench.Opened);
  FPlaces.Start(FBench.Base, FBench.Ide, nil);
  Push(FBench.UnitFile, cCheckLine, 1);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackHint, ['']), FBench.Item.Hint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPlaceServiceTests);

end.
