/// <summary>Tests von Atlas.IDE.Tests.Testing.Internals.BreakingRun: Ablauf der Ursachensuche (#3932, #4003).</summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingRun.Tests;

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Tests.Testing.Breaking.TestSupport,
  Atlas.IDE.Tests.Testing.Internals.BreakingRun;

type
  /// <summary>Tests von TAtlasIdeBreakingSearch mit einem Repository auf der Platte und unechter IDE.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasIdeBreakingSearchTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Quelle der Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Ordner des Repositorys.</summary>
    FFolder: string;
    /// <summary>Roter Test dieser Sitzung; '' = keiner.</summary>
    FRed: string;
    /// <summary>Unechte IDE.</summary>
    FStage: TBreakingStage;
    /// <summary>Ändert ein anderes Programm die Datei, solange die Vorschau offen ist?</summary>
    FChangesMeanwhile: Boolean;
    /// <summary>Was nach dem Schließen des Vergleichs geschieht.</summary>
    FAfterCompare: TProc;
    /// <summary>Geprüfter Ablauf.</summary>
    FSearch: TAtlasIdeBreakingSearch;
    /// <summary>Datei des Testprojekts.</summary>
    function Project: string;
    /// <summary>Dienste für FSearch.</summary>
    function Hooks: TAtlasBreakingHooks;
    /// <summary>Einstellungen mit den Schaltern ACommit und AChange.</summary>
    procedure Apply(ACommit, AChange: Boolean);
    /// <summary>Werkzeug antwortet mit AOutcome und AText.</summary>
    procedure Answer(AOutcome: TAtlasServerToolOutcome; const AText: string);
    /// <summary>Letzte Meldung.</summary>
    function LastSaid: string;
    /// <summary>Startet die Änderungssuche und beantwortet sie mit einem Block „alt“ → ANew (JSON-Liste).</summary>
    procedure FindCause(const ANew: string);
    /// <summary>Datei Unit1.pas im Repository mit AText; Puffer ABuffer. Der Benutzer nimmt die Vorschau an, wenn
    /// AConfirm.</summary>
    procedure PutFile(const AText, ABuffer: string; AConfirm: Boolean);
  public
    /// <summary>Repository, deutsche Texte, eingeschaltete Suchen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt alles wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Commit-Suche: Werkzeug, Ordner, bestätigt, Argumente mit dem roten der gewählten Tests.</summary>
    [Test]
    procedure CommitSearchStartsTool;
    /// <summary>Änderungssuche am Cursor: eigenes Werkzeug mit einem Test.</summary>
    [Test]
    procedure ChangeSearchAtCursorStartsTool;
    /// <summary>Ein einzelner Test darf ohne roten Lauf gesucht werden, mehrere nicht.</summary>
    [Test]
    procedure WithoutRedRunOnlySingleTest;
    /// <summary>Ausgeschaltet geschieht nichts.</summary>
    [Test]
    procedure SwitchedOffDoesNothing;
    /// <summary>Ohne Git-Repository keine Suche.</summary>
    [Test]
    procedure WithoutRepositorySaysSo;
    /// <summary>Startet der Server nicht, steht der Grund da (ohne Grund: Werkzeuge fehlen), und nichts läuft.
    /// </summary>
    [Test]
    [TestCase('MitGrund', 'fehlt,: fehlt')]
    [TestCase('OhneGrund', ',gerade nicht bereit')]
    procedure ServerFailureNamesReason(const AReason, AExpected: string);
    /// <summary>Höchstens eine Suche; Fortschritt je Schritt einmal in der Meldungsansicht.</summary>
    [Test]
    procedure OneSearchWithProgress;
    /// <summary>Abbrechen geht an das Werkzeug; erst seine Antwort beendet die Suche, ohne Fenster.</summary>
    [Test]
    procedure CancelWaitsForAnswer;
    /// <summary>Ein zweites Abbrechen im Kontextmenü tut nichts; nur das Statusfeld nennt das sofortige Ende.
    /// </summary>
    [Test]
    procedure OnlyStatusFieldSkipsCleanUp;
    /// <summary>Abgebrochen, aber schon eingegrenzt: Aussage und Blöcke stehen in der Meldungsansicht, ohne Fenster.
    /// </summary>
    [Test]
    procedure CancelShowsNarrowedBlocks;
    /// <summary>Ende ohne Ergebnis: je Fall eine Meldung und kein Fenster.</summary>
    [Test]
    [TestCase('Getrennt', '2,,Tests: Suche beendet')]
    [TestCase('VorherAbgebrochen', '3,,Tests: Suche abgebrochen')]
    [TestCase('KeinErgebnis', '0,Text,Tests: Die Antwort')]
    procedure EndWithoutResultHasNoWindow(AOutcome: Integer; const AText, AExpected: string);
    /// <summary>Verursacher gefunden: „Zum Commit“ und „Vergleich“ gehen mit Ordner und Commit an die IDE; nach dem
    /// Vergleich kommt das Fenster wieder.</summary>
    [Test]
    procedure CulpritOpensAndCompares;
    /// <summary>Kommt das Fenster nach dem Vergleich wieder, gilt noch das Repository seines Ergebnisses.</summary>
    [Test]
    procedure WindowKeepsItsRepository;
    /// <summary>Läuft beim Schließen des Vergleichs schon die nächste Suche, kommt das alte Fenster nicht wieder.
    /// </summary>
    [Test]
    procedure ComparisonDoesNotReturnIntoNextSearch;
    /// <summary>Guter Stand taugt nicht: Der gewählte steht im nächsten Aufruf.</summary>
    [Test]
    procedure OtherGoodStateSearchesAgain;
    /// <summary>Änderungssuche: Der andere gute Stand geht als „base“ mit; auch ein Fehler des Werkzeugs bietet die
    /// Wahl dann erneut an.</summary>
    [Test]
    procedure OtherBaseSearchesAgain;
    /// <summary>Fehler des Werkzeugs steht im Fenster; ohne Eingabe beginnt keine neue Suche.</summary>
    [Test]
    procedure RefusedShowsReason;
    /// <summary>Nach dem Vergleichen der Blöcke kommt das Fenster wieder; Zurücknehmen ändert über die IDE.</summary>
    [Test]
    procedure ComparesThenReverts;
    /// <summary>Ändert sich die Datei, solange die Vorschau offen ist, bleibt sie, wie sie ist.</summary>
    [Test]
    procedure ChangeDuringPreviewStopsRevert;
    /// <summary>Verlässt der Benutzer die Vorschau, bleibt die Datei, und das Fenster kommt wieder.</summary>
    [Test]
    procedure DeclinedPreviewReturnsToWindow;
    /// <summary>Entfernte Zeilen kommen nur zurück, solange Datei und Puffer seit der Suche gleich sind.</summary>
    [Test]
    [TestCase('Unveraendert', 'True')]
    [TestCase('Geaendert', 'False')]
    procedure RemovedLinesNeedSavedState(ASame: Boolean);
    /// <summary>Schreibt ein anderes Programm während der Suche eine Zeile davor und lädt die IDE neu, sind Puffer und
    /// Datei gleich; nur die Änderungszeit verrät, dass die Stelle entfernter Zeilen nicht mehr stimmt.</summary>
    [Test]
    procedure RemovedLinesStayAfterReload;
    /// <summary>Freigeben während der Suche bricht ab; späte Antworten und das Schließen des Fensters schaden nicht.
    /// </summary>
    [Test]
    procedure DestroyCancelsAndIgnoresLateAnswers;
    /// <summary>Wird die Suche frei, während das Fenster offen ist, geschieht nach dem Schließen nichts mehr.</summary>
    [Test]
    procedure DestroyWhileWindowIsOpen;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Text.Lines,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Plugin.Settings.TestSupport;

const
  cTestA = 'U.TFix.A';
  cTestB = 'U.TFix.B';
  cFound = '{"status":"found","commits":3,"culprit":{"commit":"abc","title":"T"},"message":"Verursacher: abc."}';
  cGoodRed = '{"status":"notReproducible","message":"Nicht nachstellbar."}';
  cCause = '{"status":"found","blocks":2,"cause":[{"file":"Unit1.pas","line":2,"old":["alt"],"new":%s}],' +
    '"message":"Ursache."}';
  cCancelled = '{"status":"cancelled","blocks":4,"runs":[{"reverted":2,"outcome":"red"}],' +
    '"cause":[{"file":"Unit1.pas","line":2,"old":["alt"],"new":["neu"]}],"message":"Abgebrochen."}';

{ TAtlasIdeBreakingSearchTests }

procedure TAtlasIdeBreakingSearchTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  Apply(True, True);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-breaking-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, '.git'));
  TDirectory.CreateDirectory(ExtractFileDir(Project));
  FRed := cTestB;
  FChangesMeanwhile := False;
  FStage := TBreakingStage.Create;
  FStage.UseHost;
  FSearch := TAtlasIdeBreakingSearch.Create(Hooks);
end;

procedure TAtlasIdeBreakingSearchTests.TearDown;
begin
  FAfterCompare := nil;
  FreeAndNil(FSearch);
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
  FreeAndNil(FStage);
  TTestTempFolder.Remove(FFolder);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FRed := '';
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

function TAtlasIdeBreakingSearchTests.Project: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Tests'), 'App.Tests.dproj');
end;

procedure TAtlasIdeBreakingSearchTests.Apply(ACommit, AChange: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'TestsBreakingCommit', ACommit);
  PutSetting(mSettings, 'TestsBreakingChange', AChange);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeBreakingSearchTests.Hooks: TAtlasBreakingHooks;
begin
  Result.Say :=
    procedure(AText: string)
    begin
      FStage.Said.Add(AText);
    end;
  Result.Resolve :=
    procedure(const AFileName: string; const ADone: TProc<string>)
    begin
      Assert.AreEqual('U.pas', AFileName);
      ADone(Project);
    end;
  Result.AtCursor :=
    function(out AFileName: string; out ANames: TArray<string>): Boolean
    begin
      AFileName := 'U.pas';
      ANames := [cTestB];
      Result := True;
    end;
  Result.FirstFailed :=
    function(const AProject: string; const ANames: TArray<string>): string
    begin
      Assert.AreEqual(Project, AProject);
      Result := FRed;
    end;
  Result.StartTool :=
    function(const ACall: TAtlasServerToolCall; out AReason: string): IAtlasServerToolRun
    begin
      AReason := '';
      Result := FStage.NewRun(ACall);
    end;
  Result.ShowCommit :=
    procedure(ARoot: string; ACommit: TAtlasBreakingCommit)
    begin
      Assert.AreEqual(FFolder, ARoot);
      FStage.Said.Add('Commit ' + ACommit.Id);
    end;
  Result.CompareCommit :=
    procedure(const ARoot: string; const ACommit: TAtlasBreakingCommit; const AAfter: TProc)
    begin
      Assert.AreEqual(FFolder, ARoot);
      FStage.Said.Add('Vergleich ' + ACommit.Id);
      FAfterCompare := AAfter;
    end;
  Result.Windows := FStage.NewWindows;
  Result.Progress := FStage.ProgressHooks;
end;

procedure TAtlasIdeBreakingSearchTests.Answer(AOutcome: TAtlasServerToolOutcome; const AText: string);
var
  mAnswer: TAtlasServerToolAnswer;
begin
  mAnswer.Outcome := AOutcome;
  mAnswer.Text := AText;
  FStage.Call.OnDone(mAnswer);
end;

function TAtlasIdeBreakingSearchTests.LastSaid: string;
begin
  Result := FStage.Said[FStage.Said.Count - 1];
end;

procedure TAtlasIdeBreakingSearchTests.FindCause(const ANew: string);
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  Answer(TAtlasServerToolOutcome.Answered, Format(cCause, [ANew]));
end;

procedure TAtlasIdeBreakingSearchTests.PutFile(const AText, ABuffer: string; AConfirm: Boolean);
var
  mServices: TAtlasTestsHostServices;
  mFileName: string;
begin
  mFileName := TPath.Combine(FFolder, 'Unit1.pas');
  TFile.WriteAllText(mFileName, AText);
  mServices := Default(TAtlasTestsHostServices);
  mServices.CurrentText :=
    function(AFileName: string): string
    begin
      Assert.AreEqual(mFileName, AFileName);
      Result := ABuffer;
    end;
  mServices.DiskLines :=
    function(AFileName: string): TArray<string>
    begin
      Result := TTextLines.SplitLines(TFile.ReadAllText(AFileName));
    end;
  mServices.ConfirmEdit :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      FStage.Said.Add('Vorschau ' + AApply);
      if FChangesMeanwhile then
      begin
        TFile.WriteAllText(mFileName, 'davor'#10 + AText);
      end;
      Result := AConfirm;
    end;
  mServices.ApplyEdit :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      Result := Default(TAtlasWorkspaceEditResult);
      FStage.Said.Add(TLspEdits.Apply(ABuffer, AEdit.Files[0].Edits).Replace(#10, '|'));
    end;
  TAtlasTestsHost.Use(mServices);
end;

procedure TAtlasIdeBreakingSearchTests.CommitSearchStartsTool;
begin
  FSearch.StartNames(TAtlasBreakingKind.Commit, 'U.pas', [cTestA, cTestB]);
  Assert.IsTrue(FSearch.Running);
  Assert.AreEqual('find_breaking_commit', FStage.Call.Tool);
  Assert.AreEqual(FFolder, FStage.Call.Folder);
  Assert.IsTrue(FStage.Call.Confirmed);
  Assert.Contains(FStage.Call.ArgumentsJson, '"tests":["' + cTestB + '"]');
  Assert.Contains(FStage.Call.ArgumentsJson, 'App.Tests.dproj"');
  Assert.Contains(FStage.Call.ArgumentsJson, '"format":"json"');
  Assert.DoesNotContain(FStage.Call.ArgumentsJson, '"good"');
  Assert.Contains(LastSaid, cTestB);
  Assert.StartsWith('Atlas: Verursachenden Commit suchen'#13#10 + cTestB, FStage.Hint);
end;

procedure TAtlasIdeBreakingSearchTests.ChangeSearchAtCursorStartsTool;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  Assert.AreEqual('find_breaking_change', FStage.Call.Tool);
  Assert.Contains(FStage.Call.ArgumentsJson, '"test":"' + cTestB + '"');
end;

procedure TAtlasIdeBreakingSearchTests.WithoutRedRunOnlySingleTest;
begin
  FRed := '';
  FSearch.StartNames(TAtlasBreakingKind.Commit, 'U.pas', [cTestA, cTestB]);
  Assert.AreEqual(0, FStage.Starts);
  Assert.StartsWith('Tests: Kein roter Test', LastSaid);
  FSearch.StartNames(TAtlasBreakingKind.Commit, 'U.pas', [cTestA]);
  Assert.Contains(FStage.Call.ArgumentsJson, cTestA);
end;

procedure TAtlasIdeBreakingSearchTests.SwitchedOffDoesNothing;
begin
  Apply(False, True);
  FSearch.StartNames(TAtlasBreakingKind.Commit, 'U.pas', [cTestB]);
  Assert.AreEqual(0, FStage.Starts + FStage.Said.Count);
  Assert.IsTrue(TAtlasIdeBreakingSearch.Wanted(TAtlasBreakingKind.Change));
  Apply(True, False);
  FSearch.StartNames(TAtlasBreakingKind.Change, 'U.pas', [cTestB]);
  Assert.AreEqual(0, FStage.Starts + FStage.Said.Count);
end;

procedure TAtlasIdeBreakingSearchTests.WithoutRepositorySaysSo;
begin
  TDirectory.Delete(TPath.Combine(FFolder, '.git'), True);
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Assert.AreEqual(0, FStage.Starts);
  Assert.Contains(LastSaid, 'Git-Repository');
end;

procedure TAtlasIdeBreakingSearchTests.ServerFailureNamesReason(const AReason, AExpected: string);
var
  mHooks: TAtlasBreakingHooks;
  mGiven: string;
begin
  mGiven := AReason;
  mHooks := Hooks;
  mHooks.StartTool :=
    function(const ACall: TAtlasServerToolCall; out AReason: string): IAtlasServerToolRun
    begin
      AReason := mGiven;
      Result := nil;
    end;
  FreeAndNil(FSearch);
  FSearch := TAtlasIdeBreakingSearch.Create(mHooks);
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Assert.IsFalse(FSearch.Running);
  Assert.EndsWith(AExpected, LastSaid);
  Assert.AreEqual(0, FStage.Status.Count);
end;

procedure TAtlasIdeBreakingSearchTests.OneSearchWithProgress;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  Assert.AreEqual(1, FStage.Starts);
  Assert.StartsWith('Tests: Es läuft schon', LastSaid);
  FStage.Call.OnProgress(1, 5);
  Assert.AreEqual('Tests: Schritt 1 von etwa 5 …', LastSaid);
  FStage.Said.Clear;
  FStage.Call.OnProgress(1, 5);
  Assert.AreEqual(0, FStage.Said.Count);
end;

procedure TAtlasIdeBreakingSearchTests.CancelWaitsForAnswer;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FStage.ClickStatus();
  Assert.AreEqual(1, FStage.Cancels);
  Assert.IsTrue(FSearch.Running);
  Answer(TAtlasServerToolOutcome.Answered, '{"status":"cancelled","message":"Abgebrochen."}');
  Assert.IsFalse(FSearch.Running);
  Assert.AreEqual('Tests: Suche abgebrochen.', LastSaid);
  Assert.AreEqual('', FStage.Info.Title);
  Assert.AreEqual('-', FStage.Status[FStage.Status.Count - 1]);
end;

procedure TAtlasIdeBreakingSearchTests.OnlyStatusFieldSkipsCleanUp;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FSearch.Cancel;
  FSearch.Cancel;
  Assert.AreEqual(1, FStage.Cancels, 'Abbrechen im Kontextmenü');
  FStage.ClickStatus();
  Assert.AreEqual(2, FStage.Cancels, 'Nicht auf das Aufräumen warten');
  Answer(TAtlasServerToolOutcome.Cancelled, '');
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FSearch.Cancel;
  Assert.AreEqual(3, FStage.Cancels, 'nächste Suche');
end;

procedure TAtlasIdeBreakingSearchTests.CancelShowsNarrowedBlocks;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  FStage.Said.Clear;
  Answer(TAtlasServerToolOutcome.Answered, cCancelled);
  Assert.AreEqual(2, FStage.Said.Count);
  Assert.EndsWith('suchen: Abgebrochen. Bisher eingegrenzt auf 1 von 4 Blöcken.', FStage.Said[0]);
  Assert.Contains(LastSaid, 'Unit1.pas:2');
  Assert.AreEqual('', FStage.Info.Title);
end;

procedure TAtlasIdeBreakingSearchTests.EndWithoutResultHasNoWindow(AOutcome: Integer; const AText,
  AExpected: string);
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome(AOutcome), AText);
  Assert.IsFalse(FSearch.Running);
  Assert.StartsWith(AExpected, LastSaid);
  Assert.AreEqual('', FStage.Info.Title);
end;

procedure TAtlasIdeBreakingSearchTests.CulpritOpensAndCompares;
begin
  FStage.Choices := [TAtlasBreakingChoice.Open];
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  Assert.AreEqual('Commit abc', LastSaid);
  Assert.AreEqual('Atlas: Verursachenden Commit suchen: Verursacher: abc.', FStage.Said[FStage.Said.Count - 2]);
  FStage.Choices := [TAtlasBreakingChoice.Compare, TAtlasBreakingChoice.Open];
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  Assert.AreEqual('Vergleich abc', LastSaid, 'das Fenster wartet auf den Vergleich');
  FAfterCompare();
  Assert.AreEqual('Commit abc', LastSaid);
end;

procedure TAtlasIdeBreakingSearchTests.ComparisonDoesNotReturnIntoNextSearch;
begin
  FStage.Choices := [TAtlasBreakingChoice.Compare, TAtlasBreakingChoice.Open];
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FStage.Said.Clear;
  FAfterCompare();
  Assert.AreEqual(0, FStage.Said.Count);
  FreeAndNil(FSearch);
  FStage.Said.Clear;
  FAfterCompare();
  Assert.AreEqual(0, FStage.Said.Count, 'nach dem Abmelden');
end;

procedure TAtlasIdeBreakingSearchTests.WindowKeepsItsRepository;
begin
  FStage.Choices := [TAtlasBreakingChoice.Compare, TAtlasBreakingChoice.Open];
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  TDirectory.Delete(TPath.Combine(FFolder, '.git'));
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Assert.IsFalse(FSearch.Running, 'ohne Repository keine Suche');
  FAfterCompare();
  Assert.AreEqual('Commit abc', LastSaid);
end;

procedure TAtlasIdeBreakingSearchTests.OtherGoodStateSearchesAgain;
begin
  FStage.Choices := [TAtlasBreakingChoice.ChooseGood];
  FStage.GoodState := ' v2.3.0 ';
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cGoodRed);
  Assert.AreEqual(2, FStage.Starts);
  Assert.IsTrue(FSearch.Running);
  Assert.Contains(FStage.Call.ArgumentsJson, '"good":"v2.3.0"');
end;

procedure TAtlasIdeBreakingSearchTests.OtherBaseSearchesAgain;
begin
  FStage.Choices := [TAtlasBreakingChoice.ChooseGood];
  FStage.GoodState := 'v2.3.0';
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  Assert.DoesNotContain(FStage.Call.ArgumentsJson, '"base"');
  Answer(TAtlasServerToolOutcome.Answered, '{"status":"baseNotGreen","message":"HEAD ist auch rot."}');
  Assert.Contains(FStage.Call.ArgumentsJson, '"base":"v2.3.0"');
  Assert.DoesNotContain(FStage.Call.ArgumentsJson, '"good"');
  FStage.Choices := [TAtlasBreakingChoice.ChooseGood];
  FStage.GoodState := 'v2.4.0';
  Answer(TAtlasServerToolOutcome.Failed, 'v2.3.0 gibt es nicht.');
  Assert.AreEqual(3, FStage.Starts);
  Assert.Contains(FStage.Call.ArgumentsJson, '"base":"v2.4.0"');
end;

procedure TAtlasIdeBreakingSearchTests.RefusedShowsReason;
begin
  FStage.Choices := [TAtlasBreakingChoice.ChooseGood];
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Failed, 'Kein Tag gefunden.');
  Assert.AreEqual('Kein Tag gefunden.', FStage.Info.Summary);
  Assert.AreEqual(1, FStage.Starts);
  Assert.IsFalse(FSearch.Running);
end;

procedure TAtlasIdeBreakingSearchTests.ComparesThenReverts;
begin
  PutFile('a'#10'neu'#10'c', 'a'#10'neu'#10'c', True);
  FStage.Choices := [TAtlasBreakingChoice.Compare, TAtlasBreakingChoice.Revert];
  FindCause('["neu"]');
  Assert.AreEqual(1, FStage.Diffs.Count);
  Assert.EndsWith('|-alt|+neu', FStage.Diffs[0]);
  Assert.AreEqual('a|alt|c', FStage.Said[FStage.Said.Count - 2]);
  Assert.AreEqual('Vorschau Zurücknehmen', FStage.Said[FStage.Said.Count - 3]);
  Assert.StartsWith('Tests: Zurückgenommene Änderungsblöcke: 1.', LastSaid);
  Assert.Contains(LastSaid, TAtlasStrings.Text(TAtlasTextId.UndoMenu));
end;

procedure TAtlasIdeBreakingSearchTests.ChangeDuringPreviewStopsRevert;
begin
  PutFile('a'#10'neu'#10'c', 'a'#10'neu'#10'c', True);
  FChangesMeanwhile := True;
  FStage.Choices := [TAtlasBreakingChoice.Revert];
  FindCause('["neu"]');
  Assert.AreEqual('Vorschau Zurücknehmen', FStage.Said[FStage.Said.Count - 2]);
  Assert.StartsWith('Tests: Nicht zurückgenommen: Unit1.pas', LastSaid);
end;

procedure TAtlasIdeBreakingSearchTests.DeclinedPreviewReturnsToWindow;
begin
  PutFile('a'#10'neu'#10'c', 'a'#10'neu'#10'c', False);
  FStage.Choices := [TAtlasBreakingChoice.Revert, TAtlasBreakingChoice.Compare];
  FindCause('["neu"]');
  Assert.AreEqual('Vorschau Zurücknehmen', LastSaid);
  Assert.AreEqual(1, FStage.Diffs.Count, 'das Fenster kam wieder');
end;

procedure TAtlasIdeBreakingSearchTests.RemovedLinesNeedSavedState(ASame: Boolean);
begin
  PutFile('a'#10'c', 'a'#10'c' + StringOfChar('!', Ord(not ASame)), True);
  FStage.Choices := [TAtlasBreakingChoice.Revert];
  FindCause('[]');
  if ASame then
  begin
    Assert.AreEqual('a|alt|c', FStage.Said[FStage.Said.Count - 2]);
  end
  else
  begin
    Assert.StartsWith('Tests: Nicht zurückgenommen: Unit1.pas', LastSaid);
  end;
end;

procedure TAtlasIdeBreakingSearchTests.RemovedLinesStayAfterReload;
begin
  FStage.Choices := [TAtlasBreakingChoice.Revert];
  FSearch.StartAtCursor(TAtlasBreakingKind.Change);
  PutFile('davor'#10'a'#10'c', 'davor'#10'a'#10'c', True);
  TFile.SetLastWriteTime(TPath.Combine(FFolder, 'Unit1.pas'), IncMinute(Now));
  Answer(TAtlasServerToolOutcome.Answered, Format(cCause, ['[]']));
  Assert.StartsWith('Tests: Nicht zurückgenommen: Unit1.pas', LastSaid);
  Assert.AreEqual(-1, FStage.Said.IndexOf('Vorschau Zurücknehmen'), 'keine Vorschau');
end;

procedure TAtlasIdeBreakingSearchTests.DestroyCancelsAndIgnoresLateAnswers;
begin
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  FreeAndNil(FSearch);
  Assert.AreEqual(1, FStage.Cancels);
  FStage.Said.Clear;
  FStage.Call.OnProgress(1, 2);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  Assert.AreEqual(0, FStage.Said.Count);
  Assert.AreEqual('', FStage.Info.Title);
end;

procedure TAtlasIdeBreakingSearchTests.DestroyWhileWindowIsOpen;
begin
  FStage.Choices := [TAtlasBreakingChoice.Open];
  FStage.WhileOpen :=
    procedure
    begin
      FreeAndNil(FSearch);
    end;
  FSearch.StartAtCursor(TAtlasBreakingKind.Commit);
  Answer(TAtlasServerToolOutcome.Answered, cFound);
  Assert.StartsWith('Atlas: Verursachenden Commit', LastSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBreakingSearchTests);

end.
