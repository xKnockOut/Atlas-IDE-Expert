unit Core.MergeRisks.Tests;

// Tests von get_merge_risks (#3637) über einen gefälschten Git-Zugang und eine einfache Prüfung: Befund nur nach dem
// Zusammenführen mit dem Commit der Gegenseite (auch über weitere Namen des Befunds), Befund schon auf einer Seite
// (nicht gemeldet), Textkonflikte (nicht geprüft), direkte Nutzer über git grep, Git älter als 2.38, kein
// Repository, unbekanntes Ziel, Vorgabe für das Ziel (Hauptbranch des Projekts, sonst der erste vorhandene), Prüfung
// ohne RTL, nur lesende Git-Befehle, Bericht als Text und JSON.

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
    FAvailable: Boolean;
    /// <summary>Die Wortsuche (-S) findet keinen Commit, nur die Suche in geänderten Zeilen (-G).</summary>
    FOnlyChangedLines: Boolean;
    /// <summary>Related des Befunds aus Check.</summary>
    FRelated: TArray<string>;
    function Git: TCheckCiGit;
    function Check: TMergeRiskCheck;
    function Host: TMergeRiskHost;
    function Request: TMergeRiskRequest;
    function Called(const APrefix: string): Integer;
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
    /// <summary>Unbekanntes Ziel: Fehler mit Namen.</summary>
    [Test]
    procedure UnknownTargetFails;
    /// <summary>Ohne target: der erste vorhandene Kandidat (origin/HEAD, main, master).</summary>
    [Test]
    procedure DefaultTargetIsFirstExistingCandidate;
    /// <summary>Ohne target zuerst der Hauptbranch des Projekts, auf dem Server vor dem lokalen; gibt es ihn nicht,
    /// die übrigen Kandidaten. Ein angegebenes Ziel hat Vorrang.</summary>
    [Test]
    procedure MainBranchOfProjectIsDefaultTarget;
    /// <summary>Kein Kandidat vorhanden: Fehler mit allen versuchten Namen.</summary>
    [Test]
    procedure NoTargetNamesTheCandidates;
    /// <summary>Prüfung ohne RTL: Hinweis im Bericht, keine Befunde.</summary>
    [Test]
    procedure UnavailableCheckIsNamed;
    /// <summary>Arbeitskopie, Index und Branches bleiben unberührt: nur lesende Git-Befehle.</summary>
    [Test]
    procedure UsesOnlyReadingGitCommands;
    /// <summary>JSON mit Status, Seiten, Konflikten, geprüften Units und Befunden.</summary>
    [Test]
    procedure JsonCarriesTheSameFields;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

const
  cBasisOld = 'unit Basis; procedure Alt;';
  cBasisNew = 'unit Basis; procedure Neu;';
  cNutzer = 'unit Nutzer; begin Alt; end.';
  cAndere = 'unit Andere; uses Basis; begin Neu; end.';

{ TMergeRisksTests }

procedure TMergeRisksTests.Setup;
begin
  FCalls := nil;
  FVersion := 'git version 2.43.0';
  FConflicts := '';
  FBranchBasis := cBasisOld;
  FTargets := ['main'];
  FRoot := '/repo';
  FAvailable := True;
  FOnlyChangedLines := False;
  FRelated := nil;
end;

procedure TMergeRisksTests.TearDown;
begin
  FCalls := nil;
  FVersion := '';
  FConflicts := '';
  FBranchBasis := '';
  FTargets := nil;
  FRoot := '';
  FRelated := nil;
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
  cCalls: array[0..9] of string = ('rev-parse --abbrev-ref HEAD', 'rev-parse --verify --quiet HEAD^{commit}',
    'merge-base b1 t1', 'rev-list --count base..b1', 'rev-list --count base..t1',
    'diff --name-only --no-renames --diff-filter=d base b1 -- *.pas',
    'diff --name-only --no-renames --diff-filter=d base t1 -- *.pas',
    'grep -l -i -w -F -e Nutzer tree1 -- *.pas', 'grep -l -i -w -F -e Nutzer -e Basis tree1 -- *.pas',
    'log -n 1 --format=%h%x09%s --pickaxe-regex -S\bAlt\b base..t1');
  cAnswers: array[0..9] of string = ('feature/x', 'b1', 'base', '4', '12', 'Src/Nutzer.pas', 'Src/Basis.pas',
    'tree1:Src/Andere.pas'#10'tree1:Src/Nutzer.pas', 'tree1:Src/Andere.pas'#10'tree1:Src/Nutzer.pas',
    'abc1234'#9'Alt in Neu umbenannt (#5)');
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
      if mCall = 'log -n 1 --format=%h%x09%s -G\bAlt\b base..t1' then
      begin
        AOutput := 'def5678'#9'Alt bekommt einen Parameter (#6)'#10;
        Exit;
      end;
      if mCall = 'log -n 1 --format=%h%x09%s -G\bTKarte\b base..t1' then
      begin
        AOutput := 'fed9012'#9'TKarte ist jetzt ein Record (#8)'#10;
        Exit;
      end;
      if FixedAnswer(mCall, AOutput) then
      begin
        Exit;
      end;
      if mCall = 'version' then
      begin
        AOutput := FVersion + #10;
      end
      else if mCall = 'rev-parse --show-toplevel' then
      begin
        AOutput := FRoot + #10;
        Result := FRoot <> '';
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
  mRelated: TArray<string>;
begin
  mAvailable := FAvailable;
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
        Assert.AreEqual('/repo/' + mUnit.Path, mUnit.FileName.Replace('\', '/'));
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
  Assert.AreEqual(1, Called('log -n 1 --format=%h%x09%s -G\bFremd\b base..t1'));
  Assert.AreEqual(0, Called('log -n 1 --format=%h%x09%s --pickaxe-regex -S\bAlt\b'));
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
  Assert.Contains(mResult.Error, 'origin/develop, develop, origin/HEAD, main, master');
end;

procedure TMergeRisksTests.UnavailableCheckIsNamed;
var
  mResult: TMergeRiskResult;
begin
  FAvailable := False;
  mResult := TMergeRisks.Run(Request, Host);
  Assert.IsFalse(mResult.CheckAvailable);
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
  Assert.Contains(TMergeRisks.Text(mResult), 'System');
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

initialization
  TDUnitX.RegisterTestFixture(TMergeRisksTests);

end.
