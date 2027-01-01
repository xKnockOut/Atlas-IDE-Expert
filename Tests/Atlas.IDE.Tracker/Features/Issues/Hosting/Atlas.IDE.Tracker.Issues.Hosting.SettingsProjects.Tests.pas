/// <summary>Tests des Teils Projekte auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsProjects.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsProjects,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Eingaben des Teils erreichen Tabelle und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsProjectsTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerProjectsPart;
    /// <summary>Wie oft der Teil eine Änderung gemeldet hat.</summary>
    FChanges: Integer;
    /// <summary>Meldung des Teils zählen.</summary>
    procedure Changed;
  public
    /// <summary>Teil auf der Seite anlegen und zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teil vor der Seite freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Das eingegebene Projekt steht in der Tabelle.</summary>
    [Test]
    procedure ProjectReachesTheTable;
    /// <summary>Arbeitskopien kommen getrimmt und ohne leere Zeilen in die Tabelle.</summary>
    [Test]
    procedure WorkingCopiesReachTheTable;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTrackerSettingsProjectsTests }

procedure TAtlasTrackerSettingsProjectsTests.Setup;
begin
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerProjectsPart.Create(FBench.Rows, FBench.Hooks, FBench.Tables, Changed);
  FPart.Build;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsProjectsTests.Changed;
begin
  Inc(FChanges);
end;

procedure TAtlasTrackerSettingsProjectsTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
end;

procedure TAtlasTrackerSettingsProjectsTests.ProjectReachesTheTable;
begin
  Assert.AreEqual('KAS', FPart.View.Project.Text);
  FPart.View.Project.Text := 'LAG';
  Assert.AreEqual('LAG', FBench.Tables.Projects.Items[0].Project);
end;

procedure TAtlasTrackerSettingsProjectsTests.WorkingCopiesReachTheTable;
var
  mPaths: TArray<string>;
begin
  FPart.Paths.View.Paths.Text := ' C:\Eins ' + #13#10#13#10 + 'C:\Zwei';
  mPaths := FBench.Tables.Projects.Items[0].Paths;
  Assert.AreEqual('C:\Eins|C:\Zwei', string.Join('|', mPaths));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsProjectsTests);

end.
