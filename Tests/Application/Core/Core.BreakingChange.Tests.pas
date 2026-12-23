/// <summary>Tests von Core.BreakingChange: Ablauf und Bericht von find_breaking_change.</summary>
/// <remarks>
/// git und Arbeitskopie stellt TFakeWorktreeGit nach. Die Probe liest die Arbeitskopie: Der Test ist rot, wenn A.pas
/// die Zeile „b := 20;“ enthält.</remarks>
unit Core.BreakingChange.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.FakeWorktreeGit,
  Core.BreakingChange,
  Core.BreakingChange.Search;

type
  /// <summary>Tests der Klasse TBreakingChanges.</summary>
  [TestFixture]
  TBreakingChangeTests = class
  private
    /// <summary>Repository mit nachgestelltem git.</summary>
    FGit: TFakeWorktreeGit;
    /// <summary>Feste Ergebnisse der ersten Läufe; danach entscheidet die Arbeitskopie.</summary>
    FScript: TArray<TBreakingChangeOutcome>;
    /// <summary>Je Lauf „A“ mit neuem b, „N“ mit Neu.pas, sonst „-“.</summary>
    FRuns: TArray<string>;
    /// <summary>Pfade, die die Vorauswahl nennt.</summary>
    FReachable: TArray<string>;
    /// <summary>Lauf (ab 1), in dem der Benutzer abbricht; 0 = nie.</summary>
    FCancelAt: Integer;
    /// <summary>Der Abbruchwunsch kommt während der Vorauswahl.</summary>
    FStopWhilePreselecting: Boolean;
    /// <summary>Abbruchwunsch aus der Vorauswahl.</summary>
    FStopped: Boolean;
    /// <summary>Lauf (ab 1), der mit einer Ausnahme endet; 0 = keiner.</summary>
    FRaiseAt: Integer;
    /// <summary>Baut und testet die Arbeitskopie zum Schein.</summary>
    function Probe(const AState: TBreakingChangeState; out ADetail: string): TBreakingChangeOutcome;
    /// <summary>Zugänge für die Suche.</summary>
    function Host: TBreakingChangeHost;
    /// <summary>Anfrage für einen Test ab HEAD.</summary>
    function Request: TBreakingChangeRequest;
    /// <summary>Sucht mit Request und Host.</summary>
    function Run: TBreakingChangeReport;
  public
    /// <summary>A.pas mit zwei geänderten Zeilen, Neu.pas neu.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Repository frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die schuldige Zeile mit altem und neuem Text; Arbeitskopie weg, Dateien des Benutzers wie vorher.
    /// </summary>
    [Test]
    procedure FindsCause;
    /// <summary>Jeder begonnene Lauf mit seiner Nummer und der geschätzten Zahl, die nie kleiner ist.</summary>
    [Test]
    procedure ReportsProgressPerRun;
    /// <summary>dryRun zählt und schätzt, ohne zu bauen.</summary>
    [Test]
    procedure DryRunCountsAndEstimates;
    /// <summary>Nichts geändert: nichts zu suchen.</summary>
    [Test]
    procedure WithoutChangesNothingToSearch;
    /// <summary>Ergebnisse vor der eigentlichen Suche: nicht rot, nicht baubar, flackernd, Ausgangsstand rot oder
    /// nicht baubar.</summary>
    [Test]
    [TestCase('NichtRot', 'g,NotRed,nicht rot')]
    [TestCase('NichtBaubar', 'u,NotRed,nicht bauen')]
    [TestCase('Flackernd', 'rg,Flaky,nicht stabil rot')]
    [TestCase('AusgangRot', 'rrr,BaseNotGreen,Keine Ursache unter den')]
    [TestCase('AusgangNichtBaubar', 'rru,BaseNotGreen,Der Ausgangsstand HEAD')]
    procedure StopsBeforeSearch(const AOutcomes, AStatus, AText: string);
    /// <summary>Was den Test nicht erreicht, bleibt in jedem Lauf stehen.</summary>
    [Test]
    procedure UnreachableChangesStay;
    /// <summary>Vorauswahl und Kopplung warten, bis der Index vollständig ist.</summary>
    [Test]
    procedure WaitsForIndexBeforeSelecting;
    /// <summary>Abbrechen beendet auch das Warten auf den Index; gebaut wird nichts.</summary>
    [Test]
    procedure CancelEndsIndexWait;
    /// <summary>Vorauswahl zu eng: Die Suche beginnt mit allen Änderungen neu und wiederholt den jetzigen Stand
    /// nicht.</summary>
    [Test]
    procedure WidensTooNarrowPreselection;
    /// <summary>Höchstzahl der Läufe: Der Bericht nennt die Eingrenzung.</summary>
    [Test]
    procedure RunLimitNamesNarrowedBlocks;
    /// <summary>Abbruch: Der laufende Lauf zählt nicht, die Arbeitskopie ist weg.</summary>
    [Test]
    procedure CancelStopsSearch;
    /// <summary>Auch nach einer Ausnahme der Probe ist die Arbeitskopie weg.</summary>
    [Test]
    procedure ExceptionRemovesCopy;
    /// <summary>Ohne Probe ist nur dryRun möglich.</summary>
    [Test]
    procedure WithoutProbeUnavailable;
    /// <summary>Fehler von git stehen im Bericht.</summary>
    [Test]
    [TestCase('KeinRepository', 'rev-parse --show,in keinem Git-Repository')]
    [TestCase('UnbekannterStand', 'rev-parse --verify,Unbekannter Ausgangsstand HEAD: Exit-Code 128: fatal: kaputt')]
    [TestCase('Worktree', 'worktree add,Arbeitskopie nicht angelegt: Exit-Code 128: fatal: kaputt')]
    procedure GitErrorsFail(const ACall, AText: string);
    /// <summary>JSON mit Status, Zahlen, Ursache und Läufen.</summary>
    [Test]
    procedure JsonNamesCauseAndRuns;
    /// <summary>Neue und gelöschte Dateien gelten als Ganzes geändert; ihre Zeilen stehen trotzdem im Ergebnis.
    /// </summary>
    [Test]
    [TestCase('Neu', 'True')]
    [TestCase('Geloescht', 'False')]
    procedure NewAndDeletedFilesCountAsWhole(ANew: Boolean);
    /// <summary>Auch bei Daten ohne lesbaren Text sagt das Ergebnis, dass die Datei neu ist.</summary>
    [Test]
    procedure NewDataFileIsNamedNew;
    /// <summary>Lange Blöcke kürzt der Text, das JSON nicht.</summary>
    [Test]
    procedure TextShortensLongBlocks;
    /// <summary>Schätzung: drei feste Läufe und anderthalb je Halbierung.</summary>
    [Test]
    [TestCase('Eine', '1,3')]
    [TestCase('Zwei', '2,5')]
    [TestCase('Vier', '4,6')]
    [TestCase('Zehn', '10,9')]
    procedure EstimatesRuns(AGroups, AExpected: Integer);
    /// <summary>Abbruch während der Vorauswahl: abgebrochen, auch beim Probelauf, und nichts gebaut.</summary>
    [Test]
    [TestCase('Suche', 'False')]
    [TestCase('Probelauf', 'True')]
    procedure CancelWhilePreselecting(ADryRun: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Rtti,
  Core.BreakingChange.Blocks;

const
  /// <summary>Datei mit zwei geänderten Zeilen.</summary>
  cUnitPath = 'Quelle/A.pas';
  /// <summary>Neue Datei.</summary>
  cNewPath = 'Neu.pas';
  /// <summary>Ausgangsstand von cUnitPath.</summary>
  cOld = 'unit A;'#10'a := 1;'#10'x'#10'x'#10'x'#10'b := 2;'#10'end.'#10;
  /// <summary>Jetziger Stand von cUnitPath.</summary>
  cNew = 'unit A;'#10'a := 10;'#10'x'#10'x'#10'x'#10'b := 20;'#10'end.'#10;
  /// <summary>Zeile, die den Test rot macht.</summary>
  cCulprit = 'b := 20;';
  /// <summary>Der gesuchte Test.</summary>
  cTest = 'A.Tests.TATests.Prueft';

procedure TBreakingChangeTests.Setup;
begin
  FGit := TFakeWorktreeGit.Create;
  FGit.Change(cUnitPath, cOld, cNew);
  FGit.AddNew(cNewPath, TEncoding.UTF8.GetBytes('unit Neu;'#10'end.'#10));
  FScript := nil;
  FRuns := nil;
  FReachable := nil;
  FCancelAt := 0;
  FStopWhilePreselecting := False;
  FStopped := False;
  FRaiseAt := 0;
end;

procedure TBreakingChangeTests.TearDown;
begin
  FreeAndNil(FGit);
  FScript := nil;
  FRuns := nil;
  FReachable := nil;
end;

function TBreakingChangeTests.Probe(const AState: TBreakingChangeState; out ADetail: string): TBreakingChangeOutcome;
var
  mSeen: string;
begin
  Assert.AreEqual(FGit.Repo, AState.Root);
  Assert.AreEqual(FGit.Worktree, AState.Folder);
  Assert.AreEqual(cTest, AState.Tests[0]);
  mSeen := '';
  if FGit.Copied(cUnitPath).Contains(cCulprit) then
  begin
    mSeen := 'A';
  end;
  if FGit.Copied(cNewPath) <> TFakeWorktreeGit.cMissing then
  begin
    mSeen := mSeen + 'N';
  end;
  FRuns := FRuns + [mSeen + '-'];
  if Length(FRuns) = FRaiseAt then
  begin
    raise EInvalidOpException.Create('Compiler weg');
  end;
  ADetail := '';
  if Length(FRuns) <= Length(FScript) then
  begin
    Result := FScript[High(FRuns)];
  end
  else if mSeen.StartsWith('A') then
  begin
    Result := TBreakingChangeOutcome.Red;
    ADetail := 'erwartet 2';
  end
  else
  begin
    Result := TBreakingChangeOutcome.Green;
  end;
end;

function TBreakingChangeTests.Host: TBreakingChangeHost;
begin
  Result := Default(TBreakingChangeHost);
  Result.Git := FGit.Git();
  Result.Worktree :=
    function: string
    begin
      Result := FGit.Worktree;
    end;
  Result.Probe :=
    function(const AState: TBreakingChangeState; out ADetail: string): TBreakingChangeOutcome
    begin
      Result := Probe(AState, ADetail);
    end;
  Result.Reachable :=
    function(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>; const ATests: TArray<string>;
      const ACancelled: TFunc<Boolean>): TArray<string>
    begin
      Assert.IsTrue(Assigned(ACancelled));
      FStopped := FStopWhilePreselecting;
      Result := FReachable;
    end;
  Result.Cancelled :=
    function: Boolean
    begin
      Result := FStopped or ((FCancelAt > 0) and (Length(FRuns) >= FCancelAt));
    end;
end;

function TBreakingChangeTests.Request: TBreakingChangeRequest;
begin
  Result := Default(TBreakingChangeRequest);
  Result.Folder := FGit.Repo;
  Result.Tests := [cTest];
end;

function TBreakingChangeTests.Run: TBreakingChangeReport;
begin
  Result := TBreakingChanges.Run(Request, Host);
end;

/// <summary>Name des Ausgangs AStatus.</summary>
function StatusName(AStatus: TBreakingChangeStatus): string;
begin
  Result := TRttiEnumerationType.GetName<TBreakingChangeStatus>(AStatus);
end;

procedure TBreakingChangeTests.FindsCause;
var
  mReport: TBreakingChangeReport;
begin
  mReport := Run;
  Assert.AreEqual('Found', StatusName(mReport.Status));
  Assert.AreEqual(1, Integer(Length(mReport.Places)));
  Assert.AreEqual(cUnitPath, mReport.Places[0].FileName);
  Assert.AreEqual(6, mReport.Places[0].Line);
  Assert.AreEqual('b := 2;', mReport.Places[0].OldLines[0]);
  Assert.AreEqual(cCulprit, mReport.Places[0].NewLines[0]);
  Assert.AreEqual(Integer(Length(FRuns)), Integer(Length(mReport.Steps)));
  Assert.AreEqual('AN- AN- -', string.Join(' ', Copy(FRuns, 0, 3)));
  Assert.IsFalse(DirectoryExists(FGit.Worktree));
  Assert.IsTrue(TBreakingChanges.Text(mReport).Contains('  Quelle/A.pas:6'#13#10'  - b := 2;'#13#10'  + b := 20;') or
    TBreakingChanges.Text(mReport).Contains('  Quelle/A.pas:6'#10'  - b := 2;'#10'  + b := 20;'));
end;

procedure TBreakingChangeTests.ReportsProgressPerRun;
var
  mHost: TBreakingChangeHost;
  mReport: TBreakingChangeReport;
  mReported: Integer;
begin
  mReported := 0;
  mHost := Host;
  mHost.Progress :=
    procedure(AStep, APlanned: Integer)
    begin
      Inc(mReported);
      Assert.AreEqual(mReported, AStep);
      Assert.IsTrue(APlanned >= AStep, 'Schätzung');
    end;
  mReport := TBreakingChanges.Run(Request, mHost);
  Assert.AreEqual(Integer(Length(mReport.Steps)), mReported);
  Assert.IsTrue(mReported > 1);
end;

procedure TBreakingChangeTests.DryRunCountsAndEstimates;
var
  mRequest: TBreakingChangeRequest;
  mReport: TBreakingChangeReport;
begin
  FReachable := [cUnitPath];
  mRequest := Request;
  mRequest.DryRun := True;
  mRequest.StepSeconds := 60;
  mReport := TBreakingChanges.Run(mRequest, Host);
  Assert.AreEqual('DryRun', StatusName(mReport.Status));
  Assert.AreEqual(2, mReport.Files);
  Assert.AreEqual(3, mReport.Blocks);
  Assert.AreEqual(2, mReport.Candidates);
  Assert.AreEqual(5, mReport.EstimatedRuns);
  Assert.AreEqual(300, mReport.EstimatedSeconds);
  Assert.AreEqual(0, Integer(Length(FRuns)));
  Assert.IsFalse(DirectoryExists(FGit.Worktree));
  Assert.Contains(TBreakingChanges.Text(mReport), 'etwa 5 Bauten');
  Assert.Contains(TBreakingChanges.Text(mReport), 'Geschätzte Dauer: 5 min');
end;

procedure TBreakingChangeTests.WithoutChangesNothingToSearch;
var
  mReport: TBreakingChangeReport;
begin
  FreeAndNil(FGit);
  FGit := TFakeWorktreeGit.Create;
  mReport := Run;
  Assert.AreEqual('NoChanges', StatusName(mReport.Status));
  Assert.AreEqual('Seit HEAD hat sich nichts geändert.', TBreakingChanges.Text(mReport));
end;

/// <summary>Ergebnis zu einem Buchstaben: g grün, r rot, sonst unbestimmt.</summary>
function OutcomeOf(AChar: Char): TBreakingChangeOutcome;
begin
  Result := TBreakingChangeOutcome.Unresolved;
  if AChar = 'g' then
  begin
    Result := TBreakingChangeOutcome.Green;
  end
  else if AChar = 'r' then
  begin
    Result := TBreakingChangeOutcome.Red;
  end;
end;

procedure TBreakingChangeTests.StopsBeforeSearch(const AOutcomes, AStatus, AText: string);
var
  mChar: Char;
  mReport: TBreakingChangeReport;
begin
  for mChar in AOutcomes do
  begin
    FScript := FScript + [OutcomeOf(mChar)];
  end;
  mReport := Run;
  Assert.AreEqual(AStatus, StatusName(mReport.Status));
  Assert.AreEqual(Integer(Length(AOutcomes)), Integer(Length(mReport.Steps)));
  Assert.AreEqual(0, Integer(Length(mReport.Places)));
  Assert.Contains(TBreakingChanges.Text(mReport), AText);
end;

procedure TBreakingChangeTests.CancelWhilePreselecting(ADryRun: Boolean);
var
  mRequest: TBreakingChangeRequest;
begin
  FStopWhilePreselecting := True;
  mRequest := Request;
  mRequest.DryRun := ADryRun;
  Assert.AreEqual('Cancelled', StatusName(TBreakingChanges.Run(mRequest, Host).Status));
  Assert.AreEqual(0, Integer(Length(FRuns)));
end;

procedure TBreakingChangeTests.UnreachableChangesStay;
var
  mSeen: string;
begin
  FReachable := [cUnitPath];
  Assert.AreEqual('Found', StatusName(Run.Status));
  for mSeen in FRuns do
  begin
    Assert.Contains(mSeen, 'N');
  end;
end;

procedure TBreakingChangeTests.WaitsForIndexBeforeSelecting;
var
  mHost: TBreakingChangeHost;
  mAsked, mAskedBefore: Integer;
begin
  mAsked := 0;
  mAskedBefore := 0;
  mHost := Host;
  mHost.WaitIndex :=
    function(ATimeoutMs: Cardinal): Boolean
    begin
      Inc(mAsked);
      Result := mAsked > 2;
    end;
  mHost.Reachable :=
    function(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>; const ATests: TArray<string>;
      const ACancelled: TFunc<Boolean>): TArray<string>
    begin
      Result := nil;
      mAskedBefore := mAsked;
    end;
  Assert.AreEqual('Found', StatusName(TBreakingChanges.Run(Request, mHost).Status));
  Assert.AreEqual(3, mAskedBefore);
end;

procedure TBreakingChangeTests.CancelEndsIndexWait;
var
  mHost: TBreakingChangeHost;
  mAsked: Integer;
begin
  mAsked := 0;
  mHost := Host;
  mHost.WaitIndex :=
    function(ATimeoutMs: Cardinal): Boolean
    begin
      Inc(mAsked);
      Result := False;
    end;
  mHost.Cancelled :=
    function: Boolean
    begin
      Result := mAsked > 1;
    end;
  Assert.AreEqual('Cancelled', StatusName(TBreakingChanges.Run(Request, mHost).Status));
  Assert.AreEqual(2, mAsked);
  Assert.AreEqual(0, Integer(Length(FRuns)));
end;

procedure TBreakingChangeTests.WidensTooNarrowPreselection;
var
  mReport: TBreakingChangeReport;
begin
  FReachable := [cNewPath];
  mReport := Run;
  Assert.AreEqual('Found', StatusName(mReport.Status));
  Assert.AreEqual(6, mReport.Places[0].Line);
  Assert.AreEqual('AN- AN- A- -', string.Join(' ', Copy(FRuns, 0, 4)));
end;

procedure TBreakingChangeTests.RunLimitNamesNarrowedBlocks;
var
  mRequest: TBreakingChangeRequest;
  mReport: TBreakingChangeReport;
begin
  mRequest := Request;
  mRequest.MaxRuns := 4;
  mReport := TBreakingChanges.Run(mRequest, Host);
  Assert.AreEqual('RunLimit', StatusName(mReport.Status));
  Assert.AreEqual(4, Integer(Length(mReport.Steps)));
  Assert.AreEqual(2, Integer(Length(mReport.Places)));
  Assert.Contains(TBreakingChanges.Text(mReport), 'Bisher eingegrenzt auf 2 von 3 Blöcken:');
end;

procedure TBreakingChangeTests.CancelStopsSearch;
var
  mReport: TBreakingChangeReport;
begin
  FCancelAt := 2;
  mReport := Run;
  Assert.AreEqual('Cancelled', StatusName(mReport.Status));
  Assert.AreEqual(1, Integer(Length(mReport.Steps)));
  Assert.AreEqual(0, Integer(Length(mReport.Places)));
  Assert.IsFalse(DirectoryExists(FGit.Worktree));
end;

procedure TBreakingChangeTests.ExceptionRemovesCopy;
begin
  FRaiseAt := 2;
  Assert.WillRaise(
    procedure
    begin
      Run;
    end, EInvalidOpException);
  Assert.IsFalse(DirectoryExists(FGit.Worktree));
end;

procedure TBreakingChangeTests.WithoutProbeUnavailable;
var
  mHost: TBreakingChangeHost;
begin
  mHost := Host;
  mHost.Probe := nil;
  Assert.AreEqual('Unavailable', StatusName(TBreakingChanges.Run(Request, mHost).Status));
end;

procedure TBreakingChangeTests.GitErrorsFail(const ACall, AText: string);
var
  mReport: TBreakingChangeReport;
begin
  FGit.Failing := ACall;
  mReport := Run;
  Assert.AreEqual('Failed', StatusName(mReport.Status));
  Assert.Contains(TBreakingChanges.Text(mReport), AText);
end;

procedure TBreakingChangeTests.JsonNamesCauseAndRuns;
var
  mJson: string;
begin
  mJson := TBreakingChanges.Json(Run);
  Assert.Contains(mJson, '"status":"found"');
  Assert.Contains(mJson, '"base":"HEAD"');
  Assert.Contains(mJson, '"blocks":3');
  Assert.Contains(mJson, '"line":6');
  Assert.Contains(mJson, '"old":["b := 2;"]');
  Assert.Contains(mJson, '"new":["b := 20;"]');
  Assert.Contains(mJson, '"outcome":"red","detail":"erwartet 2"');
end;

procedure TBreakingChangeTests.NewAndDeletedFilesCountAsWhole(ANew: Boolean);
var
  mReport: TBreakingChangeReport;
begin
  FreeAndNil(FGit);
  FGit := TFakeWorktreeGit.Create;
  if ANew then
  begin
    FGit.AddNew(cUnitPath, TEncoding.UTF8.GetBytes(cNew));
  end
  else
  begin
    FGit.Remove(cUnitPath, cOld);
    FScript := [TBreakingChangeOutcome.Red, TBreakingChangeOutcome.Red];
  end;
  mReport := Run;
  Assert.AreEqual('Found', StatusName(mReport.Status));
  Assert.IsTrue(mReport.Places[0].Whole);
  // Sieben Zeilen und die leere hinter dem letzten Zeilenende.
  Assert.AreEqual(Ord(ANew) * 8, Integer(Length(mReport.Places[0].NewLines)));
  Assert.AreEqual(Ord(not ANew) * 8, Integer(Length(mReport.Places[0].OldLines)));
  Assert.Contains(TBreakingChanges.Json(mReport), '"wholeFile":true');
  Assert.Contains(TBreakingChanges.Text(mReport), IfThen(ANew, 'Datei neu', 'Datei gelöscht'));
end;

procedure TBreakingChangeTests.NewDataFileIsNamedNew;
var
  mReport: TBreakingChangeReport;
begin
  FreeAndNil(FGit);
  FGit := TFakeWorktreeGit.Create;
  FGit.AddNew('Data/Rates.json', TEncoding.UTF8.GetBytes('{"rate":19}'));
  FScript := [TBreakingChangeOutcome.Red, TBreakingChangeOutcome.Red];
  mReport := Run;
  Assert.AreEqual('Found', StatusName(mReport.Status));
  Assert.Contains(TBreakingChanges.Text(mReport).Replace(#13, ''), 'Rates.json:1'#10'  Datei neu');
  Assert.DoesNotContain(TBreakingChanges.Text(mReport), '  + ');
  Assert.Contains(TBreakingChanges.Json(mReport).Replace(' ', ''), '"old":[],"new":[""],"wholeFile":true');
end;

procedure TBreakingChangeTests.TextShortensLongBlocks;
var
  mReport: TBreakingChangeReport;
begin
  mReport := Default(TBreakingChangeReport);
  mReport.Status := TBreakingChangeStatus.Found;
  SetLength(mReport.Places, 1);
  mReport.Places[0].FileName := 'B.pas';
  mReport.Places[0].Line := 1;
  mReport.Places[0].NewLines := ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', 'zwoelf'];
  Assert.Contains(TBreakingChanges.Text(mReport), '+ … 2 weitere Zeilen');
  Assert.DoesNotContain(TBreakingChanges.Text(mReport), 'zwoelf');
  Assert.Contains(TBreakingChanges.Json(mReport), 'zwoelf');
end;

procedure TBreakingChangeTests.EstimatesRuns(AGroups, AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TBreakingChanges.EstimatedRuns(AGroups));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeTests);

end.
