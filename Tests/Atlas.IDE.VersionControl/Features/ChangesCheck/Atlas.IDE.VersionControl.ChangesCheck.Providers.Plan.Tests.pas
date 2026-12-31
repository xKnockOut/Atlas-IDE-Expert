/// <summary>Rechnung zur Prüfung der Änderungen (#2585): nächste Scheibe, Zusammenlegen, Zählung und wann ein Ergebnis
/// nicht mehr gilt.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>TAtlasChangesCheckPlan über IAtlasChangesCheckPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckPlanTests = class
  private
    FPlan: IAtlasChangesCheckPlan;
    /// <summary>Eigener Ordner im Temp-Verzeichnis; '' ohne.</summary>
    FFolder: string;
    /// <summary>Datei AName im eigenen Ordner mit dem Inhalt AText, geschrieben zu AUtc.</summary>
    function NewFile(const AName, AText: string; const AUtc: TDateTime): string;
  public
    /// <summary>Neue Rechnung je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Rechnung frei und löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die nächste Anfrage beginnt bei next, nennt den Lauf der Antwort und keine Texte.</summary>
    [Test]
    procedure FollowUpContinuesRun;
    /// <summary>Scheiben hängen aneinander; Wurzel, Anzahl und Hinweise kommen aus der Antwort.</summary>
    [Test]
    procedure JoinedAppendsFiles;
    /// <summary>Befunde aller Dateien zählen; ein Fehler darunter fällt auf.</summary>
    [Test]
    procedure StatusCountsFindings;
    /// <summary>Geprüft und nichts gefunden: Clean, auch neben nicht geprüften Dateien.</summary>
    [Test]
    procedure StatusCleanWithoutFindings;
    /// <summary>Keine Datei geprüft: Idle statt „sauber“.</summary>
    [Test]
    procedure StatusIdleWhenNothingWasChecked;
    /// <summary>Texte braucht der Server von Units, Include-Dateien und Formularen, nicht von .dproj oder .md.
    /// </summary>
    [Test]
    procedure UnsentAreSourcesAndForms;
    /// <summary>Was der Server schon kennt, geht nicht noch einmal mit.</summary>
    [Test]
    procedure UnsentLeavesOutSynced;
    /// <summary>Zur Arbeitskopie gehört, was unter der Wurzel liegt, gleich mit welchem Trenner.</summary>
    [Test]
    procedure CoversFilesBelowRoot;
    /// <summary>Andere Größe, andere Zeit und eine gelöschte Datei ändern den Vergleichstext.</summary>
    [Test]
    procedure StampFollowsSizeTimeAndDeletion;
    /// <summary>Nur spätere Schreibzeiten zählen; eine fehlende Datei zählt nicht.</summary>
    [Test]
    procedure WrittenSinceComparesUtc;
    /// <summary>Der Befehl an den Server steht fest.</summary>
    [Test]
    procedure CommandNamesTheServerCommand;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.VersionControl.ChangesCheck.Providers.Plan;

/// <summary>Geänderte Datei AFileName, geprüft oder nicht, mit ACount Befunden der Schwere ASeverity.</summary>
function NewEntry(const AFileName: string; AChecked: Boolean; ACount: Integer;
  ASeverity: TAtlasChangesCheckSeverity): TAtlasChangesCheckFile;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasChangesCheckFile);
  Result.FileName := AFileName;
  Result.Checked := AChecked;
  SetLength(Result.Findings, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Findings[mIndex].Severity := ASeverity;
  end;
end;

/// <summary>Fertiges Ergebnis mit AFiles in C:\Kasse.</summary>
function NewResult(const AFiles: TArray<TAtlasChangesCheckFile>): TAtlasChangesCheckResult;
begin
  Result := Default(TAtlasChangesCheckResult);
  Result.Root := 'C:\Kasse';
  Result.Total := Length(AFiles);
  Result.Files := AFiles;
end;

{ TAtlasChangesCheckPlanTests }

procedure TAtlasChangesCheckPlanTests.Setup;
begin
  FPlan := TAtlasChangesCheckPlan.Create;
  FFolder := '';
end;

procedure TAtlasChangesCheckPlanTests.TearDown;
begin
  FPlan := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasChangesCheckPlanTests.NewFile(const AName, AText: string; const AUtc: TDateTime): string;
begin
  if FFolder = '' then
  begin
    FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-changescheck-' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(FFolder);
  end;
  Result := TPath.Combine(FFolder, AName);
  TFile.WriteAllText(Result, AText);
  TFile.SetLastWriteTime(Result, TTimeZone.Local.ToLocalTime(AUtc));
end;

procedure TAtlasChangesCheckPlanTests.FollowUpContinuesRun;
var
  mRequest: TAtlasChangesCheckRequest;
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mRequest := Default(TAtlasChangesCheckRequest);
  mRequest.Folder := 'C:\Kasse';
  mRequest.ChangedLines := True;
  mRequest.Run := 'alt';
  SetLength(mRequest.Texts, 1);
  mAnswer := Default(TAtlasChangesCheckAnswer);
  mAnswer.Run := 'neu';
  mAnswer.Next := 4;
  mRequest := FPlan.FollowUp(mRequest, mAnswer);
  Assert.AreEqual('C:\Kasse', mRequest.Folder);
  Assert.IsTrue(mRequest.ChangedLines, 'Umfang bleibt');
  Assert.AreEqual(4, mRequest.From, 'from');
  Assert.AreEqual('neu', mRequest.Run, 'run');
  Assert.AreEqual(0, Integer(Length(mRequest.Texts)), 'Texte');
end;

procedure TAtlasChangesCheckPlanTests.JoinedAppendsFiles;
var
  mResult: TAtlasChangesCheckResult;
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mResult := Default(TAtlasChangesCheckResult);
  mResult.ChangedLines := True;
  mAnswer := Default(TAtlasChangesCheckAnswer);
  mAnswer.Root := 'C:\Kasse';
  mAnswer.Total := 2;
  mAnswer.Widened := ['Kasse.dproj'];
  mAnswer.Files := [NewEntry('A.pas', True, 0, TAtlasChangesCheckSeverity.Hint)];
  mResult := FPlan.Joined(mResult, mAnswer);
  mAnswer.Files := [NewEntry('B.pas', True, 0, TAtlasChangesCheckSeverity.Hint)];
  mResult := FPlan.Joined(mResult, mAnswer);
  Assert.IsTrue(mResult.ChangedLines, 'Umfang bleibt');
  Assert.AreEqual('C:\Kasse', mResult.Root);
  Assert.AreEqual(2, mResult.Total, 'Anzahl');
  Assert.AreEqual('Kasse.dproj', string.Join('|', mResult.Widened));
  Assert.AreEqual(2, Integer(Length(mResult.Files)), 'Dateien');
  Assert.AreEqual('A.pas', mResult.Files[0].FileName);
  Assert.AreEqual('B.pas', mResult.Files[1].FileName);
end;

procedure TAtlasChangesCheckPlanTests.StatusCountsFindings;
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus := FPlan.StatusOf(NewResult([NewEntry('A.pas', True, 2, TAtlasChangesCheckSeverity.Warning),
    NewEntry('B.pas', True, 1, TAtlasChangesCheckSeverity.Hint)]));
  Assert.IsTrue(mStatus.State = TAtlasChangesCheckState.Findings, 'Befunde');
  Assert.AreEqual(3, mStatus.Findings, 'Anzahl');
  Assert.IsFalse(mStatus.HasErrors, 'nur Warnungen und Hinweise');
  Assert.AreEqual(2, mStatus.Position, 'durchgesehen');
  Assert.AreEqual(2, mStatus.Total, 'gesamt');
  mStatus := FPlan.StatusOf(NewResult([NewEntry('A.pas', True, 1, TAtlasChangesCheckSeverity.Error),
    NewEntry('B.pas', True, 1, TAtlasChangesCheckSeverity.Hint)]));
  Assert.IsTrue(mStatus.HasErrors, 'mit Fehler');
end;

procedure TAtlasChangesCheckPlanTests.StatusCleanWithoutFindings;
begin
  Assert.IsTrue(FPlan.StatusOf(NewResult([NewEntry('LIESMICH.md', False, 0, TAtlasChangesCheckSeverity.Hint),
    NewEntry('A.pas', True, 0, TAtlasChangesCheckSeverity.Hint)])).State = TAtlasChangesCheckState.Clean);
end;

procedure TAtlasChangesCheckPlanTests.StatusIdleWhenNothingWasChecked;
begin
  Assert.IsTrue(FPlan.StatusOf(NewResult(nil)).State = TAtlasChangesCheckState.Idle, 'keine Dateien');
  Assert.IsTrue(FPlan.StatusOf(NewResult([NewEntry('LIESMICH.md', False, 0,
    TAtlasChangesCheckSeverity.Hint)])).State = TAtlasChangesCheckState.Idle, 'nur nicht geprüfte');
end;

procedure TAtlasChangesCheckPlanTests.UnsentAreSourcesAndForms;
begin
  Assert.AreEqual('C:\Kasse\Kasse.PAS|C:\Kasse\Kasse.dpr|C:\Kasse\Schalter.inc|C:\Kasse\Maske.dfm|C:\Kasse\Maske.fmx',
    string.Join('|', FPlan.Unsent(TArray<string>.Create('C:\Kasse\Kasse.PAS', 'C:\Kasse\Kasse.dproj',
    'C:\Kasse\Kasse.dpr', 'C:\Kasse\Schalter.inc', 'C:\Kasse\LIESMICH.md', 'C:\Kasse\Maske.dfm',
    'C:\Kasse\Maske.fmx'), nil)));
end;

procedure TAtlasChangesCheckPlanTests.UnsentLeavesOutSynced;
begin
  Assert.AreEqual('C:\Kasse\Bon.pas', string.Join('|', FPlan.Unsent(
    TArray<string>.Create('C:\Kasse\Kasse.pas', 'C:\Kasse\Bon.pas'),
    TArray<string>.Create('C:\Kasse\Lager.pas', 'C:\Kasse\Kasse.pas'))));
  Assert.AreEqual(0, Integer(Length(FPlan.Unsent(nil, TArray<string>.Create('C:\Kasse\Kasse.pas')))),
    'nichts ungespeichert');
end;

procedure TAtlasChangesCheckPlanTests.CoversFilesBelowRoot;
var
  mResult: TAtlasChangesCheckResult;
begin
  mResult := NewResult(nil);
  Assert.IsTrue(FPlan.Covers(mResult, 'c:\kasse\Source\Beleg.pas'), 'darunter');
  Assert.IsTrue(FPlan.Covers(mResult, 'C:/Kasse/Beleg.pas'), 'anderer Trenner');
  Assert.IsFalse(FPlan.Covers(mResult, 'C:\Kasse2\Beleg.pas'), 'Nachbarordner');
  Assert.IsFalse(FPlan.Covers(mResult, ''), 'ohne Datei');
  mResult.Root := '';
  Assert.IsFalse(FPlan.Covers(mResult, 'C:\Kasse\Beleg.pas'), 'Wurzel unbekannt');
end;

procedure TAtlasChangesCheckPlanTests.StampFollowsSizeTimeAndDeletion;
var
  mResult: TAtlasChangesCheckResult;
  mUtc: TDateTime;
  mFile, mStamp: string;
begin
  mUtc := EncodeDateTime(2026, 12, 22, 10, 0, 0, 0);
  mFile := NewFile('A.pas', 'unit A;', mUtc);
  mResult := NewResult([NewEntry(mFile, True, 0, TAtlasChangesCheckSeverity.Hint)]);
  Assert.AreEqual('', FPlan.Stamp(NewResult(nil)), 'ohne Dateien');
  mStamp := FPlan.Stamp(mResult);
  Assert.AreNotEqual('', mStamp);
  Assert.AreEqual(mStamp, FPlan.Stamp(mResult), 'unverändert');
  NewFile('A.pas', 'unit AB;', mUtc);
  Assert.AreNotEqual(mStamp, FPlan.Stamp(mResult), 'Größe');
  NewFile('A.pas', 'unit A;', IncSecond(mUtc, 5));
  Assert.AreNotEqual(mStamp, FPlan.Stamp(mResult), 'Zeit');
  TFile.Delete(mFile);
  Assert.AreNotEqual(mStamp, FPlan.Stamp(mResult), 'gelöscht');
end;

procedure TAtlasChangesCheckPlanTests.WrittenSinceComparesUtc;
var
  mUtc: TDateTime;
  mFile: string;
  mResult: TAtlasChangesCheckResult;
begin
  mUtc := EncodeDateTime(2026, 12, 22, 10, 0, 0, 0);
  mFile := NewFile('A.pas', 'unit A;', mUtc);
  mResult := NewResult([NewEntry(TPath.Combine(FFolder, 'Fehlt.pas'), False, 0, TAtlasChangesCheckSeverity.Hint),
    NewEntry(mFile, True, 0, TAtlasChangesCheckSeverity.Hint)]);
  Assert.IsTrue(FPlan.WrittenSince(mFile, IncSecond(mUtc, -1)), 'danach geschrieben');
  Assert.IsFalse(FPlan.WrittenSince(mFile, mUtc), 'zugleich');
  Assert.IsFalse(FPlan.WrittenSince(mFile, IncSecond(mUtc, 1)), 'vorher geschrieben');
  Assert.IsFalse(FPlan.WrittenSince(TPath.Combine(FFolder, 'Fehlt.pas'), 0), 'gibt es nicht');
  Assert.IsTrue(FPlan.AnyWrittenSince(mResult, IncSecond(mUtc, -1)), 'eine von zweien');
  Assert.IsFalse(FPlan.AnyWrittenSince(mResult, mUtc), 'keine');
end;

procedure TAtlasChangesCheckPlanTests.CommandNamesTheServerCommand;
begin
  Assert.AreEqual('atlas.server.checkChanges', FPlan.Command);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckPlanTests);

end.
