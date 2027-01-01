unit Atlas.IDE.Editor.Selection.Internals.Steps.Tests;

// Tests für „Auswahl erweitern/verkleinern“ (#399): Schritte in der Kette der Bereiche und die Stelle der Abfrage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSelectionStepsTests = class
  public
    [Test]
    procedure ExpandsStepByStep;
    [Test]
    procedure ShrinksBackToCursor;
    [Test]
    procedure FetchesChainAtAnchor;
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.Selection.Internals.Steps;

function Chain: TArray<TLspRange>;
begin
  // Bezeichner, Anweisung, Datei.
  Result := [TLspRange.Create(3, 2, 3, 7), TLspRange.Create(3, 2, 3, 20), TLspRange.Create(0, 0, 9, 0)];
end;

{ TAtlasSelectionStepsTests }

procedure TAtlasSelectionStepsTests.ExpandsStepByStep;
var
  mNext: TLspRange;
begin
  Assert.IsTrue(TAtlasSelectionSteps.Expand(Chain, TLspRange.Create(3, 4, 3, 4), mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 7)), 'erst der Bezeichner');
  Assert.IsTrue(TAtlasSelectionSteps.Expand(Chain, mNext, mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 20)), 'dann die Anweisung');
  // Eine selbst gezogene Auswahl springt zum nächsten Bereich, der sie ganz enthält.
  Assert.IsTrue(TAtlasSelectionSteps.Expand(Chain, TLspRange.Create(3, 5, 3, 12), mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 20)));
  Assert.IsFalse(TAtlasSelectionSteps.Expand(Chain, TLspRange.Create(0, 0, 9, 0), mNext), 'ganze Datei');
  Assert.IsFalse(TAtlasSelectionSteps.Expand(nil, TLspRange.Create(3, 4, 3, 4), mNext), 'ohne Server');
end;

procedure TAtlasSelectionStepsTests.ShrinksBackToCursor;
var
  mNext: TLspRange;
begin
  Assert.IsTrue(TAtlasSelectionSteps.Shrink(Chain, TLspRange.Create(0, 0, 9, 0), mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 20)));
  Assert.IsTrue(TAtlasSelectionSteps.Shrink(Chain, mNext, mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 7)));
  Assert.IsTrue(TAtlasSelectionSteps.Shrink(Chain, mNext, mNext));
  Assert.IsTrue(mNext.Same(TLspRange.Create(3, 2, 3, 2)), 'zuletzt leer am Anfang');
  Assert.IsFalse(TAtlasSelectionSteps.Shrink(Chain, mNext, mNext), 'leere Auswahl bleibt');
end;

procedure TAtlasSelectionStepsTests.FetchesChainAtAnchor;
var
  mPosition: TLspTextPosition;
begin
  mPosition := TAtlasSelectionSteps.ChainPosition(TLspRange.Create(3, 2, 3, 20), True, TLspTextPosition.Create(3, 4));
  Assert.AreEqual(4, mPosition.Character, 'Anker in der Auswahl');
  mPosition := TAtlasSelectionSteps.ChainPosition(TLspRange.Create(5, 1, 5, 8), True, TLspTextPosition.Create(3, 4));
  Assert.AreEqual(5, mPosition.Line, 'Anker außerhalb: Anfang der Auswahl');
  Assert.AreEqual(1, mPosition.Character);
  mPosition := TAtlasSelectionSteps.ChainPosition(TLspRange.Create(5, 1, 5, 8), False, TLspTextPosition.Create(5, 4));
  Assert.AreEqual(1, mPosition.Character, 'ohne Anker');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelectionStepsTests);

end.
