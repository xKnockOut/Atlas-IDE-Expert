unit Atlas.IDE.Editor.Shell.Composition.CommandList.Tests;

// Tests der Befehlsliste für Palette und Tasten: Reihenfolge, Kennung, Text und Sichtbarkeit bleiben erhalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorCommandListTests = class
  public
    /// <summary>Befehle behalten ihre Reihenfolge; Text aus der Text-Kennung oder gegeben; sichtbar nur mit
    /// Bedingung.</summary>
    [Test]
    procedure KeepsOrderTextAndVisibility;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Editor.Shell.Composition.CommandList;

procedure TAtlasEditorCommandListTests.KeepsOrderTextAndVisibility;
var
  mList: TAtlasEditorCommandList;
  mItems: TArray<TAtlasModuleCommand>;
  mRuns: Integer;
begin
  mRuns := 0;
  mList := Default(TAtlasEditorCommandList);
  Assert.AreEqual(0, Integer(Length(mList.Items)), 'leer');
  mList.AddText('a.one', 'Eins', procedure begin Inc(mRuns); end, nil);
  mList.AddText('a.two', 'Zwei', nil, function: Boolean begin Result := False; end);
  mList.Add('a.three', Low(TAtlasTextId), nil);
  mItems := mList.Items;
  Assert.AreEqual(3, Integer(Length(mItems)));
  Assert.AreEqual('a.one', mItems[0].Id);
  Assert.AreEqual('Eins', mItems[0].Caption);
  mItems[0].Run();
  Assert.AreEqual(1, mRuns, 'Befehl läuft');
  Assert.IsFalse(Assigned(mItems[0].Visible), 'ohne Bedingung immer sichtbar');
  Assert.AreEqual('a.two', mItems[1].Id);
  Assert.IsFalse(mItems[1].Visible(), 'Bedingung gilt');
  Assert.AreEqual('a.three', mItems[2].Id);
  Assert.AreEqual(TAtlasStrings.Text(Low(TAtlasTextId)), mItems[2].Caption, 'Text aus der Kennung');
  mItems := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorCommandListTests);

end.
