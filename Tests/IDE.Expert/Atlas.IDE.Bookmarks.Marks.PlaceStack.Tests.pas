unit Atlas.IDE.Bookmarks.Marks.PlaceStack.Tests;

// Tests des Ortsstapels (#2563): Merken, Zurück, Höchstzahl, dieselbe Zeile oben, Sprung aus der Mitte und
// Wiederfinden der Zeile nach Bearbeitungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasPlaceStackTests = class
  public
    /// <summary>Mehrfaches Merken bildet einen Stapel; Zurück nimmt die oberste.</summary>
    [Test]
    procedure PushAndPopAreLastInFirstOut;
    /// <summary>Über der Höchstzahl fällt die älteste weg.</summary>
    [Test]
    procedure PushDropsOldestAboveMax;
    /// <summary>Dieselbe Zeile wie oben ersetzt den Eintrag (neue Spalte), statt ihn zu verdoppeln.</summary>
    [Test]
    procedure PushSameLineReplacesTop;
    /// <summary>Ein Eintrag aus der Mitte nimmt alles darüber mit.</summary>
    [Test]
    procedure TakeAtRemovesEverythingAbove;
    [Test]
    procedure PopOnEmptyStackFails;
    /// <summary>Zeilen oberhalb eingefügt bzw. gelöscht: Die Stelle wandert mit.</summary>
    [Test]
    procedure RelocateFollowsEditsAbove;
    /// <summary>Nicht zuzuordnen: gemerkte Zeile, auf den Text begrenzt.</summary>
    [Test]
    procedure RelocateKeepsLineWhenOrphaned;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.PlaceStack;

function Code(const ALines: array of string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ALines) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + #13#10;
    end;
    Result := Result + ALines[mIndex];
  end;
end;

function Unit1: string;
begin
  Result := Code(['unit A;', '', 'implementation', '', 'procedure Laden;', 'begin', '  Lesen;', '  Pruefen;', 'end;',
    '', 'end.']);
end;

function At(const AFileName: string; ALine: Integer): TAtlasPlace;
begin
  Result := TAtlasPlaceStack.Capture(AFileName, Unit1, ALine, 2, 'Laden');
end;

{ TAtlasPlaceStackTests }

procedure TAtlasPlaceStackTests.PushAndPopAreLastInFirstOut;
var
  mStack: TArray<TAtlasPlace>;
  mPlace: TAtlasPlace;
begin
  mStack := nil;
  TAtlasPlaceStack.Push(mStack, At('A.pas', 6));
  TAtlasPlaceStack.Push(mStack, At('B.pas', 7));
  Assert.AreEqual(2, Integer(Length(mStack)));
  Assert.IsTrue(TAtlasPlaceStack.Pop(mStack, mPlace));
  Assert.AreEqual('B.pas', mPlace.FileName);
  Assert.AreEqual(7, mPlace.Line);
  Assert.AreEqual(2, mPlace.Column);
  Assert.AreEqual('Laden', mPlace.Caption);
  Assert.IsTrue(TAtlasPlaceStack.Pop(mStack, mPlace));
  Assert.AreEqual('A.pas', mPlace.FileName);
  Assert.AreEqual(0, Integer(Length(mStack)));
end;

procedure TAtlasPlaceStackTests.PushDropsOldestAboveMax;
var
  mStack: TArray<TAtlasPlace>;
  mIndex: Integer;
begin
  mStack := nil;
  for mIndex := 0 to TAtlasPlaceStack.cMaxPlaces do
  begin
    TAtlasPlaceStack.Push(mStack, At('F' + IntToStr(mIndex) + '.pas', 1));
  end;
  Assert.AreEqual(TAtlasPlaceStack.cMaxPlaces, Integer(Length(mStack)));
  Assert.AreEqual('F1.pas', mStack[0].FileName, 'die älteste fiel weg');
  Assert.AreEqual('F' + IntToStr(TAtlasPlaceStack.cMaxPlaces) + '.pas', mStack[High(mStack)].FileName);
end;

procedure TAtlasPlaceStackTests.PushSameLineReplacesTop;
var
  mStack: TArray<TAtlasPlace>;
  mPlace: TAtlasPlace;
begin
  mStack := nil;
  TAtlasPlaceStack.Push(mStack, At('A.pas', 6));
  mPlace := At('a.PAS', 6);
  mPlace.Column := 9;
  TAtlasPlaceStack.Push(mStack, mPlace);
  Assert.AreEqual(1, Integer(Length(mStack)));
  Assert.AreEqual(9, mStack[0].Column);
end;

procedure TAtlasPlaceStackTests.TakeAtRemovesEverythingAbove;
var
  mStack: TArray<TAtlasPlace>;
  mPlace: TAtlasPlace;
begin
  mStack := nil;
  TAtlasPlaceStack.Push(mStack, At('A.pas', 1));
  TAtlasPlaceStack.Push(mStack, At('B.pas', 2));
  TAtlasPlaceStack.Push(mStack, At('C.pas', 3));
  Assert.IsTrue(TAtlasPlaceStack.TakeAt(mStack, 1, mPlace));
  Assert.AreEqual('B.pas', mPlace.FileName);
  Assert.AreEqual(1, Integer(Length(mStack)));
  Assert.AreEqual('A.pas', mStack[0].FileName);
  Assert.IsFalse(TAtlasPlaceStack.TakeAt(mStack, 1, mPlace));
  Assert.IsFalse(TAtlasPlaceStack.TakeAt(mStack, -1, mPlace));
end;

procedure TAtlasPlaceStackTests.PopOnEmptyStackFails;
var
  mStack: TArray<TAtlasPlace>;
  mPlace: TAtlasPlace;
begin
  mStack := nil;
  Assert.IsFalse(TAtlasPlaceStack.Pop(mStack, mPlace));
  Assert.AreEqual('', mPlace.FileName);
end;

procedure TAtlasPlaceStackTests.RelocateFollowsEditsAbove;
var
  mPlace: TAtlasPlace;
begin
  mPlace := At('A.pas', 7);
  Assert.AreEqual(7, TAtlasPlaceStack.Relocate(mPlace, Unit1));
  Assert.AreEqual(9, TAtlasPlaceStack.Relocate(mPlace, Code(['unit A;', '', 'uses B;', '', 'implementation', '',
    'procedure Laden;', 'begin', '  Lesen;', '  Pruefen;', 'end;', '', 'end.'])), 'zwei Zeilen eingefügt');
  Assert.AreEqual(6, TAtlasPlaceStack.Relocate(mPlace, Code(['unit A;', 'implementation', '', 'procedure Laden;',
    'begin', '  Lesen;', '  Pruefen;', 'end;', '', 'end.'])), 'eine Zeile gelöscht');
end;

procedure TAtlasPlaceStackTests.RelocateKeepsLineWhenOrphaned;
var
  mPlace: TAtlasPlace;
begin
  mPlace := At('A.pas', 7);
  Assert.AreEqual(1, TAtlasPlaceStack.Relocate(mPlace, Code(['ganz', 'anders'])), 'auf den Text begrenzt');
  Assert.AreEqual(7, TAtlasPlaceStack.Relocate(mPlace, Code(['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j'])));
end;

end.
