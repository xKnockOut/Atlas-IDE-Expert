/// <summary>Tests von Mcp.Internals.IdeBuilds.</summary>
unit Mcp.Internals.IdeBuilds.Tests;

// Tests für build_project über die laufende IDE (#261). Die Rolle des Plugins
// spielt der Warte-Rückruf: Er übernimmt den Auftrag und antwortet im Format
// von Atlas.IDE.Assistants.Access.Internals.BuildInbox.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpIdeBuildsTests = class
  private
    FInbox: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsIdeEntry;
    [Test]
    procedure PicksActiveProjectUnderRoot;
    [Test]
    procedure PicksProjectByName;
    [Test]
    procedure ExplainsWhenNoIdeHasTheProject;
    /// <summary>#2895: Projekt in keiner IDE offen, aber unter dem Arbeitsordner: nach Zustimmung die IDE mit dem
    /// aktiven Projekt unter dem Arbeitsordner und die Datei.</summary>
    [Test]
    procedure OpensProjectAfterConsent;
    [Test]
    procedure KeepsReasonWhenConsentIsMissing;
    /// <summary>#3932: Das gleichnamige Projekt des Benutzers ist nicht das der Arbeitskopie; die IDE soll die Kopie
    /// öffnen, und zwar die mit dem Arbeitsordner.</summary>
    [Test]
    procedure CopyIsNotTheProjectOfTheUser;
    /// <summary>Ist genau die Kopie schon offen, gilt diese IDE ohne Rückfrage.</summary>
    [Test]
    procedure OpenCopyNeedsNoConsent;
    /// <summary>Ohne Zustimmung bleibt das Projekt der Arbeitskopie zu, die Antwort nennt den Grund.</summary>
    [Test]
    procedure CopyWithoutConsentGivesReason;
    [Test]
    procedure OpenPolicyDecides;
    [Test]
    procedure AskAsksWithProjectName;
    [Test]
    procedure ReportsBuildOfThePlugin;
    /// <summary>Bau eines Stands (#3932): Die IDE soll das Projekt danach schließen.</summary>
    [Test]
    procedure TemporaryBuildClosesProject;
    [Test]
    procedure ReportsRefusal;
    /// <summary>Eine beschäftigte IDE lehnt nicht ab: Der Auftrag gilt als nicht angenommen, der Aufrufer darf später
    /// fragen (#3932).</summary>
    [Test]
    procedure BusyIdeDidNotTakeTheRequest;
    [Test]
    procedure WithdrawsWhenNobodyTakesTheRequest;
    [Test]
    procedure TimesOutWhenTakenButNeverAnswered;
    /// <summary>#2616: Läuft ein Build eines anderen Assistenten, nennt die Ablehnung ihn.</summary>
    [Test]
    procedure RefusalNamesAssistantOfRunningBuild;
    /// <summary>Ein Punkt im Projektnamen ist keine Endung: Atlas.Tests meint nicht Atlas (#4585).</summary>
    [Test]
    procedure PickKeepsDottedProjectName;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Internals.BuildTools,
  Atlas.Text.AssistantOrigin.Contract,
  Mcp.Internals.IdeInbox,
  Mcp.Internals.IdeBuilds,
  Mcp.Internals.Confirm,
  Mcp.Internals.IdeInbox.Tests;

const
  /// <summary>Antwort des Plugins wie TAtlasBuildInbox.SuccessText (Zeilen und Spalten 1-basiert).</summary>
  cPluginAnswer = '{"ok":true,"build":{"project":"C:\\P\\App.dproj","kind":"make","configuration":"Debug",' +
    '"platform":"Win32","success":false,"durationMs":1200,"finishedAt":"2026-10-16T10:00:00.000+02:00",' +
    '"requestedBy":"mcp","messages":[{"file":"C:\\P\\Main.pas","line":12,"column":3,"severity":"error",' +
    '"code":"E2003","text":"Undeklarierter Bezeichner: ''Foo''"}]}}';

var
  Now_: Int64;

function Clock: Int64;
begin
  Result := Now_;
end;

/// <summary>Wie das Plugin: Auftrag übernehmen (umbenennen), lesen und mit AAnswer beantworten.</summary>
function Plugin(const AInbox, AAnswer: string; out ARequest: string): Boolean;
var
  mRequest: string;
begin
  Result := False;
  if not TDirectory.Exists(AInbox) then
  begin
    Exit;
  end;
  for mRequest in TDirectory.GetFiles(AInbox, '*.json') do
  begin
    if not mRequest.EndsWith('.result.json') then
    begin
      RenameFile(mRequest, ChangeFileExt(mRequest, '.taken'));
      ARequest := TFile.ReadAllText(ChangeFileExt(mRequest, '.taken'), TEncoding.UTF8);
      if AAnswer <> '' then
      begin
        TFile.WriteAllText(ChangeFileExt(mRequest, '') + '.result.json', AAnswer, TEncoding.UTF8);
      end;
      Exit(True);
    end;
  end;
end;

function Ide(APid: Cardinal; const AProjects: TArray<string>; const AActive: string): TMcpIdeEntry;
begin
  Result := Default(TMcpIdeEntry);
  Result.Pid := APid;
  Result.Projects := AProjects;
  Result.ActiveProject := AActive;
end;

function Request(const AProject, AMode: string): TMcpIdeBuildRequest;
begin
  Result := Default(TMcpIdeBuildRequest);
  Result.Project := AProject;
  Result.Mode := AMode;
end;

function Candidates(const AFiles: TArray<string>): TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    begin
      Result := AFiles;
    end;
end;

function Consent(AValue: Boolean): TMcpMayOpenFunc;
begin
  Result :=
    function(const AProjectFile: string; out AReason: string): Boolean
    begin
      AReason := 'abgelehnt';
      Result := AValue;
    end;
end;

var
  /// <summary>Zuletzt gestellte Frage von Chooser.</summary>
  GAsked: string;

function Chooser(AChoice: Integer): TMcpChooseFunc;
begin
  GAsked := '';
  Result :=
    function(const AText: string; const AOptions: TArray<string>): Integer
    begin
      GAsked := AText;
      Result := AChoice;
    end;
end;

{ TMcpIdeBuildsTests }

procedure TMcpIdeBuildsTests.Setup;
begin
  FInbox := TMcpIdeBuilds.InboxOf(TPath.Combine(TPath.GetTempPath, 'Atlas-IdeBuilds-' + IntToStr(Random(MaxInt))),
    42);
  Now_ := 0;
end;

procedure TMcpIdeBuildsTests.TearDown;
begin
  RemoveTestInbox(FInbox);
end;

procedure TMcpIdeBuildsTests.ReadsIdeEntry;
var
  mEntry: TMcpIdeEntry;
begin
  Assert.IsTrue(TMcpIdeBuilds.ParseEntry('{"pid": 4711, "files": [], "open": [], ' +
    '"projects": ["C:\\P\\App.dproj", "C:\\P\\Lib.dproj"], "activeProject": "C:\\P\\App.dproj"}', mEntry));
  Assert.AreEqual(Cardinal(4711), mEntry.Pid);
  Assert.AreEqual(2, Integer(Length(mEntry.Projects)));
  Assert.AreEqual('C:\P\Lib.dproj', mEntry.Projects[1]);
  Assert.AreEqual('C:\P\App.dproj', mEntry.ActiveProject);
  // Älteres Plugin ohne Projekte: Eintrag ja, Projekte leer.
  Assert.IsTrue(TMcpIdeBuilds.ParseEntry('{"pid": 1, "files": []}', mEntry));
  Assert.AreEqual(0, Integer(Length(mEntry.Projects)));
  Assert.IsFalse(TMcpIdeBuilds.ParseEntry('{"files": []}', mEntry));
  Assert.IsFalse(TMcpIdeBuilds.ParseEntry('kaputt', mEntry));
end;

procedure TMcpIdeBuildsTests.PicksActiveProjectUnderRoot;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.Pick([Ide(1, ['C:\Other\X.dproj'], 'C:\Other\X.dproj'),
    Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', '', mPid, mProject, mReason));
  Assert.AreEqual(Cardinal(2), mPid);
  Assert.AreEqual('C:\P\App.dproj', mProject);
  Assert.IsFalse(TMcpIdeBuilds.Pick([Ide(1, ['C:\Other\X.dproj'], 'C:\Other\X.dproj')], 'C:\P', '', mPid, mProject,
    mReason));
  Assert.IsTrue(Pos('aktives Projekt', mReason) > 0, mReason);
end;

procedure TMcpIdeBuildsTests.PicksProjectByName;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  // Dateiname, Name ohne Endung und voller Pfad; nicht aktive Projekte zählen auch.
  Assert.IsTrue(TMcpIdeBuilds.Pick([Ide(7, ['C:\P\App.dproj', 'C:\P\Lib\Lib.dproj'], 'C:\P\App.dproj')], 'C:\P',
    'Lib.dproj', mPid, mProject, mReason));
  Assert.AreEqual('C:\P\Lib\Lib.dproj', mProject);
  Assert.IsTrue(TMcpIdeBuilds.Pick([Ide(7, ['C:\P\App.dproj'], '')], 'C:\P', 'app', mPid, mProject, mReason));
  Assert.AreEqual('C:\P\App.dproj', mProject);
  Assert.IsTrue(TMcpIdeBuilds.Pick([Ide(7, ['C:\P\App.dproj'], '')], 'C:\P', 'C:\P\App.dproj', mPid, mProject, mReason));
  Assert.AreEqual(Cardinal(7), mPid);
end;

procedure TMcpIdeBuildsTests.ExplainsWhenNoIdeHasTheProject;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  Assert.IsFalse(TMcpIdeBuilds.Pick(nil, 'C:\P', 'App', mPid, mProject, mReason));
  Assert.IsTrue(Pos('Keine RAD-Studio-IDE', mReason) > 0, mReason);
  Assert.IsFalse(TMcpIdeBuilds.Pick([Ide(7, ['C:\P\App.dproj'], '')], 'C:\P', 'Kasse', mPid, mProject, mReason));
  Assert.IsTrue(Pos('Kasse', mReason) > 0, mReason);
  Assert.AreEqual(Cardinal(0), mPid);
end;

procedure TMcpIdeBuildsTests.OpensProjectAfterConsent;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.PickOrOpen([Ide(1, ['C:\Other\X.dproj'], 'C:\Other\X.dproj'),
    Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'AppTests',
    Candidates(TArray<string>.Create('C:\P\App.dproj', 'C:\P\Tests\AppTests.dproj')), Consent(True), mPid,
    mProject, mReason), mReason);
  Assert.AreEqual(Cardinal(2), mPid);
  Assert.AreEqual('C:\P\Tests\AppTests.dproj', mProject);
  // Offen ist offen: Pick gewinnt, ohne zu fragen.
  Assert.IsTrue(TMcpIdeBuilds.PickOrOpen([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'App',
    Candidates(nil), Consent(False), mPid, mProject, mReason));
  Assert.AreEqual('C:\P\App.dproj', mProject);
end;

procedure TMcpIdeBuildsTests.KeepsReasonWhenConsentIsMissing;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  Assert.IsFalse(TMcpIdeBuilds.PickOrOpen([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'AppTests',
    Candidates(TArray<string>.Create('C:\P\Tests\AppTests.dproj')), Consent(False), mPid, mProject, mReason));
  Assert.AreEqual('abgelehnt', mReason);
  // Ohne Zustimmungsweg wie bisher: nur Pick.
  Assert.IsFalse(TMcpIdeBuilds.PickOrOpen([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'AppTests',
    Candidates(TArray<string>.Create('C:\P\Tests\AppTests.dproj')), nil, mPid, mProject, mReason));
  Assert.IsTrue(Pos('AppTests', mReason) > 0, mReason);
  // Datei gibt es nicht: Grund von Pick.
  Assert.IsFalse(TMcpIdeBuilds.PickOrOpen([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'Kasse',
    Candidates(TArray<string>.Create('C:\P\Tests\AppTests.dproj')), Consent(True), mPid, mProject, mReason));
  Assert.IsTrue(Pos('Kasse', mReason) > 0, mReason);
end;

procedure TMcpIdeBuildsTests.CopyIsNotTheProjectOfTheUser;
var
  mPid: Cardinal;
  mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.PickCopy([Ide(1, ['C:\Other\X.dproj'], 'C:\Other\X.dproj'),
    Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P', 'D:\Temp\copy\App.dproj', Consent(True), mPid, mReason),
    mReason);
  Assert.AreEqual(Cardinal(2), mPid);
  // Ohne Zustimmung nicht: Vorher traf der Name das Projekt des Benutzers, ganz ohne Frage.
  Assert.IsFalse(TMcpIdeBuilds.PickCopy([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P',
    'D:\Temp\copy\App.dproj', Consent(False), mPid, mReason));
  Assert.AreEqual('abgelehnt', mReason);
  Assert.AreEqual(Cardinal(0), mPid);
end;

procedure TMcpIdeBuildsTests.OpenCopyNeedsNoConsent;
var
  mPid: Cardinal;
  mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.PickCopy([Ide(1, ['C:\P\App.dproj'], 'C:\P\App.dproj'),
    Ide(3, ['D:\Temp\COPY\App.dproj'], '')], 'C:\P', 'D:\Temp\copy\App.dproj', Consent(False), mPid, mReason),
    mReason);
  Assert.AreEqual(Cardinal(3), mPid);
end;

procedure TMcpIdeBuildsTests.CopyWithoutConsentGivesReason;
var
  mPid: Cardinal;
  mReason: string;
begin
  Assert.IsFalse(TMcpIdeBuilds.PickCopy(nil, 'C:\P', 'D:\Temp\copy\App.dproj', Consent(True), mPid, mReason));
  Assert.IsTrue(mReason <> '');
  Assert.IsFalse(TMcpIdeBuilds.PickCopy([Ide(2, ['C:\P\App.dproj'], 'C:\P\App.dproj')], 'C:\P',
    'D:\Temp\copy\App.dproj', nil, mPid, mReason));
  Assert.IsTrue(Pos('App.dproj', mReason) > 0, mReason);
end;

procedure TMcpIdeBuildsTests.OpenPolicyDecides;
var
  mReason: string;
begin
  Assert.AreEqual(Ord(TMcpOpenProjects.Always), Ord(TMcpIdeBuilds.OpenPolicyOf('always')));
  Assert.AreEqual(Ord(TMcpOpenProjects.Never), Ord(TMcpIdeBuilds.OpenPolicyOf('never')));
  Assert.AreEqual(Ord(TMcpOpenProjects.Ask), Ord(TMcpIdeBuilds.OpenPolicyOf('')));
  Assert.IsTrue(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Always, 'C:\P\A.dproj', Chooser(1), mReason));
  Assert.AreEqual('', GAsked, 'always fragt nicht');
  Assert.IsFalse(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Never, 'C:\P\A.dproj', Chooser(0), mReason));
  Assert.IsTrue(Pos('never', mReason) > 0, mReason);
  Assert.AreEqual('', GAsked, 'never fragt nicht');
  Assert.IsFalse(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Ask, 'C:\P\A.dproj', nil, mReason));
  Assert.IsTrue(Pos('always', mReason) > 0, mReason);
end;

procedure TMcpIdeBuildsTests.AskAsksWithProjectName;
var
  mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Ask, 'C:\P\A.dproj', Chooser(0), mReason));
  Assert.IsTrue(Pos('A.dproj', GAsked) > 0, GAsked);
  Assert.IsFalse(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Ask, 'C:\P\A.dproj', Chooser(1), mReason));
  Assert.IsTrue(Pos('A.dproj', mReason) > 0, mReason);
  Assert.IsFalse(TMcpIdeBuilds.MayOpen(TMcpOpenProjects.Ask, 'C:\P\A.dproj', Chooser(TMcpConfirm.cNoAnswer),
    mReason));
  GAsked := '';
end;

procedure TMcpIdeBuildsTests.ReportsBuildOfThePlugin;
var
  mBuildText, mReason, mSeen: string;
  mJson: TJSONValue;
  mBuild: TIdeBuild;
  mWanted: TMcpIdeBuildRequest;
begin
  mWanted := Request('C:\P\App.dproj', 'Build');
  mWanted.Configuration := 'Release';
  mWanted.Origin := TAtlasAssistantOrigin.Make('Assistent A', '3f2a');
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.Done, TMcpIdeBuilds.Send(FInbox, mWanted,
    procedure
    begin
      Inc(Now_, 100);
      Plugin(FInbox, cPluginAnswer, mSeen);
    end, Clock, mBuildText, mReason), mReason);
  mJson := TJSONObject.ParseJSONValue(mSeen);
  try
    Assert.AreEqual('C:\P\App.dproj', mJson.GetValue<string>('project'));
    Assert.AreEqual('build', mJson.GetValue<string>('mode'), 'klein geschrieben');
    Assert.AreEqual('Release', mJson.GetValue<string>('configuration'));
    Assert.AreEqual('', mJson.GetValue<string>('platform'));
    // Herkunft (#2616).
    Assert.AreEqual('Assistent A', mJson.GetValue<string>('client'));
    Assert.AreEqual('3f2a', mJson.GetValue<string>('session'));
    Assert.IsNull(mJson.FindValue('temporary'), 'gewöhnlicher Bau lässt das Projekt offen');
  finally
    mJson.Free;
  end;
  // Das Ergebnis hat das Format von get_last_build.
  Assert.IsTrue(TMcpBuildTools.FromFileText(mBuildText, mBuild));
  Assert.AreEqual('mcp', mBuild.RequestedBy);
  Assert.AreEqual(1, Integer(Length(mBuild.Messages)));
  Assert.AreEqual(11, mBuild.Messages[0].Line);
  Assert.AreEqual(Ord(TCompilerSeverity.Error), Ord(mBuild.Messages[0].Severity));
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(FInbox, '*.result.json'))), 'Antwort gelesen und gelöscht');
end;

procedure TMcpIdeBuildsTests.TemporaryBuildClosesProject;
var
  mRequest: TMcpIdeBuildRequest;
begin
  mRequest := Request('C:\P\App.dproj', 'make');
  mRequest.Temporary := True;
  Assert.Contains(TMcpIdeBuilds.RequestText(mRequest), '"temporary":true');
end;

procedure TMcpIdeBuildsTests.BusyIdeDidNotTakeTheRequest;
var
  mBuildText, mReason, mSeen: string;
begin
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.NotTaken,
    TMcpIdeBuilds.Send(FInbox, Request('C:\P\App.dproj', 'make'),
    procedure
    begin
      Inc(Now_, 100);
      Plugin(FInbox, '{"ok":false,"busy":true,"reason":"In der IDE läuft der Debugger"}', mSeen);
    end, Clock, mBuildText, mReason));
  Assert.AreEqual('In der IDE läuft der Debugger', mReason);
end;

procedure TMcpIdeBuildsTests.ReportsRefusal;
var
  mBuildText, mReason, mSeen: string;
begin
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.Refused,
    TMcpIdeBuilds.Send(FInbox, Request('C:\P\App.dproj', 'make'),
    procedure
    begin
      Inc(Now_, 100);
      Plugin(FInbox, '{"ok":false,"reason":"In der IDE läuft der Debugger"}', mSeen);
    end, Clock, mBuildText, mReason));
  Assert.AreEqual('In der IDE läuft der Debugger', mReason);
  Assert.AreEqual('', mBuildText);
end;

procedure TMcpIdeBuildsTests.WithdrawsWhenNobodyTakesTheRequest;
var
  mBuildText, mReason: string;
begin
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.NotTaken,
    TMcpIdeBuilds.Send(FInbox, Request('C:\P\App.dproj', 'make'),
    procedure
    begin
      Inc(Now_, 100);
    end, Clock, mBuildText, mReason));
  Assert.IsNotEmpty(mReason);
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(FInbox))), 'Auftrag zurückgezogen');
end;

procedure TMcpIdeBuildsTests.TimesOutWhenTakenButNeverAnswered;
var
  mBuildText, mReason, mSeen: string;
begin
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.TimedOut,
    TMcpIdeBuilds.Send(FInbox, Request('C:\P\App.dproj', 'check'), TMcpIdeWaiting.Make(
    procedure
    begin
      Inc(Now_, 1000);
      Plugin(FInbox, '', mSeen);
    end, Clock, 5000, 3000), mBuildText, mReason));
  Assert.IsNotEmpty(mReason);
  Assert.IsTrue(TMcpIdeBuilds.ModeValid('Check'));
  Assert.IsFalse(TMcpIdeBuilds.ModeValid('clean'));
end;

procedure TMcpIdeBuildsTests.RefusalNamesAssistantOfRunningBuild;
var
  mBuildText, mReason: string;
  mOrigin: TAtlasAssistantOrigin;
begin
  // Kein übernommener Auftrag: allgemeiner Grund.
  Assert.IsFalse(TMcpIdeBuilds.RunningFor(FInbox, mOrigin));
  // Das Plugin baut gerade für Assistent B (übernommen, noch ohne Antwort).
  ForceDirectories(FInbox);
  TFile.WriteAllText(TPath.Combine(FInbox, 'laufend.taken'),
    '{"project":"C:\\P\\App.dproj","mode":"make","client":"Assistent B","session":"a91b"}', TEncoding.UTF8);
  Assert.IsTrue(TMcpIdeBuilds.RunningFor(FInbox, mOrigin));
  Assert.AreEqual('Assistent B', mOrigin.Client);
  Assert.AreEqual<TMcpIdeBuildOutcome>(TMcpIdeBuildOutcome.NotTaken,
    TMcpIdeBuilds.Send(FInbox, Request('C:\P\App.dproj', 'make'),
    procedure
    begin
      Inc(Now_, 100);
    end, Clock, mBuildText, mReason));
  Assert.IsTrue(mReason.Contains('Assistent B · a91b'), mReason);
  // Beantwortet: läuft nicht mehr.
  TFile.WriteAllText(TPath.Combine(FInbox, 'laufend.result.json'), '{"ok":true}', TEncoding.UTF8);
  Assert.IsFalse(TMcpIdeBuilds.RunningFor(FInbox, mOrigin));
end;

procedure TMcpIdeBuildsTests.PickKeepsDottedProjectName;
var
  mPid: Cardinal;
  mProject, mReason: string;
begin
  Assert.IsTrue(TMcpIdeBuilds.Pick([Ide(7, ['C:\P\Atlas.dproj', 'C:\P\Atlas.Tests.dproj'], '')], 'C:\P',
    'Atlas.Tests', mPid, mProject, mReason), mReason);
  Assert.AreEqual('C:\P\Atlas.Tests.dproj', mProject);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpIdeBuildsTests);

end.
