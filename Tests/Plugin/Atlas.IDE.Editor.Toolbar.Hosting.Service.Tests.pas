unit Atlas.IDE.Editor.Toolbar.Hosting.Service.Tests;

// Editorleiste als Objekt ihrer Composition: Die Befehle, die Menü und Palette halten, überleben die Leiste und tun
// danach nichts mehr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorToolbarLifeTests = class
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne laufende Leiste erreichen die Befehle keinen Dienst.</summary>
    [Test]
    procedure ActionsOutliveTheToolbar;
    /// <summary>Ein zweites Install ersetzt die Leiste samt ihren Diensten.</summary>
    [Test]
    procedure SecondInstallReplacesTheToolbar;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Editor.Toolbar.Hosting.Service;

type
  /// <summary>Zähler, den die Dienste der Leiste erhöhen.</summary>
  ICallCount = interface
    ['{5C0D7C7E-5E0B-4E0F-9D0E-4F2D6D0B7A11}']
    procedure Note;
    function Count: Integer;
  end;

  TCallCount = class(TInterfacedObject, ICallCount)
  private
    FCount: Integer;
  public
    procedure Note;
    function Count: Integer;
  end;

procedure TCallCount.Note;
begin
  Inc(FCount);
end;

function TCallCount.Count: Integer;
begin
  Result := FCount;
end;

/// <summary>Dienste, die jede Frage nach der Befehlsliste bei ACount melden.</summary>
function HooksOf(const ACount: ICallCount): TAtlasToolbarHooks;
begin
  Result := Default(TAtlasToolbarHooks);
  Result.Commands :=
    function: TArray<TAtlasCommand>
    begin
      ACount.Note;
      Result := nil;
    end;
end;

{ TAtlasEditorToolbarLifeTests }

procedure TAtlasEditorToolbarLifeTests.TearDown;
begin
  TAtlasToolbarComposition.Uninstall;
end;

procedure TAtlasEditorToolbarLifeTests.ActionsOutliveTheToolbar;
var
  mActions: TAtlasToolbarActions;
  mCount: ICallCount;
  mBefore: Integer;
begin
  mCount := TCallCount.Create;
  TAtlasToolbarComposition.Install(HooksOf(mCount));
  mActions := TAtlasToolbarComposition.Actions;
  TAtlasToolbarComposition.ApplySettings;
  mBefore := mCount.Count;
  Assert.IsTrue(mBefore > 0, 'die laufende Leiste liest ihre Befehle');
  TAtlasToolbarComposition.Uninstall;
  mActions.GotoInterface();
  mActions.ReturnFromSection();
  mActions.FindMethod();
  TAtlasToolbarComposition.ApplySettings;
  TAtlasToolbarComposition.ThemeChanged;
  Assert.AreEqual(mBefore, mCount.Count, 'nach dem Abmelden fragt niemand mehr');
end;

procedure TAtlasEditorToolbarLifeTests.SecondInstallReplacesTheToolbar;
var
  mFirst, mSecond: ICallCount;
  mBefore: Integer;
begin
  mFirst := TCallCount.Create;
  mSecond := TCallCount.Create;
  TAtlasToolbarComposition.Install(HooksOf(mFirst));
  TAtlasToolbarComposition.Install(HooksOf(mSecond));
  mBefore := mFirst.Count;
  TAtlasToolbarComposition.ApplySettings;
  Assert.AreEqual(mBefore, mFirst.Count, 'die erste Leiste ist weg');
  Assert.IsTrue(mSecond.Count > 0);
end;

end.
