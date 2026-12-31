unit Atlas.IDE.Debugger.Debug.Adapters.ReportSource.Tests;

// Tests für den Bericht an andere Module (#1455) ohne IDE: Prozess und Projekt, Notiz mit Dateinamen und
// Exception-Verlauf mit Grenze.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.ReportAccess;

type
  /// <summary>Nachgestellte Debug-Sitzung.</summary>
  TFakeReportAccess = class(TInterfacedObject, IAtlasDebugReportAccess)
  public
    HasNote: Boolean;
    Exceptions: IAtlasDebugExceptionHistory;
    function ProcessId: Cardinal;
    function LaunchProject: string;
    function NoteData(out AData: TAtlasDebugNoteData): Boolean;
    function NoteTexts: TAtlasDebugNoteTexts;
    function NoteFileName(ATime: TDateTime): string;
    function History: IAtlasDebugExceptionHistory;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugReportSourceAdapterTests = class
  private
    FFake: TFakeReportAccess;
    FAccess: IAtlasDebugReportAccess;
    FSource: IAtlasDebugReportSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NamesProcessAndProject;
    [Test]
    procedure NoteOnlyAtStop;
    [Test]
    procedure WithoutHistoryNoText;
    [Test]
    procedure HistoryIsCutButCounted;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.Exceptions,
  Atlas.IDE.Debugger.Debug.Providers.Note,
  Atlas.IDE.Debugger.Debug.Adapters.ReportSource;

{ TFakeReportAccess }

function TFakeReportAccess.ProcessId: Cardinal;
begin
  Result := 4711;
end;

function TFakeReportAccess.LaunchProject: string;
begin
  Result := 'Kasse.dproj';
end;

function TFakeReportAccess.NoteData(out AData: TAtlasDebugNoteData): Boolean;
begin
  AData := Default(TAtlasDebugNoteData);
  AData.Project := 'Kasse';
  AData.Time := EncodeDate(2026, 12, 31);
  Result := HasNote;
end;

function TFakeReportAccess.NoteTexts: TAtlasDebugNoteTexts;
begin
  Result := Default(TAtlasDebugNoteTexts);
  Result.Title := 'Halt';
end;

function TFakeReportAccess.NoteFileName(ATime: TDateTime): string;
begin
  Result := FormatDateTime('yyyy', ATime) + '.md';
end;

function TFakeReportAccess.History: IAtlasDebugExceptionHistory;
begin
  Result := Exceptions;
end;

{ TAtlasDebugReportSourceAdapterTests }

procedure TAtlasDebugReportSourceAdapterTests.Setup;
var
  mNote: IAtlasDebugNoteLogic;
begin
  FFake := TFakeReportAccess.Create;
  FAccess := FFake;
  mNote := TAtlasDebugNoteLogic.Create;
  FSource := TAtlasDebugReportSourceAdapter.Create(FAccess, mNote);
end;

procedure TAtlasDebugReportSourceAdapterTests.TearDown;
begin
  FSource := nil;
  FAccess := nil;
end;

procedure TAtlasDebugReportSourceAdapterTests.NamesProcessAndProject;
begin
  Assert.IsTrue(FSource.DebuggedProcessId = 4711);
  Assert.AreEqual('Kasse.dproj', FSource.LaunchProject);
end;

procedure TAtlasDebugReportSourceAdapterTests.NoteOnlyAtStop;
var
  mMarkdown, mFileName: string;
begin
  Assert.IsFalse(FSource.DebugNote(mMarkdown, mFileName));
  Assert.AreEqual('', mMarkdown);
  Assert.AreEqual('', mFileName);
  FFake.HasNote := True;
  Assert.IsTrue(FSource.DebugNote(mMarkdown, mFileName));
  Assert.Contains(mMarkdown, 'Kasse');
  Assert.AreEqual('2026.md', mFileName);
end;

procedure TAtlasDebugReportSourceAdapterTests.WithoutHistoryNoText;
var
  mCount: Integer;
begin
  Assert.AreEqual('', FSource.ExceptionsText(5, mCount));
  Assert.AreEqual(0, mCount);
end;

procedure TAtlasDebugReportSourceAdapterTests.HistoryIsCutButCounted;
var
  mException: TAtlasDebugException;
  mIndex, mCount: Integer;
  mText: string;
begin
  FFake.Exceptions := TAtlasDebugExceptionHistory.Create;
  for mIndex := 1 to 3 do
  begin
    mException := Default(TAtlasDebugException);
    mException.ExceptionClass := Format('EFehler%d', [mIndex]);
    mException.LastTime := EncodeDate(2026, 1, mIndex);
    FFake.Exceptions.Add(mException);
  end;
  mText := FSource.ExceptionsText(2, mCount);
  Assert.AreEqual(3, mCount);
  Assert.Contains(mText, 'EFehler3');
  Assert.Contains(mText, 'EFehler2');
  Assert.DoesNotContain(mText, 'EFehler1');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugReportSourceAdapterTests);

end.
