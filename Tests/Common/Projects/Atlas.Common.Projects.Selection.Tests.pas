unit Atlas.Common.Projects.Selection.Tests;

// Tests der gemerkten Projektwahl (#46): Konfiguration und Plattform je
// Projekt, gewähltes Projekt je Arbeitsbereich, Datei über Neustarts, kaputte
// Datei, Aufheben der Wahl.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectSelectionTests = class
  public
    [Test]
    procedure BuildIsMergedAndIgnoresCase;
    [Test]
    procedure ProjectCanBeCleared;
    [Test]
    procedure SurvivesRestart;
    [Test]
    procedure BrokenFileStartsEmpty;
    /// <summary>#4619: Ändern mehrere Threads die Auswahl, steht am Ende der letzte Stand in der Datei.</summary>
    [Test]
    procedure ParallelChangesAreAllSaved;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Projects.Selection;

/// <summary>Angehaltener Thread, der in ASelection die Konfiguration von AProject setzt; der Aufrufer gibt ihn frei.
/// </summary>
function SetterThread(ASelection: TProjectSelection; const AProject: string): TThread;
begin
  Result := TThread.CreateAnonymousThread(
    procedure
    begin
      ASelection.SetBuild(AProject, 'Debug', 'Win32');
    end);
  Result.FreeOnTerminate := False;
end;

{ TProjectSelectionTests }

procedure TProjectSelectionTests.BuildIsMergedAndIgnoresCase;
var
  mSelection: TProjectSelection;
  mChoice: TProjectBuildChoice;
begin
  mSelection := TProjectSelection.Create('');
  try
    Assert.IsFalse(mSelection.Build('C:\P\App.dproj', mChoice));
    mSelection.SetBuild('C:\P\App.dproj', 'Release', '');
    mSelection.SetBuild('c:\p\app.dproj', '', 'Win64');
    Assert.IsTrue(mSelection.Build('C:\P\APP.DPROJ', mChoice));
    Assert.AreEqual('Release', mChoice.Config);
    Assert.AreEqual('Win64', mChoice.Platform);
    mSelection.SetBuild('C:\P\App.dproj', '', '');
    Assert.IsFalse(mSelection.Build('C:\P\App.dproj', mChoice));
  finally
    mSelection.Free;
  end;
end;

procedure TProjectSelectionTests.ProjectCanBeCleared;
var
  mSelection: TProjectSelection;
begin
  mSelection := TProjectSelection.Create('');
  try
    Assert.AreEqual('', mSelection.Project('file:///c%3A/P'));
    mSelection.SetProject('file:///c%3A/P', 'C:\P\Kern.dproj');
    Assert.AreEqual('C:\P\Kern.dproj', mSelection.Project('FILE:///C%3A/P'));
    mSelection.SetProject('file:///c%3A/P', '');
    Assert.AreEqual('', mSelection.Project('file:///c%3A/P'));
  finally
    mSelection.Free;
  end;
end;

procedure TProjectSelectionTests.SurvivesRestart;
var
  mFileName: string;
  mSelection: TProjectSelection;
  mChoice: TProjectBuildChoice;
begin
  mFileName := TPath.Combine(TPath.Combine(TPath.GetTempPath, 'AtlasAuswahlTest'), 'projektauswahl.json');
  if TFile.Exists(mFileName) then
  begin
    TFile.Delete(mFileName);
  end;
  mSelection := TProjectSelection.Create(mFileName);
  try
    mSelection.SetBuild('C:\P\App.dproj', 'Debug', 'Win32');
    mSelection.SetProject('Gruppe', 'C:\P\App.dproj');
  finally
    mSelection.Free;
  end;
  Assert.IsTrue(TFile.Exists(mFileName));
  mSelection := TProjectSelection.Create(mFileName);
  try
    Assert.IsTrue(mSelection.Build('C:\P\App.dproj', mChoice));
    Assert.AreEqual('Debug', mChoice.Config);
    Assert.AreEqual('Win32', mChoice.Platform);
    Assert.AreEqual('C:\P\App.dproj', mSelection.Project('Gruppe'));
    // Schlüssel behalten ihre Schreibweise.
    Assert.IsTrue(mSelection.ToText.Contains('"C:\\P\\App.dproj":{'), mSelection.ToText);
  finally
    mSelection.Free;
    TFile.Delete(mFileName);
  end;
end;

procedure TProjectSelectionTests.BrokenFileStartsEmpty;
var
  mSelection: TProjectSelection;
begin
  mSelection := TProjectSelection.Create('');
  try
    mSelection.LoadText('{"projects": {"Gruppe": "C:\\P\\App.dproj"}}');
    Assert.AreEqual('C:\P\App.dproj', mSelection.Project('Gruppe'));
    mSelection.LoadText('{kaputt');
    Assert.AreEqual('', mSelection.Project('Gruppe'));
    mSelection.LoadText('{"builds": [], "projects": {"Gruppe": 3}}');
    Assert.AreEqual('', mSelection.Project('Gruppe'));
  finally
    mSelection.Free;
  end;
end;

procedure TProjectSelectionTests.ParallelChangesAreAllSaved;
const
  cRounds = 40;
  cThreads = 4;
var
  mSelection: TProjectSelection;
  mThreads: array[0..cThreads - 1] of TThread;
  mFile: string;
  mRound, mIndex: Integer;
begin
  mFile := TPath.Combine(TPath.GetTempPath, 'atlas-auswahl-' + TGUID.NewGuid.ToString + '.json');
  mSelection := TProjectSelection.Create(mFile);
  try
    for mRound := 1 to cRounds do
    begin
      for mIndex := 0 to cThreads - 1 do
      begin
        mThreads[mIndex] := SetterThread(mSelection, Format('C:\P\%d-%d.dproj', [mRound, mIndex]));
      end;
      for mIndex := 0 to cThreads - 1 do
      begin
        mThreads[mIndex].Start;
      end;
      for mIndex := 0 to cThreads - 1 do
      begin
        mThreads[mIndex].WaitFor;
        FreeAndNil(mThreads[mIndex]);
      end;
      Assert.AreEqual(mSelection.ToText, TFile.ReadAllText(mFile, TEncoding.UTF8), Format('Runde %d', [mRound]));
    end;
  finally
    mSelection.Free;
    TFile.Delete(mFile);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectSelectionTests);

end.
