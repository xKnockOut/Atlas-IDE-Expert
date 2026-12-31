unit Atlas.IDE.Designer.Forms.Internals.StoredButtons.Tests;

// Tests für den gemerkten Zustand der Knöpfe der Designer-Leiste über die Einstellungen: mit
// designer.rememberButtons gilt der gespeicherte Zustand, ohne die Vorgabe des Werkzeugs; ein Klick wird nur
// geschrieben, wenn sich etwas ändert. Die Einstellungen kommen aus einer festen Testquelle.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasIdeDesignerButtonStatesTests = class
  private
    FSource: TAtlasSettingsSource;
    procedure UseSettings(ARemember: Boolean; const AButtons: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PressedReadsStoredState;
    [Test]
    procedure SwitchedOffKeepsDefault;
    [Test]
    procedure RememberWritesOnlyChanges;
    [Test]
    procedure SwitchedOffWritesNothing;
    [Test]
    procedure RemembersForHosting;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Designer.Forms.Internals.ButtonStates,
  Atlas.IDE.Designer.Forms.Internals.Settings,
  Atlas.IDE.Designer.Forms.Internals.StoredButtons,
  Atlas.IDE.Designer.Forms.Contract.StoredButtons;

/// <summary>Prüfling als IAtlasIdeDesignerButtonStates.</summary>
function IdeDesignerButtonStatesLogic: IAtlasIdeDesignerButtonStates;
begin
  Result := TAtlasIdeDesignerButtonStates.Create;
end;

const
  cGrid = 'grid';

{ TAtlasIdeDesignerButtonStatesTests }

procedure TAtlasIdeDesignerButtonStatesTests.UseSettings(ARemember: Boolean; const AButtons: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'DesignerRememberButtons', ARemember);
  PutSetting(mSettings, 'DesignerBarButtons', AButtons);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeDesignerButtonStatesTests.Setup;
begin
  FSource := TAtlasSettings.Source;
end;

procedure TAtlasIdeDesignerButtonStatesTests.TearDown;
begin
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeDesignerButtonStatesTests.PressedReadsStoredState;
begin
  UseSettings(True, TAtlasDesignerButtonStates.WithPressed('', cGrid, True));
  Assert.IsTrue(IdeDesignerButtonStatesLogic.Pressed(cGrid, False), 'gemerkt gedrückt');
  Assert.IsTrue(IdeDesignerButtonStatesLogic.Pressed('GRID', False), 'ohne Groß-/Kleinschreibung');
  Assert.IsFalse(IdeDesignerButtonStatesLogic.Pressed('magnifier', False), 'ohne Eintrag die Vorgabe');
  Assert.IsTrue(IdeDesignerButtonStatesLogic.Pressed('magnifier', True));
end;

procedure TAtlasIdeDesignerButtonStatesTests.SwitchedOffKeepsDefault;
begin
  UseSettings(False, TAtlasDesignerButtonStates.WithPressed('', cGrid, True));
  Assert.IsFalse(IdeDesignerButtonStatesLogic.Pressed(cGrid, False), 'ausgeschaltet zählt der Speicher nicht');
  Assert.IsTrue(IdeDesignerButtonStatesLogic.Pressed(cGrid, True));
end;

procedure TAtlasIdeDesignerButtonStatesTests.RememberWritesOnlyChanges;
var
  mRevision: Cardinal;
begin
  UseSettings(True, '');
  mRevision := TAtlasSettings.Revision;
  IdeDesignerButtonStatesLogic.Remember(cGrid, True);
  Assert.AreEqual(TAtlasDesignerButtonStates.WithPressed('', cGrid, True),
    TAtlasDesignerButtonsSettings.Stored.DesignerBarButtons);
  Assert.AreEqual(Integer(mRevision + 1), Integer(TAtlasSettings.Revision), 'einmal gespeichert');
  IdeDesignerButtonStatesLogic.Remember(cGrid, True);
  Assert.AreEqual(Integer(mRevision + 1), Integer(TAtlasSettings.Revision), 'gleicher Zustand: nicht schreiben');
  IdeDesignerButtonStatesLogic.Remember(cGrid, False);
  Assert.IsFalse(IdeDesignerButtonStatesLogic.Pressed(cGrid, True));
  Assert.AreEqual(Integer(mRevision + 2), Integer(TAtlasSettings.Revision));
end;

procedure TAtlasIdeDesignerButtonStatesTests.SwitchedOffWritesNothing;
var
  mRevision: Cardinal;
begin
  UseSettings(False, '');
  mRevision := TAtlasSettings.Revision;
  IdeDesignerButtonStatesLogic.Remember(cGrid, True);
  Assert.AreEqual('', TAtlasDesignerButtonsSettings.Stored.DesignerBarButtons);
  Assert.AreEqual(Integer(mRevision), Integer(TAtlasSettings.Revision));
end;

procedure TAtlasIdeDesignerButtonStatesTests.RemembersForHosting;
var
  mStates: IAtlasIdeDesignerButtonStates;
begin
  UseSettings(True, '');
  mStates := TAtlasIdeDesignerButtonStates.Create;
  Assert.IsFalse(mStates.Pressed(cGrid, False));
  mStates.Remember(cGrid, True);
  Assert.IsTrue(mStates.Pressed(cGrid, False));
  Assert.IsTrue(IdeDesignerButtonStatesLogic.Pressed(cGrid, False), 'derselbe Speicher');
  mStates.Remember(cGrid, False);
  Assert.IsFalse(mStates.Pressed(cGrid, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeDesignerButtonStatesTests);

end.
