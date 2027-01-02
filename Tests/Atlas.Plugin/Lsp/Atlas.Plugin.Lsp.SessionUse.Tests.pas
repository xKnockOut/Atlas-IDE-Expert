unit Atlas.Plugin.Lsp.SessionUse.Tests;

// Nutzung der Serversitzung im Hintergrund (#4718): Die Sitzung wartet bei der Freigabe auf laufende Nutzer, spätere
// bekommen den Fehler einer beendeten Verbindung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSessionUseTests = class
  private
    FLog: string;
    /// <summary>Arbeit, die sich in FLog einträgt.</summary>
    function Logging: TProc;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Freigabe der Sitzung kehrt erst zurück, wenn die laufende Anfrage fertig ist.</summary>
    [Test]
    procedure SessionWaitsForRunningWork;
    /// <summary>Ein Auftrag, der erst nach dem Ende der Sitzung anläuft, fasst sie nicht mehr an.</summary>
    [Test]
    procedure WorkAfterEndIsRefused;
    /// <summary>Nie gestartete und gescheiterte Arbeit hält die Sitzung nicht fest.</summary>
    [Test]
    procedure SkippedAndFailedWorkDoNotBlock;
    /// <summary>Wächter: Wer die Sitzung im Hintergrund verwendet, tut es über TLspSession.Use.</summary>
    [Test]
    procedure BackgroundWorkUsesTheGuard;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session;

{ TLspSessionUseTests }

procedure TLspSessionUseTests.Setup;
begin
  FLog := '';
end;

procedure TLspSessionUseTests.TearDown;
begin
  FLog := '';
end;

function TLspSessionUseTests.Logging: TProc;
begin
  Result :=
    procedure
    begin
      FLog := FLog + 'Arbeit;';
    end;
end;

procedure TLspSessionUseTests.SessionWaitsForRunningWork;
const
  cWorkMs = 100;
var
  mSession: TLspSession;
  mStarted: TEvent;
  mWorker: TThread;
  mWork: TProc;
begin
  mStarted := TEvent.Create(nil, True, False, '');
  try
    mSession := TLspSession.Create(nil);
    mWork := mSession.Use.Guarded(
      procedure
      begin
        mStarted.SetEvent;
        TThread.Sleep(cWorkMs);
        FLog := FLog + 'Arbeit;';
      end);
    mWorker := TThread.CreateAnonymousThread(mWork);
    mWorker.FreeOnTerminate := False;
    try
      mWorker.Start;
      mStarted.WaitFor(INFINITE);
      mSession.Free;
      FLog := FLog + 'frei;';
      mWorker.WaitFor;
    finally
      mWorker.Free;
    end;
    Assert.AreEqual('Arbeit;frei;', FLog);
  finally
    mStarted.Free;
  end;
end;

procedure TLspSessionUseTests.WorkAfterEndIsRefused;
var
  mSession: TLspSession;
  mWork: TProc;
begin
  mSession := TLspSession.Create(nil);
  mWork := mSession.Use.Guarded(Logging());
  mSession.Free;
  Assert.WillRaise(
    procedure
    begin
      mWork();
    end, ELspClientError);
  Assert.AreEqual('', FLog);
end;

/// <summary>Arbeit, die scheitert; eigene Routine, damit sich der Rahmen des Tests nicht selbst festhält.</summary>
function Failing: TProc;
begin
  Result :=
    procedure
    begin
      raise EInvalidOpException.Create('x');
    end;
end;

procedure TLspSessionUseTests.SkippedAndFailedWorkDoNotBlock;
var
  mSession: TLspSession;
  mSkipped, mFailing: TProc;
begin
  mSession := TLspSession.Create(nil);
  try
    mSkipped := mSession.Use.Guarded(Logging());
    mFailing := mSession.Use.Guarded(Failing());
    Assert.WillRaise(
      procedure
      begin
        mFailing();
      end, EInvalidOpException);
  finally
    mSession.Free;
  end;
  Assert.IsTrue(Assigned(mSkipped));
  Assert.AreEqual('', FLog);
end;

/// <summary>Ordner Packages des Repositorys, in dem der Testlauf liegt; leer außerhalb.</summary>
function PackageSources: string;
const
  cProbe = 'Packages' + PathDelim + 'Atlas.Plugin' + PathDelim + 'Source';
var
  mFolder: string;
begin
  mFolder := ExtractFileDir(ParamStr(0));
  while not TDirectory.Exists(TPath.Combine(mFolder, cProbe)) do
  begin
    if ExtractFileDir(mFolder) = mFolder then
    begin
      Result := '';
      Exit;
    end;
    mFolder := ExtractFileDir(mFolder);
  end;
  Result := TPath.Combine(mFolder, 'Packages');
end;

/// <summary>Verwendet die Unit mit dem Text ASource die Sitzung im Hintergrund, aber nirgends Use?</summary>
function Unguarded(const ASource: string): Boolean;
const
  cBackground: array[0..8] of string = ('CreateAnonymousThread', 'TAtlasBackgroundRequest', 'TAtlasBackgroundQueue',
    'TAtlasBackgroundJobs', 'TAtlasThreadList', 'class(TThread)', 'FThreads.Start', 'TTask.', 'TAtlasGhostWork');
var
  mMark: string;
begin
  Result := False;
  if not ASource.Contains('TLspSession') or ASource.Contains('.Use.') or ASource.Contains('.Use;') then
  begin
    Exit;
  end;
  for mMark in cBackground do
  begin
    Result := Result or ASource.Contains(mMark);
  end;
end;

/// <summary>Braucht die Unit AFileName den Schutz nicht?</summary>
function Excepted(const AFileName: string): Boolean;
const
  // Auf sie wartet Base beim Ende der Sitzung: Hover und Parameterhilfe (SessionClosed, SessionClosing des Editors),
  // Probleme und Build-Auswahl (WaitStopped), eigene Befehle (IAtlasWorkSignal).
  // Der Schattentext rechnet mit TLspSession nur Spalten um, die Sitzung haben seine Anbieter.
  cNames: array[0..7] of string = ('Atlas.IDE.Editor.Hover.Hosting.Editor.pas',
    'Atlas.IDE.Editor.Hover.Hosting.EditorContent.pas', 'Atlas.IDE.Base.Adapters.ProblemsServer.pas',
    'Atlas.ToolsApi.Build.Target.pas', 'Atlas.IDE.Editor.Typing.Hosting.Ghost.pas',
    'Atlas.IDE.Editor.Signature.Providers.Server.pas', 'Atlas.IDE.Base.Shell.Session.Commands.pas',
    'Atlas.IDE.Base.Shell.Session.State.pas');
var
  mName: string;
begin
  Result := False;
  for mName in cNames do
  begin
    Result := Result or SameText(ExtractFileName(AFileName), mName);
  end;
end;

procedure TLspSessionUseTests.BackgroundWorkUsesTheGuard;
var
  mFolder, mFileName, mOffenders: string;
begin
  mFolder := PackageSources;
  if mFolder = '' then
  begin
    // Quelltexte nicht gefunden; Prüfung übersprungen
    Exit;
  end;
  mOffenders := '';
  for mFileName in TDirectory.GetFiles(mFolder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    if not Excepted(mFileName) and Unguarded(TFile.ReadAllText(mFileName, TEncoding.UTF8)) then
    begin
      mOffenders := mOffenders + ' ' + ExtractFileName(mFileName);
    end;
  end;
  Assert.AreEqual('', mOffenders, 'Die Sitzung im Hintergrund nur über TLspSession.Use verwenden');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSessionUseTests);

end.
