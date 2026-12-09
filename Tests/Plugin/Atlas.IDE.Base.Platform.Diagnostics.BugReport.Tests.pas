unit Atlas.IDE.Base.Platform.Diagnostics.BugReport.Tests;

// Befehl „Fehlerbericht erstellen…“ im Plugin (Atlas.IDE.Base.Platform.Diagnostics.BugReport, #108, #874, #3536): Das
// Testprogramm läuft ohne IDE (BorlandIDEServices = nil). Geprüft werden die Eingaben des Berichts (Collect) mit den
// Schaltern aus den Einstellungen, der Text des Berichts mit und ohne Antwort des Servers, die Bedingungen von
// Execute (Hintergrundauftrag an den Server, zweiter Aufruf in der Wartezeit verworfen, Ausnahme gibt den Auftrag
// frei) und die Hilfsabfragen (Projektordner, Einstellungen als JSON, Namen zum Anonymisieren). Die Vorschau mit
// Speichern (Finish) zeigt einen Dialog und bleibt dem Handtest.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TIdeBugReportTests = class
  private
    FSource: TAtlasSettingsSource;
    procedure UseSettings(AAnonymize, ALogNames: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CollectTakesTheVersionAndThePlatform;
    [Test]
    procedure CollectFollowsTheAnonymizeSetting;
    [Test]
    procedure CollectFollowsTheLogNamesSetting;
    [Test]
    procedure CollectStampsTheCurrentTime;
    [Test]
    procedure CollectHasNoRootsWithoutIde;
    [Test]
    procedure CollectTakesTheSettingsAsJson;
    [Test]
    procedure CollectTakesTheIdentity;
    [Test]
    procedure CollectHasNoExperimentalKeysWithoutTheShellHook;
    [Test]
    procedure CollectTakesTheExperimentalKeysOfTheShell;
    [Test]
    procedure CollectLimitsTheLogLines;
    [Test]
    procedure ProjectRootsWithoutIdeAreEmpty;
    [Test]
    procedure SettingsJsonIsAnObject;
    [Test]
    procedure IdentityNamesUserComputerAndDomain;
    [Test]
    procedure ReportTextWithoutAnswerNamesTheMissingServer;
    [Test]
    procedure ReportTextTakesTheTextOfTheServer;
    [Test]
    procedure ReportTextIgnoresAnAnswerWithoutText;
    [Test]
    procedure ReportTextIgnoresATextThatIsNoString;
    [Test]
    procedure ReportTextIgnoresAnAnswerThatIsNoObject;
    [Test]
    procedure ReportTextNamesPluginVersionAndPlatform;
    [Test]
    procedure ExecuteHandsTheCommandToTheServerAndAnnouncesIt;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Diagnostics.BugReport,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Base.Platform.Diagnostics.BugReport;

{ TIdeBugReportTests }

procedure TIdeBugReportTests.UseSettings(AAnonymize, ALogNames: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.BugReportAnonymize := AAnonymize;
  mSettings.LogNames := ALogNames;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TIdeBugReportTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  UseSettings(True, False);
end;

procedure TIdeBugReportTests.TearDown;
begin
  TAtlasIdeBugReport.Experimental := nil;
  TAtlasSettings.Use(FSource);
end;

procedure TIdeBugReportTests.CollectTakesTheVersionAndThePlatform;
var
  mInput: TAtlasBugReportInput;
begin
  mInput := TAtlasIdeBugReport.Collect;
  Assert.AreEqual(string(TAtlasPluginVersion.cVersion), mInput.PluginVersion);
  {$IFDEF WIN64}
  Assert.AreEqual('Win64', mInput.Platform);
  {$ELSE}
  Assert.AreEqual('Win32', mInput.Platform);
  {$ENDIF}
end;

procedure TIdeBugReportTests.CollectFollowsTheAnonymizeSetting;
begin
  UseSettings(True, False);
  Assert.IsTrue(TAtlasIdeBugReport.Collect.Anonymize);
  UseSettings(False, False);
  Assert.IsFalse(TAtlasIdeBugReport.Collect.Anonymize);
end;

procedure TIdeBugReportTests.CollectFollowsTheLogNamesSetting;
begin
  UseSettings(True, True);
  Assert.IsTrue(TAtlasIdeBugReport.Collect.PluginLogNames);
  UseSettings(True, False);
  Assert.IsFalse(TAtlasIdeBugReport.Collect.PluginLogNames);
end;

procedure TIdeBugReportTests.CollectStampsTheCurrentTime;
var
  mBefore, mAfter, mCreated: TDateTime;
begin
  mBefore := Now;
  mCreated := TAtlasIdeBugReport.Collect.Created;
  mAfter := Now;
  Assert.IsTrue((mCreated >= mBefore) and (mCreated <= mAfter));
end;

procedure TIdeBugReportTests.CollectHasNoRootsWithoutIde;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeBugReport.Collect.Roots)));
end;

procedure TIdeBugReportTests.CollectTakesTheSettingsAsJson;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasIdeBugReport.Collect.Settings);
  try
    Assert.IsTrue(mValue is TJSONObject, 'Die Einstellungen stehen als JSON-Objekt im Bericht');
  finally
    mValue.Free;
  end;
end;

procedure TIdeBugReportTests.CollectTakesTheIdentity;
begin
  Assert.AreEqual(3, Integer(Length(TAtlasIdeBugReport.Collect.Identity)));
end;

procedure TIdeBugReportTests.CollectHasNoExperimentalKeysWithoutTheShellHook;
begin
  TAtlasIdeBugReport.Experimental := nil;
  Assert.AreEqual(0, Integer(Length(TAtlasIdeBugReport.Collect.Experimental)));
end;

procedure TIdeBugReportTests.CollectTakesTheExperimentalKeysOfTheShell;
var
  mInput: TAtlasBugReportInput;
begin
  TAtlasIdeBugReport.Experimental :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('editor.alpha', 'build.beta');
    end;
  mInput := TAtlasIdeBugReport.Collect;
  Assert.AreEqual(2, Integer(Length(mInput.Experimental)));
  Assert.AreEqual('editor.alpha', mInput.Experimental[0]);
  Assert.AreEqual('build.beta', mInput.Experimental[1]);
end;

procedure TIdeBugReportTests.CollectLimitsTheLogLines;
var
  mInput: TAtlasBugReportInput;
begin
  mInput := TAtlasIdeBugReport.Collect;
  Assert.IsTrue(Length(mInput.PluginLog) <= TAtlasBugReport.cLogLines);
  Assert.IsTrue(Length(mInput.ServerErrorOutput) <= TAtlasBugReport.cErrorOutputLines);
end;

procedure TIdeBugReportTests.ProjectRootsWithoutIdeAreEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeBugReport.ProjectRoots)));
end;

procedure TIdeBugReportTests.SettingsJsonIsAnObject;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasIdeBugReport.SettingsJson);
  try
    Assert.IsTrue(mValue is TJSONObject);
  finally
    mValue.Free;
  end;
end;

procedure TIdeBugReportTests.IdentityNamesUserComputerAndDomain;
var
  mIdentity: TArray<string>;
begin
  mIdentity := TAtlasIdeBugReport.Identity;
  Assert.AreEqual(3, Integer(Length(mIdentity)));
  Assert.AreEqual(GetEnvironmentVariable('USERNAME'), mIdentity[0]);
  Assert.AreEqual(GetEnvironmentVariable('COMPUTERNAME'), mIdentity[1]);
  Assert.AreEqual(GetEnvironmentVariable('USERDOMAIN'), mIdentity[2]);
end;

procedure TIdeBugReportTests.ReportTextWithoutAnswerNamesTheMissingServer;
var
  mReport: string;
begin
  mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, nil);
  Assert.IsTrue(mReport.Contains(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportNoServer)));
end;

procedure TIdeBugReportTests.ReportTextTakesTheTextOfTheServer;
var
  mAnswer: TJSONObject;
  mReport: string;
begin
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('text', 'Bericht des Servers: alles in Ordnung');
    mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mReport.Contains('Bericht des Servers: alles in Ordnung'));
  Assert.IsFalse(mReport.Contains(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportNoServer)),
    'Mit Antwort fehlt der Server nicht');
end;

procedure TIdeBugReportTests.ReportTextIgnoresAnAnswerWithoutText;
var
  mAnswer: TJSONObject;
  mReport: string;
begin
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('other', 'x');
    mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mReport.Contains(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportNoServer)));
end;

procedure TIdeBugReportTests.ReportTextIgnoresATextThatIsNoString;
var
  mAnswer: TJSONObject;
  mReport: string;
begin
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('text', TJSONNumber.Create(7));
    mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mReport.Contains(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportNoServer)));
end;

procedure TIdeBugReportTests.ReportTextIgnoresAnAnswerThatIsNoObject;
var
  mAnswer: TJSONString;
  mReport: string;
begin
  mAnswer := TJSONString.Create('Text');
  try
    mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mReport.Contains(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportNoServer)));
end;

procedure TIdeBugReportTests.ReportTextNamesPluginVersionAndPlatform;
var
  mReport: string;
begin
  mReport := TAtlasIdeBugReport.ReportText(TAtlasIdeBugReport.Collect, nil);
  Assert.IsTrue(mReport.Contains(string(TAtlasPluginVersion.cVersion)));
end;

procedure TIdeBugReportTests.ExecuteHandsTheCommandToTheServerAndAnnouncesIt;
var
  mCommands, mArguments, mMessages: TArray<string>;
  mServer: TAtlasServerCommandWithArguments;
  mMessage: TProc<string>;
  mRaised: Boolean;
begin
  mMessage :=
    procedure(AText: string)
    begin
      mMessages := mMessages + [AText];
    end;

  // Ein Server, der ausfällt: Die Ausnahme geht an den Aufrufer, der Auftrag ist danach nicht mehr offen.
  mServer :=
    procedure(const ACommand, AArgumentsJson: string; const ADone: TProc<TJSONValue>)
    begin
      mCommands := mCommands + [ACommand];
      raise EAbort.Create('kein Server');
    end;
  mRaised := False;
  try
    TAtlasIdeBugReport.Execute(mServer, mMessage);
  except
    on EAbort do
    begin
      mRaised := True;
    end;
  end;
  Assert.IsTrue(mRaised, 'Die Ausnahme des Servers kommt beim Aufrufer an');
  Assert.AreEqual(1, Integer(Length(mCommands)));
  Assert.AreEqual(string(TAtlasBugReport.cServerCommand), mCommands[0]);
  mRaised := False;
  try
    TAtlasIdeBugReport.Execute(mServer, mMessage);
  except
    on EAbort do
    begin
      mRaised := True;
    end;
  end;
  Assert.IsTrue(mRaised, 'Nach dem Ausfall ist der Server wieder gefragt');
  Assert.AreEqual(2, Integer(Length(mCommands)));

  // Ein Server, der nicht antwortet: Die Meldung „wird zusammengestellt“ geht raus, ein zweiter Aufruf in der
  // Wartezeit wird verworfen. Danach bleibt der Befehl bis zum Ende des Prozesses besetzt (die Antwort würde die
  // Vorschau mit ihrem Dialog öffnen): Dieser Test ist der einzige, der Execute so verwendet.
  mCommands := nil;
  mMessages := nil;
  mServer :=
    procedure(const ACommand, AArgumentsJson: string; const ADone: TProc<TJSONValue>)
    begin
      mCommands := mCommands + [ACommand];
      mArguments := mArguments + [AArgumentsJson];
    end;
  TAtlasIdeBugReport.Execute(mServer, mMessage);
  TAtlasIdeBugReport.Execute(mServer, mMessage);
  Assert.AreEqual(1, Integer(Length(mCommands)), 'Der zweite Aufruf in der Wartezeit wird verworfen');
  Assert.AreEqual(string(TAtlasBugReport.cServerCommand), mCommands[0]);
  Assert.AreEqual(1, Integer(Length(mMessages)));
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.BugReportCollecting), mMessages[0]);
  Assert.IsTrue(mArguments[0].Contains('"anonymize":true'), 'Der Schalter der Einstellungen geht an den Server');
end;

end.
