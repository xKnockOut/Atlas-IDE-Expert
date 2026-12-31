unit Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter.Tests;

// Tests des Melders „Fehlalarm melden …“ (#2604) über die Dienste der Shell: nur mit problems.reportFalseAlarm,
// ohne Regel oder Datei nur die Meldung, sonst atlas.server.minimalCase mit Datei, Regel und Stelle; die Antwort
// öffnet den Dialog (mit Neuanfrage ohne ersetzte Namen), eine leere meldet den Fehlschlag; startet der Befehl
// nicht, meldet der Melder „kein Server“.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.FalseAlarm.Contract,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasFalseAlarmReporterTests = class
  private
    FEnabled: Boolean;
    FStarted: Boolean;
    FTopFile: string;
    FCommand: string;
    FArguments: string;
    FAsked: Integer;
    FDone: TProc<string>;
    FMessages: TArray<string>;
    FShown: Integer;
    FSession: TAtlasFalseAlarmSession;
    function Services: TAtlasFalseAlarmServices;
    class function Place(const AFileName, ARule: string): TAtlasRuleFindingPlace; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffWithoutSetting;
    [Test]
    procedure NoRuleOnlyTellsSo;
    [Test]
    procedure NoFileOnlyTellsSo;
    [Test]
    procedure AsksServerForTheCase;
    [Test]
    procedure TopEditorFileWithoutPlaceFile;
    [Test]
    procedure AnswerShowsDialog;
    [Test]
    procedure EmptyAnswerReportsFailure;
    [Test]
    procedure NoServerTellsSo;
    [Test]
    procedure RebuildAsksWithoutReplacedNames;
    [Test]
    procedure RebuildWithoutServerFails;
  end;

implementation

uses
  Atlas.IDE.Rules.FalseAlarm.Internals.Report,
  Atlas.IDE.Rules.FalseAlarm.Providers.Text;

const
  cAnswer = '{"text":"procedure A;\nbegin\nend;","firesStill":true,"reduced":true,"checks":5,"originalLines":40,' +
    '"lines":3,"findingLine":1,"findingMessage":"Leer","routine":"A"}';

{ TAtlasFalseAlarmReporterTests }

procedure TAtlasFalseAlarmReporterTests.Setup;
begin
  FEnabled := True;
  FStarted := True;
  FTopFile := 'C:\P\Top.pas';
  FCommand := '';
  FArguments := '';
  FAsked := 0;
  FDone := nil;
  FMessages := nil;
  FShown := 0;
  FSession := Default(TAtlasFalseAlarmSession);
end;

procedure TAtlasFalseAlarmReporterTests.TearDown;
begin
  FTopFile := '';
  FCommand := '';
  FArguments := '';
  FDone := nil;
  FMessages := nil;
  FSession := Default(TAtlasFalseAlarmSession);
end;

function TAtlasFalseAlarmReporterTests.Services: TAtlasFalseAlarmServices;
begin
  Result := Default(TAtlasFalseAlarmServices);
  Result.Ask :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      FCommand := ACommand;
      FArguments := AArgumentsJson;
      FDone := ADone;
      Inc(FAsked);
      Result := FStarted;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
  Result.Show :=
    procedure(const ASession: TAtlasFalseAlarmSession)
    begin
      FSession := ASession;
      Inc(FShown);
    end;
  Result.Text := TAtlasFalseAlarmReportText.Create;
  Result.TopFile :=
    function: string
    begin
      Result := FTopFile;
    end;
  Result.Version :=
    function: string
    begin
      Result := '2.5.0';
    end;
  Result.ReportUrl :=
    function: string
    begin
      Result := 'https://example.org/issues/new';
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
end;

class function TAtlasFalseAlarmReporterTests.Place(const AFileName, ARule: string): TAtlasRuleFindingPlace;
begin
  Result := Default(TAtlasRuleFindingPlace);
  Result.FileName := AFileName;
  Result.Rule := ARule;
  Result.StartLine := 7;
  Result.StartCharacter := 3;
  Result.EndLine := 7;
  Result.EndCharacter := 9;
end;

procedure TAtlasFalseAlarmReporterTests.OffWithoutSetting;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  FEnabled := False;
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    Assert.IsFalse(mReporter.CanReport);
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    Assert.AreEqual(0, FAsked);
    Assert.AreEqual(0, Integer(Length(FMessages)));
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.NoRuleOnlyTellsSo;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    Assert.IsTrue(mReporter.CanReport);
    mReporter.Report(Place('C:\P\A.pas', ''));
    Assert.AreEqual(0, FAsked);
    Assert.AreEqual(1, Integer(Length(FMessages)));
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.NoFileOnlyTellsSo;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  FTopFile := '';
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('', 'empty-block'));
    Assert.AreEqual(0, FAsked);
    Assert.AreEqual(1, Integer(Length(FMessages)));
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.AsksServerForTheCase;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    Assert.AreEqual(TAtlasFalseAlarmReport.cCommand, FCommand);
    Assert.AreEqual(TAtlasFalseAlarmReport.ArgumentsJson('C:\P\A.pas', 'empty-block', 7, 3, True), FArguments);
    Assert.AreEqual(1, Integer(Length(FMessages)), 'Meldung „wird gebaut“');
    Assert.IsTrue(Pos('empty-block', FMessages[0]) > 0);
    Assert.AreEqual(0, FShown, 'der Dialog wartet auf die Antwort');
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.TopEditorFileWithoutPlaceFile;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('', 'empty-block'));
    Assert.AreEqual(TAtlasFalseAlarmReport.ArgumentsJson('C:\P\Top.pas', 'empty-block', 7, 3, True), FArguments);
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.AnswerShowsDialog;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    FDone(cAnswer);
    Assert.AreEqual(1, FShown);
    Assert.AreEqual('empty-block', FSession.Rule);
    Assert.AreEqual('2.5.0', FSession.Version);
    Assert.AreEqual('https://example.org/issues/new', FSession.ReportUrl);
    Assert.AreEqual('procedure A;' + #10 + 'begin' + #10 + 'end;', FSession.Found.Text);
    Assert.IsTrue(FSession.NamesReplaced, 'zuerst mit ersetzten Namen');
    Assert.IsTrue(Assigned(FSession.Rebuild));
    Assert.IsTrue(Assigned(FSession.Text), 'Texte zum Fall für den Dialog');
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.EmptyAnswerReportsFailure;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    FDone('');
    Assert.AreEqual(0, FShown);
    Assert.AreEqual(2, Integer(Length(FMessages)), 'wird gebaut, dann der Fehlschlag');
    Assert.IsTrue(Pos('empty-block', FMessages[1]) > 0);
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.NoServerTellsSo;
var
  mReporter: TAtlasIdeFalseAlarm;
begin
  FStarted := False;
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    Assert.AreEqual(TAtlasFalseAlarmReport.cCommand, FCommand);
    Assert.AreEqual(2, Integer(Length(FMessages)));
    Assert.AreEqual(0, FShown);
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.RebuildAsksWithoutReplacedNames;
var
  mReporter: TAtlasIdeFalseAlarm;
  mSucceeded: Boolean;
  mText: string;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    FDone(cAnswer);
    mSucceeded := False;
    mText := '';
    FSession.Rebuild(False,
      procedure(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean)
      begin
        mSucceeded := ASucceeded;
        mText := AFound.Text;
      end);
    Assert.AreEqual(TAtlasFalseAlarmReport.ArgumentsJson('C:\P\A.pas', 'empty-block', 7, 3, False), FArguments);
    FDone(cAnswer);
    Assert.IsTrue(mSucceeded);
    Assert.AreEqual('procedure A;' + #10 + 'begin' + #10 + 'end;', mText);
  finally
    mReporter.Free;
  end;
end;

procedure TAtlasFalseAlarmReporterTests.RebuildWithoutServerFails;
var
  mReporter: TAtlasIdeFalseAlarm;
  mCalled, mSucceeded: Boolean;
begin
  mReporter := TAtlasIdeFalseAlarm.Create(Services);
  try
    mReporter.Report(Place('C:\P\A.pas', 'empty-block'));
    FDone(cAnswer);
    FStarted := False;
    mCalled := False;
    mSucceeded := True;
    FSession.Rebuild(False,
      procedure(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean)
      begin
        mCalled := True;
        mSucceeded := ASucceeded;
      end);
    Assert.IsTrue(mCalled, 'der Dialog erfährt den Fehlschlag sofort');
    Assert.IsFalse(mSucceeded);
  finally
    mReporter.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFalseAlarmReporterTests);

end.
