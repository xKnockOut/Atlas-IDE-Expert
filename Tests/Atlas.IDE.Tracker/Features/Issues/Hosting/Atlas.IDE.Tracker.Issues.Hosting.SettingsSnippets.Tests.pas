/// <summary>Tests des Teils Textbausteine auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsSnippets.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSnippets,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Eingaben des Teils erreichen Tabelle und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsSnippetsTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerSnippetsPart;
  public
    /// <summary>Teil auf der Seite anlegen und zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teil vor der Seite freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Name und Text des gewählten Bausteins stehen in der Tabelle.</summary>
    [Test]
    procedure EditedSnippetReachesTheTable;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTrackerSettingsSnippetsTests }

procedure TAtlasTrackerSettingsSnippetsTests.Setup;
begin
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerSnippetsPart.Create(FBench.Rows, FBench.Tables);
  FPart.Build;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsSnippetsTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
end;

procedure TAtlasTrackerSettingsSnippetsTests.EditedSnippetReachesTheTable;
begin
  Assert.AreEqual('Dank', FPart.View.Name.Text);
  FPart.View.Name.Text := 'Gruß';
  FPart.View.Text.Text := 'Viele Grüße';
  Assert.AreEqual('Gruß', FBench.Tables.Snippets.Items[0].Name);
  Assert.AreEqual('Viele Grüße', FBench.Tables.Snippets.Items[0].Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsSnippetsTests);

end.
