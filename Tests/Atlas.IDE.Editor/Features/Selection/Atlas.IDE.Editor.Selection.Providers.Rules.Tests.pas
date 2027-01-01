/// <summary>Tests des Anbieters für Auswahl und F3-Suche (#399) und der leeren Befehle.</summary>
unit Atlas.IDE.Editor.Selection.Providers.Rules.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Selection.Contract;

type
  /// <summary>Ablauf des Hostings über den Vertrag.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSelectionRulesProviderTests = class
  private
    FRules: IAtlasSelectionRules;
  public
    /// <summary>Legt den Anbieter an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Anbieter frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erweitern und wieder verkleinern führt zum Anker zurück.</summary>
    [Test]
    procedure ShrinkUndoesExpand;
    /// <summary>Die Suche geht vorwärts und rückwärts über das Dateiende.</summary>
    [Test]
    procedure FindsBothWays;
    /// <summary>Ohne laufendes Feature geht F3 an die IDE.</summary>
    [Test]
    procedure EmptyActionsLeaveKey;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Selection.Providers.Rules;

{ TAtlasSelectionRulesProviderTests }

procedure TAtlasSelectionRulesProviderTests.Setup;
begin
  FRules := TAtlasSelectionRulesProvider.Create;
end;

procedure TAtlasSelectionRulesProviderTests.TearDown;
begin
  FRules := nil;
end;

procedure TAtlasSelectionRulesProviderTests.ShrinkUndoesExpand;
var
  mChain: TArray<TLspRange>;
  mCaret, mName, mLine, mBack: TLspRange;
  mPosition: TLspTextPosition;
begin
  mCaret := TLspRange.Create(1, 4, 1, 4);
  mChain := TArray<TLspRange>.Create(TLspRange.Create(1, 2, 1, 6), TLspRange.Create(1, 0, 1, 20));
  Assert.IsTrue(FRules.Expand(mChain, mCaret, mName));
  Assert.IsTrue(mName.Same(mChain[0]));
  Assert.IsTrue(FRules.Expand(mChain, mName, mLine));
  Assert.IsTrue(mLine.Same(mChain[1]));
  mPosition := FRules.ChainPosition(mLine, True, mCaret.StartPos);
  Assert.AreEqual(4, mPosition.Character, 'am Anker, nicht am Anfang der Auswahl');
  Assert.IsTrue(FRules.Shrink(mChain, mLine, mBack));
  Assert.IsTrue(mBack.Same(mName));
end;

procedure TAtlasSelectionRulesProviderTests.FindsBothWays;
var
  mLines: TArray<string>;
  mFound: TLspRange;
begin
  mLines := TArray<string>.Create('Eins := Zwei;', 'zwei := 2;');
  Assert.IsTrue(FRules.Find(mLines, 'Zwei', TLspTextPosition.Create(0, 12), False, mFound));
  Assert.AreEqual(1, mFound.StartPos.Line);
  Assert.IsTrue(FRules.Find(mLines, 'Zwei', TLspTextPosition.Create(0, 8), True, mFound));
  Assert.AreEqual(1, mFound.StartPos.Line, 'rückwärts über den Dateianfang');
end;

procedure TAtlasSelectionRulesProviderTests.EmptyActionsLeaveKey;
begin
  Assert.IsFalse(Default(TAtlasSelectionActions).RunTryFind(False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelectionRulesProviderTests);

end.
