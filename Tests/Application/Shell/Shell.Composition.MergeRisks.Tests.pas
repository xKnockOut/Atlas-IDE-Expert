unit Shell.Composition.MergeRisks.Tests;

// Tests der Komposition von --merge-risks (#3637) mit echtem git: Index, Prüfregeln und Einstellungen der Gruppe
// ergeben dieselben Befunde wie das MCP-Werkzeug get_merge_risks; das Ziel kommt ohne Angabe aus der Anfrage. Laufzeit
// mit 20 geänderten Units des Referenzprojekts.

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
    /// <summary>Lauf für den Branch feature gegen ATarget über eine Gruppe mit der Unit System im Index.</summary>
    function Run(const ATarget, AMainBranch: string): TMergeRiskResult;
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
    /// <summary>Ohne Ziel gilt der Hauptbranch der Anfrage.</summary>
    [Test]
    procedure UsesMainBranchOfRequest;
    /// <summary>Referenzprojekt mit 20 geänderten Units, je Seite die Hälfte: unter 5 s.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TwentyChangedUnitsStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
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
end;

procedure TShellMergeRisksTests.TearDown;
var
  mFolder: string;
begin
  mFolder := FRepository.Folder;
  FreeAndNil(FRepository);
  RemoveLinterRun(mFolder, '');
end;

function TShellMergeRisksTests.Run(const ATarget, AMainBranch: string): TMergeRiskResult;
var
  mGroup: TCoreWorkspaceGroup;
  mRequest: TMergeRiskRequest;
begin
  mGroup := TLinterShell.Host.NewGroup(FRepository.Folder, TMergeRiskRepository.SystemIndex);
  try
    mRequest := Default(TMergeRiskRequest);
    mRequest.Folder := FRepository.Folder;
    mRequest.Target := ATarget;
    mRequest.MainBranch := AMainBranch;
    mRequest.Depth := 1;
    Result := TShellMergeRisks.Run(mGroup, mRequest);
  finally
    TLinterIndex.Release(mGroup);
  end;
  Assert.AreEqual<TMergeRiskStatus>(TMergeRiskStatus.Done, Result.Status, Result.Error);
  Assert.IsTrue(Result.CheckAvailable);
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
    if (Length(Result) < ACount) and TCoreBootstrap.ReadSourceText(mFile, mText) then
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

procedure TShellMergeRisksTests.TwentyChangedUnitsStayFast;
const
  cUnits = 20;
  cLimitMs = 5000;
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
