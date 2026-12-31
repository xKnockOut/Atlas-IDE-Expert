unit Atlas.IDE.Editor.Adapters.EditorMenu.Tests;

// Test der Anbindung des Editor-Menüs (Atlas.IDE.Editor.Adapters.EditorMenu): Ausführen, Beschriftung und Sichtbarkeit
// eines Befehls gehen an die gegebenen Methodenreferenzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorMenuAdapterTests = class
  public
    /// <summary>Der Befehl kommt bei Run, Caption und Shown an, die Antworten kommen zurück.</summary>
    [Test]
    procedure CommandGoesToItsPart;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Editor.Adapters.EditorMenu;

procedure TAtlasEditorMenuAdapterTests.CommandGoesToItsPart;
var
  mParts: TAtlasEditorMenuParts;
  mMenu: IAtlasEditorMenu;
  mRan: TAtlasEditorMenuCommand;
begin
  mRan := TAtlasEditorMenuCommand.CodeActions;
  mParts := Default(TAtlasEditorMenuParts);
  mParts.Run :=
    procedure(ACommand: TAtlasEditorMenuCommand)
    begin
      mRan := ACommand;
    end;
  mParts.Caption :=
    function(ACommand: TAtlasEditorMenuCommand): string
    begin
      Result := 'Befehl ' + IntToStr(Ord(ACommand));
    end;
  mParts.Shown :=
    function(ACommand: TAtlasEditorMenuCommand): Boolean
    begin
      Result := ACommand = TAtlasEditorMenuCommand.Format;
    end;
  mMenu := TAtlasEditorMenuAdapter.Create(mParts);
  mMenu.Run(TAtlasEditorMenuCommand.Outline);
  Assert.AreEqual(Ord(TAtlasEditorMenuCommand.Outline), Ord(mRan));
  Assert.AreEqual('Befehl ' + IntToStr(Ord(TAtlasEditorMenuCommand.Format)),
    mMenu.Caption(TAtlasEditorMenuCommand.Format));
  Assert.IsTrue(mMenu.Shown(TAtlasEditorMenuCommand.Format));
  Assert.IsFalse(mMenu.Shown(TAtlasEditorMenuCommand.Outline));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorMenuAdapterTests);

end.
