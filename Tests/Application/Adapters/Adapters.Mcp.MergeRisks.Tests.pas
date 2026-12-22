unit Adapters.Mcp.MergeRisks.Tests;

// Tests von get_merge_risks (#3637) mit echtem git und der Prüfung aus Mcp, ein Test-Repository je Fall: Umbenennung
// auf dem Ziel gegen neue Verwendung im Branch, entferntes Feld gegen neues Lesen, geänderter Typ (Feld mit anderem
// Typ, Record statt Klasse) mit dem Commit, der ihn geändert hat, beide Seiten passen (kein Befund),
// Fehler schon im Branch allein (nicht gemeldet), Textkonflikt (genannt, nicht geprüft); Arbeitskopie, Git-Index und
// Branches sind nach dem Aufruf unverändert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpMergeRiskAdapterTests = class
  private
    FFolder: string;
    FGit: string;
    procedure Git(const AArguments: TArray<string>);
    procedure Put(const AName, AText: string);
    procedure Commit(const AMessage: string);
    /// <summary>Repository mit Basis.pas und Nutzer.pas; Branch ziel ersetzt in Basis.pas AOld durch ANew, Branch
    /// feature legt Neu.pas mit ANeu an und ist ausgecheckt.</summary>
    procedure Prepare(const AOld, ANew, ANeu: string);
    /// <summary>JSON-Antwort von get_merge_risks für feature gegen ziel.</summary>
    function Run(out AFailed: Boolean): string;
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
  Atlas.VersionControl.Repository.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Shell.Composition.Platform,
  Core.VersionControlChanges,
  Core.VersionControl.TestSupport,
  Core.MergeRisks,
  Atlas.Common.Configuration.Contract,
  Rules.Builtin,
  Rules.Providers.TextChecks,
  Mcp.CodeTools,
  Mcp.Contract,
  Mcp.Contract.MergeRisks,
  Mcp.MergeRiskCheck,
  Adapters.Mcp.TextChecks,
  Adapters.Mcp.MergeRisks;

const
  cSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TObject = class'#10 +
    '    constructor Create;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TObject.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox = class'#10 +
    '  public'#10 +
    '    Wert: Integer;'#10 +
    '  end;'#10 +
    '  TMarke = class'#10 +
    '  end;'#10 +
    'procedure Zaehle;'#10 +
    'implementation'#10 +
    'procedure Zaehle;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;
  cNutzer =
    'unit Nutzer;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'var'#10 +
    '  B: TBox;'#10 +
    'initialization'#10 +
    '  B := TBox.Create;'#10 +
    'end.'#10;
  cNeuHead =
    'unit Neu;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure Los;'#10 +
    'var'#10 +
    '  B: TBox; M: TMarke; Z: Integer;'#10 +
    'begin'#10 +
    '  B := TBox.Create;'#10;
  cNeuTail =
    'end;'#10 +
    'end.'#10;

{ TMcpMergeRiskAdapterTests }

procedure TMcpMergeRiskAdapterTests.Setup;
begin
  FGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMergeRisks-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
end;

procedure TMcpMergeRiskAdapterTests.TearDown;
begin
  RemoveFolder(FFolder);
  FFolder := '';
  FGit := '';
end;

procedure TMcpMergeRiskAdapterTests.Git(const AArguments: TArray<string>);
begin
  Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), FGit, AArguments, FFolder);
end;

procedure TMcpMergeRiskAdapterTests.Put(const AName, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'Src'), AName), AText, TEncoding.UTF8);
end;

procedure TMcpMergeRiskAdapterTests.Commit(const AMessage: string);
begin
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', AMessage]);
end;

procedure TMcpMergeRiskAdapterTests.Prepare(const AOld, ANew, ANeu: string);
begin
  Git(['init', '-q']);
  Git(['config', 'user.name', 'Atlas Test']);
  Git(['config', 'user.email', 'test@example.org']);
  Git(['config', 'core.autocrlf', 'false']);
  Git(['config', 'commit.gpgsign', 'false']);
  Put('Basis.pas', cBasis);
  Put('Nutzer.pas', cNutzer);
  Commit('Basis');
  Git(['branch', 'feature']);
  Git(['checkout', '-q', '-b', 'ziel']);
  Put('Basis.pas', cBasis.Replace(AOld, ANew));
  Commit('Ziel geändert (#7)');
  Git(['checkout', '-q', 'feature']);
  Put('Neu.pas', cNeuHead + ANeu + cNeuTail);
  Commit('Neu.pas');
end;

function TMcpMergeRiskAdapterTests.Run(out AFailed: Boolean): string;
var
  mIndex: ISymbolIndex;
  mCode: TMcpCodeTools;
  mQuery: TMcpMergeRiskQuery;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cSystem, TPath.Combine(TPath.GetTempPath, 'System.pas'), nil));
  mCode := TMcpCodeTools.Create(mIndex, nil, nil);
  try
    mQuery := Default(TMcpMergeRiskQuery);
    mQuery.Root := FFolder;
    mQuery.Target := 'ziel';
    mQuery.Depth := 1;
    mQuery.Json := True;
    Result := TMcpMergeRiskAdapter.New(TMergeRisks.ProcessGit(TShellPlatformAdapters.CreateVcsRunner(True, nil),
      FGit)).Run(mQuery, TMcpMergeRiskChecks.CheckOf(mCode, mIndex, TMcpRuleScope.Checking(
      TMcpTextChecksAdapter.Create(TRuleTextChecksProvider.Create(BuiltinRules, nil, nil)), TServerSettings.Default,
      FFolder)), AFailed);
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
var
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  Result := Exec(mRunner, FGit, ['status', '--porcelain=v1', '-uall'], FFolder) + '|' +
    Exec(mRunner, FGit, ['rev-parse', 'HEAD'], FFolder) + '|' +
    Exec(mRunner, FGit, ['for-each-ref', '--format=%(refname) %(objectname)'], FFolder) + '|' +
    THashSHA2.GetHashString(TFile.ReadAllText(TPath.Combine(TPath.Combine(FFolder, '.git'), 'index'),
    TEncoding.ANSI));
end;

procedure TMcpMergeRiskAdapterTests.ReportsRenameAgainstNewUse;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Zaehle|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
  Assert.IsFalse(mFailed);
end;

procedure TMcpMergeRiskAdapterTests.ReportsRemovedFieldAgainstNewRead;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('    Wert: Integer;'#10, '', '  B.Wert := 1;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Wert|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsSignatureChangeAgainstNewCall;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehle(A: Integer);', '  Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:Zaehle|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsRecordInsteadOfClass;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('TMarke = class', 'TMarke = record', '  if M <> nil then'#10'    Zaehle;'#10);
  Assert.AreEqual('Src/Neu.pas:10:M|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsChangedFieldTypeWithItsCommit;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Wert: Integer', 'Wert: string', '  Z := B.Wert;'#10);
  Assert.AreEqual('Src/Neu.pas:10:B|Ziel geändert (#7),', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.ReportsNothingWhenBothSidesFit;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehlen;', '  B.Wert := 1;'#10);
  Assert.AreEqual('', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.IgnoresErrorOfOneSide;
var
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehlen;', '  Unbekannt;'#10);
  Assert.AreEqual('', FindingsOf(Run(mFailed)));
end;

procedure TMcpMergeRiskAdapterTests.NamesTextConflicts;
var
  mFailed: Boolean;
  mRoot: TJSONObject;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  Put('Basis.pas', cBasis.Replace('Zaehle;', 'Zaehlt;'));
  Commit('Zaehle umbenannt');
  mRoot := TJsonRead.ParseObject(Run(mFailed));
  try
    Assert.AreEqual('Src/Basis.pas', string.Join(',', TJsonRead.Strings(mRoot, 'conflicts')));
    Assert.AreEqual('Src/Neu.pas', string.Join(',', TJsonRead.Strings(mRoot, 'checked')));
  finally
    mRoot.Free;
  end;
end;

procedure TMcpMergeRiskAdapterTests.LeavesRepositoryUnchanged;
var
  mBefore: string;
  mFailed: Boolean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  Put('Nutzer.pas', cNutzer + '// offen'#10);
  mBefore := Fingerprint;
  Run(mFailed);
  Assert.AreEqual(mBefore, Fingerprint);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpMergeRiskAdapterTests);

end.
