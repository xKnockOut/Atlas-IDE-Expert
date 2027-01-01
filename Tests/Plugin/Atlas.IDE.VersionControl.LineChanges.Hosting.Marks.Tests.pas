unit Atlas.IDE.VersionControl.LineChanges.Hosting.Marks.Tests;

// IAtlasLineMarks ohne laufende Marken: Der Schalter folgt den Einstellungen, Abfragen liefern nichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.VersionControl.LineChanges.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineMarksTests = class
  private
    FSource: TAtlasSettingsSource;
    FMarks: IAtlasLineMarks;
    /// <summary>Quelle der Einstellungen mit AGutter für den Schalter der Marken.</summary>
    procedure UseGutter(AGutter: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Enabled ist der Schalter der Randmarken.</summary>
    [Test]
    [TestCase('an', 'True')]
    [TestCase('aus', 'False')]
    procedure EnabledFollowsSettings(AGutter: Boolean);
    /// <summary>Ohne laufende Marken gibt es weder Änderungen noch eine Zeilenhistorie; Befehle schaden nicht.
    /// </summary>
    [Test]
    procedure NothingWithoutMarks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Marks;

/// <summary>Es laufen keine Marken.</summary>
function NoMarks: TAtlasIdeLineChanges;
begin
  Result := nil;
end;

{ TAtlasLineMarksTests }

procedure TAtlasLineMarksTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  FMarks := TAtlasLineMarks.Create(NoMarks);
end;

procedure TAtlasLineMarksTests.TearDown;
begin
  FMarks := nil;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasLineMarksTests.UseGutter(AGutter: Boolean);
var
  mSource: TAtlasSettingsSource;
begin
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasPluginSettings.Defaults;
      Result.GitGutter := AGutter;
    end;
  TAtlasSettings.Use(mSource);
end;

procedure TAtlasLineMarksTests.EnabledFollowsSettings(AGutter: Boolean);
begin
  UseGutter(AGutter);
  Assert.AreEqual(AGutter, FMarks.Enabled);
end;

procedure TAtlasLineMarksTests.NothingWithoutMarks;
var
  mChanges: TAtlasLineChangeList;
  mCount: Integer;
  mCommit: TAtlasBlameCommit;
begin
  UseGutter(True);
  mCount := 7;
  Assert.IsFalse(FMarks.Snapshot('C:\P\Unit1.pas', mChanges, mCount));
  Assert.AreEqual(0, mCount);
  Assert.IsFalse(FMarks.BlameAt(0, 1, 1, mCommit));
  FMarks.GoToChange(True);
  FMarks.RefreshBlameTip;
  FMarks.HideBlameTip;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineMarksTests);

end.
