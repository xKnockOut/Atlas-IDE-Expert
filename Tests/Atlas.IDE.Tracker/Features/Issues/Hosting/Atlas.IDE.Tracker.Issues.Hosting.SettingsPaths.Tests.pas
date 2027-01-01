/// <summary>Tests des Felds Arbeitskopien auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsPaths.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsPaths,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Eingaben des Teils erreichen Tabelle und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsPathsTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerPathsPart;
    /// <summary>Zuletzt gemeldete Pfade.</summary>
    FChanged: TArray<string>;
  public
    /// <summary>Teil auf der Seite anlegen und zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teil vor der Seite freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eingaben gehen als Liste ohne leere und doppelte Pfade an den Aufrufer.</summary>
    [Test]
    procedure EnteredPathsAreReported;
    /// <summary>Eine Zeile aus der .atlas lässt sich nicht ändern.</summary>
    [Test]
    procedure ReadOnlyRowReportsNothing;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTrackerSettingsPathsTests }

procedure TAtlasTrackerSettingsPathsTests.Setup;
begin
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerPathsPart.Create(FBench.Rows, FBench.Hooks, FBench.Rows.AddPanel(1), nil,
    procedure(APaths: TArray<string>)
    begin
      FChanged := APaths;
    end);
  FPart.Build;
end;

procedure TAtlasTrackerSettingsPathsTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
  FChanged := nil;
end;

procedure TAtlasTrackerSettingsPathsTests.EnteredPathsAreReported;
begin
  FPart.Show(FBench.Tables.Projects.Items[0], True);
  Assert.AreEqual(0, Integer(Length(FChanged)), 'Füllen meldet nichts');
  FPart.View.Paths.Text := 'C:\Eins;C:\Eins' + #13#10 + 'C:\Zwei';
  Assert.AreEqual('C:\Eins|C:\Zwei', string.Join('|', FChanged));
end;

procedure TAtlasTrackerSettingsPathsTests.ReadOnlyRowReportsNothing;
begin
  FPart.Show(FBench.Tables.Projects.Items[0], False);
  FPart.View.Paths.Text := 'C:\Eins';
  Assert.AreEqual(0, Integer(Length(FChanged)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsPathsTests);

end.
