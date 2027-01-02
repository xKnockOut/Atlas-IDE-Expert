unit Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange.Tests;

// Tests der Begleitänderungen (coChange, #3921) in der Prüfung vor dem Compile, ohne IDE und Server: was als Fehler
// zählt, was nur gemeldet wird, wie oft gemeldet wird und was ohne Antwort oder Arbeitskopie geschieht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateCoChangeTests = class
  private
    FAnswer: TAtlasGateCoChangeAnswer;
    FAnswered: Boolean;
    FAsked: string;
    FReported: string;
    FCheck: TAtlasGateCoChange;
    /// <summary>Fragt für das Projekt AProject mit der Restzeit ATimeoutMs und dem eigenen Zeitlimit AOwnMs; Ergebnis
    /// „Fehler/offen“, mit „?“ dahinter, wenn nicht geprüft wurde.</summary>
    function Ask(const AProject: string; ATimeoutMs: Integer; AOwnMs: Integer = 0): string;
    /// <summary>Legt fest, was die nächste Frage ergibt: eine Warnung je Name in AWarnings, ein Fehler je Name in
    /// AErrors.</summary>
    procedure Answer(const AErrors, AWarnings: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Schweregrad Fehler zählt wie jeder Fehler der Prüfung, alles andere ist nur offen.</summary>
    [Test]
    procedure OnlyErrorsCount;
    /// <summary>Dieselben offenen Begleitänderungen stehen nicht bei jedem Build wieder im Meldungsfenster.</summary>
    [Test]
    procedure SameWarningsAreReportedOnce;
    /// <summary>Dazugekommene und wieder aufgetauchte Begleitänderungen meldet Atlas; fällt nur eine weg, bleibt es
    /// still.</summary>
    [Test]
    procedure ChangedWarningsAreReportedAgain;
    /// <summary>„Alle Projekte erzeugen“: Derselbe Befund steht nicht je Projekt der Gruppe wieder da, auch wenn ein
    /// Projekt einer anderen Arbeitskopie dazwischen liegt.</summary>
    [Test]
    procedure GroupReportsAFindingOnce;
    /// <summary>Behoben und wieder aufgetaucht: Es genügt, dass ein Projekt die Lücke dazwischen geprüft hat.</summary>
    [Test]
    procedure FindingFixedInOneProjectIsNewAgain;
    /// <summary>Der Grund, warum nichts geprüft wurde, steht einmal je Sitzung da.</summary>
    [Test]
    procedure NoteOncePerSession;
    /// <summary>Ohne Antwort des Servers: keine Befunde, ein Hinweis je Sitzung, der alte Stand bleibt.</summary>
    [Test]
    procedure NoAnswerIsNoFinding;
    /// <summary>Hat das Projekt noch nie mit Regeln geantwortet, bleibt eine ausgefallene Prüfung still, im
    /// Meldungsfenster und im Schritt (#4320).</summary>
    [Test]
    procedure NoAnswerStaysSilentWithoutKnownRules;
    /// <summary>Die Frage bekommt das eigene Zeitlimit, wenn die Prüfung davor weniger übrig lässt; ein Projekt ohne
    /// Regeln nur die Restzeit (#4320).</summary>
    [Test]
    procedure OwnTimeLimitUnlessWithoutRules;
    /// <summary>Ohne verbleibende Zeit fragt die Prüfung nicht mehr.</summary>
    [Test]
    procedure NoTimeLeftAsksNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

const
  cProject = 'C:\P\Kasse.dproj';
  cOtherProject = 'C:\P\Lager.dproj';
  cTime = 300;

/// <summary>Befund an der Datei AName mit dem Schweregrad ASeverity.</summary>
function Finding(const AName: string; ASeverity: TAtlasProblemSeverity): TAtlasGateFinding;
begin
  Result := Default(TAtlasGateFinding);
  Result.FileName := 'C:\P\' + AName;
  Result.Problem.Severity := ASeverity;
  Result.Problem.Code := 'co-change-missing';
  Result.Problem.Message := AName + ' ohne Partner';
end;

{ TAtlasGateCoChangeTests }

procedure TAtlasGateCoChangeTests.Setup;
begin
  FAnswer := Default(TAtlasGateCoChangeAnswer);
  FAnswered := True;
  FAsked := '';
  FReported := '';
  FCheck := TAtlasGateCoChange.Create(
    function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean
    begin
      FAsked := FAsked + ExtractFileName(AProject.FileName) + '/' + IntToStr(ATimeoutMs) + ' ';
      AAnswer := FAnswer;
      Result := FAnswered;
    end,
    procedure(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer)
    var
      mFinding: TAtlasGateFinding;
    begin
      for mFinding in AAnswer.Findings do
      begin
        FReported := FReported + ExtractFileName(mFinding.FileName) + ',';
      end;
      if AAnswer.Unanswered then
      begin
        FReported := FReported + '?';
      end;
      FReported := FReported + AAnswer.Note + ';';
    end);
end;

procedure TAtlasGateCoChangeTests.TearDown;
begin
  FreeAndNil(FCheck);
  FAnswer := Default(TAtlasGateCoChangeAnswer);
  FAsked := '';
  FReported := '';
end;

function TAtlasGateCoChangeTests.Ask(const AProject: string; ATimeoutMs, AOwnMs: Integer): string;
var
  mProject: TAtlasCompileProject;
  mErrors: TAtlasGateFindings;
  mInfo: TAtlasGateCoChangeInfo;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := AProject;
  mErrors := FCheck.Check(mProject, ATimeoutMs, AOwnMs, mInfo);
  Result := Format('%d/%d', [Length(mErrors), mInfo.Open]);
  if mInfo.Skipped then
  begin
    Result := Result + '?';
  end;
end;

procedure TAtlasGateCoChangeTests.Answer(const AErrors, AWarnings: TArray<string>);
var
  mName: string;
begin
  FAnswer := Default(TAtlasGateCoChangeAnswer);
  FAnswer.HasRules := True;
  for mName in AErrors do
  begin
    FAnswer.Findings := FAnswer.Findings + [Finding(mName, TAtlasProblemSeverity.Error)];
  end;
  for mName in AWarnings do
  begin
    FAnswer.Findings := FAnswer.Findings + [Finding(mName, TAtlasProblemSeverity.Warning)];
  end;
end;

procedure TAtlasGateCoChangeTests.OnlyErrorsCount;
begin
  Answer(['A.pas'], ['README.md', 'B.pas']);
  Assert.AreEqual('1/2', Ask(cProject, cTime));
  Assert.AreEqual('README.md,B.pas,;', FReported, 'Fehler meldet die Prüfung selbst');
  Assert.AreEqual('Kasse.dproj/300 ', FAsked);
end;

procedure TAtlasGateCoChangeTests.SameWarningsAreReportedOnce;
begin
  Answer(nil, ['README.md']);
  Assert.AreEqual('0/1', Ask(cProject, cTime));
  Assert.AreEqual('0/1', Ask(cProject, cTime), 'offen bleibt offen, für die Schrittübersicht');
  Assert.AreEqual('README.md,;', FReported);
end;

procedure TAtlasGateCoChangeTests.ChangedWarningsAreReportedAgain;
begin
  Answer(nil, ['README.md']);
  Ask(cProject, cTime);
  Answer(nil, ['README.md', 'B.pas']);
  Ask(cProject, cTime);
  Answer(nil, ['B.pas']);
  Ask(cProject, cTime);
  Answer(nil, nil);
  Assert.AreEqual('0/0', Ask(cProject, cTime));
  Answer(nil, ['README.md']);
  Ask(cProject, cTime);
  Assert.AreEqual('README.md,;README.md,B.pas,;README.md,;', FReported);
end;

procedure TAtlasGateCoChangeTests.GroupReportsAFindingOnce;
begin
  Answer(nil, ['README.md']);
  Assert.AreEqual('0/1', Ask(cProject, cTime));
  Answer(nil, ['Fremd.md']);
  Ask('D:\Andere\Export.dproj', cTime);
  Answer(nil, ['README.md']);
  Assert.AreEqual('0/1', Ask(cOtherProject, cTime), 'der Schritt nennt sie trotzdem');
  Ask(UpperCase(cProject), cTime);
  Assert.AreEqual('README.md,;Fremd.md,;', FReported);
end;

procedure TAtlasGateCoChangeTests.FindingFixedInOneProjectIsNewAgain;
begin
  Answer(nil, ['README.md']);
  Ask(cProject, cTime);
  Ask(cOtherProject, cTime);
  Answer(nil, nil);
  Ask(cProject, cTime);
  Answer(nil, ['README.md']);
  Ask(cProject, cTime);
  Ask(cOtherProject, cTime);
  Assert.AreEqual('README.md,;README.md,;', FReported);
end;

procedure TAtlasGateCoChangeTests.NoteOncePerSession;
begin
  FAnswer.Note := 'keine Arbeitskopie';
  Assert.AreEqual('0/0?', Ask(cProject, cTime));
  Assert.AreEqual('0/0?', Ask(cOtherProject, cTime), 'der Schritt nennt es jedes Mal');
  Assert.AreEqual('keine Arbeitskopie;', FReported);
end;

procedure TAtlasGateCoChangeTests.NoAnswerIsNoFinding;
begin
  Answer(nil, ['README.md']);
  Ask(cProject, cTime);
  FAnswered := False;
  Assert.AreEqual('0/0?', Ask(cProject, cTime));
  Assert.AreEqual('0/0?', Ask(UpperCase(cProject), cTime));
  FAnswered := True;
  Ask(cProject, cTime);
  Assert.AreEqual('README.md,;?;', FReported);
end;

procedure TAtlasGateCoChangeTests.NoAnswerStaysSilentWithoutKnownRules;
begin
  FAnswered := False;
  Assert.AreEqual('0/0', Ask(cProject, cTime), 'noch nie geantwortet');
  FAnswered := True;
  Ask(cProject, cTime);
  FAnswered := False;
  Assert.AreEqual('0/0', Ask(cProject, cTime), 'ohne Regeln geantwortet');
  Assert.AreEqual('0/0', Ask(cProject, 0), 'keine Zeit');
  Assert.AreEqual('', FReported);
  FAnswered := True;
  Answer(nil, nil);
  Ask(cProject, cTime);
  FAnswered := False;
  Assert.AreEqual('0/0', Ask(cOtherProject, cTime), 'anderes Projekt');
  Assert.AreEqual('0/0?', Ask(cProject, cTime), 'mit Regeln geantwortet');
  Assert.AreEqual('?;', FReported);
end;

procedure TAtlasGateCoChangeTests.OwnTimeLimitUnlessWithoutRules;
begin
  Ask(cProject, 20, 3000);
  Ask(cProject, 20, 3000);
  Answer(nil, nil);
  Ask(cProject, 20, 3000);
  Ask(cProject, 0, 3000);
  Ask(cProject, 5000, 3000);
  Assert.AreEqual('Kasse.dproj/3000 Kasse.dproj/20 Kasse.dproj/20 Kasse.dproj/3000 Kasse.dproj/5000 ', FAsked);
end;

procedure TAtlasGateCoChangeTests.NoTimeLeftAsksNothing;
begin
  Answer(['A.pas'], ['README.md']);
  Ask(cProject, cTime);
  FAsked := '';
  Assert.AreEqual('0/0?', Ask(cProject, 0));
  Assert.AreEqual('0/0?', Ask(cProject, -5, -1));
  Assert.AreEqual('', FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateCoChangeTests);

end.
