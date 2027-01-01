unit Shell.Composition.MergeRisks.Tests;

// Tests der Komposition von --merge-risks (#3637) mit echtem git: Index, Prüfregeln und Einstellungen der Gruppe
// ergeben dieselben Befunde wie das MCP-Werkzeug get_merge_risks, auch über die Namespaces des Projekts; das Ziel
// kommt ohne Angabe aus der Anfrage. Gelöschte, umbenannte und verschobene Units, Endung .PAS, Tiefe der Nutzer, Seite
// des genannten Commits, Farben in der git-Konfiguration, eigener Pfad von git. Laufzeit mit 20 geänderten Units des
// Referenzprojekts.

interface

uses
  DUnitX.TestFramework,
  Core.MergeRisks,
  Core.MergeRisks.TestSupport;

type
  [TestFixture]
  TShellMergeRisksTests = class
  private
    FRepository: TMergeRiskRepository;
    /// <summary>Dateien in Src, die der Index schon aus der Arbeitskopie kennt.</summary>
    FIndexed: TArray<string>;
    /// <summary>Ebenen der Nutzer.</summary>
    FDepth: Integer;
    /// <summary>Text der settings.json der Gruppe; '' = keine.</summary>
    FSettings: string;
    /// <summary>Lauf wie RunProject, auch gescheitert.</summary>
    function RunAny(const AProject, ATarget, AMainBranch: string): TMergeRiskResult;
    /// <summary>Lauf für den ausgecheckten Branch gegen ATarget über eine Gruppe mit der Unit System im Index und dem
    /// Projekt AProject ('' = keins).</summary>
    function RunProject(const AProject, ATarget, AMainBranch: string): TMergeRiskResult;
    /// <summary>Wie RunProject ohne Projekt.</summary>
    function Run(const ATarget, AMainBranch: string): TMergeRiskResult;
    /// <summary>Genau ein Befund in Src/Ruf.pas: die Unit Alt aus uses fehlt, mit dem Titel ATitle des Commits.
    /// </summary>
    procedure CheckGone(const AResult: TMergeRiskResult; const ATitle: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Namensprüfung: Ziel benennt um, der Branch ruft noch den alten Namen.</summary>
    [Test]
    procedure ReportsRename;
    /// <summary>Prüfregeln: Ziel ändert die Signatur, der Branch ruft ohne Argument.</summary>
    [Test]
    procedure ReportsSignatureChange;
    /// <summary>Kurze Unit-Namen gelten mit den Namespaces des Projekts: uses Kern meint Ref.Kern, eine dort auf dem
    /// Ziel umbenannte Routine fehlt.</summary>
    [Test]
    procedure ResolvesShortUnitNames;
    /// <summary>Das Ziel löscht eine Unit, die der Branch neu verwendet; der Index kennt sie noch.</summary>
    [Test]
    procedure DeletedUnitIsReported;
    /// <summary>Das Ziel benennt eine Unit um, der Branch verwendet den alten Namen neu.</summary>
    [Test]
    procedure RenamedUnitIsReported;
    /// <summary>Gespiegelt: Der Branch löscht, das Ziel verwendet neu; der Commit ist der des Branches.</summary>
    [Test]
    procedure DeletedInBranchUsedOnTarget;
    /// <summary>Ein Befund des Branches bleibt bekannt, wenn das Ziel die Unit in einen anderen Ordner verschiebt.
    /// </summary>
    [Test]
    procedure MovedUnitKeepsKnownFinding;
    /// <summary>Units mit der Endung .PAS zählen mit.</summary>
    [Test]
    procedure UpperCaseExtensionIsChecked;
    /// <summary>Ein jüngerer Commit, der den Namen nur in einer Textdatei nennt, ist nicht der gesuchte.</summary>
    [Test]
    procedure CommitIgnoresOtherFiles;
    /// <summary>Beide Seiten nennen den Namen: Genannt wird der Commit der Seite, die die Unit nicht geändert hat, auch
    /// gespiegelt.</summary>
    [Test]
    procedure CommitIsTheOneOfTheOtherSide;
    /// <summary>Tiefe 1 prüft die Nutzer der geänderten Unit, Tiefe 2 auch deren Nutzer.</summary>
    [Test]
    procedure DepthFollowsUsersOfUsers;
    /// <summary>Farbige Ausgabe in der git-Konfiguration verliert keine Nutzer.</summary>
    [Test]
    procedure ColorConfigKeepsUsers;
    /// <summary>Zwei Branches ohne gemeinsamen Abzweig: Fehler mit beiden Namen.</summary>
    [Test]
    procedure UnrelatedBranchesFail;
    /// <summary>git kommt aus vcs.git.path; fehlt die Datei, nennt der Fehler sie.</summary>
    [Test]
    procedure UsesConfiguredGit;
    /// <summary>Ohne Ziel gilt der Hauptbranch der Anfrage.</summary>
    [Test]
    procedure UsesMainBranchOfRequest;
    /// <summary>Referenzprojekt mit 20 geänderten Units, je Seite die Hälfte. Die Grenze ist nur eine Notbremse: Die
    /// Dauer hängt an den Prozessstarts des Rechners, die Zahl der Aufrufe prüft Core.MergeRisks.Tests.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TwentyChangedUnitsStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.Files,
  Core.Bootstrap,
  Core.WorkspaceGroup,
  Core.Linter.Index,
  Core.VersionControl.TestSupport,
  Shell.Linter,
  Shell.Composition.MergeRisks;

procedure TShellMergeRisksTests.Setup;
begin
  FRepository := TMergeRiskRepository.Create;
  FIndexed := nil;
  FDepth := 1;
  FSettings := '';
end;

procedure TShellMergeRisksTests.TearDown;
var
  mFolder: string;
begin
  mFolder := FRepository.Folder;
  FreeAndNil(FRepository);
  FIndexed := nil;
  FSettings := '';
  RemoveLinterRun(mFolder, '');
end;

function TShellMergeRisksTests.RunAny(const AProject, ATarget, AMainBranch: string): TMergeRiskResult;
var
  mGroup: TCoreWorkspaceGroup;
  mIndex: ISymbolIndex;
  mRequest: TMergeRiskRequest;
  mName, mFile, mText: string;
begin
  mIndex := TMergeRiskRepository.SystemIndex;
  for mName in FIndexed do
  begin
    mFile := TPath.Combine(TPath.Combine(FRepository.Folder, 'Src'), mName);
    Assert.IsTrue(TCoreBootstrap.ReadSourceText(mFile, nil, mText), mFile);
    mIndex.AddUnit(TIndexExtractor.ExtractText(mText, mFile, nil));
  end;
  mGroup := TLinterShell.Host.NewGroup(FRepository.Folder, mIndex);
  try
    if FSettings <> '' then
    begin
      mGroup.Load(FSettings);
    end;
    if AProject <> '' then
    begin
      mGroup.Main.Setup.ProjectFile := TPath.Combine(FRepository.Folder, AProject);
      mGroup.CacheRoot := TPath.Combine(FRepository.Folder, 'Cache');
      mGroup.Load('');
      Assert.IsTrue(mGroup.WaitForIndex(60000), 'Index fertig');
    end;
    mRequest := Default(TMergeRiskRequest);
    mRequest.Folder := FRepository.Folder;
    mRequest.Target := ATarget;
    mRequest.MainBranch := AMainBranch;
    mRequest.Depth := FDepth;
    Result := TShellMergeRisks.Run(mGroup, mRequest);
  finally
    TLinterIndex.Release(mGroup);
  end;
end;

function TShellMergeRisksTests.RunProject(const AProject, ATarget, AMainBranch: string): TMergeRiskResult;
begin
  Result := RunAny(AProject, ATarget, AMainBranch);
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, Result.Status, Result.Error);
  Assert.IsTrue(Result.CheckAvailable);
end;

function TShellMergeRisksTests.Run(const ATarget, AMainBranch: string): TMergeRiskResult;
begin
  Result := RunProject('', ATarget, AMainBranch);
end;

procedure TShellMergeRisksTests.ReportsRename;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  mResult := Run('ziel', '');
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('unresolved-identifier', mResult.Findings[0].Rule);
  Assert.AreEqual('Ziel geändert (#7)', mResult.Findings[0].CommitTitle);
end;

procedure TShellMergeRisksTests.ReportsSignatureChange;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehle(A: Integer);', '  Zaehle;'#10);
  mResult := Run('ziel', '');
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('argument-count-mismatch', mResult.Findings[0].Rule);
end;

procedure TShellMergeRisksTests.UsesMainBranchOfRequest;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  Assert.AreEqual('ziel', Run('', 'ziel').Target);
end;

/// <summary>Dateinamen von ACount Units, ihre Texte in ATexts: die des Referenzprojekts und, soweit sie nicht
/// reichen, weitere mit je einer Klasse.</summary>
function BenchmarkUnits(ACount: Integer; out ATexts: TArray<string>): TArray<string>;
const
  cExtra = 'unit %0:s;'#10'interface'#10'uses Ref.Daten.Suche;'#10'type'#10'  T%1:d = class'#10 +
    '    Wert: Integer;'#10'    procedure Los;'#10'  end;'#10'implementation'#10'procedure T%1:d.Los;'#10'begin'#10 +
    '  Wert := Wert + 1;'#10'end;'#10'end.'#10;
var
  mFile, mText, mName: string;
begin
  Result := nil;
  ATexts := nil;
  for mFile in TDirectory.GetFiles(TPath.Combine(TTestData.ReferenceFolder, 'Source'), '*.pas') do
  begin
    if (Length(Result) < ACount) and TCoreBootstrap.ReadSourceText(mFile, nil, mText) then
    begin
      Result := Result + [ExtractFileName(mFile)];
      ATexts := ATexts + [mText];
    end;
  end;
  while Length(Result) < ACount do
  begin
    mName := Format('Ref.Zusatz.Teil%d', [Length(Result)]);
    ATexts := ATexts + [Format(cExtra, [mName, Length(Result)])];
    Result := Result + [mName + '.pas'];
  end;
end;

/// <summary>Neuer Branch ABranch ab AStart, der die Units AFrom bis ATo mit AHead vor dem Text schreibt.</summary>
procedure CommitUnits(ARepository: TMergeRiskRepository; const ABranch, AStart, AHead: string;
  const ANames, ATexts: TArray<string>; AFrom, ATo: Integer);
var
  mIndex: Integer;
begin
  ARepository.Git(['checkout', '-q', '-b', ABranch, AStart]);
  for mIndex := AFrom to ATo do
  begin
    ARepository.Put(ANames[mIndex], AHead + ATexts[mIndex]);
  end;
  ARepository.Commit(ABranch);
end;

const
  cAlt = 'unit Alt;'#10'interface'#10'procedure Hole;'#10'implementation'#10'procedure Hole;'#10'begin'#10'end;'#10 +
    'end.'#10;
  cRufHead = 'unit Ruf;'#10'interface'#10'implementation'#10'uses Alt;'#10'procedure Los;'#10'begin'#10;
  cRufTail = 'end;'#10'end.'#10;
  cRuf = cRufHead + '  Hole;'#10 + cRufTail;

/// <summary>Neuer Branch ABranch ab AStart mit der Unit AName und dem Text AText.</summary>
procedure CommitUnit(ARepository: TMergeRiskRepository; const ABranch, AStart, AName, AText: string);
begin
  CommitUnits(ARepository, ABranch, AStart, '', [AName], [AText], 0, 0);
end;

/// <summary>Neuer Branch ABranch ab AStart mit dem Ergebnis des git-Befehls AArguments (rm, mv).</summary>
procedure CommitGit(ARepository: TMergeRiskRepository; const ABranch, AStart: string;
  const AArguments: TArray<string>);
begin
  ARepository.Git(['checkout', '-q', '-b', ABranch, AStart]);
  ARepository.Git(AArguments);
  ARepository.Commit(ABranch);
end;

procedure TShellMergeRisksTests.CheckGone(const AResult: TMergeRiskResult; const ATitle: string);
begin
  Assert.AreEqual(1, Integer(Length(AResult.Findings)));
  Assert.AreEqual('uses-unit-not-found', AResult.Findings[0].Rule);
  Assert.AreEqual('Src/Ruf.pas', AResult.Findings[0].Path);
  Assert.AreEqual(4, AResult.Findings[0].Line);
  Assert.AreEqual('Alt', AResult.Findings[0].Name);
  Assert.AreEqual(ATitle, AResult.Findings[0].CommitTitle);
end;

procedure TShellMergeRisksTests.DeletedUnitIsReported;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnit(FRepository, 'bestand', 'feature', 'Alt.pas', cAlt);
  CommitGit(FRepository, 'links', 'bestand', ['rm', '-q', 'Src/Alt.pas']);
  CommitUnit(FRepository, 'rechts', 'bestand', 'Ruf.pas', cRuf);
  FIndexed := ['Alt.pas', 'Ruf.pas'];
  CheckGone(Run('links', ''), 'links');
end;

procedure TShellMergeRisksTests.RenamedUnitIsReported;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnit(FRepository, 'bestand', 'feature', 'Alt.pas', cAlt);
  FRepository.Git(['checkout', '-q', '-b', 'links', 'bestand']);
  FRepository.Git(['mv', 'Src/Alt.pas', 'Src/Neuer.pas']);
  FRepository.Put('Neuer.pas', cAlt.Replace('unit Alt;', 'unit Neuer;'));
  FRepository.Commit('links');
  CommitUnit(FRepository, 'rechts', 'bestand', 'Ruf.pas', cRuf);
  FIndexed := ['Alt.pas', 'Ruf.pas'];
  CheckGone(Run('links', ''), 'links');
end;

procedure TShellMergeRisksTests.DeletedInBranchUsedOnTarget;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnit(FRepository, 'bestand', 'feature', 'Alt.pas', cAlt);
  CommitUnit(FRepository, 'links', 'bestand', 'Ruf.pas', cRuf);
  CommitGit(FRepository, 'rechts', 'bestand', ['rm', '-q', 'Src/Alt.pas']);
  CheckGone(Run('links', ''), 'rechts');
end;

procedure TShellMergeRisksTests.MovedUnitKeepsKnownFinding;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnits(FRepository, 'bestand', 'feature', '', ['Alt.pas', 'Ruf.pas'], [cAlt, cRuf], 0, 1);
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(FRepository.Folder, 'Src'), 'Teil'));
  CommitGit(FRepository, 'links', 'bestand', ['mv', 'Src/Ruf.pas', 'Src/Teil/Ruf.pas']);
  CommitUnit(FRepository, 'rechts', 'bestand', 'Ruf.pas', cRufHead + '  Hole;'#10'  Fehlt;'#10 + cRufTail);
  mResult := Run('links', '');
  Assert.Contains(string.Join(',', mResult.Checked), 'Src/Teil/Ruf.pas');
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
end;

procedure TShellMergeRisksTests.UpperCaseExtensionIsChecked;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnit(FRepository, 'bestand', 'feature', 'Alt.PAS', cAlt);
  CommitUnit(FRepository, 'links', 'bestand', 'Alt.PAS', cAlt.Replace('Hole', 'Lade'));
  CommitUnit(FRepository, 'rechts', 'bestand', 'Ruf.PAS', cRuf);
  mResult := Run('links', '');
  Assert.AreEqual('Src/Alt.PAS,Src/Ruf.PAS', string.Join(',', mResult.Checked));
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('links', mResult.Findings[0].CommitTitle);
end;

procedure TShellMergeRisksTests.CommitIgnoresOtherFiles;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  FRepository.Git(['checkout', '-q', 'ziel']);
  FRepository.Put('Notiz.txt', 'Zaehle heißt jetzt Zaehlen'#10);
  FRepository.Commit('Notiz');
  FRepository.Git(['checkout', '-q', 'feature']);
  Assert.AreEqual('Ziel geändert (#7)', Run('ziel', '').Findings[0].CommitTitle);
end;

procedure TShellMergeRisksTests.CommitIsTheOneOfTheOtherSide;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnit(FRepository, 'bestand', 'feature', 'Alt.pas', cAlt);
  CommitUnit(FRepository, 'umbenannt', 'bestand', 'Alt.pas', cAlt.Replace('Hole', 'Lade'));
  CommitUnit(FRepository, 'verwendet', 'bestand', 'Ruf.pas', cRuf);
  mResult := Run('umbenannt', '');
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('umbenannt', mResult.Findings[0].CommitTitle, 'Commit des Ziels');
  FRepository.Git(['checkout', '-q', 'umbenannt']);
  mResult := Run('verwendet', '');
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('umbenannt', mResult.Findings[0].CommitTitle, 'Commit des Branches');
end;

procedure TShellMergeRisksTests.DepthFollowsUsersOfUsers;
const
  cUser = 'unit %s;'#10'interface'#10'uses %s;'#10'implementation'#10'end.'#10;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnits(FRepository, 'bestand', 'feature', '', ['Alt.pas', 'Stufe1.pas', 'Stufe2.pas'],
    [cAlt, Format(cUser, ['Stufe1', 'Alt']), Format(cUser, ['Stufe2', 'Stufe1'])], 0, 2);
  CommitUnit(FRepository, 'links', 'bestand', 'Alt.pas', '// geändert'#10 + cAlt);
  CommitUnit(FRepository, 'rechts', 'bestand', 'Fern.pas', cAlt.Replace('unit Alt;', 'unit Fern;'));
  Assert.AreEqual('Src/Alt.pas,Src/Fern.pas,Src/Stufe1.pas', string.Join(',', Run('links', '').Checked));
  FDepth := 2;
  Assert.AreEqual('Src/Alt.pas,Src/Fern.pas,Src/Stufe1.pas,Src/Stufe2.pas',
    string.Join(',', Run('links', '').Checked));
end;

procedure TShellMergeRisksTests.ColorConfigKeepsUsers;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  FRepository.Git(['config', 'color.ui', 'always']);
  Assert.AreEqual('Src/Basis.pas,Src/Neu.pas,Src/Nutzer.pas', string.Join(',', Run('ziel', '').Checked));
end;

procedure TShellMergeRisksTests.UnrelatedBranchesFail;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  FRepository.Git(['checkout', '-q', '--orphan', 'allein']);
  FRepository.Commit('allein');
  mResult := RunAny('', 'ziel', '');
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, 'allein');
  Assert.Contains(mResult.Error, 'ziel');
end;

procedure TShellMergeRisksTests.UsesConfiguredGit;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  FSettings := '{"vcs": {"git": {"path": "/gibt/es/nicht/git"}}}';
  mResult := RunAny('', 'ziel', '');
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, '/gibt/es/nicht/git');
end;

procedure TShellMergeRisksTests.ResolvesShortUnitNames;
const
  cProject = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <MainSource>Lauf.dpr</MainSource>'#10'    <DCC_Namespace>Ref</DCC_Namespace>'#10'  </PropertyGroup>'#10 +
    '</Project>'#10;
  cKern = 'unit Ref.Kern;'#10'interface'#10'procedure Hole;'#10'implementation'#10'procedure Hole;'#10'begin'#10 +
    'end;'#10'end.'#10;
  cRuf = 'unit Ref.Ruf;'#10'interface'#10'implementation'#10'uses Kern;'#10'procedure Los;'#10'begin'#10'  Hole;'#10 +
    'end;'#10'end.'#10;
var
  mResult: TMergeRiskResult;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '');
  CommitUnits(FRepository, 'bestand', 'feature', '', ['Ref.Kern.pas'], [cKern], 0, 0);
  CommitUnits(FRepository, 'links', 'bestand', '', ['Ref.Kern.pas'], [cKern.Replace('Hole', 'Lade')], 0, 0);
  CommitUnits(FRepository, 'rechts', 'bestand', '', ['Ref.Ruf.pas'], [cRuf], 0, 0);
  TFile.WriteAllText(TPath.Combine(FRepository.Folder, 'Lauf.dproj'), cProject);
  TFile.WriteAllText(TPath.Combine(FRepository.Folder, 'Lauf.dpr'), 'program Lauf;'#10'begin'#10'end.'#10);
  mResult := RunProject('Lauf.dproj', 'links', '');
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('Hole', mResult.Findings[0].Name);
  Assert.AreEqual('Src/Ref.Ruf.pas', mResult.Findings[0].Path);
end;

procedure TShellMergeRisksTests.TwentyChangedUnitsStayFast;
const
  cUnits = 20;
  cLimitMs = 60000;
  cChange = '// geändert'#10;
var
  mNames, mTexts: TArray<string>;
  mResult: TMergeRiskResult;
  mWatch: TStopwatch;
begin
  if not FRepository.HasGit then
  begin
    Exit;
  end;
  mNames := BenchmarkUnits(cUnits, mTexts);
  FRepository.Prepare('Zaehle;', 'Zaehlen;', '  Zaehle;'#10);
  CommitUnits(FRepository, 'bestand', 'feature', '', mNames, mTexts, 0, High(mNames));
  CommitUnits(FRepository, 'links', 'bestand', cChange, mNames, mTexts, 0, cUnits div 2 - 1);
  CommitUnits(FRepository, 'rechts', 'bestand', cChange, mNames, mTexts, cUnits div 2, High(mNames));
  mWatch := TStopwatch.StartNew;
  mResult := Run('links', '');
  mWatch.Stop;
  Assert.IsTrue(Length(mResult.Checked) >= cUnits, Format('%d Units geprüft', [Length(mResult.Checked)]));
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TShellMergeRisksTests);

end.
