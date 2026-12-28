unit Atlas.IDE.Editor.Adapters.EditorCommands.Tests;

// Test der Anbindung der Editor-Befehle (Atlas.IDE.Editor.Adapters.EditorCommands): qualifizierter Name, Suche in der
// Auswahl und Testunit gehen an die gegebenen Methodenreferenzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorCommandsAdapterTests = class
  public
    /// <summary>Aufrufe und Antworten gehen unverändert durch.</summary>
    [Test]
    procedure CallsGoToTheirActions;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.IDE.Editor.Adapters.EditorCommands;

procedure TAtlasEditorCommandsAdapterTests.CallsGoToTheirActions;
var
  mActions: TAtlasEditorCommandsActions;
  mCommands: IAtlasEditorCommands;
  mName, mOpened: string;
  mBackward: Boolean;
begin
  mBackward := False;
  mOpened := '';
  mActions := Default(TAtlasEditorCommandsActions);
  mActions.QualifiedNameHere :=
    function(out AName: string): Boolean
    begin
      AName := 'Unit.TKlasse.Methode';
      Result := True;
    end;
  mActions.TryFindSelection :=
    function(ABackward: Boolean): Boolean
    begin
      mBackward := ABackward;
      Result := ABackward;
    end;
  mActions.OpenTestUnitFor :=
    procedure(const AFileName: string)
    begin
      mOpened := AFileName;
    end;
  mCommands := TAtlasEditorCommandsAdapter.Create(mActions);
  Assert.IsTrue(mCommands.QualifiedNameHere(mName));
  Assert.AreEqual('Unit.TKlasse.Methode', mName);
  Assert.IsTrue(mCommands.TryFindSelection(True));
  Assert.IsTrue(mBackward);
  Assert.IsFalse(mCommands.TryFindSelection(False));
  mCommands.OpenTestUnitFor('C:\P\Kasse.pas');
  Assert.AreEqual('C:\P\Kasse.pas', mOpened);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorCommandsAdapterTests);

end.
