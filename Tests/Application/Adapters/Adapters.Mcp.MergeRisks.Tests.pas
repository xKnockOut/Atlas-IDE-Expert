unit Adapters.Mcp.MergeRisks.Tests;

// Tests von get_merge_risks (#3637) mit echtem git und der Prüfung aus Mcp, ein Test-Repository je Fall: Umbenennung
// auf dem Ziel gegen neue Verwendung im Branch, entferntes Feld gegen neues Lesen, geänderter Typ (Feld mit anderem
// Typ, Record statt Klasse) mit dem Commit, der ihn geändert hat, beide Seiten passen (kein Befund),
// Fehler schon im Branch allein (nicht gemeldet), Textkonflikt (genannt, nicht geprüft); Arbeitskopie, Git-Index und
// Branches sind nach dem Aufruf unverändert.

interface

uses
  DUnitX.TestFramework,
  Core.MergeRisks.TestSupport;

type
  [TestFixture]
  TMcpMergeRiskAdapterTests = class
  private
    FRepository: TMergeRiskRepository;
    /// <summary>JSON-Antwort von get_merge_risks für feature gegen ziel.</summary>
    function Run(out AFailed: Boolean): string;
    /// <summary>Wie Run mit dem Ziel ATarget und den Zuordnungen AProjects aus vcs.projects.</summary>
    function RunAgainst(const ATarget, AProjects: string; out AFailed: Boolean): string;
    function Fingerprint: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ziel benennt Zaehle in Zaehlen um, der Branch ruft in Neu.pas noch Zaehle: ein Befund mit dem
    /// Commit des Ziels.</summary>
    [Test]
    procedure ReportsRenameAgainstNewUse;
    /// <summary>Ziel entfernt das Feld Wert, der Branch liest es in Neu.pas: ein Befund.</summary>
    [Test]
    procedure ReportsRemovedFieldAgainstNewRead;
    /// <summary>Ziel gibt Zaehle einen Parameter, der Branch ruft in Neu.pas Zaehle ohne Argument: ein Befund der
    /// Regel argument-count-mismatch mit dem Commit des Ziels.</summary>
    [Test]
    procedure ReportsSignatureChangeAgainstNewCall;
    /// <summary>Ziel macht aus der Klasse TMarke einen Record, der Branch vergleicht eine Variable davon mit nil: ein
    /// Befund der Regel type-mismatch mit dem Commit, der den Typ geändert hat, obwohl dessen Zeile die Variable
    /// nicht nennt.</summary>
    [Test]
    procedure ReportsRecordInsteadOfClass;
    /// <summary>Ziel ändert den Typ des Felds Wert, der Branch weist es zu: Der Commit kommt über den Namen hinter
    /// der lokalen Variablen, an der der Befund beginnt.</summary>
    [Test]
    procedure ReportsChangedFieldTypeWithItsCommit;
    /// <summary>Ziel benennt um, der Branch nutzt nur, was bleibt: kein Befund.</summary>
    [Test]
    procedure ReportsNothingWhenBothSidesFit;
    /// <summary>Der Branch ruft einen Namen, den es nirgends gibt: Fehler schon auf einer Seite, nicht gemeldet.
    /// </summary>
    [Test]
    procedure IgnoresErrorOfOneSide;
    /// <summary>Beide Seiten benennen Zaehle verschieden um: Textkonflikt genannt; Basis.pas und ihre Nutzer
    /// werden nicht geprüft.</summary>
    [Test]
    procedure NamesTextConflicts;
    /// <summary>Eine Unit mit Umlaut im Dateinamen wird gelesen und geprüft wie jede andere.</summary>
    [Test]
    procedure ReadsUnitWithUmlautName;
    /// <summary>Ohne Ziel gilt der Hauptbranch des Ordners aus vcs.projects.</summary>
    [Test]
    procedure TakesTargetFromProjects;
    /// <summary>Arbeitskopie, Git-Index, HEAD und Branches sind nach dem Aufruf unverändert.</summary>
    [Test]
    procedure LeavesRepositoryUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Index.Contract,
  Shell.Composition.Platform,
  Core.GitCall,
  Core.MergeRisks,
  Atlas.Common.Configuration.Contract,
  Rules.Internals.Builtin,
  Rules.Providers.TextChecks,
  Mcp.Internals.CodeTools,
  Mcp.Internals.RuleScope,
  Mcp.Contract.MergeRisks,
  Mcp.Internals.MergeRiskCheck,
  Adapters.Mcp.TextChecks,
  Adapters.Mcp.MergeRisks;

{ TMcpMergeRiskAdapterTests }

procedure TMcpMergeRiskAdapterTests.Setup;
begin
  FRepository := TMergeRiskRepository.Create;
end;

procedure TMcpMergeRiskAdapterTests.TearDown;
begin
  FreeAndNil(FRepository);
end;

function TMcpMergeRiskAdapterTests.Run(out AFailed: Boolean): string;
begin
  Result := RunAgainst('ziel', '', AFailed);
end;

function TMcpMergeRiskAdapterTests.RunAgainst(const ATarget, AProjects: string; out AFailed: Boolean): string;
var
  mIndex: ISymbolIndex;
  mCode: TMcpCodeTools;
  mQuery: TMcpMergeRiskQuery;
begin
  mIndex := TMergeRiskRepository.SystemIndex;
  mCode := TMcpCodeTools.Create(mIndex, nil, nil);
  try
    mQuery := Default(TMcpMergeRiskQuery);
    mQuery.Root := FRepository.Folder;
    mQuery.Target := ATarget;
    mQuery.Projects := AProjects;
    mQuery.Depth := 1;
    mQuery.Json := True;
    Result := TMcpMergeRiskAdapter.New(TGitCalls.New(TShellPlatformAdapters.CreateVcsRunner(True, nil),
      FRepository.GitTool, TMergeRisks.cGitTimeoutMs, nil)).Run(mQuery, TMcpMergeRiskChecks.CheckOf(mCode, mIndex,
      TMcpRuleScope.Checking(TMcpTextChecksAdapter.Create(TRuleTextChecksProvider.Create(BuiltinRules, nil, nil), nil),
      TServerSettings.Default, FRepository.Folder)), AFailed);
  finally
    mCode.Free;
  end;
end;

/// <summary>Findings aus der JSON-Antwort als "Pfad:Zeile:Name|Commit-Titel", durch Komma getrennt.</summary>
function FindingsOf(const AJson: string): string;
var
  mRoot, mFinding: TJSONObject;
begin
  Result := '';
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Assert.AreEqual('done', TJsonRead.Text(mRoot, 'status'), AJson);
    Assert.IsTrue(TJsonRead.Flag(mRoot, 'checkAvailable'), AJson);
    for mFinding in TJsonRead.Objects(mRoot, 'findings') do
    begin
      Result := Result + Format('%s:%d:%s|%s,', [TJsonRead.Text(mFinding, 'path'), TJsonRead.Int(mFinding, 'line'),
        TJsonRead.Text(mFinding, 'name'), TJsonRead.Text(mFinding, 'commitTitle')]);
    end;
  finally
    mRoot.Free;
  end;
end;

function TMcpMergeRiskAdapterTests.Fingerprint: string;
begin
  Result := FRepository.Git(['status', '--porcelain=v1', '-uall']) + '|' +
    FRepository.Git(['rev-parse', 'HEAD']) + '|' +
    FRepository.Git(['for-each-ref', '--format=%(refname) %(objectname)']) + '|' +
    THashSHA2.GetHashString(TFile.ReadAllText(TPath.Combine(TPath.Combine(FRepository.Folder, '.git'), 'index'),
    TEncoding.ANSI));
end;

procedure TMcpMergeRiskAdapterTests.ReportsRenameAgainstNewUse;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Zaehle|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
  Assert.IsFalse(mFailed);
end;

procedure TMcpMergeRiskAdapterTests.ReportsRemovedFieldAgainstNewRead;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('    Wert: Integer;'#10, '', '  B.Wert := 1;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Wert|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsSignatureChangeAgainstNewCall;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehle(A: Integer);', '  Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Zaehle|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsRecordInsteadOfClass;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('TMarke = class', 'TMarke = record', '  if M <> nil then'#10'    Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:M|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsChangedFieldTypeWithItsCommit;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Wert: Integer', 'Wert: string', '  Z := B.Wert;'#10);
  Assert.AreEqual('Src/Neu.pas:10:B|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsNothingWhenBothSidesFit;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  B.Wert := 1;'#10);
  Assert.AreEqual('', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.IgnoresErrorOfOneSide;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Unbekannt;'#10);
  Assert.AreEqual('', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.NamesTextConflicts;
var
  mFailed: Boolean;
  mRoot: TJSONObject;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  FRepository.Put('Basis.pas', cBasis.Replace('Zaehle;', 'Zaehlt;'));
  FRepository.Commit('Zaehle umbenannt');
  mRoot := TJsonRead.ParseObject(Run(mFailed));
  try
    Assert.AreEqual('Src/Basis.pas', string.Join(',', TJsonRead.Strings(mRoot, 'conflicts')));
    Assert.AreEqual('Src/Neu.pas', string.Join(',', TJsonRead.Strings(mRoot, 'checked')));
  finally
    mRoot.Free;
  end;
end;

procedure TMcpMergeRiskAdapterTests.ReadsUnitWithUmlautName;
var
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  B.Wert := 1;'#10);
  FRepository.Put('Prüfung.pas', 'unit Prüfung;'#10'interface'#10'implementation'#10'uses Basis;'#10 +
    'initialization'#10'  Zaehle;'#10'end.'#10);
  FRepository.Commit('Prüfung.pas');
  Assert.AreEqual('Src/Prüfung.pas:6:Zaehle|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.TakesTargetFromProjects;
var
  mFailed: Boolean;
  mRoot: TJSONObject;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  mRoot := TJsonRead.ParseObject(RunAgainst('', Format('[{"match": %s, "mainBranch": "ziel"}]',
    [TJsonText.Quote(FRepository.Folder)]), mFailed));
  try
    Assert.AreEqual('ziel', TJsonRead.Text(mRoot, 'target'));
    Assert.AreEqual(1, Integer(Length(TJsonRead.Objects(mRoot, 'findings'))));
  finally
    mRoot.Free;
  end;
end;

procedure TMcpMergeRiskAdapterTests.LeavesRepositoryUnchanged;
var
  mBefore: string;
  mFailed: Boolean;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  FRepository.Put('Nutzer.pas', cNutzer + '// offen'#10);
  mBefore := Fingerprint;
  Run(mFailed);
  Assert.AreEqual(mBefore, Fingerprint);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpMergeRiskAdapterTests);

end.
