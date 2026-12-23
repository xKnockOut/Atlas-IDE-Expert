unit Core.MergeRisks.Tests;

// Tests von get_merge_risks (#3637) über einen gefälschten Git-Zugang und eine einfache Prüfung: Befund nur nach dem
// Zusammenführen mit dem Commit der Gegenseite (auch über weitere Namen des Befunds), Befund schon auf einer Seite
// (nicht gemeldet), Textkonflikte (nicht geprüft), direkte Nutzer über git grep, Git älter als 2.38, kein
// Repository, unbekanntes Ziel, Vorgabe für das Ziel (Hauptbranch des Projekts, sonst der erste vorhandene), Prüfung
// ohne RTL, mehr Units als ein Lauf prüft, nicht lesbare Units und gescheiterte Suche nach Nutzern (Fehler statt
// Lücke), nur lesende Git-Befehle, Bericht als Text und JSON; dazu der Aufruf von Git (ProcessGit) über einen
// gefälschten Runner: Pfade mit Umlauten, Quelltexte in Windows-1252, Exit-Codes, fehlendes git und Zeitlimit.
// Dateinamen in der Schreibweise des geöffneten Ordners, Grund von „kein Repository“, Stand ohne Branch und Zahl der
// git-Aufrufe je Unit.

interface

uses
  DUnitX.TestFramework,
  Core.CheckCi,
  Core.MergeRisks;

type
  [TestFixture]
  TMergeRisksTests = class
  private
    FCalls: TArray<string>;
    FVersion: string;
    FConflicts: string;
    FBranchBasis: string;
    FTargets: TArray<string>;
    FRoot: string;
    /// <summary>Ausgabe von git ohne Repository (FRoot = '').</summary>
    FRootError: string;
    /// <summary>Wurzel, unter der die Prüfung die Dateinamen erwartet.</summary>
    FFileRoot: string;
    /// <summary>Kein Branch ausgecheckt.</summary>
    FDetached: Boolean;
    FAvailable: Boolean;
    /// <summary>Die Wortsuche (-S) findet keinen Commit, nur die Suche in geänderten Zeilen (-G).</summary>
    FOnlyChangedLines: Boolean;
    /// <summary>Related des Befunds aus Check.</summary>
    FRelated: TArray<string>;
    /// <summary>So viele weitere Units (Src/U0.pas …) hat das Ziel geändert.</summary>
    FMoreUnits: Integer;
    /// <summary>Dieses „Stand:Pfad“ gibt es, git show scheitert aber daran.</summary>
    FUnreadable: string;
    /// <summary>git grep nach den Nutzern scheitert.</summary>
    FGrepFails: Boolean;
    function Git: TCheckCiGit;
    function Check: TMergeRiskCheck;
    function Host: TMergeRiskHost;
    function Request: TMergeRiskRequest;
    function Called(const APrefix: string): Integer;
    /// <summary>Lauf mit AMore weiteren Units; Aufrufe von git, die nicht den Text einer Unit holen.</summary>
    function OtherCalls(AMore: Integer): Integer;
    function TargetWithMainBranch(const ATarget: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Umbenennung auf dem Ziel gegen neue Verwendung im Branch: ein Befund, mit dem Commit des Ziels;
    /// geprüft werden die geänderten Units beider Seiten und der direkte Nutzer aus git grep.</summary>
    [Test]
    procedure ReportsFindingOnlyAfterMerge;
    /// <summary>Ändert die Gegenseite nur die Zeile mit dem Namen (Signatur), ändert sich die Zahl der Vorkommen
    /// nicht: der Commit kommt aus der Suche in geänderten Zeilen (-G).</summary>
    [Test]
    procedure FindsCommitThatChangedTheLine;
    /// <summary>Nennt der Befund weitere Namen (Typ statt der Variablen an der Stelle), kommt der Commit vom ersten,
    /// den die Gegenseite geändert hat; nach Name wird dann nicht gesucht.</summary>
    [Test]
    procedure FindsCommitThroughRelatedNames;
    /// <summary>Steht ein Name mehrfach zur Suche an, fragt der Lauf git je Seite nur einmal nach ihm.</summary>
    [Test]
    procedure SearchesEachNameOnce;
    /// <summary>Je Unit und Stand ein git show; alle anderen Aufrufe hängen nicht von der Zahl der Units ab.</summary>
    [Test]
    procedure GitCallsPerUnitAreBounded;
    /// <summary>Besteht der Fehler schon im Branch allein, wird er nicht gemeldet.</summary>
    [Test]
    procedure IgnoresFindingOfOneSide;
    /// <summary>Textkonflikte werden genannt; die Unit mit Konflikt wird nicht gelesen und nicht geprüft.</summary>
    [Test]
    procedure ListsConflictsAndSkipsTheirUnits;
    /// <summary>Mit depth 0 kein git grep nach Nutzern.</summary>
    [Test]
    procedure DepthZeroChecksOnlyChangedUnits;
    /// <summary>Git 2.37: klare Meldung statt Fehler, ohne Probe-Zusammenführung.</summary>
    [Test]
    procedure OldGitGivesClearMessage;
    /// <summary>Versionsangaben von Git: ab 2.38, auch mit Zusatz (windows.1).</summary>
    [Test]
    procedure RecognisesSupportedGitVersions;
    /// <summary>Kein Repository: Fehler mit Ordner.</summary>
    [Test]
    procedure NoRepositoryFails;
    /// <summary>Den Grund nennt die erste Zeile von git (z. B. fremder Eigentümer des Ordners).</summary>
    [Test]
    procedure FirstGitErrorIsNamed;
    /// <summary>Ohne ausgecheckten Branch steht der kurze Commit im Bericht statt „HEAD“.</summary>
    [Test]
    procedure DetachedHeadNamesCommit;
    /// <summary>Ist das Repository über eine Verknüpfung geöffnet, haben die Dateinamen deren Schreibweise wie im
    /// Index; liegt der Ordner anders, gilt die Wurzel von git.</summary>
    [Test]
    procedure FileNamesFollowTheOpenedFolder;
    /// <summary>Unbekanntes Ziel: Fehler mit Namen.</summary>
    [Test]
    procedure UnknownTargetFails;
    /// <summary>Ohne target: der erste vorhandene Kandidat (origin/HEAD, main, master).</summary>
    [Test]
    procedure DefaultTargetIsFirstExistingCandidate;
    /// <summary>Der Hauptbranch auf dem Server geht dem lokalen vor, auch ohne origin/HEAD.</summary>
    [Test]
    procedure DefaultTargetPrefersServerBranch;
    /// <summary>Ohne target zuerst der Hauptbranch des Projekts, auf dem Server vor dem lokalen; gibt es ihn nicht,
    /// die übrigen Kandidaten. Ein angegebenes Ziel hat Vorrang.</summary>
    [Test]
    procedure MainBranchOfProjectIsDefaultTarget;
    /// <summary>Kein Kandidat vorhanden: Fehler mit allen versuchten Namen.</summary>
    [Test]
    procedure NoTargetNamesTheCandidates;
    /// <summary>Prüfung ohne RTL: Hinweis im Bericht, keine Befunde; im JSON checkAvailable = false mit Grund.
    /// </summary>
    [Test]
    procedure UnavailableCheckIsNamed;
    /// <summary>Mehr Units, als ein Lauf prüft: Der Bericht nennt die Zahl der ausgelassenen.</summary>
    [Test]
    procedure CountsOmittedUnits;
    /// <summary>Lässt sich eine vorhandene Unit nicht lesen, scheitert der Lauf und nennt sie; fehlt sie nur im Stand,
    /// entfällt sie.</summary>
    [Test]
    procedure UnreadableUnitFails;
    /// <summary>Scheitert die Suche nach Nutzern, scheitert der Lauf, statt sie auszulassen.</summary>
    [Test]
    procedure FailedUserSearchFails;
    /// <summary>Arbeitskopie, Index und Branches bleiben unberührt: nur lesende Git-Befehle.</summary>
    [Test]
    procedure UsesOnlyReadingGitCommands;
    /// <summary>JSON mit Status, Seiten, Konflikten, geprüften Units und Befunden.</summary>
    [Test]
    procedure JsonCarriesTheSameFields;
    /// <summary>Pfade mit Umlauten kommen unverändert, Git nimmt keine Sperre und schreibt Commit-Texte in UTF-8.
    /// </summary>
    [Test]
    procedure ProcessGitAsksForPlainPaths;
    /// <summary>Quelltexte in Windows-1252 und UTF-8 behalten ihre Umlaute.</summary>
    [Test]
    procedure ProcessGitReadsAnsiSources;
    /// <summary>Exit-Code 0 und 1 gelten, andere und ein nicht gestartetes Git sind Fehler mit dem Text aus stderr,
    /// ohne den mit dem Grund (nicht gefunden, Zeitlimit).</summary>
    [Test]
    procedure ProcessGitReportsErrors;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.VersionControl.Repository.Contract;

const
  cBasisOld = 'unit Basis; procedure Alt;';
  cBasisNew = 'unit Basis; procedure Neu;';
  cNutzer = 'unit Nutzer; begin Alt; end.';
  cAndere = 'unit Andere; uses Basis; begin Neu; end.';
  /// <summary>Anfang der Suche nach dem Commit.</summary>
  cLog = 'log -n 1 --no-renames --format=%h%x09%s ';

{ TMergeRisksTests }

procedure TMergeRisksTests.Setup;
begin
  FCalls := nil;
  FVersion := 'git version 2.43.0';
  FConflicts := '';
  FBranchBasis := cBasisOld;
  FTargets := ['main'];
  FRoot := '/repo';
  FRootError := '';
  FFileRoot := '/repo';
  FDetached := False;
  FAvailable := True;
  FOnlyChangedLines := False;
  FRelated := nil;
  FMoreUnits := 0;
  FUnreadable := '';
  FGrepFails := False;
end;

procedure TMergeRisksTests.TearDown;
begin
  FCalls := nil;
  FVersion := '';
  FConflicts := '';
  FBranchBasis := '';
  FTargets := nil;
  FRoot := '';
  FRootError := '';
  FFileRoot := '';
  FRelated := nil;
  FUnreadable := '';
end;

/// <summary>Inhalt einer Datei je Stand: b1 = Branch, t1 = Ziel, tree1 = zusammengeführt.</summary>
function ShowText(const ASpec, ABranchBasis: string; out AText: string): Boolean;
begin
  Result := True;
  if (ASpec = 'b1:Src/Basis.pas') then
  begin
    AText := ABranchBasis;
  end
  else if (ASpec = 't1:Src/Basis.pas') or (ASpec = 'tree1:Src/Basis.pas') then
  begin
    AText := cBasisNew;
  end
  else if (ASpec = 'b1:Src/Nutzer.pas') or (ASpec = 'tree1:Src/Nutzer.pas') then
  begin
    AText := #$FEFF + cNutzer;
  end
  else if (ASpec = 'b1:Src/Andere.pas') or (ASpec = 't1:Src/Andere.pas') or (ASpec = 'tree1:Src/Andere.pas') then
  begin
    AText := cAndere;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Feste Antworten des gefälschten git je Aufruf; False für andere Aufrufe.</summary>
function FixedAnswer(const ACall: string; out AOutput: string): Boolean;
const
  cCalls: array[0..11] of string = ('rev-parse --abbrev-ref HEAD', 'rev-parse --verify --quiet HEAD^{commit}',
    'merge-base b1 t1', 'rev-list --count base..b1', 'rev-list --count base..t1',
    'diff --name-only --no-renames base b1 -- :(icase)*.pas',
    'diff --name-only --no-renames base t1 -- :(icase)*.pas',
    'grep --no-color -l -i -w -F -e Nutzer tree1 -- :(icase)*.pas',
    'grep --no-color -l -i -w -F -e Nutzer -e Basis tree1 -- :(icase)*.pas',
    cLog + '--pickaxe-regex -S\bAlt\b base..t1 -- :(icase)*.pas', cLog + '-G\bAlt\b base..t1 -- :(icase)*.pas',
    cLog + '-G\bTKarte\b base..t1 -- :(icase)*.pas');
  cAnswers: array[0..11] of string = ('feature/x', 'b1', 'base', '4', '12', 'Src/Nutzer.pas', 'Src/Basis.pas',
    'tree1:Src/Andere.pas'#10'tree1:Src/Nutzer.pas', 'tree1:Src/Andere.pas'#10'tree1:Src/Nutzer.pas',
    'abc1234'#9'Alt in Neu umbenannt (#5)', 'def5678'#9'Alt bekommt einen Parameter (#6)',
    'fed9012'#9'TKarte ist jetzt ein Record (#8)');
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(cCalls) do
  begin
    if ACall = cCalls[mIndex] then
    begin
      AOutput := cAnswers[mIndex] + #10;
      Exit(True);
    end;
  end;
  AOutput := '';
  Result := False;
end;

/// <summary>Stand zu "rev-parse --verify --quiet X^{commit}": t1 für ein Ziel aus ATargets, sonst False.</summary>
function TargetAnswer(const ACall: string; const ATargets: TArray<string>; out AOutput: string): Boolean;
var
  mTarget: string;
begin
  AOutput := '';
  for mTarget in ATargets do
  begin
    if ACall = 'rev-parse --verify --quiet ' + mTarget + '^{commit}' then
    begin
      AOutput := 't1'#10;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>ACount Zeilen Src/U0.pas, Src/U1.pas …</summary>
function MoreUnits(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to ACount - 1 do
  begin
    Result := Result + Format('Src/U%d.pas'#10, [mIndex]);
  end;
end;

/// <summary>Antworten auf gescheiterte Aufrufe: git grep mit AGrepFails, git show für AUnreadable, das es nach
/// git rev-parse aber gibt; False für andere Aufrufe.</summary>
function FailingAnswer(const ACall, AUnreadable: string; AGrepFails: Boolean; out AOutput: string;
  out ASuccess: Boolean): Boolean;
begin
  AOutput := '';
  ASuccess := False;
  Result := True;
  if AGrepFails and ACall.StartsWith('grep ') then
  begin
    AOutput := 'grep kaputt';
  end
  else if (AUnreadable <> '') and (ACall = 'show ' + AUnreadable) then
  begin
    AOutput := 'show kaputt';
  end
  else if (AUnreadable <> '') and (ACall = 'rev-parse --verify --quiet ' + AUnreadable) then
  begin
    AOutput := 'blob1'#10;
    ASuccess := True;
  end
  else
  begin
    Result := False;
  end;
end;

function TMergeRisksTests.Git: TCheckCiGit;
begin
  Result :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      mCall := string.Join(' ', AArgs);
      FCalls := FCalls + [mCall];
      Result := True;
      AOutput := '';
      if FOnlyChangedLines and mCall.Contains(' -S') then
      begin
        Exit;
      end;
      if FailingAnswer(mCall, FUnreadable, FGrepFails, AOutput, Result) then
      begin
        Exit;
      end;
      Result := True;
      if FDetached and (mCall = 'rev-parse --abbrev-ref HEAD') then
      begin
        AOutput := 'HEAD'#10;
        Exit;
      end;
      if FixedAnswer(mCall, AOutput) then
      begin
        if mCall.StartsWith('diff ') and mCall.Contains(' t1 ') then
        begin
          AOutput := AOutput + MoreUnits(FMoreUnits);
        end;
        Exit;
      end;
      if mCall = 'version' then
      begin
        AOutput := FVersion + #10;
      end
      else if mCall = 'rev-parse --show-toplevel' then
      begin
        Result := FRoot <> '';
        AOutput := FRoot + FRootError + #10;
      end
      else if mCall = 'rev-parse --show-prefix' then
      begin
        AOutput := 'Src/'#10;
      end
      else if mCall = 'rev-parse --short HEAD' then
      begin
        AOutput := 'b1b1b1b'#10;
      end
      else if mCall.StartsWith('rev-parse --verify --quiet ') then
      begin
        Result := TargetAnswer(mCall, FTargets, AOutput);
      end
      else if mCall = 'merge-tree --write-tree --name-only --no-messages b1 t1' then
      begin
        AOutput := 'tree1'#10 + FConflicts;
      end
      else if mCall.StartsWith('show ') then
      begin
        Result := ShowText(AArgs[1], FBranchBasis, AOutput);
      end;
    end;
end;

/// <summary>Einfache Prüfung: "Alt;" in einer Unit ist ein Befund, wenn keine Unit des Stands "procedure Alt"
/// deklariert.</summary>
function TMergeRisksTests.Check: TMergeRiskCheck;
var
  mAvailable: Boolean;
  mRoot: string;
  mRelated: TArray<string>;
begin
  mAvailable := FAvailable;
  mRoot := FFileRoot;
  mRelated := FRelated;
  Result :=
    function(const AUnits: TArray<TMergeRiskUnit>; out AFindings: TArray<TMergeRiskFinding>): Boolean
    var
      mUnit: TMergeRiskUnit;
      mDeclared: Boolean;
      mFinding: TMergeRiskFinding;
    begin
      AFindings := nil;
      mDeclared := False;
      for mUnit in AUnits do
      begin
        mDeclared := mDeclared or mUnit.Text.Contains('procedure Alt');
      end;
      for mUnit in AUnits do
      begin
        Assert.IsFalse(mUnit.Text.StartsWith(#$FEFF), 'BOM entfernt');
        Assert.AreEqual(mRoot + '/' + mUnit.Path, mUnit.FileName.Replace('\', '/'));
        if mUnit.Text.Contains(' Alt;') and not mUnit.Text.Contains('procedure Alt') and not mDeclared then
        begin
          mFinding := Default(TMergeRiskFinding);
          mFinding.Path := mUnit.Path;
          mFinding.Line := 3;
          mFinding.Rule := 'unresolved-identifier';
          mFinding.Name := 'Alt';
          mFinding.Message := 'Undeklarierter Bezeichner "Alt"';
          mFinding.Related := mRelated;
          AFindings := AFindings + [mFinding];
        end;
      end;
      Result := mAvailable;
    end;
end;

function TMergeRisksTests.Host: TMergeRiskHost;
begin
  Result := Default(TMergeRiskHost);
  Result.Git := Git();
  Result.Check := Check();
end;

function TMergeRisksTests.Request: TMergeRiskRequest;
begin
  Result := Default(TMergeRiskRequest);
  Result.Folder := '/repo/Src';
  Result.Target := 'main';
  Result.Depth := 1;
end;

function TMergeRisksTests.Called(const APrefix: string): Integer;
var
  mCall: string;
begin
  Result := 0;
  for mCall in FCalls do
  begin
    if mCall.StartsWith(APrefix) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TMergeRisksTests.FindsCommitThatChangedTheLine;
var
  mResult: TMergeRiskResult;
begin
  FOnlyChangedLines := True;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('def5678', mResult.Findings[0].Commit);
  Assert.AreEqual('Alt bekommt einen Parameter (#6)', mResult.Findings[0].CommitTitle);
end;

procedure TMergeRisksTests.FindsCommitThroughRelatedNames;
var
  mResult: TMergeRiskResult;
begin
  FRelated := ['Fremd', 'TKarte'];
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('fed9012', mResult.Findings[0].Commit);
  Assert.AreEqual('TKarte ist jetzt ein Record (#8)', mResult.Findings[0].CommitTitle);
  Assert.AreEqual(1, Called(cLog + '-G\bFremd\b base..t1'));
  Assert.AreEqual(0, Called(cLog + '--pickaxe-regex -S\bAlt\b'));
end;

procedure TMergeRisksTests.SearchesEachNameOnce;
begin
  FRelated := ['Fremd', 'Fremd', 'TKarte'];
  Assert.AreEqual('fed9012', TMergeRisks.Run(Request, Host).Findings[0].Commit);
  Assert.AreEqual(1, Called(cLog + '--pickaxe-regex -S\bFremd\b base..t1'));
  Assert.AreEqual(1, Called(cLog + '-G\bFremd\b base..t1'));
end;

function TMergeRisksTests.OtherCalls(AMore: Integer): Integer;
var
  mResult: TMergeRiskResult;
  mCall: string;
begin
  FCalls := nil;
  FMoreUnits := AMore;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.IsTrue(Length(mResult.Checked) >= AMore);
  Assert.AreEqual(3 * Integer(Length(mResult.Checked)), Called('show '), 'je Stand ein Text');
  Result := 0;
  for mCall in FCalls do
  begin
    // rev-parse <Stand>:<Pfad> fragt nach, ob es eine nicht gelesene Unit gibt.
    if not mCall.StartsWith('show ') and not (mCall.StartsWith('rev-parse ') and mCall.Contains(':Src/')) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TMergeRisksTests.GitCallsPerUnitAreBounded;
begin
  Assert.AreEqual(OtherCalls(10), OtherCalls(20));
end;

procedure TMergeRisksTests.ReportsFindingOnlyAfterMerge;
var
  mResult: TMergeRiskResult;
  mText: string;
begin
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Assert.AreEqual('feature/x', mResult.Branch);
  Assert.AreEqual('main', mResult.Target);
  Assert.AreEqual(4, mResult.BranchCommits);
  Assert.AreEqual(12, mResult.TargetCommits);
  Assert.AreEqual('Src/Andere.pas,Src/Basis.pas,Src/Nutzer.pas', string.Join(',', mResult.Checked));
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('Src/Nutzer.pas', mResult.Findings[0].Path);
  Assert.AreEqual('abc1234', mResult.Findings[0].Commit);
  Assert.AreEqual('Alt in Neu umbenannt (#5)', mResult.Findings[0].CommitTitle);
  mText := TMergeRisks.Text(mResult);
  Assert.Contains(mText, 'feature/x', mText);
  Assert.Contains(mText, 'Src/Nutzer.pas:3', mText);
  Assert.Contains(mText, 'unresolved-identifier', mText);
  Assert.Contains(mText, 'abc1234', mText);
end;

procedure TMergeRisksTests.IgnoresFindingOfOneSide;
var
  mResult: TMergeRiskResult;
begin
  FBranchBasis := cBasisNew;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
end;

procedure TMergeRisksTests.ListsConflictsAndSkipsTheirUnits;
var
  mResult: TMergeRiskResult;
  mText: string;
begin
  FConflicts := 'Src/Basis.pas'#10'Doku.md'#10;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Assert.AreEqual('Src/Basis.pas,Doku.md', string.Join(',', mResult.Conflicts));
  Assert.AreEqual('Src/Andere.pas,Src/Nutzer.pas', string.Join(',', mResult.Checked));
  Assert.AreEqual(0, Called('show tree1:Src/Basis.pas'));
  mText := TMergeRisks.Text(mResult);
  Assert.Contains(mText, 'Src/Basis.pas', mText);
end;

procedure TMergeRisksTests.DepthZeroChecksOnlyChangedUnits;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  mRequest := Request;
  mRequest.Depth := 0;
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual('Src/Basis.pas,Src/Nutzer.pas', string.Join(',', mResult.Checked));
  Assert.AreEqual(0, Called('grep '));
end;

procedure TMergeRisksTests.OldGitGivesClearMessage;
var
  mResult: TMergeRiskResult;
begin
  FVersion := 'git version 2.37.1';
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.OldGit, mResult.Status);
  Assert.Contains(TMergeRisks.Text(mResult), '2.38');
  Assert.Contains(TMergeRisks.Text(mResult), '2.37.1');
  Assert.AreEqual(0, Called('merge-tree'));
end;

procedure TMergeRisksTests.RecognisesSupportedGitVersions;
begin
  Assert.IsTrue(TMergeRisks.GitSupported('git version 2.38.0'));
  Assert.IsTrue(TMergeRisks.GitSupported('git version 2.45.1.windows.1'));
  Assert.IsTrue(TMergeRisks.GitSupported('git version 3.0'));
  Assert.IsFalse(TMergeRisks.GitSupported('git version 2.37.9'));
  Assert.IsFalse(TMergeRisks.GitSupported('git version 2.9.0'));
  Assert.IsFalse(TMergeRisks.GitSupported('kein git'));
end;

procedure TMergeRisksTests.NoRepositoryFails;
var
  mResult: TMergeRiskResult;
begin
  FRoot := '';
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, '/repo/Src');
end;

procedure TMergeRisksTests.FirstGitErrorIsNamed;
var
  mResult: TMergeRiskResult;
begin
  FRoot := '';
  FRootError := 'fatal: fremder Eigentümer'#10'Hinweis: safe.directory';
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.EndsWith('/repo/Src (fatal: fremder Eigentümer)', mResult.Error);
end;

procedure TMergeRisksTests.DetachedHeadNamesCommit;
begin
  FDetached := True;
  Assert.AreEqual('b1b1b1b', TMergeRisks.Run(Request, Host).Branch);
end;

procedure TMergeRisksTests.FileNamesFollowTheOpenedFolder;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  // Die Dateinamen vergleicht Check.
  mRequest := Request;
  mRequest.Folder := PathDelim + 'Link' + PathDelim + 'Src' + PathDelim;
  FFileRoot := '/Link';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  mRequest.Folder := '/Link/Quellen';
  FFileRoot := '/repo';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
end;

procedure TMergeRisksTests.UnknownTargetFails;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  mRequest := Request;
  mRequest.Target := 'gibtsnicht';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, 'gibtsnicht');
end;

procedure TMergeRisksTests.DefaultTargetIsFirstExistingCandidate;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  FTargets := ['master', 'main'];
  mRequest := Request;
  mRequest.Target := '';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Assert.AreEqual('main', mResult.Target);
end;

procedure TMergeRisksTests.DefaultTargetPrefersServerBranch;
var
  mRequest: TMergeRiskRequest;
begin
  mRequest := Request;
  mRequest.Target := '';
  FTargets := ['main', 'master', 'origin/master'];
  Assert.AreEqual('origin/master', TMergeRisks.Run(mRequest, Host).Target);
  FTargets := FTargets + ['origin/main'];
  Assert.AreEqual('origin/main', TMergeRisks.Run(mRequest, Host).Target);
end;

/// <summary>Ziel eines Laufs mit dem Hauptbranch develop, ohne bzw. mit angegebenem Ziel ATarget.</summary>
function TMergeRisksTests.TargetWithMainBranch(const ATarget: string): string;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  mRequest := Request;
  mRequest.Target := ATarget;
  mRequest.MainBranch := 'develop';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Result := mResult.Target;
end;

procedure TMergeRisksTests.MainBranchOfProjectIsDefaultTarget;
begin
  FTargets := ['origin/HEAD', 'develop', 'origin/develop', 'main'];
  Assert.AreEqual('origin/develop', TargetWithMainBranch(''));
  Assert.AreEqual('main', TargetWithMainBranch('main'));
  FTargets := ['origin/HEAD', 'develop'];
  Assert.AreEqual('develop', TargetWithMainBranch(''));
  FTargets := ['origin/HEAD', 'main'];
  Assert.AreEqual('origin/HEAD', TargetWithMainBranch(''));
end;

procedure TMergeRisksTests.NoTargetNamesTheCandidates;
var
  mRequest: TMergeRiskRequest;
  mResult: TMergeRiskResult;
begin
  FTargets := nil;
  mRequest := Request;
  mRequest.Target := '';
  mRequest.MainBranch := 'develop';
  mResult := TMergeRisks.Run(mRequest, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, 'origin/develop, develop, origin/HEAD, origin/main, origin/master, main, master');
end;

procedure TMergeRisksTests.UnavailableCheckIsNamed;
var
  mResult: TMergeRiskResult;
  mObject: TJSONObject;
begin
  FAvailable := False;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.IsFalse(mResult.CheckAvailable);
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
  Assert.Contains(TMergeRisks.Text(mResult), 'System');
  mObject := TJsonRead.ParseObject(TMergeRisks.Json(mResult));
  try
    Assert.AreEqual('done', TJsonRead.Text(mObject, 'status'));
    // Mit Vorgabe True bzw. -1: Die Angaben müssen dastehen, nicht nur fehlen.
    Assert.IsFalse(TJsonRead.FlagOr(mObject, 'checkAvailable', True));
    Assert.AreEqual(0, TJsonRead.IntOr(mObject, 'omitted', -1));
    Assert.Contains(TJsonRead.Text(mObject, 'message'), 'System');
  finally
    mObject.Free;
  end;
end;

procedure TMergeRisksTests.CountsOmittedUnits;
var
  mResult: TMergeRiskResult;
  mObject: TJSONObject;
begin
  Assert.AreEqual(0, TMergeRisks.Run(Request, Host).Omitted);
  FMoreUnits := TMergeRisks.cMaxUnits + 5;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, mResult.Status, mResult.Error);
  Assert.AreEqual(TMergeRisks.cMaxUnits, Integer(Length(mResult.Checked)));
  // Nutzer.pas und Basis.pas zählen mit.
  Assert.AreEqual(7, mResult.Omitted);
  Assert.Contains(TMergeRisks.Text(mResult), Format('7 Units (höchstens %d', [TMergeRisks.cMaxUnits]));
  mObject := TJsonRead.ParseObject(TMergeRisks.Json(mResult));
  try
    Assert.AreEqual(7, TJsonRead.Int(mObject, 'omitted'));
  finally
    mObject.Free;
  end;
end;

procedure TMergeRisksTests.UnreadableUnitFails;
var
  mResult: TMergeRiskResult;
begin
  FUnreadable := 'b1:Src/Nutzer.pas';
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, 'Src/Nutzer.pas');
  Assert.Contains(mResult.Error, 'show kaputt');
  // t1:Src/Nutzer.pas gibt es nicht: kein Fehler (ReportsFindingOnlyAfterMerge).
end;

procedure TMergeRisksTests.FailedUserSearchFails;
var
  mResult: TMergeRiskResult;
begin
  FGrepFails := True;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, 'grep kaputt');
end;

procedure TMergeRisksTests.UsesOnlyReadingGitCommands;
const
  cReading: array[0..8] of string = ('version', 'rev-parse', 'merge-base', 'rev-list', 'merge-tree', 'diff', 'grep',
    'show', 'log');
var
  mCall, mCommand: string;
  mKnown: Boolean;
begin
  FConflicts := 'Doku.md'#10;
  TMergeRisks.Run(Request, Host);
  for mCall in FCalls do
  begin
    mKnown := False;
    for mCommand in cReading do
    begin
      mKnown := mKnown or mCall.StartsWith(mCommand + ' ') or (mCall = mCommand);
    end;
    Assert.IsTrue(mKnown, mCall);
  end;
end;

procedure TMergeRisksTests.JsonCarriesTheSameFields;
var
  mObject, mFinding: TJSONObject;
begin
  FConflicts := 'Doku.md'#10;
  mObject := TJsonRead.ParseObject(TMergeRisks.Json(TMergeRisks.Run(Request, Host)));
  try
    Assert.AreEqual('done', TJsonRead.Text(mObject, 'status'));
    Assert.AreEqual('feature/x', TJsonRead.Text(mObject, 'branch'));
    Assert.AreEqual('main', TJsonRead.Text(mObject, 'target'));
    Assert.AreEqual(4, TJsonRead.Int(mObject, 'branchCommits'));
    Assert.AreEqual(12, TJsonRead.Int(mObject, 'targetCommits'));
    Assert.AreEqual('Doku.md', string.Join(',', TJsonRead.Strings(mObject, 'conflicts')));
    Assert.AreEqual(3, Integer(Length(TJsonRead.Strings(mObject, 'checked'))));
    Assert.IsTrue(TJsonRead.Flag(mObject, 'checkAvailable'));
    mFinding := TJsonRead.Objects(mObject, 'findings')[0];
    Assert.AreEqual('Src/Nutzer.pas', TJsonRead.Text(mFinding, 'path'));
    Assert.AreEqual(3, TJsonRead.Int(mFinding, 'line'));
    Assert.AreEqual('unresolved-identifier', TJsonRead.Text(mFinding, 'rule'));
    Assert.AreEqual('Alt', TJsonRead.Text(mFinding, 'name'));
    Assert.AreEqual('abc1234', TJsonRead.Text(mFinding, 'commit'));
  finally
    mObject.Free;
  end;
end;

type
  /// <summary>Attrappe für den Start von Git: merkt sich die Argumente und liefert Answer.</summary>
  TFakeGitRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    Arguments: TArray<string>;
    Answer: TAtlasVcsRunResult;
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

function TFakeGitRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Assert.AreEqual('git', AExecutable);
  Assert.AreEqual('/repo', AWorkingDir);
  Arguments := AArguments;
  Result := Answer;
end;

procedure TMergeRisksTests.ProcessGitAsksForPlainPaths;
var
  mFake: TFakeGitRunner;
  mRunner: IAtlasVcsRunner;
  mText: string;
begin
  mFake := TFakeGitRunner.Create;
  mRunner := mFake;
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, nil);
  Assert.IsTrue(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['diff', '--name-only'], mText));
  Assert.AreEqual('--no-optional-locks -c core.quotepath=off -c i18n.logOutputEncoding=UTF-8 diff --name-only',
    string.Join(' ', mFake.Arguments));
end;

procedure TMergeRisksTests.ProcessGitReadsAnsiSources;
var
  mFake: TFakeGitRunner;
  mRunner: IAtlasVcsRunner;
  mText: string;
begin
  mFake := TFakeGitRunner.Create;
  mRunner := mFake;
  // „Größe“ in Windows-1252, danach „Maß“ in UTF-8.
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, TBytes.Create($47, $72, $F6, $DF, $65, $0A, $4D,
    $61, $C3, $9F));
  Assert.IsTrue(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['show', 'b1:U.pas'], mText));
  Assert.AreEqual('Größe'#10'Maß', mText);
end;

procedure TMergeRisksTests.ProcessGitReportsErrors;
var
  mFake: TFakeGitRunner;
  mRunner: IAtlasVcsRunner;
  mText: string;
begin
  mFake := TFakeGitRunner.Create;
  mRunner := mFake;
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 1, nil);
  Assert.IsTrue(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['grep'], mText), 'Exit-Code 1');
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 128, nil);
  mFake.Answer.ErrorText := 'fatal: kaputt'#10;
  Assert.IsFalse(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['grep'], mText), 'Exit-Code 128');
  Assert.AreEqual('fatal: kaputt', mText);
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, 0, nil);
  Assert.IsFalse(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['grep'], mText), 'nicht gestartet');
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.ToolMissing, -1, nil);
  Assert.IsFalse(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['grep'], mText), 'fehlt');
  Assert.AreEqual('git nicht gefunden', mText);
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.TimedOut, -1, nil);
  Assert.IsFalse(TMergeRisks.ProcessGit(mRunner, 'git')('/repo', ['grep'], mText), 'Zeitlimit');
  Assert.Contains(mText, '120');
end;

initialization
  TDUnitX.RegisterTestFixture(TMergeRisksTests);

end.
