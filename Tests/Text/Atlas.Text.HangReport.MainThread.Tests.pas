unit Atlas.Text.HangReport.MainThread.Tests;

// Tests für Atlas.Text.HangReport.MainThread (#3925): Abschnitt „Hauptthread je Modul“ der Auswertung des
// Diagnosepakets, deutsch und englisch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangMainThreadTests = class
  public
    [Test]
    procedure SectionListsModulesWithTimes;
    [Test]
    procedure SectionInEnglish;
    [Test]
    procedure MoreModulesShareOneLine;
    [Test]
    procedure WithoutModulesSaysSo;
    [Test]
    procedure UnreadableFileSaysSo;
    /// <summary>Zählten offene Kontextmenüs mit, steht das unter der Tabelle.</summary>
    [Test]
    procedure MenusCountedIsNamed;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.HangReport.MainThread;

const
  cTwoModules = '{"windowSeconds":60,"slowUs":50000,"modules":[' +
    '{"module":"Atlas.IDE.Editor","windowUs":1234500,"windowCalls":900,"windowSlow":2,"totalUs":9000000,' +
    '"totalCalls":5000,"maxUs":88100,"frequent":{"name":"TCaret.Moved","calls":4000,"totalUs":500},' +
    '"costly":{"name":"TBar.Paint","calls":12,"totalUs":7000400}},' +
    '{"module":"Atlas.IDE.Search","windowUs":500,"windowCalls":1,"totalUs":500,"totalCalls":1,"maxUs":500}]}';

/// <summary>JSON mit ACount Modulen M1, M2, … zu je 1 ms im Fenster.</summary>
function Modules(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ACount do
  begin
    Result := Result + Format(',{"module":"M%d","windowUs":1000}', [mIndex]);
  end;
  Result := '{"windowSeconds":60,"modules":[' + Copy(Result, 2, MaxInt) + ']}';
end;

procedure THangMainThreadTests.SectionListsModulesWithTimes;
var
  mText: string;
begin
  mText := THangMainThread.Section(cTwoModules, False);
  Assert.IsTrue(mText.StartsWith('### Hauptthread je Modul'), mText);
  Assert.IsTrue(mText.Contains('| Modul | letzte 60 s (ms) | Spitzen ab 50 ms |'), mText);
  Assert.IsTrue(mText.Contains('| Atlas.IDE.Editor | 1234.5 | 2 | 9000.0 | 88.1 | TCaret.Moved (4000) | ' +
    'TBar.Paint (7000.4 ms) |'), mText);
  Assert.IsTrue(mText.Contains('| Atlas.IDE.Search | 0.5 | 0 | 0.5 | 0.5 |  |  |'), mText);
  Assert.IsTrue(mText.EndsWith('Atlas gesamt 1235.0 ms von 60 s im Hauptthread.'), mText);
  Assert.IsFalse(mText.Contains('Übrige'), mText);
end;

procedure THangMainThreadTests.SectionInEnglish;
var
  mText: string;
begin
  mText := THangMainThread.Section(cTwoModules, True);
  Assert.IsTrue(mText.StartsWith('### Main thread per module'), mText);
  Assert.IsTrue(mText.Contains('| Module | last 60 s (ms) | Peaks from 50 ms |'), mText);
  Assert.IsTrue(mText.EndsWith('Atlas total 1235.0 ms of 60 s on the main thread.'), mText);
end;

procedure THangMainThreadTests.MoreModulesShareOneLine;
var
  mText: string;
begin
  mText := THangMainThread.Section(Modules(THangMainThread.cTopModules + 3), False);
  Assert.IsTrue(mText.Contains('| M10 | 1.0 |'), mText);
  Assert.IsFalse(mText.Contains('| M11 |'), mText);
  Assert.IsTrue(mText.Contains('Übrige Module: 3, zusammen 3.0 ms.'), mText);
  Assert.IsTrue(mText.Contains('Atlas gesamt 13.0 ms'), mText);
  Assert.IsFalse(THangMainThread.Section(Modules(THangMainThread.cTopModules), False).Contains('Übrige'));
end;

procedure THangMainThreadTests.WithoutModulesSaysSo;
var
  mText: string;
begin
  mText := THangMainThread.Section('{"windowSeconds":60,"modules":[]}', False);
  Assert.IsTrue(mText.EndsWith('Kein Eintrag gemessen.'), mText);
  Assert.IsFalse(mText.Contains('| Modul |'), mText);
end;

procedure THangMainThreadTests.UnreadableFileSaysSo;
var
  mText: string;
begin
  mText := THangMainThread.Section('{"windowSeconds":60,', False);
  Assert.IsTrue(mText.StartsWith('### Hauptthread je Modul'), mText);
  Assert.IsTrue(mText.Contains('nicht lesbar'), mText);
end;

procedure THangMainThreadTests.MenusCountedIsNamed;
const
  cJson = '{"windowSeconds":60,"menusCounted":true,"modules":[{"module":"M1","windowUs":1000}]}';
begin
  Assert.IsTrue(THangMainThread.Section(cJson, False).EndsWith(
    'Offene Kontextmenüs zählen mit (Plugin-Zeiten nicht gemessen).'));
  Assert.IsTrue(THangMainThread.Section(cJson, True).EndsWith('Open context menus count (plugin times not measured).'));
end;

initialization
  TDUnitX.RegisterTestFixture(THangMainThreadTests);

end.
