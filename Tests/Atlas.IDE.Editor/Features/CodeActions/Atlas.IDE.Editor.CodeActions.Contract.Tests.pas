/// <summary>Befehle der Code-Aktionen ohne laufendes Feature.</summary>
unit Atlas.IDE.Editor.CodeActions.Contract.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Leere Befehle tun nichts, gesetzte bekommen ihre Werte.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCodeActionCommandsTests = class
  public
    /// <summary>Ein leerer Record wirft nicht.</summary>
    [Test]
    procedure EmptyCommandsDoNothing;
    /// <summary>Aktion, Liste und Kennung kommen an.</summary>
    [Test]
    procedure PassesValues;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Contract;

{ TAtlasCodeActionCommandsTests }

procedure TAtlasCodeActionCommandsTests.EmptyCommandsDoNothing;
var
  mCommands: TAtlasCodeActionCommands;
begin
  mCommands := Default(TAtlasCodeActionCommands);
  mCommands.RunOffer(nil);
  mCommands.RunApply(Default(TLspCodeAction));
  mCommands.RunApplyTagged(Default(TLspRange), 'uses.remove');
  Assert.IsFalse(Assigned(mCommands.Show));
end;

procedure TAtlasCodeActionCommandsTests.PassesValues;
var
  mCommands: TAtlasCodeActionCommands;
  mAction: TLspCodeAction;
  mSeen: string;
begin
  mSeen := '';
  mCommands := Default(TAtlasCodeActionCommands);
  mCommands.Offer :=
    procedure(const AFound: TArray<TLspCodeAction>)
    begin
      mSeen := mSeen + AFound[0].Title + ';';
    end;
  mCommands.Apply :=
    procedure(const AAction: TLspCodeAction)
    begin
      mSeen := mSeen + AAction.Title + ';';
    end;
  mCommands.ApplyTagged :=
    procedure(const ARange: TLspRange; const ATag: string)
    begin
      mSeen := mSeen + ATag + ';';
    end;
  mAction := Default(TLspCodeAction);
  mAction.Title := 'x';
  mCommands.RunOffer(TArray<TLspCodeAction>.Create(mAction));
  mCommands.RunApply(mAction);
  mCommands.RunApplyTagged(Default(TLspRange), 'fix.rule');
  Assert.AreEqual('x;x;fix.rule;', mSeen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeActionCommandsTests);

end.
