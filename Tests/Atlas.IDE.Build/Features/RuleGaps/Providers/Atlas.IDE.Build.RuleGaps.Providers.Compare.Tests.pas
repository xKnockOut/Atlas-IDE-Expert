unit Atlas.IDE.Build.RuleGaps.Providers.Compare.Tests;

// Ablauf nach einem Bau (#3933): schickt vergleichbare Meldungen abschnittsweise, fasst die Abschnitte zusammen, stellt
// weitere Bauten an und endet bei fehlendem Server, fehlender Antwort oder ohne Fortschritt mit Failed.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapCompareTests = class
  private
    FCompare: IAtlasRuleGapCompare;
    /// <summary>Geschickte Argumente und die Antwortwege dazu.</summary>
    FSent: TArray<string>;
    FAnswers: TArray<TProc<string>>;
    FServerRuns: Boolean;
    /// <summary>Gemeldete Ergebnisse: Stand und Zahl.</summary>
    FStates: TArray<TAtlasRuleGapState>;
    FFound: TArray<Integer>;
    /// <summary>Meldet einen Bau mit einer Meldung in jeder genannten Datei.</summary>
    procedure Build(const AFiles: TArray<string>);
    /// <summary>Beantwortet die letzte Anfrage.</summary>
    procedure Answer(const AText: string);
    /// <summary>Hält die Anfrage AArguments mit ihrem Antwortweg fest.</summary>
    procedure Remember(const AArguments: string; const ADone: TProc<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartsWithoutState;
    [Test]
    procedure ComparesAndReportsGaps;
    [Test]
    procedure ContinuesWithNextFileAndSameDate;
    [Test]
    procedure BuildWithoutMessagesIsDoneAtOnce;
    [Test]
    procedure QueuesFurtherBuilds;
    [Test]
    procedure WithoutServerItFails;
    [Test]
    procedure WithoutAnswerItFails;
    /// <summary>Derselbe Abschnitt noch einmal: kein endloser Ablauf.</summary>
    [Test]
    procedure StopsWithoutProgress;
    [Test]
    procedure ReportsUncheckedOnlyWithoutAnyComparison;
    /// <summary>Meldungen, die nie zählen (F2063, Folgefehler), nennt der Server weder verglichen noch ungeprüft: Sie
    /// verdecken nicht, dass nichts verglichen wurde.</summary>
    [Test]
    procedure ReportsUncheckedBesideExemptMessages;
    [Test]
    procedure NothingArrivesAfterClose;
  end;

implementation

uses
  Atlas.IDE.Build.RuleGaps.Providers.Compare;

{ TAtlasRuleGapCompareTests }

procedure TAtlasRuleGapCompareTests.Setup;
var
  mServices: TAtlasRuleGapCompareServices;
begin
  FServerRuns := True;
  mServices := Default(TAtlasRuleGapCompareServices);
  mServices.Run :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Assert.AreEqual('atlas.server.ruleGaps', ACommand);
      Remember(AArgumentsJson, ADone);
      Result := FServerRuns;
    end;
  mServices.DelphiVersion :=
    function: string
    begin
      Result := '37.0';
    end;
  mServices.Finished :=
    procedure(AState: TAtlasRuleGapState; AFound: Integer)
    begin
      FStates := FStates + [AState];
      FFound := FFound + [AFound];
    end;
  FCompare := TAtlasRuleGapCompare.Create(mServices);
end;

procedure TAtlasRuleGapCompareTests.TearDown;
begin
  FCompare.Close;
  FCompare := nil;
  FSent := nil;
  FAnswers := nil;
  FStates := nil;
  FFound := nil;
end;

procedure TAtlasRuleGapCompareTests.Remember(const AArguments: string; const ADone: TProc<string>);
begin
  FSent := FSent + [AArguments];
  // Eine Methodenreferenz im Array-Literal riefe Delphi auf.
  SetLength(FAnswers, Length(FAnswers) + 1);
  FAnswers[High(FAnswers)] := ADone;
end;

procedure TAtlasRuleGapCompareTests.Build(const AFiles: TArray<string>);
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mIndex: Integer;
begin
  SetLength(mMessages, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mMessages[mIndex] := Default(TAtlasCompilerMessage);
    mMessages[mIndex].Code := 'W1036';
    mMessages[mIndex].FileName := AFiles[mIndex];
    mMessages[mIndex].Line := 3;
  end;
  FCompare.BuildDone(mMessages);
end;

procedure TAtlasRuleGapCompareTests.Answer(const AText: string);
var
  mAnswer: TProc<string>;
begin
  mAnswer := FAnswers[High(FAnswers)];
  mAnswer(AText);
end;

procedure TAtlasRuleGapCompareTests.StartsWithoutState;
begin
  Assert.AreEqual(Ord(TAtlasRuleGapState.None), Ord(FCompare.State));
end;

procedure TAtlasRuleGapCompareTests.ComparesAndReportsGaps;
begin
  Build(['A.pas', 'B.pas']);
  Assert.AreEqual(1, Integer(Length(FSent)));
  Assert.IsTrue(FSent[0].Contains('"delphiVersion":"37.0"'), FSent[0]);
  Assert.AreEqual(Ord(TAtlasRuleGapState.Running), Ord(FCompare.State));
  Answer('{"new":2,"next":2,"files":2,"date":"D"}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Done), Ord(FCompare.State));
  Assert.AreEqual(1, Integer(Length(FStates)));
  Assert.AreEqual(2, FFound[0]);
end;

procedure TAtlasRuleGapCompareTests.ContinuesWithNextFileAndSameDate;
begin
  Build(['A.pas', 'B.pas', 'C.pas']);
  Answer('{"new":1,"next":1,"files":3,"date":"2026-12-20T10:15:00"}');
  Assert.AreEqual(2, Integer(Length(FSent)), 'zweiter Abschnitt');
  Assert.IsTrue(FSent[1].Contains('"from":1'), FSent[1]);
  Assert.IsTrue(FSent[1].Contains('"date":"2026-12-20T10:15:00"'), FSent[1]);
  Assert.IsTrue(FSent[1].Contains('A.pas'), 'die Meldungen gehen vollständig mit');
  Assert.AreEqual(0, Integer(Length(FStates)), 'noch nicht fertig');
  Answer('{"new":2,"next":3,"files":3,"date":"2026-12-20T10:15:00"}');
  Assert.AreEqual(1, Integer(Length(FStates)));
  Assert.AreEqual(3, FFound[0], 'Summe der Abschnitte');
end;

procedure TAtlasRuleGapCompareTests.BuildWithoutMessagesIsDoneAtOnce;
begin
  Build(nil);
  Assert.AreEqual(0, Integer(Length(FSent)));
  Assert.AreEqual(Ord(TAtlasRuleGapState.Done), Ord(FCompare.State));
end;

procedure TAtlasRuleGapCompareTests.QueuesFurtherBuilds;
begin
  Build(['A.pas']);
  Build(['B.pas']);
  Build(nil);
  Assert.AreEqual(1, Integer(Length(FSent)), 'der zweite Bau wartet');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Running), Ord(FCompare.State), 'ein leerer Bau ändert daran nichts');
  Answer('{"new":1,"next":1,"files":1}');
  Assert.AreEqual(2, Integer(Length(FSent)));
  Assert.IsTrue(FSent[1].Contains('B.pas'), FSent[1]);
  Assert.IsFalse(FSent[1].Contains('A.pas'), FSent[1]);
  Assert.IsTrue(FSent[1].Contains('"from":0') or not FSent[1].Contains('"from"'), 'von vorn');
  Answer('{"next":1,"files":1}');
  Assert.AreEqual(2, Integer(Length(FStates)));
  Assert.AreEqual(1, FFound[0]);
  Assert.AreEqual(0, FFound[1], 'die Zahl des ersten Baus bleibt beim ersten');
end;

procedure TAtlasRuleGapCompareTests.WithoutServerItFails;
begin
  FServerRuns := False;
  Build(['A.pas']);
  Assert.AreEqual(Ord(TAtlasRuleGapState.Failed), Ord(FCompare.State));
  FServerRuns := True;
  Build(['A.pas']);
  Assert.AreEqual(Ord(TAtlasRuleGapState.Running), Ord(FCompare.State), 'der nächste Bau versucht es wieder');
end;

procedure TAtlasRuleGapCompareTests.WithoutAnswerItFails;
begin
  Build(['A.pas']);
  Answer('');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Failed), Ord(FCompare.State));
  Assert.AreEqual(Ord(TAtlasRuleGapState.Failed), Ord(FStates[0]));
end;

procedure TAtlasRuleGapCompareTests.StopsWithoutProgress;
begin
  Build(['A.pas', 'B.pas']);
  Answer('{"next":1,"files":2}');
  Answer('{"next":1,"files":2}');
  Assert.AreEqual(2, Integer(Length(FSent)));
  Assert.AreEqual(Ord(TAtlasRuleGapState.Failed), Ord(FCompare.State));
end;

procedure TAtlasRuleGapCompareTests.ReportsUncheckedOnlyWithoutAnyComparison;
begin
  Build(['A.pas', 'B.pas']);
  Answer('{"skipped":1,"unchecked":1,"next":2,"files":2}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Unchecked), Ord(FCompare.State));
  Build(['A.pas', 'B.pas']);
  Answer('{"unchecked":1,"compared":1,"next":2,"files":2}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Done), Ord(FCompare.State), 'eine Meldung wurde verglichen');
  Build(['A.pas']);
  Answer('{"skipped":1,"next":1,"files":1}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Done), Ord(FCompare.State), 'nur Bibliotheken: nichts ausgeschaltet');
end;

procedure TAtlasRuleGapCompareTests.ReportsUncheckedBesideExemptMessages;
begin
  Build(['A.pas', 'B.pas', 'C.pas']);
  Answer('{"unchecked":1,"next":1,"files":3}');
  Answer('{"unchecked":1,"next":3,"files":3}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Unchecked), Ord(FCompare.State), 'eine von dreien zählt nie');
  Build(['A.pas', 'B.pas', 'C.pas']);
  Answer('{"unchecked":1,"compared":1,"next":1,"files":3}');
  Answer('{"unchecked":1,"next":3,"files":3}');
  Assert.AreEqual(Ord(TAtlasRuleGapState.Done), Ord(FCompare.State), 'im ersten Abschnitt eine verglichen');
end;

procedure TAtlasRuleGapCompareTests.NothingArrivesAfterClose;
begin
  Build(['A.pas']);
  FCompare.Close;
  Answer('{"new":1,"next":1,"files":1}');
  Build(['B.pas']);
  Assert.AreEqual(0, Integer(Length(FStates)));
  Assert.AreEqual(1, Integer(Length(FSent)));
  Assert.AreEqual(Ord(TAtlasRuleGapState.None), Ord(FCompare.State));
end;

end.
