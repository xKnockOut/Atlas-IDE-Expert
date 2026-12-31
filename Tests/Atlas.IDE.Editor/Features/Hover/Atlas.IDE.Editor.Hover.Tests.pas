unit Atlas.IDE.Editor.Hover.Tests;

// Tests für den Inhalt des Hover-Tooltips (Titel, Badge, Fundort, Kette) und seinen Verlauf (#588).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverTests = class
  public
    [Test]
    procedure ShortensLongChains;
    [Test]
    procedure BadgeTitleAndLocation;
    [Test]
    procedure ClassReferenceTitleIsOwnName;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverHistoryTests = class
  public
    [Test]
    procedure ClickPinsAndBackReturns;
    [Test]
    procedure SameTypeAddsNoStep;
    [Test]
    procedure KeepsTenStepsAndShortensPath;
    [Test]
    procedure JumpDropsLaterSteps;
    [Test]
    procedure NothingToShowKeepsState;
    [Test]
    procedure LateAnswerAfterBackIsDropped;
    [Test]
    procedure AnswerWithoutContentAddsNothing;
  end;

implementation

uses
  Atlas.IDE.Editor.Hover.Contract,
  System.SysUtils,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Internals.History;

function Ref(const AName: string; ALine: Integer): TAtlasHoverTypeRef;
begin
  Result := Default(TAtlasHoverTypeRef);
  Result.Name := AName;
  Result.FileName := 'C:\P\Typen.pas';
  Result.Line := ALine;
end;

function DataFor(const ARef: TAtlasHoverTypeRef): TAtlasHoverData;
begin
  Result := Default(TAtlasHoverData);
  Result.Declaration := ARef.Name + ' = class';
  Result.Location := ARef;
  Result.Location.Name := '';
end;

/// <summary>Klick wie im Tooltip: Inhalt sofort geholt (DataFor) und angehängt.</summary>
function Open(AHistory: TAtlasHoverHistory; const ARef: TAtlasHoverTypeRef): Boolean;
var
  mStamp: Integer;
begin
  case AHistory.BeginOpen(ARef) of
    TAtlasHoverOpenStep.Shown:
      Result := True;
    TAtlasHoverOpenStep.Fetch:
      begin
        mStamp := AHistory.Stamp;
        Result := AHistory.FinishOpen(ARef, DataFor(ARef), mStamp);
      end;
  else
    Result := False;
  end;
end;

{ TAtlasHoverTests }

procedure TAtlasHoverTests.ShortensLongChains;
var
  mData: TAtlasHoverData;
  mIndex: Integer;
  mChain: TArray<Integer>;
begin
  mData := Default(TAtlasHoverData);
  for mIndex := 0 to 4 do
  begin
    mData.Ancestors := mData.Ancestors + [Ref('T' + IntToStr(mIndex), mIndex)];
  end;
  Assert.AreEqual(5, Integer(Length(mData.VisibleChain)), 'fünf Glieder ganz');
  mData.Ancestors := mData.Ancestors + [Ref('T5', 5), Ref('TObject', 6)];
  mChain := mData.VisibleChain;
  // Die ersten vier, dann "…", dann das letzte.
  Assert.AreEqual(6, Integer(Length(mChain)));
  Assert.AreEqual(0, mChain[0]);
  Assert.AreEqual(3, mChain[3]);
  Assert.AreEqual(-1, mChain[4]);
  Assert.AreEqual(6, mChain[5]);
end;

procedure TAtlasHoverTests.BadgeTitleAndLocation;
var
  mData: TAtlasHoverData;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'TBFrame = class(TFrame)';
  mData.Kind := 'class';
  mData.Location := Ref('', 19);
  mData.Ancestors := [Ref('TBFrame', 19), Ref('TFrame', 500)];
  Assert.AreEqual('ty', mData.Badge);
  Assert.AreEqual('TBFrame', mData.Title);
  Assert.AreEqual('Typen.pas : 20', mData.LocationText);
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'procedure Lauf(A: Integer);';
  mData.Kind := 'routine';
  mData.UnitName := 'Haupt';
  Assert.AreEqual('fn', mData.Badge);
  Assert.AreEqual('Lauf', mData.Title);
  Assert.AreEqual('Haupt', mData.LocationText, 'ohne Fundort die Unit');
end;

procedure TAtlasHoverTests.ClassReferenceTitleIsOwnName;
var
  mData: TAtlasHoverData;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'TGalleryFrameClass = class of TBFrame;';
  mData.Kind := TAtlasHoverData.cKindClassRef;
  mData.ChainOf := 'TBFrame';
  mData.Ancestors := [Ref('TBFrame', 19), Ref('TObject', 10)];
  // Die Kette gehört zum Zieltyp, der Titel ist die Klassenreferenz selbst.
  Assert.AreEqual('TGalleryFrameClass', mData.Title);
end;

{ TAtlasHoverHistoryTests }

procedure TAtlasHoverHistoryTests.ClickPinsAndBackReturns;
var
  mHistory: TAtlasHoverHistory;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TGalleryFrameClass', 18)));
    Assert.IsFalse(mHistory.Pinned, 'Kurzform');
    Assert.IsTrue(Open(mHistory, Ref('TBFrame', 19)));
    Assert.IsTrue(mHistory.Pinned, 'erster Klick heftet an');
    Assert.AreEqual(2, Integer(mHistory.Count));
    Assert.AreEqual('TBFrame', mHistory.Current.Location.Name);
    Assert.IsTrue(Open(mHistory, Ref('TFrame', 500)));
    // Klick auf TFrame, dann Rücktaste: wieder TBFrame.
    Assert.IsTrue(mHistory.Back);
    Assert.AreEqual('TBFrame', mHistory.Current.Location.Name);
    Assert.IsTrue(mHistory.Back);
    Assert.IsFalse(mHistory.Back, 'am Anfang');
    Assert.IsTrue(mHistory.Pinned, 'bleibt angeheftet');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.SameTypeAddsNoStep;
var
  mHistory: TAtlasHoverHistory;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TBFrame', 19)));
    Assert.IsTrue(Open(mHistory, Ref('TBFrame', 19)));
    Assert.AreEqual(1, Integer(mHistory.Count), 'derselbe Typ: kein neuer Eintrag');
    Assert.IsTrue(mHistory.Pinned);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.KeepsTenStepsAndShortensPath;
var
  mHistory: TAtlasHoverHistory;
  mIndex: Integer;
  mPath: TArray<TAtlasHoverPathItem>;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TStart', 0)));
    // Elf Klicks: zehn Schritte bleiben, die ältesten fallen weg.
    for mIndex := 1 to 11 do
    begin
      Assert.IsTrue(Open(mHistory, Ref('T' + IntToStr(mIndex), mIndex)));
    end;
    Assert.AreEqual(TAtlasHoverHistory.cMaxSteps, mHistory.Count);
    Assert.AreEqual('T11', mHistory.Current.Location.Name);
    mPath := mHistory.Path;
    Assert.AreEqual('…', mPath[0].Caption, 'Pfad beginnt mit …');
    Assert.AreEqual(-1, mPath[0].Index);
    Assert.AreEqual(TAtlasHoverHistory.cMaxPathShown, Integer(Length(mPath)));
    Assert.AreEqual('T11', mPath[High(mPath)].Caption);
    Assert.AreEqual(mHistory.Count - 1, mPath[High(mPath)].Index);
    Assert.IsTrue(mHistory.JumpTo(0));
    Assert.AreEqual('T2', mHistory.Current.Location.Name, 'ältester Eintrag');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.JumpDropsLaterSteps;
var
  mHistory: TAtlasHoverHistory;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TA', 1)));
    Open(mHistory, Ref('TB', 2));
    Open(mHistory, Ref('TC', 3));
    Assert.AreEqual(3, Integer(Length(mHistory.Path)), 'ohne … bei wenigen Einträgen');
    Assert.IsTrue(mHistory.JumpTo(1));
    Assert.AreEqual(2, Integer(mHistory.Count));
    Assert.AreEqual('TB', mHistory.Current.Location.Name);
    Assert.IsFalse(mHistory.JumpTo(5));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.NothingToShowKeepsState;
var
  mHistory: TAtlasHoverHistory;
  mNoLocation: TAtlasHoverTypeRef;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TA', 1)));
    mNoLocation := Default(TAtlasHoverTypeRef);
    mNoLocation.Name := 'TUnbekannt';
    Assert.IsFalse(Open(mHistory, mNoLocation));
    Assert.AreEqual(1, Integer(mHistory.Count));
    Assert.IsFalse(mHistory.Pinned);
    mHistory.Clear;
    Assert.IsFalse(Open(mHistory, Ref('TB', 2)), 'ohne Start nichts');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.LateAnswerAfterBackIsDropped;
var
  mHistory: TAtlasHoverHistory;
  mStamp: Integer;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TA', 1)));
    Assert.IsTrue(Open(mHistory, Ref('TB', 2)));
    Assert.AreEqual<TAtlasHoverOpenStep>(TAtlasHoverOpenStep.Fetch, mHistory.BeginOpen(Ref('TC', 3)));
    Assert.IsTrue(mHistory.Pinned, 'angeheftet, solange die Antwort unterwegs ist');
    mStamp := mHistory.Stamp;
    // Während die Anfrage läuft, geht der Benutzer zurück: Die Antwort gehört zu einem anderen Stand.
    Assert.IsTrue(mHistory.Back);
    Assert.IsFalse(mHistory.FinishOpen(Ref('TC', 3), DataFor(Ref('TC', 3)), mStamp));
    Assert.AreEqual(1, Integer(mHistory.Count));
    Assert.AreEqual('TA = class', mHistory.Current.Declaration);
    // Ebenso nach einem neuen Tooltip.
    mStamp := mHistory.Stamp;
    mHistory.Start(DataFor(Ref('TX', 9)));
    Assert.IsFalse(mHistory.FinishOpen(Ref('TC', 3), DataFor(Ref('TC', 3)), mStamp));
    Assert.AreEqual(1, Integer(mHistory.Count));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasHoverHistoryTests.AnswerWithoutContentAddsNothing;
var
  mHistory: TAtlasHoverHistory;
  mStamp: Integer;
begin
  mHistory := TAtlasHoverHistory.Create;
  try
    mHistory.Start(DataFor(Ref('TA', 1)));
    Assert.AreEqual<TAtlasHoverOpenStep>(TAtlasHoverOpenStep.Fetch, mHistory.BeginOpen(Ref('TB', 2)));
    mStamp := mHistory.Stamp;
    Assert.IsFalse(mHistory.FinishOpen(Ref('TB', 2), Default(TAtlasHoverData), mStamp), 'Server liefert nichts');
    Assert.AreEqual(1, Integer(mHistory.Count));
    Assert.AreEqual(mStamp, mHistory.Stamp, 'nichts geändert');
  finally
    mHistory.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHoverTests);
  TDUnitX.RegisterTestFixture(TAtlasHoverHistoryTests);

end.
