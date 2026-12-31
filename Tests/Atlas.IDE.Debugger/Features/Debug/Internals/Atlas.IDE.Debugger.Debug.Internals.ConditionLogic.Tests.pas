unit Atlas.IDE.Debugger.Debug.Internals.ConditionLogic.Tests;

// Tests für die gemeinsame Logik der Bedingungen (#1878, #3927) ohne IDE: Wahrheitswert von and, or, xor und not,
// Kurzschluss und gekürzte Werte.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.ConditionLogic;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionLogicTests = class
  private
    FNodes: TAtlasConditionNodes;
    /// <summary>Hängt einen Teil an: Art, Elternteil und bekannter Wahrheitswert („T“, „F“ oder „“).</summary>
    procedure Add(const AKind: string; AParent: Integer; const AKnown: string);
    /// <summary>Wahrheitswert des Teils APart als „T“, „F“ oder „?“.</summary>
    function TruthOf(APart: Integer): string;
    /// <summary>Wurzel AKind mit je einem Wert aus AValues („TF?“); Rückgabe: Wahrheitswert der Wurzel.</summary>
    function Joined(const AKind, AValues: string): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AndIsDecidedByFalse;
    [Test]
    procedure OrIsDecidedByTrue;
    [Test]
    procedure XorNeedsAllParts;
    [Test]
    procedure NotTurnsItsChild;
    [Test]
    procedure NotWithoutChildIsUnknown;
    [Test]
    procedure ChildrenInOrder;
    [Test]
    procedure DecidedPartsAreNotNeeded;
    [Test]
    procedure XorNeedsEveryPart;
    [Test]
    procedure ChildOfSkippedPartIsNotNeeded;
    [Test]
    procedure TruthOfTextReadsBothSpellings;
    [Test]
    procedure ShortensLongValues;
  end;

implementation

{ TAtlasConditionLogicTests }

procedure TAtlasConditionLogicTests.TearDown;
begin
  FNodes := nil;
end;

procedure TAtlasConditionLogicTests.Add(const AKind: string; AParent: Integer; const AKnown: string);
var
  mNode: TAtlasConditionNode;
begin
  mNode := Default(TAtlasConditionNode);
  mNode.Kind := AKind;
  mNode.Parent := AParent;
  if AKnown = 'T' then
  begin
    mNode.Known := TAtlasWhyHereTruth.IsTrue;
  end
  else if AKnown = 'F' then
  begin
    mNode.Known := TAtlasWhyHereTruth.IsFalse;
  end;
  FNodes := FNodes + [mNode];
end;

function TAtlasConditionLogicTests.TruthOf(APart: Integer): string;
begin
  case TAtlasConditionLogic.Truth(FNodes, APart) of
    TAtlasWhyHereTruth.IsTrue:
      Result := 'T';
    TAtlasWhyHereTruth.IsFalse:
      Result := 'F';
  else
    Result := '?';
  end;
end;

function TAtlasConditionLogicTests.Joined(const AKind, AValues: string): string;
var
  mIndex: Integer;
begin
  FNodes := nil;
  Add(AKind, -1, '');
  for mIndex := 1 to Length(AValues) do
  begin
    Add('value', 0, AValues[mIndex]);
  end;
  Result := TruthOf(0);
end;

procedure TAtlasConditionLogicTests.AndIsDecidedByFalse;
begin
  Assert.AreEqual('T', Joined('and', 'TTT'));
  Assert.AreEqual('F', Joined('and', 'T?F'));
  Assert.AreEqual('?', Joined('and', 'T?T'));
end;

procedure TAtlasConditionLogicTests.OrIsDecidedByTrue;
begin
  Assert.AreEqual('F', Joined('or', 'FF'));
  Assert.AreEqual('T', Joined('or', '?T'));
  Assert.AreEqual('?', Joined('or', 'F?'));
end;

procedure TAtlasConditionLogicTests.XorNeedsAllParts;
begin
  Assert.AreEqual('T', Joined('xor', 'TF'));
  Assert.AreEqual('F', Joined('xor', 'TT'));
  Assert.AreEqual('T', Joined('xor', 'TTT'));
  Assert.AreEqual('?', Joined('xor', 'T?'));
end;

procedure TAtlasConditionLogicTests.NotTurnsItsChild;
begin
  Assert.AreEqual('F', Joined('not', 'T'));
  Assert.AreEqual('T', Joined('not', 'F'));
  Assert.AreEqual('?', Joined('not', '?'));
end;

procedure TAtlasConditionLogicTests.NotWithoutChildIsUnknown;
begin
  Assert.AreEqual('?', Joined('not', ''));
end;

procedure TAtlasConditionLogicTests.ChildrenInOrder;
var
  mChildren: TArray<Integer>;
begin
  Add('or', -1, '');
  Add('and', 0, '');
  Add('value', 1, 'T');
  Add('value', 1, 'T');
  Add('value', 0, 'F');
  mChildren := TAtlasConditionLogic.ChildrenOf(FNodes, 0);
  Assert.AreEqual(2, Integer(Length(mChildren)));
  Assert.AreEqual(1, mChildren[0]);
  Assert.AreEqual(4, mChildren[1]);
end;

procedure TAtlasConditionLogicTests.DecidedPartsAreNotNeeded;
begin
  Joined('and', 'TFT');
  Assert.IsTrue(TAtlasConditionLogic.Needed(FNodes, 0), 'Wurzel');
  Assert.IsTrue(TAtlasConditionLogic.Needed(FNodes, 1), 'vor dem False');
  Assert.IsTrue(TAtlasConditionLogic.Needed(FNodes, 2), 'das False selbst');
  Assert.IsFalse(TAtlasConditionLogic.Needed(FNodes, 3), 'nach dem False');
  Joined('or', 'FT?');
  Assert.IsTrue(TAtlasConditionLogic.Needed(FNodes, 2), 'das True selbst');
  Assert.IsFalse(TAtlasConditionLogic.Needed(FNodes, 3), 'nach dem True');
end;

procedure TAtlasConditionLogicTests.XorNeedsEveryPart;
begin
  Joined('xor', 'TF?');
  Assert.IsTrue(TAtlasConditionLogic.Needed(FNodes, 3));
end;

procedure TAtlasConditionLogicTests.ChildOfSkippedPartIsNotNeeded;
begin
  // A or (B and C) mit A = True: auch B und C sind nicht nötig.
  Add('or', -1, '');
  Add('value', 0, 'T');
  Add('and', 0, '');
  Add('value', 2, '');
  Add('value', 2, '');
  Assert.IsFalse(TAtlasConditionLogic.Needed(FNodes, 2));
  Assert.IsFalse(TAtlasConditionLogic.Needed(FNodes, 3));
end;

procedure TAtlasConditionLogicTests.TruthOfTextReadsBothSpellings;
begin
  Assert.AreEqual<TAtlasWhyHereTruth>(TAtlasWhyHereTruth.IsTrue, TAtlasConditionLogic.TruthOfText(' true '));
  Assert.AreEqual<TAtlasWhyHereTruth>(TAtlasWhyHereTruth.IsFalse, TAtlasConditionLogic.TruthOfText('False'));
  Assert.AreEqual<TAtlasWhyHereTruth>(TAtlasWhyHereTruth.Unknown, TAtlasConditionLogic.TruthOfText('1'));
end;

procedure TAtlasConditionLogicTests.ShortensLongValues;
begin
  Assert.AreEqual('abc', TAtlasConditionLogic.Shorten(' abc ', 4));
  Assert.AreEqual('abcd', TAtlasConditionLogic.Shorten('abcd', 4));
  Assert.AreEqual('abc…', TAtlasConditionLogic.Shorten('abcde', 4));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionLogicTests);

end.
