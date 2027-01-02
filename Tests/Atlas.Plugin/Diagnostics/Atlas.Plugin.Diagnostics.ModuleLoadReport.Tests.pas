unit Atlas.Plugin.Diagnostics.ModuleLoadReport.Tests;

// Abschnitt „Hauptthread je Modul“ für das Diagnosepaket (#3925): Tabelle
// mit den teuersten Modulen, Sammelzeile für die übrigen, Gesamtzeile, Zahlen
// mit Punkt, leerer Stand und dieselben Werte als JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.ModuleLoad;

type
  [TestFixture]
  TAtlasModuleLoadReportTests = class
  private
    FLoad: TAtlasModuleLoad;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TextHasHeadingAndRow;
    [Test]
    procedure TextSumsTheRestIntoOneLine;
    [Test]
    procedure TextNamesTheAtlasTotal;
    [Test]
    procedure EmptyTextSaysSo;
    [Test]
    procedure JsonHasAllModules;
    [Test]
    procedure JsonOfEmptySnapshot;
    /// <summary>analyze_report liest, was das Plugin schreibt.</summary>
    [Test]
    procedure ServerRendersTheJson;
    /// <summary>Zählen offene Kontextmenüs mit, sagen es Gesamtzeile und JSON.</summary>
    [Test]
    procedure CountedMenusAreNamed;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.HangReport.MainThread,
  Atlas.Plugin.Diagnostics.ModuleLoadReport;

const
  cSecond = 1000000;
  cMs = 1000;

{ TAtlasModuleLoadReportTests }

procedure TAtlasModuleLoadReportTests.Setup;
begin
  FLoad := TAtlasModuleLoad.Create(TAtlasModuleLoad.cDefaultSlowUs);
end;

procedure TAtlasModuleLoadReportTests.TearDown;
begin
  FreeAndNil(FLoad);
end;

procedure TAtlasModuleLoadReportTests.TextHasHeadingAndRow;
var
  mText: string;
begin
  FLoad.Add('Atlas.IDE.Analysis', 'UnitRelations.Refresh', 10 * cSecond, 60500);
  FLoad.Add('Atlas.IDE.Analysis', 'UnitRelations.Refresh', 10 * cSecond, 1000);
  FLoad.Add('Atlas.IDE.Analysis', 'Problems.Paint', 10 * cSecond, 70000);
  mText := TAtlasModuleLoadReport.Text(FLoad.Snapshot(10 * cSecond));
  Assert.StartsWith('### ', mText);
  // Modul | 60 s | Anzahl | Spitzen | seit Start | häufigster | teuerster
  Assert.Contains(mText,
    'Atlas.IDE.Analysis | 131.5 | 3 | 2 | 131.5 | UnitRelations.Refresh (2) | Problems.Paint (70.0)');
  // Überschrift, Leerzeile, Spalten: Ohne Trennzeile darunter ist es in einem Issue keine Tabelle.
  Assert.AreEqual('--- | --- | --- | --- | --- | --- | ---', mText.Split([sLineBreak])[3]);
end;

procedure TAtlasModuleLoadReportTests.TextSumsTheRestIntoOneLine;
var
  mText: string;
  mIndex: Integer;
begin
  for mIndex := 1 to TAtlasModuleLoadReport.cTopModules + 2 do
  begin
    FLoad.Add('M' + IntToStr(100 + mIndex), 'x', cSecond, mIndex * cMs);
  end;
  mText := TAtlasModuleLoadReport.Text(FLoad.Snapshot(cSecond));
  Assert.Contains(mText, 'M112 | 12.0');
  Assert.DoesNotContain(mText, 'M101 |');
  Assert.DoesNotContain(mText, 'M102 |');
  // Die zwei kleinsten (1 ms und 2 ms) stehen zusammen in einer Zeile.
  Assert.Contains(mText, Format(TAtlasModuleLoadReport.RestCaption, [2]) + ' | 3.0 | 2 | 0 | 3.0 |  | ');
end;

procedure TAtlasModuleLoadReportTests.TextNamesTheAtlasTotal;
var
  mText: string;
begin
  FLoad.Add('A', 'x', cSecond, 4000 * cMs);
  FLoad.Add('B', 'x', cSecond, 1700 * cMs);
  mText := TAtlasModuleLoadReport.Text(FLoad.Snapshot(cSecond));
  Assert.Contains(mText, Format(TAtlasModuleLoadReport.TotalCaption, ['5.7', 60]));
end;

procedure TAtlasModuleLoadReportTests.EmptyTextSaysSo;
var
  mText: string;
begin
  mText := TAtlasModuleLoadReport.Text(FLoad.Snapshot(cSecond));
  Assert.StartsWith('### ', mText);
  Assert.Contains(mText, TAtlasModuleLoadReport.EmptyCaption);
  Assert.DoesNotContain(mText, ' | ');
  Assert.AreEqual('Ohne das Zeichnen im Editor.', TAtlasModuleLoadReport.DrawingNote, 'Hinweis im Reiter');
end;

procedure TAtlasModuleLoadReportTests.CountedMenusAreNamed;
var
  mSnapshot: TAtlasModuleLoadSnapshot;
  mPlain: string;
begin
  FLoad.Add('Atlas.IDE.Editor', 'TCaret.Moved', cSecond, 60 * cMs);
  mSnapshot := FLoad.Snapshot(cSecond);
  mPlain := TAtlasModuleLoadReport.TotalLine(mSnapshot);
  mSnapshot.MenusCounted := True;
  Assert.IsTrue(TAtlasModuleLoadReport.TotalLine(mSnapshot).StartsWith(mPlain + ' '));
  Assert.IsTrue(THangMainThread.Section(TAtlasModuleLoadReport.Json(mSnapshot), False).EndsWith(
    'Offene Kontextmenüs zählen mit (Plugin-Zeiten nicht gemessen).'));
end;

procedure TAtlasModuleLoadReportTests.ServerRendersTheJson;
var
  mText: string;
begin
  FLoad.Add('Atlas.IDE.Editor', 'TCaret.Moved', cSecond, 60 * cMs);
  FLoad.Add('Atlas.IDE.Editor', 'TCaret.Moved', cSecond, 2 * cMs);
  FLoad.Add('Atlas.IDE.Search', 'TQuery.Run', cSecond, 5 * cMs);
  mText := THangMainThread.Section(TAtlasModuleLoadReport.Json(FLoad.Snapshot(cSecond)), False);
  Assert.IsTrue(mText.Contains('| Atlas.IDE.Editor | 62.0 | 1 | 62.0 | 60.0 | TCaret.Moved (2) | ' +
    'TCaret.Moved (62.0 ms) |'), mText);
  Assert.IsTrue(mText.Contains('| Atlas.IDE.Search | 5.0 | 0 |'), mText);
  Assert.IsTrue(mText.Contains('letzte 60 s (ms) | Spitzen ab 50 ms'), mText);
  Assert.IsTrue(mText.EndsWith('Atlas gesamt 67.0 ms von 60 s im Hauptthread.'), mText);
end;

procedure TAtlasModuleLoadReportTests.JsonHasAllModules;
var
  mRoot: TJSONObject;
  mModules: TArray<TJSONObject>;
  mIndex: Integer;
begin
  for mIndex := 1 to TAtlasModuleLoadReport.cTopModules + 2 do
  begin
    FLoad.Add('M' + IntToStr(100 + mIndex), 'x', cSecond, mIndex * cMs);
  end;
  FLoad.Add('M112', 'y', cSecond, 60 * cMs);
  mRoot := TJsonRead.ParseObject(TAtlasModuleLoadReport.Json(FLoad.Snapshot(cSecond)));
  try
    Assert.AreEqual(60, TJsonRead.Int(mRoot, 'windowSeconds'));
    Assert.AreEqual(Int64(50 * cMs), TJsonRead.Int64Or(mRoot, 'slowUs', 0));
    mModules := TJsonRead.Objects(mRoot, 'modules');
    // Im JSON stehen alle Module, nicht nur die teuersten.
    Assert.AreEqual(TAtlasModuleLoadReport.cTopModules + 2, Integer(Length(mModules)));
    Assert.AreEqual('M112', TJsonRead.Text(mModules[0], 'module'));
    Assert.AreEqual(Int64(72 * cMs), TJsonRead.Int64Or(mModules[0], 'windowUs', 0));
    Assert.AreEqual(2, TJsonRead.Int(mModules[0], 'windowCalls'));
    Assert.AreEqual(1, TJsonRead.Int(mModules[0], 'windowSlow'));
    Assert.AreEqual(Int64(72 * cMs), TJsonRead.Int64Or(mModules[0], 'totalUs', 0));
    Assert.AreEqual(Int64(60 * cMs), TJsonRead.Int64Or(mModules[0], 'maxUs', 0));
    Assert.AreEqual('y', TJsonRead.Text(TJsonRead.Obj(mModules[0], 'costly'), 'name'));
    Assert.AreEqual(1, TJsonRead.Int(TJsonRead.Obj(mModules[0], 'frequent'), 'calls'));
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasModuleLoadReportTests.JsonOfEmptySnapshot;
var
  mRoot: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(TAtlasModuleLoadReport.Json(FLoad.Snapshot(cSecond)));
  try
    Assert.IsNotNull(mRoot);
    Assert.AreEqual(0, Integer(Length(TJsonRead.Objects(mRoot, 'modules'))));
  finally
    mRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleLoadReportTests);

end.
