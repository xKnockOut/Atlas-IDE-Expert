unit Atlas.Common.Pascal.RoutineFlow.Tests;

// Tests für TRoutineFlow (#3248): Verlauf der Routine bis zum Cursor.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineFlowTests = class
  public
    /// <summary>Anlegen, Zuweisen, Freigeben (Free, FreeAndNil, := nil) und Verwenden in Textreihenfolge.</summary>
    [Test]
    procedure ClassifiesEvents;
    /// <summary>Zuweisung in einem then-Zweig, einer Schleife oder einem except, die vor dem Cursor enden, gilt
    /// nicht sicher; im Zweig mit dem Cursor schon.</summary>
    [Test]
    procedure BranchesBeforeCursorAreNotDefinite;
    /// <summary>Anonyme Methode: nur ihr eigener Rumpf; ohne den Cursor gehört sie nicht zum Verlauf.</summary>
    [Test]
    procedure AnonymousMethodsSeparate;
    /// <summary>"Self.FList := " zählt als FList, "Obj.FList := " nicht.</summary>
    [Test]
    procedure SelfMembersOnly;
    /// <summary>if X = nil then X := | und if not Assigned(X) then begin X := |.</summary>
    [Test]
    procedure RecognizesNilGuards;
    /// <summary>Konstruktoren einer Klasse und Art der Routine am Cursor.</summary>
    [Test]
    procedure FindsConstructorsAndRoutineWord;
    [Test]
    procedure FreeAndNilOfMembers;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.RoutineFlow;

const
  cHead = 'unit U;'#13#10'interface'#13#10'implementation'#13#10;

/// <summary>Offset hinter dem ersten Vorkommen von AMarker in AText.</summary>
function OffsetAfter(const AText, AMarker: string): Integer;
begin
  Result := Pos(AMarker, AText) - 1 + Length(AMarker);
end;

/// <summary>Position zu AOffset (Zeilen mit #13#10).</summary>
function PositionOf(const AText: string; AOffset: Integer): TTextPosition;
var
  mLine, mStart, mIndex: Integer;
begin
  mLine := 0;
  mStart := 0;
  for mIndex := 1 to AOffset do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(mLine);
      mStart := mIndex;
    end;
  end;
  Result := TTextPosition.Create(mLine, AOffset - mStart);
end;

/// <summary>Ereignisse als Text "Name:Art[!]" ("!" = sicher), durch Leerzeichen getrennt.</summary>
function EventText(const AText, AMarker: string): string;
const
  cKinds: array[TFlowKind] of string = ('use', 'assign', 'create', 'release');
var
  mTree: TSyntaxTree;
  mOffset: Integer;
  mEvent: TFlowEvent;
begin
  Result := '';
  mTree := TPascalParser.Parse(AText);
  try
    mOffset := OffsetAfter(AText, AMarker);
    for mEvent in TRoutineFlow.Events(mTree, TRoutineFlow.BodyAt(mTree, mOffset), mOffset) do
    begin
      Result := Result + ' ' + mEvent.Name + ':' + cKinds[mEvent.Kind];
      if mEvent.Definite then
      begin
        Result := Result + '!';
      end;
    end;
  finally
    mTree.Free;
  end;
  Result := Trim(Result);
end;

procedure TRoutineFlowTests.ClassifiesEvents;
const
  cText = cHead + 'procedure P;'#13#10'var'#13#10'  A, B: TObject;'#13#10'begin'#13#10 +
    '  A := TStringList.Create;'#13#10'  B := A;'#13#10'  A.Free;'#13#10'  FreeAndNil(B);'#13#10 +
    '  A := nil;'#13#10'  B := TList<Integer>.Create(10);'#13#10'  B.Add(A);'#13#10'  B := ;'#13#10'end;'#13#10'end.';
begin
  Assert.AreEqual('A:create! B:assign! A:use! A:release! B:release! A:release! B:create! B:use! A:use!',
    EventText(cText, 'B.Add(A);'));
end;

procedure TRoutineFlowTests.BranchesBeforeCursorAreNotDefinite;
const
  cText = cHead + 'procedure P(C: Boolean);'#13#10'var'#13#10'  A: TObject;'#13#10'begin'#13#10 +
    '  if C then'#13#10'    A := TObject.Create;'#13#10'  while C do'#13#10'    A.Free;'#13#10 +
    '  try'#13#10'  except'#13#10'    A := nil;'#13#10'  end;'#13#10 +
    '  if C then'#13#10'  begin'#13#10'    A := TObject.Create;'#13#10'    A := ;'#13#10'  end;'#13#10'end;'#13#10 +
    'end.';
begin
  // Die Bedingungen C gelten immer; das letzte Anlegen steht im Zweig des Cursors.
  Assert.AreEqual('C:use! A:create C:use! A:release A:release C:use! A:create! A:assign!',
    EventText(cText, 'A := TObject.Create;'#13#10'    A := '));
end;

procedure TRoutineFlowTests.AnonymousMethodsSeparate;
const
  cText = cHead + 'procedure P;'#13#10'var'#13#10'  A: TObject;'#13#10'begin'#13#10 +
    '  A := TObject.Create;'#13#10'  Run(procedure begin A.Free; end);'#13#10 +
    '  Run(procedure begin A := TObject.Create; A := ; end);'#13#10'end;'#13#10'end.';
begin
  Assert.AreEqual('A:create!', EventText(cText, 'Run(procedure begin A.Free; end);'#13#10'  Run'));
  // Das Ziel der Zuweisung am Cursor zählt als Zuweisung mit; der Aufrufer überspringt es.
  Assert.AreEqual('A:create! A:assign!', EventText(cText, 'A := TObject.Create; A := '));
end;

procedure TRoutineFlowTests.SelfMembersOnly;
const
  cText = cHead + 'procedure TK.P;'#13#10'begin'#13#10 +
    '  Self.FList := TList.Create;'#13#10'  Obj.FList := nil;'#13#10'  FList := ;'#13#10'end;'#13#10'end.';
begin
  Assert.AreEqual('FList:create! Obj:use! FList:assign!', EventText(cText, 'Obj.FList := nil;'#13#10'  FList := '));
end;

procedure TRoutineFlowTests.RecognizesNilGuards;

  function Guarded(const AText, AMarker: string): string;
  var
    mTree: TSyntaxTree;
    mName: string;
    mOffset: Integer;
  begin
    Result := '';
    mTree := TPascalParser.Parse(AText);
    try
      if TRoutineFlow.NilGuardAt(mTree, PositionOf(AText, OffsetAfter(AText, AMarker)), mName, mOffset) then
      begin
        Result := mName + '@' + IntToStr(Ord(Copy(AText, mOffset + 1, Length(mName)) = mName));
      end;
    finally
      mTree.Free;
    end;
  end;

const
  cBody = cHead + 'procedure TK.P;'#13#10'begin'#13#10'  %s'#13#10'end;'#13#10'end.';
begin
  Assert.AreEqual('FList@1', Guarded(Format(cBody, ['if FList = nil then FList := TL']), 'FList := TL'));
  Assert.AreEqual('FList@1', Guarded(Format(cBody, ['if not Assigned(FList) then begin FList := ']),
    'begin FList := '));
  Assert.AreEqual('FList@1', Guarded(Format(cBody, ['if (nil = Self.FList) then Self.FList := ']),
    'then Self.FList := '));
  Assert.AreEqual('', Guarded(Format(cBody, ['if FList <> nil then FList := ']), 'then FList := '));
  Assert.AreEqual('', Guarded(Format(cBody, ['if Other = nil then FList := ']), 'then FList := '));
  Assert.AreEqual('', Guarded(Format(cBody, ['FList := ']), 'FList := '));
end;

procedure TRoutineFlowTests.FindsConstructorsAndRoutineWord;
const
  cText = cHead + 'constructor TK.Create;'#13#10'begin'#13#10'  FList := TList.Create;'#13#10'end;'#13#10 +
    'class constructor TK.CreateClass;'#13#10'begin'#13#10'end;'#13#10 +
    'constructor TOther.Create;'#13#10'begin'#13#10'end;'#13#10 +
    'destructor TK.Destroy;'#13#10'begin'#13#10'  FList.Free;'#13#10'end;'#13#10'end.';
var
  mTree: TSyntaxTree;
  mMethod: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(cText);
  try
    Assert.AreEqual(2, Integer(Length(TRoutineFlow.ConstructorBodies(mTree, 'TK'))));
    mMethod := TRoutineFlow.MethodAt(mTree, OffsetAfter(cText, '  FList.Fr'));
    Assert.IsNotNull(mMethod);
    Assert.AreEqual('destructor', TRoutineFlow.RoutineWord(mTree, mMethod));
    Assert.AreEqual('TK', TRoutineFlow.ClassOf(mMethod));
    Assert.IsNull(TRoutineFlow.MethodAt(mTree, OffsetAfter(cText, 'implementation')));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineFlowTests.FreeAndNilOfMembers;
const
  cText = cHead + 'procedure TK.P;'#13#10'begin'#13#10'  FList := TList.Create;'#13#10 +
    '  FreeAndNil(Self.FList);'#13#10'  FreeAndNil(Obj.FList);'#13#10'  FList := ;'#13#10'end;'#13#10'end.';
begin
  // #4587: Self.FList ist FList; bei Obj.FList wird nicht Obj freigegeben.
  Assert.AreEqual('FList:create! FList:release! Obj:use! FList:assign!', EventText(cText,
    'FreeAndNil(Obj.FList);'#13#10'  FList := '));
end;

initialization
  TDUnitX.RegisterTestFixture(TRoutineFlowTests);

end.
