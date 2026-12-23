unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPopup.Tests;

// Fenster mit der zerlegten Bedingung im Editor (#3927). Das Testprogramm läuft außerhalb der IDE
// (BorlandIDEServices = nil), einen Editor gibt es nicht. Geprüft wird, was ohne ihn gilt: Der Baum wartet auf den
// Editor, und mit abgeschalteter Funktion „Debugger“ verwirft ihn der Takt, denn vom Weiterlaufen des Programms erfährt
// das Fenster dann nichts mehr.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPopup;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionPopupTests = class
  private
    FPopup: TAtlasConditionPopup;
    /// <summary>So oft hat OnOutdated gemeldet, dass der Baum nicht mehr gilt.</summary>
    FOutdated: Integer;
    /// <summary>Zeigt an einem Halt einen Baum mit einer Zeile.</summary>
    procedure Show;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutEditorItWaits;
    [Test]
    procedure CloseForgetsTheStop;
    [Test]
    procedure SwitchedOffFeatureDropsTheTree;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown;

{ TAtlasConditionPopupTests }

procedure TAtlasConditionPopupTests.Setup;
begin
  FOutdated := 0;
  FPopup := TAtlasConditionPopup.Create(nil);
  FPopup.OnOutdated :=
    procedure
    begin
      Inc(FOutdated);
    end;
end;

procedure TAtlasConditionPopupTests.TearDown;
begin
  TAtlasGuard.Enable(TAtlasFeature.Debugger);
  FreeAndNil(FPopup);
end;

procedure TAtlasConditionPopupTests.Show;
var
  mCondition: TAtlasCondition;
  mTree: TAtlasConditionTree;
begin
  mCondition := Default(TAtlasCondition);
  mCondition.Kind := 'if';
  FPopup.Follow('C:\Src\Kunden.pas', mCondition, TArray<string>.Create('if A and B then'));
  mTree := Default(TAtlasConditionTree);
  mTree.Head.Text := 'Ergebnis: False';
  SetLength(mTree.Rows, 1);
  mTree.Rows[0].Text := 'A';
  FPopup.Show(mTree, False, False);
end;

procedure TAtlasConditionPopupTests.WithoutEditorItWaits;
begin
  Show;
  FPopup.Tick(nil);
  Assert.IsTrue(FPopup.Ready, 'der Baum gilt weiter');
  Assert.AreEqual(0, FOutdated);
end;

procedure TAtlasConditionPopupTests.CloseForgetsTheStop;
begin
  Show;
  FPopup.Close;
  Assert.IsFalse(FPopup.Ready);
  Assert.AreEqual(0, FOutdated, 'wer schließt, weiß es schon');
end;

procedure TAtlasConditionPopupTests.SwitchedOffFeatureDropsTheTree;
begin
  Show;
  TAtlasGuard.Disable(TAtlasFeature.Debugger);
  FPopup.Tick(nil);
  Assert.IsFalse(FPopup.Ready, 'Baum verworfen');
  Assert.AreEqual(1, FOutdated);
  // Wieder eingeschaltet: Der alte Baum kommt nicht zurück.
  TAtlasGuard.Enable(TAtlasFeature.Debugger);
  FPopup.Tick(nil);
  Assert.IsFalse(FPopup.Ready);
  Assert.AreEqual(1, FOutdated);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionPopupTests);

end.
