unit Atlas.IDE.Designer.Forms.Hosting.Settings.Tests;

// Einstellungen des Designers, die nur sein Modul liest (#4415).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TDesignerFormsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Unbekannte Wörter fallen auf die Vorgabe, Leerraum am Namen des Layouts entfällt.</summary>
    [Test]
    procedure UnknownWordsBecomeDefault;
    /// <summary>Abstände, Wartezeit und Rückgängig-Schritte bleiben in ihren Grenzen.</summary>
    [Test]
    procedure NumbersAreLimited;
    /// <summary>Die Lupe kennt nur die Stufen 2, 4 und 8.</summary>
    [Test]
    [TestCase('unter der kleinsten', '0,2')]
    [TestCase('kleinste', '2,2')]
    [TestCase('zwischen klein und mittel', '3,4')]
    [TestCase('unter der höchsten', '5,4')]
    [TestCase('ab 6 die höchste', '6,8')]
    [TestCase('über der höchsten', '50,8')]
    procedure MagnifierZoomSteps(AValue, AExpected: Integer);
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

{ TDesignerFormsSettingsTests }

procedure TDesignerFormsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasDesignerValues>.Faults(TAtlasDesignerSettings.Create));
end;

procedure TDesignerFormsSettingsTests.UnknownWordsBecomeDefault;
var
  mValues: TAtlasDesignerValues;
begin
  mValues := TAtlasDesignerSettings.Defaults;
  mValues.DesignerSearchStyle := 'riesig';
  mValues.DesignerLayoutReturnTo := 'irgendwo';
  mValues.DesignerLayoutName := '  Designer ';
  mValues.DesignerWrapInContainerDefaultClass := ' ';
  TAtlasDesignerSettings.Normalize(mValues);
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerSearchWindow, mValues.DesignerSearchStyle);
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerLayoutPrevious, mValues.DesignerLayoutReturnTo);
  Assert.AreEqual('Designer', mValues.DesignerLayoutName);
  Assert.AreEqual('TPanel', mValues.DesignerWrapInContainerDefaultClass);
end;

procedure TDesignerFormsSettingsTests.NumbersAreLimited;
var
  mValues: TAtlasDesignerValues;
begin
  mValues := TAtlasDesignerSettings.Defaults;
  mValues.DesignerUndoSteps := 1;
  mValues.DesignerButtonBarGap := -1;
  mValues.DesignerFitToTextPadding := 201;
  mValues.DesignerSelectionBarDelayMs := 5001;
  mValues.DesignerNearAlignmentTolerance := 0;
  TAtlasDesignerSettings.Normalize(mValues);
  Assert.AreEqual(5, mValues.DesignerUndoSteps);
  Assert.AreEqual(0, mValues.DesignerButtonBarGap);
  Assert.AreEqual(200, mValues.DesignerFitToTextPadding);
  Assert.AreEqual(5000, mValues.DesignerSelectionBarDelayMs);
  Assert.AreEqual(1, mValues.DesignerNearAlignmentTolerance);
end;

procedure TDesignerFormsSettingsTests.MagnifierZoomSteps(AValue, AExpected: Integer);
var
  mValues: TAtlasDesignerValues;
begin
  mValues := TAtlasDesignerSettings.Defaults;
  mValues.DesignerMagnifierZoom := AValue;
  TAtlasDesignerSettings.Normalize(mValues);
  Assert.AreEqual(AExpected, mValues.DesignerMagnifierZoom);
end;

initialization
  TDUnitX.RegisterTestFixture(TDesignerFormsSettingsTests);

end.
