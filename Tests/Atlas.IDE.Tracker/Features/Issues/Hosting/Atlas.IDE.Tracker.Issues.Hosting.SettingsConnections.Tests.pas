/// <summary>Tests des Teils Verbindungen auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsConnections.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsConnections,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Eingaben des Teils erreichen Tabelle und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsConnectionsTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerConnectionsPart;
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
    /// <summary>Ein neuer Name gilt auch in den Abfragen, und der Teil meldet die Änderung.</summary>
    [Test]
    procedure RenamedConnectionKeepsItsQueries;
    /// <summary>Den Namen einer anderen Verbindung nimmt der Teil nicht an und nennt den Grund.</summary>
    [Test]
    procedure TakenNameIsRefused;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts;

{ TAtlasTrackerSettingsConnectionsTests }

procedure TAtlasTrackerSettingsConnectionsTests.Setup;
begin
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerConnectionsPart.Create(FBench.Rows, FBench.Hooks, FBench.Tables, Changed);
  FPart.Build;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsConnectionsTests.Changed;
begin
  Inc(FChanges);
end;

procedure TAtlasTrackerSettingsConnectionsTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
end;

procedure TAtlasTrackerSettingsConnectionsTests.RenamedConnectionKeepsItsQueries;
var
  mBefore: Integer;
begin
  mBefore := FChanges;
  FPart.View.Name.Text := 'Zentrale';
  Assert.AreEqual('Zentrale', FBench.Tables.Connections.Items[0].Name);
  Assert.AreEqual('Zentrale', FBench.Tables.Queries.Items[0].Connection);
  Assert.IsTrue(FChanges > mBefore);
end;

procedure TAtlasTrackerSettingsConnectionsTests.TakenNameIsRefused;
begin
  FPart.View.Name.Text := 'GitHub';
  Assert.AreEqual('Firma', FBench.Tables.Connections.Items[0].Name);
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionNameTaken),
    FPart.View.Note.Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsConnectionsTests);

end.
