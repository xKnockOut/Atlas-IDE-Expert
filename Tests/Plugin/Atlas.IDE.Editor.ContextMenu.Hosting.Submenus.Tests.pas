/// <summary>Untermenüs im Kontextmenü: Einträge aus Aktionen.</summary>
unit Atlas.IDE.Editor.ContextMenu.Hosting.Submenus.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Fill ersetzt die Einträge und verknüpft sie mit ihren Aktionen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeContextSubmenusTests = class
  public
    /// <summary>Alte Einträge verschwinden, neue übernehmen Text und Sichtbarkeit.</summary>
    [Test]
    procedure FillReplacesItems;
  end;

implementation

uses
  System.Classes,
  Vcl.ActnList,
  Vcl.Menus,
  Atlas.IDE.Editor.ContextMenu.Hosting.Submenus;

{ TAtlasIdeContextSubmenusTests }

procedure TAtlasIdeContextSubmenusTests.FillReplacesItems;
var
  mOwner: TComponent;
  mParent: TMenuItem;
  mFirst, mSecond: TAction;
begin
  mOwner := TComponent.Create(nil);
  try
    mFirst := TAction.Create(mOwner);
    mFirst.Caption := 'eins';
    mSecond := TAction.Create(mOwner);
    mSecond.Caption := 'zwei';
    mSecond.Visible := False;
    mParent := TMenuItem.Create(mOwner);
    TAtlasIdeContextSubmenus.Fill(mParent, TArray<TBasicAction>.Create(mFirst));
    TAtlasIdeContextSubmenus.Fill(mParent, TArray<TBasicAction>.Create(mSecond, mFirst));
    Assert.AreEqual(2, mParent.Count);
    Assert.AreEqual('zwei', mParent.Items[0].Caption);
    Assert.IsFalse(mParent.Items[0].Visible);
    Assert.AreEqual('eins', mParent.Items[1].Caption);
    Assert.IsTrue(mParent.Items[1].Action = mFirst);
  finally
    mOwner.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeContextSubmenusTests);

end.
