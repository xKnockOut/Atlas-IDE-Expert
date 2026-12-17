unit Atlas.IDE.Editor.Adapters.ElementHiding.Tests;

// Test der Anbindung für das Ausblenden an Einstellungen (Atlas.IDE.Editor.Adapters.ElementHiding): Schlüssel und
// Bildschirmpunkt kommen bei der Aktion an, ihre Antwort kommt zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorElementHidingAdapterTests = class
  public
    /// <summary>HideSetting reicht Schlüssel und Punkt weiter und gibt die Antwort zurück.</summary>
    [Test]
    procedure HideSettingGoesToItsAction;
    /// <summary>Solange das Feature nicht läuft (leere Befehle), behält die IDE die Taste und nichts passiert.
    /// </summary>
    [Test]
    procedure EmptyActionsDoNothing;
    [Test]
    procedure CaretAndCommandGoToTheirActions;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Adapters.ElementHiding;

procedure TAtlasEditorElementHidingAdapterTests.HideSettingGoesToItsAction;
var
  mActions: TAtlasHideActions;
  mHiding: IAtlasElementHiding;
  mKey: string;
  mPoint: TPoint;
begin
  mKey := '';
  mPoint := Point(0, 0);
  mActions := Default(TAtlasHideActions);
  mActions.HideSetting :=
    function(AKey: string; APoint: TPoint): Boolean
    begin
      mKey := AKey;
      mPoint := APoint;
      Result := AKey = 'editor.stickyScroll.enabled';
    end;
  mHiding := TAtlasElementHidingAdapter.Create(mActions);
  Assert.IsTrue(mHiding.HideSetting('editor.stickyScroll.enabled', Point(3, 4)));
  Assert.AreEqual('editor.stickyScroll.enabled', mKey);
  Assert.AreEqual(3, mPoint.X);
  Assert.AreEqual(4, mPoint.Y);
  Assert.IsFalse(mHiding.HideSetting('anderer.schluessel', Point(0, 0)));
end;

procedure TAtlasEditorElementHidingAdapterTests.EmptyActionsDoNothing;
var
  mActions: TAtlasHideActions;
begin
  mActions := Default(TAtlasHideActions);
  Assert.IsFalse(mActions.RunForCaret);
  mActions.RunForCommand;
  Assert.IsFalse(mActions.RunHideSetting('editor.stickyScroll.enabled', Point(0, 0)));
end;

procedure TAtlasEditorElementHidingAdapterTests.CaretAndCommandGoToTheirActions;
var
  mActions: TAtlasHideActions;
  mShown: Boolean;
  mCommands: Integer;
begin
  mShown := False;
  mCommands := 0;
  mActions := Default(TAtlasHideActions);
  mActions.ShowForCaret :=
    function: Boolean
    begin
      Result := mShown;
    end;
  mActions.ShowForCommand :=
    procedure
    begin
      Inc(mCommands);
    end;
  Assert.IsFalse(mActions.RunForCaret, 'kein Element unter der Schreibmarke');
  mShown := True;
  Assert.IsTrue(mActions.RunForCaret);
  mActions.RunForCommand;
  Assert.AreEqual(1, mCommands);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorElementHidingAdapterTests);

end.
