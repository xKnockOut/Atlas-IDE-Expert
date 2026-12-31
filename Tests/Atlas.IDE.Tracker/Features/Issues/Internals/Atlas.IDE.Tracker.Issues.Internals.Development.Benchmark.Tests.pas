unit Atlas.IDE.Tracker.Issues.Internals.Development.Benchmark.Tests;

// Abnahme des Reiters „Entwicklung“ (#1269): Ein Git-Repository mit 10 000
// Commits (git fast-import) liefert den Reiter in unter 2 s. Nur unter Windows
// (RunWithInput leitet die Standardeingabe über CreateProcess um); die übrigen
// Tests stehen in Atlas.IDE.Tracker.Issues.Internals.Development.Tests und laufen auch
// unter Free Pascal.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueDevelopmentBenchmarkTests = class
  public
    /// <summary>Abnahme: 10 000 Commits, Reiter in unter 2 s.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TenThousandCommitsUnderTwoSeconds;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Text.CommandLine,
  Atlas.IDE.Tracker.Issues.Internals.Development,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Tracker.Issues.Contract.Development;

/// <summary>Startet AExecutable mit AInput als Standardeingabe (git fast-import liest nur von dort); Ausgabe
/// verworfen. Exit-Code.</summary>
function RunWithInput(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir, AInput: string): Cardinal;
var
  mSecurity: TSecurityAttributes;
  mInput, mOutput: THandle;
  mStartup: TStartupInfo;
  mProcess: TProcessInformation;
  mLine: string;
begin
  mSecurity.nLength := SizeOf(mSecurity);
  mSecurity.lpSecurityDescriptor := nil;
  mSecurity.bInheritHandle := True;
  mInput := CreateFile(PChar(AInput), GENERIC_READ, FILE_SHARE_READ, @mSecurity, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
  if mInput = INVALID_HANDLE_VALUE then
  begin
    RaiseLastOSError;
  end;
  mOutput := CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @mSecurity, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
  try
    FillChar(mStartup, SizeOf(mStartup), 0);
    mStartup.cb := SizeOf(mStartup);
    mStartup.dwFlags := STARTF_USESTDHANDLES;
    mStartup.hStdInput := mInput;
    mStartup.hStdOutput := mOutput;
    mStartup.hStdError := mOutput;
    mLine := TTextCommandLine.Join(AExecutable, AArguments);
    UniqueString(mLine);
    if not CreateProcess(PChar(AExecutable), PChar(mLine), nil, nil, True, CREATE_NO_WINDOW, nil,
      PChar(AWorkingDir), mStartup, mProcess) then
    begin
      RaiseLastOSError;
    end;
    try
      WaitForSingleObject(mProcess.hProcess, 120000);
      if not GetExitCodeProcess(mProcess.hProcess, Result) then
      begin
        Result := High(Cardinal);
      end;
    finally
      CloseHandle(mProcess.hThread);
      CloseHandle(mProcess.hProcess);
    end;
  finally
    CloseHandle(mInput);
    if mOutput <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(mOutput);
    end;
  end;
end;

/// <summary>Strom für git fast-import: ACount Commits auf main, jeder ändert eine von sieben Units; jeder 100.
/// nennt ATL-77, jeder 1000. ATL-770 (Treffer der groben Suche, die nicht zählen). Der Branch
/// feature/ATL-77-tracker steht zehn Commits vor dem Ende.</summary>
function FastImportStream(ACount: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
  mMessage, mContent: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 1 to ACount do
    begin
      if mIndex mod 100 = 0 then
      begin
        mMessage := Format('ATL-77 Schritt %d', [mIndex]);
      end
      else if mIndex mod 1000 = 550 then
      begin
        mMessage := Format('ATL-770 anderes Issue %d', [mIndex]);
      end
      else
      begin
        mMessage := Format('Commit %d', [mIndex]);
      end;
      mContent := Format('unit U%d;'#10'// Stand %d'#10'end.'#10, [mIndex mod 7, mIndex]);
      mBuilder.Append('commit refs/heads/main'#10);
      mBuilder.Append(Format('mark :%d'#10, [mIndex]));
      mBuilder.Append(Format('committer Atlas Test <test@example.org> %d +0000'#10, [1761000000 + mIndex * 60]));
      mBuilder.Append(Format('data %d'#10'%s'#10, [Length(mMessage), mMessage]));
      if mIndex > 1 then
      begin
        mBuilder.Append(Format('from :%d'#10, [mIndex - 1]));
      end;
      mBuilder.Append(Format('M 100644 inline src/U%d.pas'#10, [mIndex mod 7]));
      mBuilder.Append(Format('data %d'#10'%s'#10, [Length(mContent), mContent]));
    end;
    mBuilder.Append('reset refs/heads/feature/ATL-77-tracker'#10);
    mBuilder.Append(Format('from :%d'#10#10, [ACount - 10]));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

const
  cTenThousandcCommits = 10000;

/// <summary>Ergebnis über das erzeugte Repository: jeder hundertste Commit, sieben Units, ein Zweig.</summary>
procedure CheckTenThousandDevelopment(const ADevelopment: TAtlasIssueDevelopment);
begin
  Assert.AreEqual(cTenThousandcCommits div 100, Integer(Length(ADevelopment.Commits)), 'ATL-770 zählt nicht');
  Assert.IsFalse(ADevelopment.Truncated);
  Assert.AreEqual(7, ADevelopment.UnitCount, 'Vereinigung der Dateien');
  Assert.AreEqual(1, Integer(Length(ADevelopment.Branches)));
  Assert.AreEqual('feature/ATL-77-tracker', ADevelopment.Branches[0].Name);
  Assert.AreEqual('main', ADevelopment.Branches[0].Base);
  Assert.AreEqual(0, ADevelopment.Branches[0].Ahead);
  Assert.AreEqual(10, ADevelopment.Branches[0].Behind);
end;

procedure TAtlasIssueDevelopmentBenchmarkTests.TenThousandCommitsUnderTwoSeconds;
var
  mGit, mFolder, mStream: string;
  mRunner: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mRequest: TAtlasIssueDevelopmentRequest;
  mDevelopment: TAtlasIssueDevelopment;
  mWatch: TStopwatch;
  mFile: string;
begin
  mGit := TAtlasVcsTools.Find(TAtlasVcsKind.Git);
  if mGit = '' then
  begin
    // git nicht installiert; Prüfung übersprungen
    Exit;
  end;
  // Im Test erlaubt: Der Hauptthread des Testprogramms ist keine IDE.
  mRunner := TAtlasVcsProcessRunner.Create(True, nil);
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDev-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(mFolder);
  try
    Assert.AreEqual(0, mRunner.Run(mGit, ['init', '-q'], mFolder, 30000).ExitCode);
    mStream := TPath.Combine(mFolder, 'import.fi');
    TFile.WriteAllText(mStream, FastImportStream(cTenThousandcCommits), TEncoding.ASCII);
    Assert.AreEqual(Cardinal(0), RunWithInput(mGit, ['fast-import', '--quiet'], mFolder, mStream), 'fast-import');
    TFile.Delete(mStream);
    Assert.AreEqual(0, mRunner.Run(mGit, ['symbolic-ref', 'HEAD', 'refs/heads/main'], mFolder, 30000).ExitCode);
    Assert.AreEqual(0, mRunner.Run(mGit, ['checkout', '-q', '-f', 'main'], mFolder, 30000).ExitCode);

    mVcs := TAtlasVersionControl.Open(mFolder, TAtlasVcsProvider.Auto, mRunner);
    mRequest := TAtlasIssueDevelopmentRequest.Create('youtrack', 'ATL', 'ATL-77', TArray<string>.Create('main'),
      nil);
    mWatch := TStopwatch.StartNew;
    Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
      TAtlasIssueDevelopmentQuery.Collect(mVcs, mRequest, mDevelopment));
    mWatch.Stop;
    CheckTenThousandDevelopment(mDevelopment);
    mFile := mDevelopment.Commits[0].Files[0].Path;
    Assert.IsTrue(TFile.Exists(mFile), mFile);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, Format('%d ms für %d Commits', [mWatch.ElapsedMilliseconds,
      cTenThousandcCommits]));
  finally
    mVcs := nil;
    for mFile in TDirectory.GetFiles(mFolder, '*', TSearchOption.soAllDirectories) do
    begin
      {$WARN SYMBOL_PLATFORM OFF}
      TFile.SetAttributes(mFile, [TFileAttribute.faNormal]);
      {$WARN SYMBOL_PLATFORM ON}
    end;
    try
      TDirectory.Delete(mFolder, True);
    except
      on EInOutError do
        ;
      on EOSError do
        ;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueDevelopmentBenchmarkTests);

end.
