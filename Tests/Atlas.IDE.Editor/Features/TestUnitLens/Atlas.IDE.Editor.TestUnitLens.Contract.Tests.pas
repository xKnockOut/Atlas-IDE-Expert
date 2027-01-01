/// <summary>Tests der Befehle des Features Testunit (#189).</summary>
unit Atlas.IDE.Editor.TestUnitLens.Contract.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Aufruf mit und ohne laufendes Feature.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTestUnitActionsTests = class
  public
    /// <summary>Ohne Feature still, sonst mit dem Dateinamen.</summary>
    [Test]
    procedure OpenForNeedsFeature;
  end;

implementation

uses
  Atlas.IDE.Editor.TestUnitLens.Contract;

{ TAtlasTestUnitActionsTests }

procedure TAtlasTestUnitActionsTests.OpenForNeedsFeature;
var
  mActions: TAtlasTestUnitActions;
  mOpened: string;
begin
  mOpened := '';
  mActions := Default(TAtlasTestUnitActions);
  mActions.RunOpenFor('A.pas');
  mActions.OpenFor :=
    procedure(AFileName: string)
    begin
      mOpened := mOpened + AFileName;
    end;
  mActions.RunOpenFor('B.pas');
  Assert.AreEqual('B.pas', mOpened);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestUnitActionsTests);

end.
