unit Atlas.IDE.Base.Platform.Problems.NewCodeSource.Tests;

// Tests für die Quelle der geänderten Zeilen von „Nur neuer Code“ (#2374) mit ersetztem Zugang zu Server,
// Arbeitskopie und Texten: Schalter aus, ohne Versionsverwaltung, SVN mit Basis branch, welche Arbeitskopie
// gilt (Bibliotheksquelle, kein Editor, neues Repository), Anfrage an atlas/changedLines und ihre Antwort (gleicher
// Inhalt, andere Basis, andere Arbeitskopie, Fehler mit Grund), ungespeicherter Text offener Dateien, wann neu gefragt
// und was abgebrochen wird, ohne Server, Statuszeile in allen Zuständen und eine späte Antwort nach dem Ende der
// Quelle.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.NewCodeCache,
  Atlas.IDE.Base.Platform.Problems.NewCodeSource;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNewCodeSourceTests = class
  private
    FSaved: TAtlasLanguage;
    FKind: TAtlasVcsKind;
    FRequests: Integer;
    FMethod: string;
    FParams: string;
    FDone: TProc<string, string>;
    FCancelled: TFunc<Boolean>;
    FServer: Boolean;
    /// <summary>Zeit von Main.pas und der Ablage der Arbeitskopie; andere Dateien haben 7.</summary>
    FAge: Int64;
    FStoreAge: Int64;
    FAgeCalls: Integer;
    FGitDir: string;
    /// <summary>Offene Dateien mit dem Text, den der Server kennt.</summary>
    FSynced: TArray<TAtlasNewCodeText>;
    /// <summary>Text, in dem die Befunde von Main.pas stehen.</summary>
    FShown: string;
    FSource: TAtlasNewCodeSource;
    function Environment: TAtlasNewCodeEnvironment;
    /// <summary>Texte des Servers und der Befunde für AEnvironment.</summary>
    procedure AddTexts(var AEnvironment: TAtlasNewCodeEnvironment);
    function Settings(AEnabled: Boolean; const ABase: string): TAtlasNewCodeSettings;
    procedure Tick(const ABase: string; ANowMs: UInt64);
    /// <summary>Takt mit AFileName im oberen Editor, dem Projekt AProject und der Basis branch.</summary>
    procedure TickFile(const AFileName, AProject: string; ANowMs: UInt64);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwitchOffHasNoLines;
    [Test]
    procedure SwitchOffStillKnowsTheBlock;
    [Test]
    procedure WithoutVcsTheSwitchIsBlocked;
    [Test]
    procedure BranchUnderSvnIsBlocked;
    [Test]
    procedure DaysUnderSvnAsksTheServer;
    [Test]
    procedure AsksTheServerWithBase;
    [Test]
    procedure AnswerGivesTheLines;
    [Test]
    procedure NoLineCountsBeforeTheAnswer;
    /// <summary>Bekommt der Server anderen Text, wird nach einer Pause nur danach gefragt.</summary>
    [Test]
    procedure ChangedTextAsksForTheTexts;
    /// <summary>Auch der Text einer Datei hinter einem anderen Reiter zählt.</summary>
    [Test]
    procedure TextBehindAnotherTabCounts;
    [Test]
    procedure TextsWaitForTheRunningQuery;
    /// <summary>Bis zur Antwort stehen die Bereiche im selben Text wie die Befunde.</summary>
    [Test]
    procedure LinesFollowTheTextOfTheFindings;
    [Test]
    procedure SavingAsksForEverything;
    [Test]
    procedure SaveAsksAgain;
    /// <summary>Zwei Dateien mit verschiedener Zeit im Wechsel: Nur Speichern fragt neu.</summary>
    [Test]
    procedure ChangingTheTabAsksOnlyOnce;
    [Test]
    procedure OutdatedRequestIsCancelled;
    /// <summary>Mehrere Takte in einer Sekunde lesen die Zeiten nur einmal.</summary>
    [Test]
    procedure AgesAreReadOncePerSecond;
    /// <summary>Worktree und Submodul: HEAD und logs liegen im verwiesenen Ordner.</summary>
    [Test]
    procedure CommitInAWorktreeAsksAgain;
    /// <summary>Andere Basis: Die alte Antwort gilt nicht mehr, auch wenn die neue Anfrage scheitert.</summary>
    [Test]
    procedure OtherBaseDropsTheAnswer;
    [Test]
    procedure FailureIsShownBesideTheOldAnswer;
    [Test]
    procedure SameAnswerKeepsTheLines;
    [Test]
    procedure AnswerForAnotherWorkingCopyDoesNotCount;
    /// <summary>Die Statusleiste zählt erst mit einer Antwort nur neue Befunde.</summary>
    [Test]
    procedure AnsweredLinesNeedAnAnswer;
    [Test]
    procedure LibrarySourceKeepsTheWorkingCopy;
    [Test]
    procedure WithoutEditorTheProjectCounts;
    /// <summary>git init im offenen Ordner hebt die Sperre nach einigen Sekunden auf.</summary>
    [Test]
    procedure NewRepositoryIsFound;
    [Test]
    procedure WithoutServerTheStatusSaysSo;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
  end;

implementation

uses
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

const
  cRoot = 'repo';

function MainFile: string;
begin
  Result := cRoot + PathDelim + 'Source' + PathDelim + 'Main.pas';
end;

function OtherFile: string;
begin
  Result := cRoot + PathDelim + 'Source' + PathDelim + 'Other.pas';
end;

/// <summary>Quelle aus dem Installationsordner, ohne Versionsverwaltung.</summary>
function LibraryFile: string;
begin
  Result := 'lib' + PathDelim + 'System.Classes.pas';
end;

function ProjectFile: string;
begin
  Result := cRoot + PathDelim + 'Kasse.dproj';
end;

/// <summary>Antwort des Servers für die Arbeitskopie ARoot ('' = nicht genannt): Main.pas mit den Zeilen 4 bis 6
/// gegenüber main.</summary>
function AnswerJson(const ARoot: string = ''): string;
begin
  Result := '{"vcs":"Git","base":"branch","ref":"main","root":"' + ARoot + '","files":[{"uri":"' +
    StringReplace(MainFile, '\', '\\', [rfReplaceAll]) + '","spans":[[4,6]]}]}';
end;

{ TAtlasNewCodeSourceTests }

procedure TAtlasNewCodeSourceTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FKind := TAtlasVcsKind.Git;
  FServer := True;
  // DUnitX legt die Testklasse nur einmal an: Zähler je Test auf null.
  FRequests := 0;
  FAge := 0;
  FSource := TAtlasNewCodeSource.Create(Environment);
end;

procedure TAtlasNewCodeSourceTests.TearDown;
begin
  FreeAndNil(FSource);
  FDone := nil;
  FCancelled := nil;
  FParams := '';
  FMethod := '';
  FGitDir := '';
  FSynced := nil;
  FShown := '';
  TAtlasStrings.Language := FSaved;
end;

function TAtlasNewCodeSourceTests.Environment: TAtlasNewCodeEnvironment;
begin
  Result := Default(TAtlasNewCodeEnvironment);
  Result.Request :=
    function(const AMethod, AParamsJson: string; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string, string>): Boolean
    begin
      Result := FServer;
      if Result then
      begin
        Inc(FRequests);
        FMethod := AMethod;
        FParams := AParamsJson;
        FCancelled := ACancelled;
        FDone := ADone;
      end;
    end;
  AddTexts(Result);
  Result.Age :=
    function(APath: string): Int64
    begin
      Inc(FAgeCalls);
      Result := 7;
      if SameText(APath, MainFile) then
      begin
        Result := FAge;
      end
      else if SameText(APath, FGitDir + PathDelim + 'logs' + PathDelim + 'HEAD') then
      begin
        Result := FStoreAge;
      end;
    end;
  Result.Detect :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider): TAtlasVcsWorkingCopy
    begin
      Result := TAtlasVcsWorkingCopy.Empty;
      if AFolder.StartsWith(cRoot) then
      begin
        Result.Kind := FKind;
        Result.Root := cRoot;
      end;
    end;
  Result.GitDir :=
    function(ARoot: string): string
    begin
      Result := FGitDir;
    end;
end;

procedure TAtlasNewCodeSourceTests.AddTexts(var AEnvironment: TAtlasNewCodeEnvironment);
begin
  AEnvironment.Synced :=
    function: TArray<TAtlasNewCodeText>
    begin
      Result := Copy(FSynced);
    end;
  AEnvironment.Shown :=
    function(AFileName: string): string
    begin
      Result := '';
      if SameText(AFileName, MainFile) then
      begin
        Result := FShown;
      end;
    end;
end;

function TAtlasNewCodeSourceTests.Settings(AEnabled: Boolean; const ABase: string): TAtlasNewCodeSettings;
begin
  Result.Enabled := AEnabled;
  Result.Base := ABase;
  Result.Days := 30;
  Result.Provider := 'auto';
end;

procedure TAtlasNewCodeSourceTests.Tick(const ABase: string; ANowMs: UInt64);
begin
  FSource.Update(Settings(True, ABase), MainFile, '', ANowMs);
end;

procedure TAtlasNewCodeSourceTests.TickFile(const AFileName, AProject: string; ANowMs: UInt64);
begin
  FSource.Update(Settings(True, 'branch'), AFileName, AProject, ANowMs);
end;

procedure TAtlasNewCodeSourceTests.SwitchOffHasNoLines;
begin
  FSource.Update(Settings(False, 'branch'), MainFile, '', 0);
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual('', FSource.Status(1, 2));
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.SwitchOffStillKnowsTheBlock;
begin
  FKind := TAtlasVcsKind.None;
  FSource.Update(Settings(False, 'branch'), MainFile, '', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block));
  Assert.AreEqual('', FSource.Status(1, 2));
end;

procedure TAtlasNewCodeSourceTests.WithoutVcsTheSwitchIsBlocked;
begin
  FKind := TAtlasVcsKind.None;
  Tick('branch', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block));
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual(TAtlasNewCodeStatus.Reason(TAtlasNewCodeBlock.NoVcs), FSource.Status(1, 2));
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.BranchUnderSvnIsBlocked;
begin
  FKind := TAtlasVcsKind.Svn;
  Tick('branch', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.BranchNeedsGit), Ord(FSource.Block));
  Assert.AreEqual('SVN', FSource.Vcs);
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.DaysUnderSvnAsksTheServer;
begin
  FKind := TAtlasVcsKind.Svn;
  Tick('days', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(FSource.Block));
  Assert.AreEqual(1, FRequests);
  Assert.Contains(FParams, '"days"');
end;

procedure TAtlasNewCodeSourceTests.AsksTheServerWithBase;
begin
  Tick('branch', 0);
  Tick('branch', 250);
  Assert.AreEqual(1, FRequests, 'eine Anfrage, solange sie läuft');
  Assert.AreEqual('atlas/changedLines', FMethod);
  Assert.Contains(FParams, '"branch"');
  Assert.AreEqual('0 neu · 3 gesamt · geänderte Zeilen werden ermittelt …', FSource.Status(0, 3));
end;

procedure TAtlasNewCodeSourceTests.AnswerGivesTheLines;
var
  mVersion: Integer;
begin
  Tick('branch', 0);
  mVersion := FSource.Version;
  FDone(AnswerJson, '');
  Tick('branch', 250);
  Assert.IsTrue(FSource.Version > mVersion);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 5, 5));
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 8, 8));
  Assert.AreEqual('2 neu · 9 gesamt · Basis: Abzweig von main', FSource.Status(2, 9));
end;

/// <summary>Der Server kennt AFileName mit dem Text AText.</summary>
function Known(const AFileName, AText: string): TAtlasNewCodeText;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
end;

/// <summary>Zehn Zeilen, dahinter AEnd.</summary>
function TenLines(const AEnd: string = ''): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to 9 do
  begin
    Result := Result + 'Zeile ' + IntToStr(mIndex) + #13#10;
  end;
  Result := Result + AEnd;
end;

procedure TAtlasNewCodeSourceTests.NoLineCountsBeforeTheAnswer;
begin
  FSynced := [Known(MainFile, TenLines)];
  FShown := 'neu'#13#10 + TenLines;
  Tick('uncommitted', 0);
  Assert.IsNotNull(FSource.Lines);
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 0, MaxInt));
end;

procedure TAtlasNewCodeSourceTests.ChangedTextAsksForTheTexts;
begin
  FSynced := [Known(MainFile, TenLines)];
  Tick('branch', 0);
  Assert.Contains(FParams, '"openDocuments":true');
  Assert.Contains(FParams, '"onlyTexts":false');
  FDone(AnswerJson, '');
  Tick('branch', 5000);
  Assert.AreEqual(1, FRequests, 'derselbe Text');
  FSynced := [Known(MainFile, TenLines('a'))];
  Tick('branch', 5250);
  FSynced := [Known(MainFile, TenLines('ab'))];
  Tick('branch', 5500);
  Tick('branch', 5500 + TAtlasNewCodeTexts.cQuietMs - 1);
  Assert.AreEqual(1, FRequests, 'es wird noch getippt');
  Tick('branch', 5500 + TAtlasNewCodeTexts.cQuietMs);
  Assert.AreEqual(2, FRequests);
  Assert.Contains(FParams, '"openDocuments":true');
  Assert.Contains(FParams, '"onlyTexts":true');
  FDone(AnswerJson, '');
  Tick('branch', 20000);
  Assert.AreEqual(2, FRequests, 'nur einmal je Text');
end;

procedure TAtlasNewCodeSourceTests.TextBehindAnotherTabCounts;
begin
  FSynced := [Known(MainFile, TenLines), Known(OtherFile, 'a')];
  TickFile(OtherFile, '', 0);
  FDone(AnswerJson, '');
  FShown := 'neu'#13#10 + TenLines;
  FSynced := [Known(MainFile, FShown), Known(OtherFile, 'a')];
  TickFile(OtherFile, '', 2000);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 7, 7), 'gleich verschoben');
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 0, 0), 'gleich neu');
  TickFile(OtherFile, '', 2000 + TAtlasNewCodeTexts.cQuietMs);
  Assert.AreEqual(2, FRequests);
  Assert.Contains(FParams, '"onlyTexts":true');
end;

procedure TAtlasNewCodeSourceTests.TextsWaitForTheRunningQuery;
begin
  FSynced := [Known(MainFile, TenLines)];
  Tick('branch', 0);
  FSynced := [Known(MainFile, TenLines('a'))];
  Tick('branch', 250);
  Tick('branch', 5000);
  Assert.AreEqual(1, FRequests, 'eine nach der anderen');
  FDone('', 'gesperrt');
  Tick('branch', 5250);
  Assert.AreEqual(1, FRequests, 'nach dem Fehler erst nach der Pause');
  Tick('branch', TAtlasNewCodeCache.cRetryMs);
  Assert.AreEqual(2, FRequests);
  Assert.Contains(FParams, '"onlyTexts":false');
end;

procedure TAtlasNewCodeSourceTests.LinesFollowTheTextOfTheFindings;
begin
  FShown := TenLines;
  FSynced := [Known(MainFile, FShown)];
  Tick('branch', 0);
  FDone(AnswerJson, '');
  Tick('branch', 250);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 4, 4));
  // Drei Zeilen oben eingefügt: Der Server weiß noch nichts davon, die Befunde stehen schon weiter unten.
  FShown := 'x'#13#10'y'#13#10'z'#13#10 + TenLines;
  Tick('branch', 500);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 0, 2), 'eingefügt');
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 3, 6), 'alte Zeilen');
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 7, 7));
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 9, 9));
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 10, 12), 'alte Zeilen dahinter');
  Assert.AreEqual(1, FRequests);
end;

procedure TAtlasNewCodeSourceTests.SavingAsksForEverything;
begin
  FSynced := [Known(MainFile, TenLines)];
  Tick('branch', 0);
  FDone(AnswerJson, '');
  FSynced := [Known(MainFile, TenLines('a'))];
  Tick('branch', 250);
  Inc(FAge);
  Tick('branch', 5000);
  Assert.AreEqual(2, FRequests);
  Assert.Contains(FParams, '"onlyTexts":false');
  FDone(AnswerJson, '');
  Tick('branch', 10000);
  Assert.AreEqual(2, FRequests, 'der Text war schon dabei');
end;

procedure TAtlasNewCodeSourceTests.SaveAsksAgain;
begin
  Tick('branch', 0);
  FDone(AnswerJson, '');
  Tick('branch', 250);
  Assert.AreEqual(1, FRequests);
  // Gespeichert: Die Datei hat eine neue Zeit.
  Inc(FAge);
  Tick('branch', TAtlasNewCodeSource.cAgeMs);
  Assert.AreEqual(2, FRequests);
end;

procedure TAtlasNewCodeSourceTests.ChangingTheTabAsksOnlyOnce;
begin
  FAge := 5;
  TickFile(MainFile, '', 0);
  FDone(AnswerJson, '');
  TickFile(OtherFile, '', 1000);
  TickFile(MainFile, '', 2000);
  TickFile(OtherFile, '', 3000);
  Assert.AreEqual(1, FRequests);
  Inc(FAge);
  TickFile(MainFile, '', 4000);
  Assert.AreEqual(2, FRequests, 'gespeichert');
end;

procedure TAtlasNewCodeSourceTests.OutdatedRequestIsCancelled;
var
  mFirst, mSecond: TFunc<Boolean>;
begin
  Tick('branch', 0);
  mFirst := FCancelled;
  Assert.IsFalse(mFirst());
  Tick('uncommitted', 250);
  mSecond := FCancelled;
  Assert.IsTrue(mFirst(), 'überholt');
  Assert.IsFalse(mSecond());
  FreeAndNil(FSource);
  Assert.IsTrue(mSecond(), 'die Quelle ist fort');
end;

procedure TAtlasNewCodeSourceTests.AgesAreReadOncePerSecond;
var
  mCalls: Integer;
begin
  Tick('branch', 0);
  mCalls := FAgeCalls;
  Tick('branch', 250);
  Tick('branch', 500);
  Tick('branch', 750);
  Assert.AreEqual(mCalls, FAgeCalls);
  TickFile(OtherFile, '', 800);
  Assert.IsTrue(FAgeCalls > mCalls, 'andere Datei: sofort');
end;

procedure TAtlasNewCodeSourceTests.CommitInAWorktreeAsksAgain;
begin
  FGitDir := 'haupt' + PathDelim + '.git' + PathDelim + 'worktrees' + PathDelim + 'w';
  Tick('branch', 0);
  FDone(AnswerJson, '');
  Tick('branch', 1000);
  Assert.AreEqual(1, FRequests);
  Inc(FStoreAge);
  Tick('branch', 2000);
  Assert.AreEqual(2, FRequests);
end;

procedure TAtlasNewCodeSourceTests.OtherBaseDropsTheAnswer;
begin
  Tick('branch', 0);
  FDone(AnswerJson, '');
  Tick('branch', 250);
  Tick('uncommitted', 500);
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 5, 5), 'Zeilen der alten Basis');
  Assert.AreEqual('0 neu · 3 gesamt · geänderte Zeilen werden ermittelt …', FSource.Status(0, 3));
  FDone('', 'Kein Zweig main');
  Tick('uncommitted', 750);
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 5, 5), 'nach dem Fehler');
  Assert.AreEqual('0 neu · 3 gesamt · geänderte Zeilen nicht ermittelt: Kein Zweig main', FSource.Status(0, 3));
end;

procedure TAtlasNewCodeSourceTests.FailureIsShownBesideTheOldAnswer;
var
  mFailedAt: UInt64;
begin
  Tick('branch', 0);
  FDone(AnswerJson, '');
  mFailedAt := TAtlasNewCodeCache.cRefreshMs;
  Tick('branch', mFailedAt);
  Assert.AreEqual(2, FRequests);
  FDone('', 'git ist'#13#10'gesperrt');
  Tick('branch', mFailedAt + 250);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 5, 5), 'derselbe Vergleich: Die alte Antwort gilt weiter');
  Assert.AreEqual('2 neu · 9 gesamt · Basis: Abzweig von main · geänderte Zeilen nicht ermittelt: git ist gesperrt',
    FSource.Status(2, 9));
  Tick('branch', mFailedAt + TAtlasNewCodeCache.cRetryMs);
  Assert.AreEqual(3, FRequests, 'bald noch einmal');
end;

procedure TAtlasNewCodeSourceTests.SameAnswerKeepsTheLines;
var
  mLines: IAtlasNewCodeLines;
begin
  Tick('branch', 0);
  FDone(AnswerJson, '');
  Tick('branch', 250);
  mLines := FSource.Lines;
  Tick('branch', TAtlasNewCodeCache.cRefreshMs);
  FDone(AnswerJson, '');
  Tick('branch', TAtlasNewCodeCache.cRefreshMs + 250);
  Assert.IsTrue(mLines = FSource.Lines, 'gleicher Inhalt');
  Tick('branch', 2 * TAtlasNewCodeCache.cRefreshMs);
  FDone('', '');
  Tick('branch', 2 * TAtlasNewCodeCache.cRefreshMs + 250);
  Assert.AreEqual(3, FRequests);
  Assert.IsTrue(mLines = FSource.Lines, 'Fehler');
end;

procedure TAtlasNewCodeSourceTests.AnswerForAnotherWorkingCopyDoesNotCount;
begin
  Tick('branch', 0);
  FDone(AnswerJson('fremd'), '');
  Tick('branch', 250);
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 5, 5));
  Assert.Contains(FSource.Status(0, 3), 'nicht ermittelt: verglichen wurde eine andere Arbeitskopie (fremd)');
  Tick('branch', TAtlasNewCodeCache.cRetryMs);
  FDone(AnswerJson('Repo/'), '');
  Tick('branch', TAtlasNewCodeCache.cRetryMs + 250);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 5, 5), 'andere Schreibung derselben Wurzel');
end;

procedure TAtlasNewCodeSourceTests.AnsweredLinesNeedAnAnswer;
begin
  Tick('branch', 0);
  Assert.IsNull(FSource.AnsweredLines);
  Assert.AreEqual('geänderte Zeilen werden ermittelt …', FSource.Notice);
  FDone(AnswerJson, '');
  Tick('branch', 250);
  Assert.IsNotNull(FSource.AnsweredLines);
  Assert.AreEqual('', FSource.Notice);
  FServer := False;
  Tick('uncommitted', 500);
  Assert.IsNull(FSource.AnsweredLines);
  Assert.Contains(FSource.Notice, 'nicht ermittelt');
  FSource.Update(Settings(False, 'branch'), MainFile, '', 750);
  Assert.AreEqual('', FSource.Notice, 'ausgeschaltet');
end;

procedure TAtlasNewCodeSourceTests.LibrarySourceKeepsTheWorkingCopy;
begin
  TickFile(MainFile, 'lib' + PathDelim + 'Kasse.dproj', 0);
  FDone(AnswerJson, '');
  TickFile(LibraryFile, 'lib' + PathDelim + 'Kasse.dproj', 1000);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(FSource.Block));
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 5, 5));
  Assert.AreEqual(1, FRequests);
  // Ein anderes Projekt, auch ohne Versionsverwaltung: Die Arbeitskopie des alten gilt nicht mehr.
  TickFile(LibraryFile, 'lib' + PathDelim + 'Lager.dproj', 2000);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block));
end;

procedure TAtlasNewCodeSourceTests.WithoutEditorTheProjectCounts;
begin
  TickFile('', ProjectFile, 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(FSource.Block));
  Assert.AreEqual(1, FRequests);
  Assert.Contains(FParams, 'Kasse.dproj');
end;

procedure TAtlasNewCodeSourceTests.NewRepositoryIsFound;
begin
  FKind := TAtlasVcsKind.None;
  Tick('branch', 0);
  FKind := TAtlasVcsKind.Git;
  Tick('branch', 250);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block), 'nicht bei jedem Takt suchen');
  Tick('branch', TAtlasNewCodeSource.cSearchMs);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(FSource.Block));
end;

procedure TAtlasNewCodeSourceTests.WithoutServerTheStatusSaysSo;
begin
  FServer := False;
  Tick('branch', 0);
  Assert.Contains(FSource.Status(0, 0), 'nicht ermittelt');
  Assert.IsNotNull(FSource.Lines, 'gefiltert bleibt gefiltert');
end;

procedure TAtlasNewCodeSourceTests.LateAnswerAfterFreeIsIgnored;
begin
  Tick('branch', 0);
  FreeAndNil(FSource);
  // Die späte Antwort fasst die freigegebene Quelle nicht an (sonst Zugriffsverletzung).
  FDone(AnswerJson, '');
  Assert.AreEqual(1, FRequests);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeSourceTests);

end.
