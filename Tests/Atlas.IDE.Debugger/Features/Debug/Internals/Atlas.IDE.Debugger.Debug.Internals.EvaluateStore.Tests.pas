unit Atlas.IDE.Debugger.Debug.Internals.EvaluateStore.Tests;

// Tests für Verlauf und Festgeheftetes des Fensters „Auswerten“ (#784): zwei Dateien mit festen Namen, je Projekt,
// Wechsel des Projekts.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasEvaluateStoreTests = class
  private
    FFolder: string;
    FStore: IAtlasEvaluateStore;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HistoryAndPinnedInTheirFiles;
    [Test]
    procedure ReadsStoredFiles;
    [Test]
    procedure UnpinRemovesFromFile;
    [Test]
    procedure SwitchProjectOnlyOnChange;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Internals.EvaluateStore;

const
  cProject = 'C:\P\Kunde.dproj';
  cHistoryFile = 'debug-evaluate-history.json';
  cPinnedFile = 'debug-evaluate-pinned.json';

/// <summary>Dateitext eines Verlaufs von cProject mit AItems (ältester zuerst).</summary>
function TextOf(const AItems: TArray<string>): string;
var
  mHistory: IAtlasExpressionHistory;
  mItem: string;
begin
  mHistory := TAtlasExpressionHistory.Create(100);
  for mItem in AItems do
  begin
    mHistory.Add(cProject, mItem);
  end;
  Result := mHistory.ToText;
end;

{ TAtlasEvaluateStoreTests }

procedure TAtlasEvaluateStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FStore := TAtlasEvaluateStore.Create(FFolder);
end;

procedure TAtlasEvaluateStoreTests.TearDown;
begin
  FStore := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasEvaluateStoreTests.HistoryAndPinnedInTheirFiles;
begin
  FStore.Remember(cProject, 'Kunde.Name');
  FStore.Remember(cProject, 'Summe');
  FStore.Pin(cProject, 'Summe');
  Assert.AreEqual('Summe,Kunde.Name', string.Join(',', FStore.HistoryItems(cProject)));
  Assert.AreEqual('Summe', string.Join(',', FStore.PinnedItems(cProject)));
  Assert.AreEqual('', string.Join(',', FStore.HistoryItems('C:\P\Anders.dproj')));
  Assert.AreEqual(TextOf(['Kunde.Name', 'Summe']), TFile.ReadAllText(TPath.Combine(FFolder, cHistoryFile),
    TEncoding.UTF8));
  Assert.AreEqual(TextOf(['Summe']), TFile.ReadAllText(TPath.Combine(FFolder, cPinnedFile), TEncoding.UTF8));
end;

procedure TAtlasEvaluateStoreTests.ReadsStoredFiles;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, cHistoryFile), TextOf(['A', 'B']), TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, cPinnedFile), TextOf(['C']), TEncoding.UTF8);
  Assert.AreEqual('B,A', string.Join(',', FStore.HistoryItems(cProject)));
  Assert.AreEqual('C', string.Join(',', FStore.PinnedItems(cProject)));
end;

procedure TAtlasEvaluateStoreTests.UnpinRemovesFromFile;
begin
  FStore.Pin(cProject, 'A');
  FStore.Pin(cProject, 'B');
  FStore.Unpin(cProject, 'A');
  Assert.AreEqual(TextOf(['B']), TFile.ReadAllText(TPath.Combine(FFolder, cPinnedFile), TEncoding.UTF8));
end;

procedure TAtlasEvaluateStoreTests.SwitchProjectOnlyOnChange;
begin
  Assert.IsTrue(FStore.SwitchProject(''), 'Ohne Projekt gilt jeder Aufruf als Wechsel');
  Assert.IsTrue(FStore.SwitchProject(''));
  Assert.IsTrue(FStore.SwitchProject(cProject));
  Assert.IsFalse(FStore.SwitchProject(UpperCase(cProject)));
  Assert.IsTrue(FStore.SwitchProject('C:\P\Anders.dproj'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEvaluateStoreTests);

end.
