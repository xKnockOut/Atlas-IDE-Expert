unit Atlas.IDE.Editor.Toolbar.Providers.Buttons.Tests;

// Knöpfe der Editorleiste als Vertrag: liest die Befehle aus den gereichten Diensten und die Abschnitte aus der
// gereichten Instanz.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasToolbarButtonsProviderTests = class
  public
    [Test]
    procedure UsesGivenSections;
  end;

implementation

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Providers.Buttons,
  Atlas.IDE.Editor.Toolbar.Providers.Sections;

{ TAtlasToolbarButtonsProviderTests }

procedure TAtlasToolbarButtonsProviderTests.UsesGivenSections;
var
  mHooks: TAtlasToolbarHooks;
  mSections: IAtlasToolbarSections;
  mButtons: IAtlasToolbarButtons;
  mEntries: TArray<TAtlasToolbarEntry>;
begin
  mHooks := Default(TAtlasToolbarHooks);
  mHooks.Commands :=
    function: TArray<TAtlasCommand>
    var
      mCommand: TAtlasCommand;
    begin
      mCommand := Default(TAtlasCommand);
      mCommand.Id := TAtlasToolbarItems.cGotoInterface;
      Result := [mCommand];
    end;
  mSections := TAtlasToolbarSectionsProvider.New;
  mButtons := TAtlasToolbarButtonsProvider.New(mHooks, mSections);
  mButtons.ReadCommands;
  mSections.Read('C:\Projekt\Unit1.pas', 'unit Unit1;'#10'interface', 1);
  mEntries := mButtons.Entries(TAtlasToolbarItems.cGotoInterface, 'C:\Projekt\Unit1.pas', 1, 0);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(mEntries[0].Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToolbarButtonsProviderTests);

end.
