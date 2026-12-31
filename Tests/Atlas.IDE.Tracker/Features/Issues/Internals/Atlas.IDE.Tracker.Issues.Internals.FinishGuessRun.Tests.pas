/// <summary>Tests zum Ablauf der KI-Einschätzung beim Beenden (#2053): wann gefragt wird, was hinausgeht, Zeitlimit,
/// Fehler und Anhalten.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.AiTextFake,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuess,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.Plugin.Localization.Language;

type
  /// <summary>Tests von TAtlasFinishGuessRun mit gestelltem Anbieter; der Test löst Hintergrund und Zeitlimit selbst
  /// aus.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishGuessRunTests = class
  private
    FLanguage: TAtlasLanguage;
    /// <summary>Anbieter und die Referenz, die ihn hält.</summary>
    FAi: TAtlasFakeAiText;
    FKeep: IAtlasAiText;
    /// <summary>Wartende Arbeit im Hintergrund, ihr Ende und das Zeitlimit.</summary>
    FWork: TProc;
    FDone: TProc;
    FTimeOver: TProc;
    /// <summary>Nimmt der Hintergrund Arbeit an? Text jeder Datei.</summary>
    FAccepts: Boolean;
    FText: string;
    /// <summary>Projektdatei, wie die IDE sie nennt.</summary>
    FProject: string;
    /// <summary>Gelesene Dateien und gemeldete Änderungen.</summary>
    FLoaded: string;
    FChanges: Integer;
    FRun: IAtlasFinishGuessRun;
    /// <summary>Quellen, die in den Feldern landen.</summary>
    function Hooks: TAtlasFinishGuessHooks;
    /// <summary>Hintergrund ausführen und sein Ende melden.</summary>
    procedure RunBackground;
    /// <summary>Beschreibung mit zwei Punkten und die geänderten Dateien AFiles hereinreichen.</summary>
    procedure Offer(const AFiles: TArray<string>);
    /// <summary>Wie Offer mit Laden.pas, danach ist der Anbieter gefragt.</summary>
    procedure BeginAndAsk;
    /// <summary>Prüft den Fortschritt.</summary>
    procedure CheckProgress(AExpected: TAtlasFinishProgress; const AMessage: string = '');
  public
    /// <summary>Deutsch, bereiter Anbieter, nichts gefragt.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Anhalten, Rückrufe lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erst mit Beschreibung und geänderten Zeilen beginnt das Lesen, erst danach die Anfrage; die
    /// Reihenfolge ist gleich.</summary>
    [Test]
    procedure AsksWhenBothAreThere;
    /// <summary>Die Antwort wird zum Ergebnis, und die Prüfung erfährt es.</summary>
    [Test]
    procedure AnswerBecomesTheResult;
    /// <summary>Ohne Punkte in der Checkliste gibt es keinen Abschnitt und keine Anfrage.</summary>
    [Test]
    procedure WithoutItemsNothingIsAsked;
    /// <summary>Ohne Anbieter bleibt jeder Aufruf wirkungslos.</summary>
    [Test]
    procedure WithoutProviderNothingHappens;
    /// <summary>Ausgenommene Dateien werden weder gelesen noch gesendet, aber gezählt; Packages zählen nicht,
    /// Include-Dateien schon.</summary>
    [Test]
    procedure ExcludedFilesStayHere;
    /// <summary>Nennt Git die Arbeitskopie anders als die IDE (subst, Netzlaufwerk), gilt die Ausnahme auch für den
    /// Pfad der IDE.</summary>
    [Test]
    procedure ExclusionMeansThePathOfTheIde;
    /// <summary>Nennen Git und IDE die Arbeitskopie gleich, zählt nur der eine Pfad.</summary>
    [Test]
    procedure SameNamesNeedNoSecondLook;
    /// <summary>Gefragt wird höchstens nach cMaxItems Punkten; die übrigen sind gezählt.</summary>
    [Test]
    procedure LongChecklistsAreCut;
    /// <summary>Sind alle Dateien ausgenommen, fragt niemand.</summary>
    [Test]
    procedure OnlyExcludedFilesAskNothing;
    /// <summary>Nimmt der Hintergrund nichts an oder ist keine Datei lesbar, gibt es keine Einschätzung.</summary>
    [Test]
    procedure WithoutTextNothingIsAsked;
    /// <summary>Meldung des Anbieters und eine unlesbare Antwort stehen als Grund da.</summary>
    [Test]
    procedure FailuresTellTheReason;
    /// <summary>Zeitlimit: Die Anfrage ist abgebrochen, eine späte Antwort zählt nicht.</summary>
    [Test]
    procedure TimeLimitCancelsTheRequest;
    /// <summary>Läuft das Zeitlimit beim Lesen ab, fragt danach niemand mehr.</summary>
    [Test]
    procedure TimeLimitWhileReading;
    /// <summary>Nach dem Abbruch liest der Hintergrund keine weitere Datei.</summary>
    [Test]
    procedure CancelledReadingStops;
    /// <summary>Nach der Antwort hält der Ablauf den Anbieter nicht mehr: Sein Modul darf gehen, während der Dialog
    /// offen bleibt.</summary>
    [Test]
    procedure LetsTheProviderGoAfterTheAnswer;
    /// <summary>Ist der Anbieter vor dem Fragen oder schon vor dem Lesen gegangen, gibt es keine Einschätzung und keine
    /// zurückgehaltenen Dateien.</summary>
    [Test]
    procedure ProviderMayDisappear;
    /// <summary>Kommt die Beschreibung erst nach GiveUp, steht der Abschnitt trotzdem da.</summary>
    [Test]
    procedure DescriptionAfterGiveUpShowsTheSection;
    /// <summary>GiveUp beendet nur, was noch nicht begonnen hat.</summary>
    [Test]
    procedure GiveUpOnlyBeforeTheBeginning;
    /// <summary>Angehalten: Anfrage abgebrochen, nichts meldet sich mehr.</summary>
    [Test]
    procedure StoppedRunStaysSilent;
  end;

implementation

const
  /// <summary>Checkliste mit einem offenen und einem erledigten Punkt.</summary>
  cDescription = '- [ ] Licht beim Öffnen'#10'- [x] Kasse zählen';
  /// <summary>Punkt 1 belegt durch Zeile 2.</summary>
  cAnswer = '{"items":[{"n":1,"covered":true,"file":"Laden.pas","line":2,"why":"Licht geht an"}]}';

{ TAtlasFinishGuessRunTests }

procedure TAtlasFinishGuessRunTests.SetUp;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FAi := TAtlasFakeAiText.Create(True, 'Probe-KI');
  FKeep := FAi;
  FAccepts := True;
  FText := 'Kasse(1);'#13#10'Licht(True);';
  FProject := '';
  FLoaded := '';
  FChanges := 0;
  FRun := TAtlasFinishGuessRun.Create(Hooks);
end;

procedure TAtlasFinishGuessRunTests.TearDown;
begin
  if FRun <> nil then
  begin
    FRun.Stop;
  end;
  FRun := nil;
  FWork := nil;
  FDone := nil;
  FTimeOver := nil;
  FAi := nil;
  FKeep := nil;
  FText := '';
  FProject := '';
  FLoaded := '';
  TAtlasTextLanguage.Current := FLanguage;
end;

function TAtlasFinishGuessRunTests.Hooks: TAtlasFinishGuessHooks;
begin
  Result := Default(TAtlasFinishGuessHooks);
  Result.Sources.Project := FProject;
  Result.Sources.Ai :=
    function: IAtlasAiText
    begin
      Result := FKeep;
    end;
  Result.Sources.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FAccepts;
      if FAccepts then
      begin
        FWork := AWork;
        FDone := ADone;
      end;
    end;
  Result.Sources.Load :=
    function(AFileName: string): string
    begin
      // Nicht ExtractFileName: Es trennt unter Windows nur an \.
      FLoaded := FLoaded + Copy(AFileName, LastDelimiter('\/', AFileName) + 1, MaxInt) + ';';
      Result := FText;
    end;
  Result.StartLimit :=
    function(ATick: TProc): IInterface
    begin
      FTimeOver := ATick;
      Result := TInterfacedObject.Create;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
end;

procedure TAtlasFinishGuessRunTests.RunBackground;
var
  mWork, mDone: TProc;
begin
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  mWork();
  mDone();
end;

procedure TAtlasFinishGuessRunTests.Offer(const AFiles: TArray<string>);
var
  mAnswer: TAtlasChangedAnswer;
  mIndex: Integer;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  mAnswer.Root := '/src';
  SetLength(mAnswer.Files, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mAnswer.Files[mIndex].FileName := '/src/' + AFiles[mIndex];
    mAnswer.Files[mIndex].Whole := True;
  end;
  FRun.Described(cDescription);
  FRun.Compared(mAnswer);
end;

procedure TAtlasFinishGuessRunTests.BeginAndAsk;
begin
  Offer(TArray<string>.Create('Laden.pas'));
  RunBackground;
  Assert.AreEqual(Integer(1), FAi.AskCount, 'gefragt');
end;

procedure TAtlasFinishGuessRunTests.CheckProgress(AExpected: TAtlasFinishProgress; const AMessage: string);
begin
  Assert.AreEqual(Integer(Ord(AExpected)), Integer(Ord(FRun.State.Progress)), AMessage);
end;

procedure TAtlasFinishGuessRunTests.AsksWhenBothAreThere;
var
  mAnswer: TAtlasChangedAnswer;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  mAnswer.Root := '/src';
  SetLength(mAnswer.Files, 1);
  mAnswer.Files[0].FileName := '/src/Laden.pas';
  mAnswer.Files[0].Whole := True;
  FRun.Compared(mAnswer);
  Assert.IsFalse(Assigned(FWork), 'ohne Beschreibung');
  Assert.IsFalse(FRun.State.Wanted, 'noch kein Abschnitt');
  FRun.Described(cDescription);
  Assert.IsTrue(Assigned(FWork), 'beides da');
  Assert.IsTrue(FRun.State.Wanted);
  Assert.AreEqual('Probe-KI', FRun.State.Provider);
  Assert.AreEqual('', FLoaded, 'gelesen wird erst im Hintergrund');
  RunBackground;
  Assert.AreEqual('Laden.pas;', FLoaded);
  Assert.AreEqual(Integer(1), FAi.AskCount);
  Assert.IsTrue(FAi.LastRequest.Task.Contains('1. Licht beim Öffnen'#10'2. Kasse zählen'), FAi.LastRequest.Task);
  Assert.IsTrue(FAi.LastRequest.Task.Contains('Licht(True);'), FAi.LastRequest.Task);
  CheckProgress(TAtlasFinishProgress.Running);
end;

procedure TAtlasFinishGuessRunTests.AnswerBecomesTheResult;
begin
  BeginAndAsk;
  FAi.Complete(1, TAtlasAiTextStatus.Ok, cAnswer);
  CheckProgress(TAtlasFinishProgress.Done);
  Assert.AreEqual(Integer(1), FChanges);
  Assert.AreEqual(Integer(2), Integer(Length(FRun.State.Items)));
  Assert.IsTrue(FRun.State.Items[0].Covered);
  Assert.AreEqual(Integer(2), FRun.State.Items[0].Line);
  Assert.IsFalse(FRun.State.Items[1].Covered);
  FTimeOver();
  CheckProgress(TAtlasFinishProgress.Done, 'das Zeitlimit nimmt nichts mehr weg');
  Assert.AreEqual(Integer(0), FAi.CancelledCount);
end;

procedure TAtlasFinishGuessRunTests.WithoutItemsNothingIsAsked;
begin
  FRun.Described('Nur Text');
  FRun.Compared(Default(TAtlasChangedAnswer));
  Assert.IsFalse(Assigned(FWork));
  Assert.IsFalse(FRun.State.Wanted);
end;

procedure TAtlasFinishGuessRunTests.WithoutProviderNothingHappens;
var
  mHooks: TAtlasFinishGuessHooks;
begin
  mHooks := Hooks;
  mHooks.Sources.Ai := nil;
  FRun := TAtlasFinishGuessRun.Create(mHooks);
  Offer(TArray<string>.Create('Laden.pas'));
  FRun.GiveUp;
  Assert.IsFalse(Assigned(FWork));
  Assert.IsFalse(FRun.State.Wanted);
  Assert.AreEqual(Integer(0), FChanges);
end;

procedure TAtlasFinishGuessRunTests.ExcludedFilesStayHere;
begin
  FAi.Withheld := 'geheim';
  Offer(TArray<string>.Create('Laden.pas', 'geheim/Schluessel.pas', 'geheim/Kasse.dpk', 'App.dpr',
    'Texte.inc'));
  RunBackground;
  Assert.AreEqual('Laden.pas;App.dpr;Texte.inc;', FLoaded);
  Assert.AreEqual(Integer(1), FRun.State.Withheld);
  Assert.IsFalse(FAi.LastRequest.Task.Contains('Schluessel'), FAi.LastRequest.Task);
end;

procedure TAtlasFinishGuessRunTests.ExclusionMeansThePathOfTheIde;
begin
  // P: zeigt auf /src/Quelle, also auf einen Ordner im Repository.
  FAi.Withheld := 'P:/Kunden/';
  FProject := 'P:/Haupt/App.dproj';
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Quelle/Kunden/Meier.pas', 'Quelle/Laden.pas', 'Kunden.pas'));
  Assert.AreEqual(Integer(1), FRun.State.Withheld);
  RunBackground;
  Assert.AreEqual('Laden.pas;Kunden.pas;', FLoaded);
end;

procedure TAtlasFinishGuessRunTests.SameNamesNeedNoSecondLook;
begin
  FAi.Withheld := '/src/Haupt/Kunden/';
  FProject := '/src/Haupt/App.dproj';
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Kunden/Meier.pas'));
  Assert.AreEqual(Integer(0), FRun.State.Withheld, 'liegt nicht unter Haupt');
end;

procedure TAtlasFinishGuessRunTests.LongChecklistsAreCut;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, TAtlasFinishGuessing.cMaxItems + 15);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := '- [ ] Punkt ' + (mIndex + 1).ToString + '.';
  end;
  FRun.Described(string.Join(#10, mLines));
  Assert.AreEqual(Integer(15), FRun.State.Left);
  Offer(TArray<string>.Create('Laden.pas'));
  Assert.AreEqual(Integer(0), FRun.State.Left, 'neue Beschreibung');
end;

procedure TAtlasFinishGuessRunTests.OnlyExcludedFilesAskNothing;
begin
  FAi.Withheld := 'geheim';
  Offer(TArray<string>.Create('geheim/Schluessel.pas'));
  Assert.IsFalse(Assigned(FWork));
  CheckProgress(TAtlasFinishProgress.Missed);
  Assert.AreEqual(Integer(1), FRun.State.Withheld);
  Assert.AreEqual(Integer(1), FChanges);
end;

procedure TAtlasFinishGuessRunTests.WithoutTextNothingIsAsked;
begin
  FText := '';
  Offer(TArray<string>.Create('Laden.pas'));
  RunBackground;
  CheckProgress(TAtlasFinishProgress.Missed, 'nicht lesbar');
  FAccepts := False;
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Laden.pas'));
  CheckProgress(TAtlasFinishProgress.Missed, 'Hintergrund nimmt nichts an');
  Assert.AreEqual(Integer(0), FAi.AskCount);
end;

procedure TAtlasFinishGuessRunTests.FailuresTellTheReason;
begin
  BeginAndAsk;
  FAi.Complete(1, TAtlasAiTextStatus.Failed, 'Kein Guthaben');
  CheckProgress(TAtlasFinishProgress.Missed);
  Assert.AreEqual('Kein Guthaben', FRun.State.Reason);
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Laden.pas'));
  RunBackground;
  FAi.Complete(2, TAtlasAiTextStatus.Ok, 'Das weiß ich nicht.');
  CheckProgress(TAtlasFinishProgress.Missed, 'kein JSON');
  Assert.AreEqual('Antwort nicht lesbar', FRun.State.Reason);
  FAi.IsReady := False;
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Laden.pas'));
  RunBackground;
  CheckProgress(TAtlasFinishProgress.Missed, 'nicht mehr bereit');
  Assert.AreEqual('', FRun.State.Reason);
end;

procedure TAtlasFinishGuessRunTests.TimeLimitCancelsTheRequest;
begin
  BeginAndAsk;
  FTimeOver();
  Assert.IsTrue(FAi.WasCancelled(1));
  CheckProgress(TAtlasFinishProgress.Missed);
  Assert.AreEqual(Integer(1), FChanges);
  FTimeOver();
  Assert.AreEqual(Integer(1), FAi.CancelledCount, 'einmal abbrechen genügt');
  Assert.AreEqual(Integer(1), FChanges);
end;

procedure TAtlasFinishGuessRunTests.TimeLimitWhileReading;
begin
  Offer(TArray<string>.Create('Laden.pas'));
  FTimeOver();
  CheckProgress(TAtlasFinishProgress.Missed);
  RunBackground;
  Assert.AreEqual(Integer(0), FAi.AskCount);
end;

procedure TAtlasFinishGuessRunTests.CancelledReadingStops;
begin
  Offer(TArray<string>.Create('Laden.pas', 'Kasse.pas'));
  FRun.Stop;
  FWork();
  Assert.AreEqual('', FLoaded);
end;

procedure TAtlasFinishGuessRunTests.LetsTheProviderGoAfterTheAnswer;
var
  mFree: Boolean;
begin
  BeginAndAsk;
  FAi.Complete(1, TAtlasAiTextStatus.Ok, cAnswer);
  mFree := False;
  FAi.OnDestroy :=
    procedure
    begin
      mFree := True;
    end;
  FAi := nil;
  FKeep := nil;
  Assert.IsTrue(mFree, 'niemand hält ihn mehr');
  CheckProgress(TAtlasFinishProgress.Done);
end;

procedure TAtlasFinishGuessRunTests.ProviderMayDisappear;
begin
  Offer(TArray<string>.Create('Laden.pas'));
  FKeep := nil;
  RunBackground;
  CheckProgress(TAtlasFinishProgress.Missed, 'vor dem Fragen');
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Laden.pas'));
  Assert.IsFalse(Assigned(FWork), 'vor dem Lesen');
  CheckProgress(TAtlasFinishProgress.Missed);
  Assert.AreEqual(Integer(0), FRun.State.Withheld);
end;

procedure TAtlasFinishGuessRunTests.DescriptionAfterGiveUpShowsTheSection;
begin
  FRun.GiveUp;
  FRun.Described(cDescription);
  Assert.IsTrue(FRun.State.Wanted);
  CheckProgress(TAtlasFinishProgress.Missed);
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasFinishGuessRunTests.GiveUpOnlyBeforeTheBeginning;
begin
  BeginAndAsk;
  FRun.GiveUp;
  CheckProgress(TAtlasFinishProgress.Running, 'hat begonnen');
  FRun.Stop;
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  FRun.Described(cDescription);
  FRun.GiveUp;
  CheckProgress(TAtlasFinishProgress.Missed, 'der Vergleich kommt nicht mehr');
  FRun.Compared(Default(TAtlasChangedAnswer));
  CheckProgress(TAtlasFinishProgress.Missed);
end;

procedure TAtlasFinishGuessRunTests.StoppedRunStaysSilent;
begin
  BeginAndAsk;
  FRun.Stop;
  Assert.IsTrue(FAi.WasCancelled(1));
  FTimeOver();
  FRun.GiveUp;
  FRun.Stop;
  Assert.AreEqual(Integer(0), FChanges);
  Assert.AreEqual(Integer(1), FAi.CancelledCount);
  FRun := TAtlasFinishGuessRun.Create(Hooks);
  Offer(TArray<string>.Create('Laden.pas'));
  FRun.Stop;
  RunBackground;
  Assert.AreEqual(Integer(1), FAi.AskCount, 'beim Lesen angehalten');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishGuessRunTests);

end.
