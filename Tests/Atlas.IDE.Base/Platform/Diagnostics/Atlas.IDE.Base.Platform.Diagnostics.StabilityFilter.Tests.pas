/// <summary>Filterzeile des Reiters „Stabilität“ (#4016): Vorgabe ohne Fenster, Auswahl mit Fenster, neue Versionen
/// behalten die gewählte.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter;

type
  [TestFixture]
  TAtlasStabilityFilterBarTests = class
  private
    FForm: TForm;
    FBar: TAtlasStabilityFilterBar;
    FChanges: Integer;
    /// <summary>Zählt OnChange.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Wählt AIndex wie der Benutzer.</summary>
    procedure Pick(AChoice: TAtlasStabilityChoice; AIndex: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DefaultsWorkWithoutAWindow;
    [Test]
    procedure ChoiceIsReadAndReported;
    [Test]
    procedure NewVersionsKeepTheSelectedOne;
  end;

implementation

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Text.Stability.Contract;

{ TAtlasStabilityFilterBarTests }

procedure TAtlasStabilityFilterBarTests.Setup;
begin
  FChanges := 0;
  FForm := TForm.CreateNew(nil);
  FBar := TAtlasStabilityFilterBar.Create(FForm);
  FBar.Parent := FForm;
  FBar.OnChange := Changed;
end;

procedure TAtlasStabilityFilterBarTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAtlasStabilityFilterBarTests.Changed(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TAtlasStabilityFilterBarTests.Pick(AChoice: TAtlasStabilityChoice; AIndex: Integer);
var
  mBox: TComboBox;
begin
  mBox := FBar.Boxes[AChoice];
  mBox.ItemIndex := AIndex;
  mBox.OnChange(mBox);
end;

procedure TAtlasStabilityFilterBarTests.DefaultsWorkWithoutAWindow;
begin
  FBar.SetVersions(TArray<string>.Create('2.6.0', '2.5.0'), '');
  Assert.AreEqual(30, FBar.Days);
  Assert.AreEqual('', FBar.Version);
  Assert.IsTrue(FBar.Kinds = [], 'alle Arten');
end;

procedure TAtlasStabilityFilterBarTests.ChoiceIsReadAndReported;
begin
  FBar.SetVersions(TArray<string>.Create('2.6.0', '2.5.0'), '');
  FBar.HandleNeeded;
  Assert.AreEqual(3, Integer(FBar.Boxes[TAtlasStabilityChoice.Version].Items.Count), 'alle und zwei Versionen');
  Pick(TAtlasStabilityChoice.Period, 0);
  Pick(TAtlasStabilityChoice.Version, 2);
  Pick(TAtlasStabilityChoice.Kind, Ord(TStabilityKind.Hang) + 1);
  Assert.AreEqual(7, FBar.Days);
  Assert.AreEqual('2.5.0', FBar.Version);
  Assert.IsTrue(FBar.Kinds = [TStabilityKind.Hang]);
  Assert.AreEqual(3, FChanges);
end;

procedure TAtlasStabilityFilterBarTests.NewVersionsKeepTheSelectedOne;
begin
  FBar.HandleNeeded;
  FBar.SetVersions(TArray<string>.Create('2.6.0', '2.5.0'), '2.5.0');
  Assert.AreEqual('2.5.0', FBar.Version);
  FBar.SetVersions(TArray<string>.Create('2.7.0', '2.6.0', '2.5.0'), '2.5.0');
  Assert.AreEqual('2.5.0', FBar.Version);
  Assert.AreEqual(3, FBar.Boxes[TAtlasStabilityChoice.Version].ItemIndex);
  FBar.SetVersions(TArray<string>.Create('2.7.0'), '2.5.0');
  Assert.AreEqual('', FBar.Version, 'nicht mehr im Buch: alle');
  Assert.AreEqual(0, FChanges, 'nur der Benutzer löst OnChange aus');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityFilterBarTests);

end.
