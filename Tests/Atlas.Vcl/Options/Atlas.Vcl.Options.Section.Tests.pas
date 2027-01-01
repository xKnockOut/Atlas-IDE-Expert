unit Atlas.Vcl.Options.Section.Tests;

// Grundklasse der Abschnitte der Optionsseite (#1456): einmal bauen, nach Close nicht mehr, Bausteine typisiert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasOptionsSectionTests = class
  public
    /// <summary>Ein Abschnitt baut seine Zeilen einmal.</summary>
    [Test]
    procedure BuildsOnce;
    /// <summary>Nach Close baut ein Abschnitt nicht mehr, auch wenn er vorher nie gebaut hat.</summary>
    [Test]
    procedure BuildsNothingAfterClose;
    /// <summary>Jeder Baustein liefert das Steuerelement der Seite in seiner Klasse.</summary>
    [Test]
    procedure RowsAreTyped;
    /// <summary>Ohne eigene Elemente gehört keine Einstellung zum Abschnitt.</summary>
    [Test]
    procedure ShowsNothingByDefault;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Tests.SettingsSectionHost,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section;

type
  TTestSection = class(TAtlasOptionsSection)
  private
    FBuilds: Integer;
    FCheck: TCheckBox;
    FEdit: TEdit;
    FChoice: TAtlasChoiceBox;
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

{ TTestSection }

procedure TTestSection.BuildRows;
begin
  Inc(FBuilds);
  Title('Titel');
  FCheck := Switch('a', 'Schalter');
  FEdit := Line('b', 'Text');
  FChoice := OwnChoice('Auswahl', ['eins', 'zwei'], ['c']);
end;

function TTestSection.AreaId: string;
begin
  Result := 'Editor';
end;

{ TAtlasOptionsSectionTests }

procedure TAtlasOptionsSectionTests.BuildsOnce;
var
  mForm: TForm;
  mHost: IAtlasSettingsSectionHost;
  mSection: TTestSection;
begin
  mForm := TForm.CreateNew(nil);
  mSection := TTestSection.Create;
  try
    mHost := TFakeSettingsSectionHost.Create(mForm);
    mSection.Build(mHost);
    mSection.Build(mHost);
    Assert.AreEqual(1, mSection.FBuilds);
  finally
    mSection.Free;
    mForm.Free;
  end;
end;

procedure TAtlasOptionsSectionTests.BuildsNothingAfterClose;
var
  mForm: TForm;
  mHost: IAtlasSettingsSectionHost;
  mSection: TTestSection;
begin
  mForm := TForm.CreateNew(nil);
  mSection := TTestSection.Create;
  try
    mHost := TFakeSettingsSectionHost.Create(mForm);
    Assert.IsFalse(mSection.Closed);
    mSection.Close;
    mSection.Build(mHost);
    Assert.IsTrue(mSection.Closed);
    Assert.AreEqual(0, mSection.FBuilds);
  finally
    mSection.Free;
    mForm.Free;
  end;
end;

procedure TAtlasOptionsSectionTests.RowsAreTyped;
var
  mForm: TForm;
  mHost: IAtlasSettingsSectionHost;
  mSection: TTestSection;
begin
  mForm := TForm.CreateNew(nil);
  mSection := TTestSection.Create;
  try
    mHost := TFakeSettingsSectionHost.Create(mForm);
    mSection.Build(mHost);
    Assert.AreEqual('Schalter', string(mSection.FCheck.Caption));
    Assert.IsNotNull(mSection.FEdit);
    Assert.IsNotNull(mSection.FChoice);
  finally
    mSection.Free;
    mForm.Free;
  end;
end;

procedure TAtlasOptionsSectionTests.ShowsNothingByDefault;
var
  mSection: TTestSection;
begin
  mSection := TTestSection.Create;
  try
    Assert.IsFalse(mSection.Show('a', ''));
  finally
    mSection.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionsSectionTests);

end.
