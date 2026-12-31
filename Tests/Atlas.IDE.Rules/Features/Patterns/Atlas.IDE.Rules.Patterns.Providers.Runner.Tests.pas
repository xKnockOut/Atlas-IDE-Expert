unit Atlas.IDE.Rules.Patterns.Providers.Runner.Tests;

// Tests zu „Muster erkennen …“ (#2614) ohne VCL: nur mit eingeschalteter Funktion, der Server wird einmal gefragt,
// die Antwort geht mit den Texten der Gruppen an den Dialog, Fehler und unlesbare Antworten erscheinen als Meldung und
// zeigen keinen Dialog.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Patterns.Contract,
  Atlas.IDE.Rules.Patterns.Providers.Runner;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasPatternRunnerTests = class
  private
    FRunner: IAtlasPatternRunner;
    FLanguage: TAtlasLanguage;
    FEnabled: Boolean;
    FAnswer: string;
    FError: string;
    FFetches: Integer;
    FMessages: string;
    FShown: Integer;
    FSession: TAtlasPatternSession;
    function Services: TAtlasPatternServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CanRunNeedsSwitchFetchAndDialog;
    [Test]
    procedure DisabledDoesNothing;
    [Test]
    procedure ShowsTheGroupsWithTheirTexts;
    [Test]
    procedure ToolErrorIsReportedWithoutDialog;
    [Test]
    procedure UnreadableAnswerIsReportedWithoutDialog;
    [Test]
    procedure WorksWithoutMessageService;
  end;

implementation

{ TAtlasPatternRunnerTests }

procedure TAtlasPatternRunnerTests.Setup;
begin
  FRunner := TAtlasPatternRunner.Create;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FEnabled := True;
  FAnswer := '{"patterns":[{"rule":"no-with","total":12,"suppressions":12,"baselined":0,"rest":0,"groups":[' +
    '{"key":"call=Pos","title":"Aufruf Pos","count":12,"suppressions":12,"baselined":0,"examples":[],' +
    '"suggestion":{"kind":"reportFalseAlarm","option":"","default":"","values":[],"applicable":false,' +
    '"text":"Muster melden"}}]}],"files":3,"minSize":10}';
  FError := '';
  FFetches := 0;
  FMessages := '';
  FShown := 0;
  FSession := Default(TAtlasPatternSession);
end;

procedure TAtlasPatternRunnerTests.TearDown;
begin
  FRunner := nil;
  FSession := Default(TAtlasPatternSession);
  FAnswer := '';
  FError := '';
  FMessages := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasPatternRunnerTests.Services: TAtlasPatternServices;
begin
  Result := Default(TAtlasPatternServices);
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.Fetch :=
    function(out AAnswer: string): string
    begin
      Inc(FFetches);
      AAnswer := FAnswer;
      Result := FError;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + AText + '|';
    end;
  Result.Show :=
    procedure(const ASession: TAtlasPatternSession)
    begin
      Inc(FShown);
      FSession := ASession;
    end;
end;

procedure TAtlasPatternRunnerTests.CanRunNeedsSwitchFetchAndDialog;
var
  mServices: TAtlasPatternServices;
begin
  Assert.IsTrue(FRunner.CanRun(Services));
  FEnabled := False;
  Assert.IsFalse(FRunner.CanRun(Services), 'Schalter aus');
  FEnabled := True;
  mServices := Services;
  mServices.Fetch := nil;
  Assert.IsFalse(FRunner.CanRun(mServices), 'ohne Auswertung');
  mServices := Services;
  mServices.Show := nil;
  Assert.IsFalse(FRunner.CanRun(mServices), 'ohne Dialog');
  Assert.IsFalse(FRunner.CanRun(Default(TAtlasPatternServices)));
end;

procedure TAtlasPatternRunnerTests.DisabledDoesNothing;
begin
  FEnabled := False;
  FRunner.Run(Services);
  Assert.AreEqual(0, FFetches, 'der Server wird nicht gefragt');
  Assert.AreEqual(0, FShown);
  Assert.AreEqual('', FMessages);
end;

procedure TAtlasPatternRunnerTests.ShowsTheGroupsWithTheirTexts;
begin
  FRunner.Run(Services);
  Assert.AreEqual(1, FFetches);
  Assert.AreEqual(1, FShown);
  Assert.AreEqual('Muster in Unterdrückungen werden ausgewertet …|', FMessages);
  Assert.AreEqual(1, Integer(Length(FSession.Found.Rules)));
  Assert.AreEqual('no-with', FSession.Found.Rules[0].Rule);
  Assert.AreEqual(Ord(TAtlasPatternSuggestion.ReportFalseAlarm), Ord(FSession.Found.Rules[0].Groups[0].Suggestion));
  Assert.IsNotNull(FSession.Text);
  Assert.AreEqual('no-with · 12 · Aufruf Pos', FSession.Text.GroupLine(FSession.Found.Rules[0].Groups[0]));
end;

procedure TAtlasPatternRunnerTests.ToolErrorIsReportedWithoutDialog;
begin
  FError := 'Server nicht gefunden';
  FRunner.Run(Services);
  Assert.AreEqual(0, FShown);
  Assert.IsTrue(FMessages.Contains('Muster in Unterdrückungen: Server nicht gefunden'), FMessages);
end;

procedure TAtlasPatternRunnerTests.UnreadableAnswerIsReportedWithoutDialog;
begin
  FAnswer := 'kein JSON';
  FRunner.Run(Services);
  Assert.AreEqual(0, FShown);
  Assert.IsTrue(FMessages.Contains('der Server hat keine Auswertung geliefert'), FMessages);
end;

procedure TAtlasPatternRunnerTests.WorksWithoutMessageService;
var
  mServices: TAtlasPatternServices;
begin
  mServices := Services;
  mServices.Message := nil;
  FRunner.Run(mServices);
  Assert.AreEqual(1, FShown);
  FAnswer := '';
  FRunner.Run(mServices);
  Assert.AreEqual(1, FShown, 'die leere Antwort zeigt keinen Dialog');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatternRunnerTests);

end.
