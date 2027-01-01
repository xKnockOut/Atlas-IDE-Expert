/// <summary>Tests des Anbieters für den Sprung zum Gegenstück (#635) und der leeren Befehle.</summary>
unit Atlas.IDE.Editor.Navigation.Providers.MatchJump.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Navigation.Contract;

type
  /// <summary>Ziel und Bereich über den Vertrag.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMatchJumpProviderTests = class
  private
    FJump: IAtlasMatchJump;
  public
    /// <summary>Legt den Anbieter an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Anbieter frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Von begin zum Anfang von end.</summary>
    [Test]
    procedure TargetIsCounterpart;
    /// <summary>Markiert von begin bis hinter end.</summary>
    [Test]
    procedure SelectionIncludesCounterpart;
    /// <summary>Ohne Gegenstück False und leere Ergebnisse.</summary>
    [Test]
    procedure WithoutCounterpartFalse;
    /// <summary>Befehle ohne laufendes Feature tun nichts.</summary>
    [Test]
    procedure EmptyActionsDoNothing;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Navigation.Providers.MatchJump;

const
  cText = 'begin'#13#10'  Lauf;'#13#10'end;';

{ TAtlasMatchJumpProviderTests }

procedure TAtlasMatchJumpProviderTests.Setup;
begin
  FJump := TAtlasMatchJumpProvider.Create;
end;

procedure TAtlasMatchJumpProviderTests.TearDown;
begin
  FJump := nil;
end;

procedure TAtlasMatchJumpProviderTests.TargetIsCounterpart;
var
  mTarget: TLspTextPosition;
begin
  Assert.IsTrue(FJump.Target(cText, 0, 2, mTarget));
  Assert.AreEqual(2, mTarget.Line);
  Assert.AreEqual(0, mTarget.Character);
end;

procedure TAtlasMatchJumpProviderTests.SelectionIncludesCounterpart;
var
  mRange: TLspRange;
begin
  Assert.IsTrue(FJump.Selection(cText, 0, 0, mRange));
  Assert.IsTrue(mRange.Same(TLspRange.Create(0, 0, 2, 3)));
end;

procedure TAtlasMatchJumpProviderTests.WithoutCounterpartFalse;
var
  mTarget: TLspTextPosition;
  mRange: TLspRange;
begin
  Assert.IsFalse(FJump.Target(cText, 1, 3, mTarget));
  Assert.IsFalse(FJump.Selection(cText, 1, 3, mRange));
  Assert.IsTrue(mRange.IsEmpty);
end;

procedure TAtlasMatchJumpProviderTests.EmptyActionsDoNothing;
var
  mActions: TAtlasNavigationActions;
  mName: string;
begin
  mActions := Default(TAtlasNavigationActions);
  mActions.RunCopyQualifiedName(True);
  mName := 'alt';
  Assert.IsFalse(mActions.RunQualifiedNameHere(mName));
  Assert.AreEqual('', mName);
  mActions.RunJumpToMatch(True);
  mActions.RunStepProblem(True);
  Assert.IsFalse(Assigned(mActions.JumpToMatch) or Assigned(mActions.StepProblem));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMatchJumpProviderTests);

end.
