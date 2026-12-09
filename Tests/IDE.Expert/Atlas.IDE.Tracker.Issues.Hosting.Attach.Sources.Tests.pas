unit Atlas.IDE.Tracker.Issues.Hosting.Attach.Sources.Tests;

// Quellen des Dialogs „An Issue anhängen …“ aus dem Bericht des Debuggers (#1276, #3536): Ohne Bericht (kein Modul
// kennt eine Debug-Sitzung) liefern alle Abfragen leere Werte, mit Bericht dessen Antworten; der Exception-Verlauf
// wird auf cMaxExceptions Einträge begrenzt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.DebugReport;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAttachSourcesTests = class
  private
    FReport: IAtlasDebugReportSource;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutReportEverythingIsEmpty;
    [Test]
    procedure ProcessIdAndProjectComeFromTheReport;
    [Test]
    procedure DebugNoteIsPassedOnWithItsFileName;
    [Test]
    procedure DebugNoteWithoutAStopIsFalseAndEmpty;
    [Test]
    procedure ExceptionsAreRequestedWithTheLimit;
    [Test]
    procedure ExceptionsWithoutEntriesAreEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.Attach.Sources;

type
  /// <summary>Bericht einer Debug-Sitzung mit festen Antworten; merkt sich die Grenze der Abfrage des Verlaufs.
  /// </summary>
  TFakeReport = class(TInterfacedObject, IAtlasDebugReportSource)
  public
    ProcessId: Cardinal;
    Project: string;
    Stopped: Boolean;
    Exceptions: string;
    Count: Integer;
    LastMax: Integer;
    function DebuggedProcessId: Cardinal;
    function LaunchProject: string;
    function DebugNote(out AMarkdown, AFileName: string): Boolean;
    function ExceptionsText(AMax: Integer; out ACount: Integer): string;
  end;

{ TFakeReport }

function TFakeReport.DebuggedProcessId: Cardinal;
begin
  Result := ProcessId;
end;

function TFakeReport.LaunchProject: string;
begin
  Result := Project;
end;

function TFakeReport.DebugNote(out AMarkdown, AFileName: string): Boolean;
begin
  Result := Stopped;
  AMarkdown := '';
  AFileName := '';
  if Stopped then
  begin
    AMarkdown := '# Halt in Unit1';
    AFileName := 'debug-notiz-1.md';
  end;
end;

function TFakeReport.ExceptionsText(AMax: Integer; out ACount: Integer): string;
begin
  LastMax := AMax;
  ACount := Count;
  Result := Exceptions;
end;

{ TAttachSourcesTests }

procedure TAttachSourcesTests.TearDown;
begin
  FReport := nil;
end;

procedure TAttachSourcesTests.WithoutReportEverythingIsEmpty;
var
  mMarkdown, mFileName: string;
  mCount: Integer;
begin
  mMarkdown := 'x';
  mFileName := 'x';
  mCount := 7;
  Assert.AreEqual(Cardinal(0), TAtlasIdeAttachSources.ProcessId(nil));
  Assert.AreEqual('', TAtlasIdeAttachSources.LaunchProject(nil));
  Assert.IsFalse(TAtlasIdeAttachSources.DebugNote(nil, mMarkdown, mFileName));
  Assert.AreEqual('', mMarkdown);
  Assert.AreEqual('', mFileName);
  Assert.AreEqual('', TAtlasIdeAttachSources.ExceptionsText(nil, mCount));
  Assert.AreEqual(0, mCount);
end;

procedure TAttachSourcesTests.ProcessIdAndProjectComeFromTheReport;
var
  mFake: TFakeReport;
begin
  mFake := TFakeReport.Create;
  FReport := mFake;
  mFake.ProcessId := 4711;
  mFake.Project := 'C:\Work\App.dproj';
  Assert.AreEqual(Cardinal(4711), TAtlasIdeAttachSources.ProcessId(FReport));
  Assert.AreEqual('C:\Work\App.dproj', TAtlasIdeAttachSources.LaunchProject(FReport));
end;

procedure TAttachSourcesTests.DebugNoteIsPassedOnWithItsFileName;
var
  mFake: TFakeReport;
  mMarkdown, mFileName: string;
begin
  mFake := TFakeReport.Create;
  FReport := mFake;
  mFake.Stopped := True;
  Assert.IsTrue(TAtlasIdeAttachSources.DebugNote(FReport, mMarkdown, mFileName));
  Assert.AreEqual('# Halt in Unit1', mMarkdown);
  Assert.AreEqual('debug-notiz-1.md', mFileName);
end;

procedure TAttachSourcesTests.DebugNoteWithoutAStopIsFalseAndEmpty;
var
  mMarkdown, mFileName: string;
begin
  FReport := TFakeReport.Create;
  Assert.IsFalse(TAtlasIdeAttachSources.DebugNote(FReport, mMarkdown, mFileName));
  Assert.AreEqual('', mMarkdown);
  Assert.AreEqual('', mFileName);
end;

procedure TAttachSourcesTests.ExceptionsAreRequestedWithTheLimit;
var
  mFake: TFakeReport;
  mCount: Integer;
begin
  mFake := TFakeReport.Create;
  FReport := mFake;
  mFake.Exceptions := 'EAccessViolation'#10'EConvertError';
  mFake.Count := 35;
  Assert.AreEqual('EAccessViolation'#10'EConvertError', TAtlasIdeAttachSources.ExceptionsText(FReport, mCount));
  Assert.AreEqual(35, mCount);
  Assert.AreEqual(TAtlasIdeAttachSources.cMaxExceptions, mFake.LastMax);
  Assert.AreEqual(20, mFake.LastMax);
end;

procedure TAttachSourcesTests.ExceptionsWithoutEntriesAreEmpty;
var
  mCount: Integer;
begin
  FReport := TFakeReport.Create;
  Assert.AreEqual('', TAtlasIdeAttachSources.ExceptionsText(FReport, mCount));
  Assert.AreEqual(0, mCount);
end;

end.
