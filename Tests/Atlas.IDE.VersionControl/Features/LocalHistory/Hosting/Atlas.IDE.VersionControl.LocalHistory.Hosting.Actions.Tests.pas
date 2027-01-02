unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions.Tests;

// Befehle des Fensters „Atlas-Lokaler Verlauf“ (#4005): Vergleich, eigene Marke und Rücknahme. Ablage, Rechnung und
// Leser sind echt; Editor, Vorschau und Rückfragen beantwortet der Test, angewendet wird auf der Platte bzw. im Puffer.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.Tests.LocalHistoryAccess,
  Atlas.Tests.LocalHistoryEditor,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryActionsTests = class
  private
    FLanguage: TAtlasLanguage;
    FFolder: TLocalHistoryFolder;
    FOther: TLocalHistoryFolder;
    /// <summary>Hält FDouble am Leben.</summary>
    FAccess: IAtlasLocalHistoryAccess;
    FDouble: TLocalHistoryAccessDouble;
    FReader: IAtlasLocalHistoryReader;
    FActions: IAtlasLocalHistoryActions;
    /// <summary>Offene Puffer und Platte.</summary>
    FEditor: TLocalHistoryEditor;
    /// <summary>Im Designer offenes Formular; '' ohne.</summary>
    FForm: string;
    /// <summary>Was die Dienste der Reihe nach gefragt wurden, mit Zeilenumbruch getrennt.</summary>
    FLog: string;
    /// <summary>Antwort der Vorschau.</summary>
    FConfirmed: Boolean;
    /// <summary>Läuft während der Vorschau und der Frage nach dem Namen; darf nil sein.</summary>
    FDuringConfirm: TProc;
    /// <summary>Hinweis der letzten Vorschau.</summary>
    FHint: string;
    /// <summary>Antwort auf „Trotzdem zurücknehmen?“.</summary>
    FAnswer: Boolean;
    /// <summary>Name der nächsten Marke.</summary>
    FName: string;
    /// <summary>Fehler beim Anwenden; '' = es gelingt.</summary>
    FApplyError: string;
    /// <summary>So viele Dateien sind trotz FApplyError bzw. vor der Ausnahme schon geändert.</summary>
    FApplyFiles: Integer;
    /// <summary>Das Anwenden endet mit einer Ausnahme.</summary>
    FApplyCrashes: Boolean;
    /// <summary>Läuft ein Änderungsprotokoll?</summary>
    FJournal: Boolean;
    /// <summary>Umgang mit nicht offenen Dateien, mit dem zuletzt angewendet wurde.</summary>
    FPolicy: TAtlasUnopenedPolicy;
    /// <summary>Wurde unter WithoutEditMark angewendet?</summary>
    FInsideEdit: Boolean;
    /// <summary>Dienste für Leser und Befehle.</summary>
    function Services: TAtlasLocalHistoryWindowServices;
    /// <summary>Dienste für den Ablauf der Rücknahme.</summary>
    function RestoreServices: TAtlasLocalHistoryRestoreServices;
    /// <summary>Trägt in AServices ein, was der Benutzer antwortet.</summary>
    procedure AddAnswers(var AServices: TAtlasLocalHistoryWindowServices);
    /// <summary>Hängt ALine an FLog.</summary>
    procedure Log(const ALine: string);
    /// <summary>Speichert AName zur Minute AMinute mit dem Text AText; liefert die Kennung des Stands.</summary>
    function Save(const AName, AText: string; AMinute: Integer): Integer;
    /// <summary>Zeigt das Fenster mit dem Stand AEntryId.</summary>
    procedure Show(AEntryId: Integer);
    /// <summary>Zeile der Datei AName im gezeigten Stand.</summary>
    function Row(const AName: string): TAtlasLocalHistoryFileRow;
    /// <summary>Nimmt AName ('' = alle) auf den gezeigten Stand zurück und wartet auf das Ende.</summary>
    procedure Restore(const AName: string);
    /// <summary>Meldung im Fenster; ein Fehler beginnt mit „!“.</summary>
    function Notice: string;
    /// <summary>Text der Datei AName auf der Platte.</summary>
    function OnDisk(const AName: string): string;
    /// <summary>Name des Stands AEntryId, wie ihn das Fenster nennt.</summary>
    function Stand(AEntryId: Integer): string;
    /// <summary>Neuester Stand der Ablage.</summary>
    function Newest: TAtlasLocalHistoryEntry;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CompareShowsThenAndNow;
    [Test]
    procedure CompareTakesTheBuffer;
    [Test]
    procedure CompareOfEqualTextSaysSo;
    [Test]
    procedure CompareIgnoresLineBreaks;
    [Test]
    procedure CompareOfANewFileStartsEmpty;
    [Test]
    procedure CompareOfADeletedFileEndsEmpty;
    [Test]
    procedure CompareSaysWhyTheVersionIsMissing;
    [Test]
    procedure OnlyTheLastComparisonOpens;
    [Test]
    procedure MarkGetsTheName;
    [Test]
    procedure MarkWithoutNameIsCancelled;
    [Test]
    procedure FailedMarkIsReported;
    /// <summary>Hält das Modul an, während nach dem Namen gefragt wird, meldet das Fenster nichts mehr.</summary>
    [Test]
    procedure MarkNamedAfterCloseIsQuiet;
    [Test]
    procedure RestoresOneFile;
    [Test]
    procedure RestoresAllFiles;
    [Test]
    procedure RestoresABufferWithoutTouchingTheDisk;
    [Test]
    procedure RecreatesADeletedFile;
    [Test]
    procedure MarkKeepsTheStateBefore;
    [Test]
    procedure NothingHappensBeforeTheMark;
    [Test]
    procedure CommandsWaitForTheRestore;
    [Test]
    procedure CancelledPreviewChangesNothing;
    [Test]
    procedure FailedMarkAsksAndStops;
    [Test]
    procedure FailedMarkAsksAndGoesOn;
    /// <summary>Zwischen Planen und Anwenden getippt: Die Rücknahme verwirft nichts.</summary>
    [Test]
    procedure TextTypedMeanwhileStays;
    /// <summary>Die Marke kann einen Inhalt mit Nullbyte nicht festhalten: Nichts wird zurückgenommen (#4346).</summary>
    [Test]
    procedure TextTheMarkCannotKeepStays;
    [Test]
    procedure FormInTheDesignerStopsEverything;
    [Test]
    procedure NothingToRestoreSaysSo;
    [Test]
    procedure RemovedEntryIsReported;
    [Test]
    procedure RefusedEditIsReported;
    [Test]
    procedure CrashingEditUnlocksTheCommands;
    /// <summary>Bricht das Anwenden mittendrin ab, sagt das Fenster, wie weit es kam und wie es zurückgeht.</summary>
    [Test]
    procedure PartOfTheFilesIsReported;
    /// <summary>Eine einzelne geänderte Datei nimmt das Protokoll nicht auf.</summary>
    [Test]
    procedure OneFileOfSeveralGoesBackByTheMark;
    [Test]
    procedure PartOfTheFilesIsReportedAfterACrash;
    [Test]
    procedure ExcludedFileIsNamed;
    [Test]
    procedure KeptFilesAreNamed;
    [Test]
    procedure ManyKeptFilesAreCounted;
    [Test]
    procedure JournalIsNamedForSeveralFiles;
    [Test]
    procedure WithoutJournalTheMarkIsNamed;
    [Test]
    procedure OtherFolderDuringThePreviewStops;
    [Test]
    procedure ClosedActionsDoNothing;
    [Test]
    procedure WithoutHistoryNothingHappens;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.VersionControl.LocalHistory.Providers.OwnMark,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Restore;

{ TAtlasLocalHistoryActionsTests }

procedure TAtlasLocalHistoryActionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TLocalHistoryFolder.Create;
  FOther := TLocalHistoryFolder.Create;
  FEditor := TLocalHistoryEditor.Create(FFolder);
  FDouble := TLocalHistoryAccessDouble.Create(FFolder.History);
  FAccess := FDouble;
  FConfirmed := True;
  FAnswer := False;
  FJournal := True;
  FInsideEdit := False;
  FApplyCrashes := False;
  FApplyFiles := 0;
  FPolicy := TAtlasUnopenedPolicy.WriteToDisk;
  FReader := TAtlasLocalHistoryReader.Create(Services, nil);
  FActions := TAtlasLocalHistoryActions.Create(Services, FReader);
end;

procedure TAtlasLocalHistoryActionsTests.TearDown;
begin
  FActions.Close;
  FActions := nil;
  FReader.Close;
  FReader := nil;
  FAccess := nil;
  FDouble := nil;
  FDuringConfirm := nil;
  FForm := '';
  FLog := '';
  FHint := '';
  FName := '';
  FApplyError := '';
  FreeAndNil(FEditor);
  FreeAndNil(FOther);
  FreeAndNil(FFolder);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLocalHistoryActionsTests.Services: TAtlasLocalHistoryWindowServices;
begin
  Result := Default(TAtlasLocalHistoryWindowServices);
  Result.Access := FAccess;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := EncodeDate(2031, 5, 1);
    end;
  Result.Restore := TAtlasLocalHistoryRestoreFlow.Create(RestoreServices);
  FEditor.AddTo(Result);
  AddAnswers(Result);
end;

function TAtlasLocalHistoryActionsTests.RestoreServices: TAtlasLocalHistoryRestoreServices;
begin
  Result := Default(TAtlasLocalHistoryRestoreServices);
  Result.Access := FAccess;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  Result.InDesigner :=
    function(AFileName: string): Boolean
    begin
      Result := AFileName = FForm;
    end;
  Result.Unopened :=
    function: TAtlasUnopenedPolicy
    begin
      Result := TAtlasUnopenedPolicy.WriteToDisk;
    end;
  Result.Journal :=
    function: Boolean
    begin
      Result := FJournal;
    end;
  FEditor.AddTo(Result);
  Result.Apply :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    var
      mEdit: TLspWorkspaceEdit;
    begin
      Log(AAction);
      FPolicy := APolicy;
      FInsideEdit := FDouble.InsideEdit;
      mEdit := AEdit;
      if FApplyCrashes or (FApplyError <> '') then
      begin
        mEdit.Files := Copy(AEdit.Files, 0, FApplyFiles);
      end;
      Result := FEditor.Apply(mEdit);
      if FApplyCrashes then
      begin
        raise EInvalidOpException.Create('Puffer weg');
      end;
      Result.Error := FApplyError;
    end;
end;

procedure TAtlasLocalHistoryActionsTests.AddAnswers(var AServices: TAtlasLocalHistoryWindowServices);
begin
  AServices.Confirm :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      Log('Vorschau ' + ATitle);
      FHint := AHint;
      if Assigned(FDuringConfirm) then
      begin
        FDuringConfirm();
      end;
      Result := FConfirmed;
    end;
  AServices.Compare :=
    procedure(const ATitle, AOld, ANew: string)
    begin
      Log(ATitle + ': ' + AOld + ' > ' + ANew);
    end;
  AServices.SetOwnMark :=
    function(ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean
    begin
      Result := (TAtlasLocalHistoryOwnMark.Create as IAtlasLocalHistoryOwnMark).Ask(FAccess,
        function: string
        begin
          Result := FName;
          if Assigned(FDuringConfirm) then
          begin
            FDuringConfirm();
          end;
        end, ADone);
    end;
  AServices.Ask :=
    function(AQuestion: string): Boolean
    begin
      Log('Frage ' + AQuestion.Substring(0, AQuestion.IndexOf('(')).Trim);
      Result := FAnswer;
    end;
end;

procedure TAtlasLocalHistoryActionsTests.Log(const ALine: string);
begin
  if FLog <> '' then
  begin
    FLog := FLog + #10;
  end;
  FLog := FLog + ALine;
end;

function TAtlasLocalHistoryActionsTests.Save(const AName, AText: string; AMinute: Integer): Integer;
begin
  FFolder.Write(AName, AText, AMinute);
  FFolder.Minute := AMinute;
  Result := FFolder.Saved(AName).EntryId;
end;

procedure TAtlasLocalHistoryActionsTests.Show(AEntryId: Integer);
begin
  FReader.SetVisible(True);
  FDouble.Drain;
  FReader.Select(AEntryId);
  FDouble.Drain;
end;

function TAtlasLocalHistoryActionsTests.Row(const AName: string): TAtlasLocalHistoryFileRow;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  Result := Default(TAtlasLocalHistoryFileRow);
  for mRow in FReader.View.Files do
  begin
    if mRow.Relative = AName then
    begin
      Result := mRow;
    end;
  end;
  Assert.AreEqual(AName, Result.Relative);
end;

procedure TAtlasLocalHistoryActionsTests.Restore(const AName: string);
var
  mFileName: string;
begin
  mFileName := '';
  if AName <> '' then
  begin
    mFileName := FFolder.PathOf(AName);
  end;
  FFolder.Minute := 60;
  FActions.Restore(mFileName);
  FDouble.Drain;
  Assert.IsFalse(FReader.View.Busy, 'am Ende gelten die Befehle wieder');
end;

function TAtlasLocalHistoryActionsTests.Notice: string;
begin
  Result := FReader.View.Message.Replace(sLineBreak, #10);
  if FReader.View.MessageIsBad then
  begin
    Result := '!' + Result;
  end;
end;

function TAtlasLocalHistoryActionsTests.OnDisk(const AName: string): string;
begin
  Result := TFile.ReadAllText(FFolder.PathOf(AName), TEncoding.UTF8);
end;

function TAtlasLocalHistoryActionsTests.Stand(AEntryId: Integer): string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in FFolder.History.Index.Entries do
  begin
    if mEntry.Id = AEntryId then
    begin
      Result := TAtlasLocalHistoryCells.Stand(mEntry.TimeUtc, FReader.View.NowUtc);
    end;
  end;
end;

function TAtlasLocalHistoryActionsTests.Newest: TAtlasLocalHistoryEntry;
var
  mEntries: TArray<TAtlasLocalHistoryEntry>;
begin
  mEntries := FFolder.History.Index.Entries;
  Result := mEntries[High(mEntries)];
end;

procedure TAtlasLocalHistoryActionsTests.CompareShowsThenAndNow;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mFirst);
  FActions.Compare(Row('A.pas'));
  Assert.AreEqual('', FLog, 'gelesen wird im Hintergrund');
  FDouble.Drain;
  Assert.AreEqual('A.pas: Stand ' + Stand(mFirst) + ' ↔ jetzt: eins > zwei', FLog);
  Assert.AreEqual('', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.CompareTakesTheBuffer;
begin
  Show(Save('A.pas', 'eins', 1));
  FEditor.TypeText('A.pas', 'getippt');
  FActions.Compare(Row('A.pas'));
  FDouble.Drain;
  Assert.Contains(FLog, 'eins > getippt');
end;

procedure TAtlasLocalHistoryActionsTests.CompareOfEqualTextSaysSo;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Show(mFirst);
  FActions.Compare(Row('A.pas'));
  FDouble.Drain;
  Assert.AreEqual('', FLog);
  Assert.AreEqual('A.pas: Der Text ist seit dem Stand ' + Stand(mFirst) + ' unverändert.', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.CompareIgnoresLineBreaks;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10'zwei', 1);
  Save('A.pas', 'eins'#10'zwei', 2);
  Show(mFirst);
  FActions.Compare(Row('A.pas'));
  FDouble.Drain;
  Assert.AreEqual('', FLog);
end;

procedure TAtlasLocalHistoryActionsTests.CompareOfANewFileStartsEmpty;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('Neu.pas', 'neu', 2);
  Show(mFirst);
  FActions.Compare(Row('Neu.pas'));
  FDouble.Drain;
  Assert.Contains(FLog, 'jetzt:  > neu');
end;

procedure TAtlasLocalHistoryActionsTests.CompareOfADeletedFileEndsEmpty;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  FFolder.Remove('A.pas');
  Show(mFirst);
  FActions.Compare(Row('A.pas'));
  FDouble.Drain;
  Assert.IsTrue(FLog.EndsWith('jetzt: eins > '), FLog);
end;

procedure TAtlasLocalHistoryActionsTests.CompareSaysWhyTheVersionIsMissing;
var
  mFirst: Integer;
  mRow: TAtlasLocalHistoryFileRow;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mFirst);
  mRow := Row('A.pas');
  mRow.Version.Hash := string.Create('0', Length(mRow.Version.Hash));
  FActions.Compare(mRow);
  FDouble.Drain;
  Assert.AreEqual('', FLog);
  Assert.IsTrue(Notice.StartsWith('!A.pas: '), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.OnlyTheLastComparisonOpens;
var
  mFirst: Integer;
begin
  Save('A.pas', 'a1', 1);
  mFirst := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  Show(mFirst);
  FActions.Compare(Row('A.pas'));
  FActions.Compare(Row('B.pas'));
  FDouble.Drain;
  Assert.IsTrue(FLog.StartsWith('B.pas'), FLog);
  Assert.DoesNotContain(FLog, 'A.pas');
end;

procedure TAtlasLocalHistoryActionsTests.MarkGetsTheName;
begin
  Show(Save('A.pas', 'eins', 1));
  FName := '  vor dem Aufräumen ';
  FActions.SetMark;
  Assert.IsTrue(FReader.View.Busy);
  FActions.SetMark;
  FDouble.Drain;
  Assert.IsFalse(FReader.View.Busy);
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.Own, Newest.Kind);
  Assert.AreEqual('vor dem Aufräumen', Newest.Text);
  Assert.AreEqual(2, Integer(Length(FFolder.History.Index.Entries)), 'der zweite Aufruf war gesperrt');
  Assert.AreEqual('', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.MarkWithoutNameIsCancelled;
begin
  Show(Save('A.pas', 'eins', 1));
  FName := ' ';
  FActions.SetMark;
  FDouble.Drain;
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)));
  Assert.IsFalse(FReader.View.Busy);
end;

procedure TAtlasLocalHistoryActionsTests.FailedMarkIsReported;
begin
  Show(Save('A.pas', 'eins', 1));
  FName := 'Pause';
  FDouble.MarkError := 'Platte voll';
  FActions.SetMark;
  FDouble.Drain;
  Assert.AreEqual('!Die Marke ließ sich nicht setzen (Platte voll).', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.MarkNamedAfterCloseIsQuiet;
begin
  Show(Save('A.pas', 'eins', 1));
  FName := 'Pause';
  FDuringConfirm :=
    procedure
    begin
      FActions.Close;
    end;
  FActions.SetMark;
  FDouble.Drain;
  Assert.IsFalse(FReader.View.Busy);
  Assert.AreEqual('', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.RestoresOneFile;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  Show(mStand);
  Restore('A.pas');
  Assert.AreEqual('a1', OnDisk('A.pas'));
  Assert.AreEqual('b2', OnDisk('B.pas'));
  Assert.AreEqual('Vorschau Auf den Stand ' + Stand(mStand) + ' zurücknehmen'#10'Rücknahme auf den Stand ' +
    Stand(mStand), FLog);
  Assert.AreEqual('Vorher setzt Atlas die Marke „vor Rücknahme“.', FHint);
  Assert.IsTrue(FInsideEdit, 'ohne eigene Marke „vor Atlas-Umbau“');
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.OpenInEditor, FPolicy);
  Assert.IsTrue(Notice.StartsWith('A.pas ist auf dem Stand ' + Stand(mStand) + '.'), Notice);
  Assert.AreEqual(mStand, FReader.View.Selected);
end;

procedure TAtlasLocalHistoryActionsTests.RestoresAllFiles;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  Show(mStand);
  Restore('');
  Assert.AreEqual('a1', OnDisk('A.pas'));
  Assert.AreEqual('b1', OnDisk('B.pas'));
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.WriteToDisk, FPolicy);
  Assert.IsTrue(Notice.StartsWith('2 Dateien sind auf dem Stand ' + Stand(mStand) + '.'), Notice);
  Assert.AreEqual('unverändert', TAtlasLocalHistoryCells.Change(Row('A.pas')), 'die Liste ist neu gelesen');
end;

procedure TAtlasLocalHistoryActionsTests.RestoresABufferWithoutTouchingTheDisk;
begin
  Show(Save('A.pas', 'eins', 1));
  FEditor.TypeText('A.pas', 'getippt');
  Restore('A.pas');
  Assert.AreEqual('eins', FEditor.BufferText('A.pas'));
  Assert.IsTrue(Notice.EndsWith('Rückgängig mit Strg+Z im Editor.'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.RecreatesADeletedFile;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  FFolder.Remove('A.pas');
  Show(mStand);
  Restore('A.pas');
  Assert.AreEqual('eins', OnDisk('A.pas'));
  Assert.IsTrue(Notice.EndsWith('Rückgängig mit „Letzte Atlas-Änderung zurücknehmen“.'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.MarkKeepsTheStateBefore;
var
  mStand: Integer;
  mText: string;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  mText := TAtlasLocalHistoryCells.LastingStand(FReader.View.Entry.TimeUtc);
  Restore('A.pas');
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.BeforeRestore, Newest.Kind);
  Assert.AreEqual(mText, Newest.Text);
  Assert.AreEqual('A.pas=zwei', FFolder.At(60));
end;

procedure TAtlasLocalHistoryActionsTests.NothingHappensBeforeTheMark;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FActions.Restore(FFolder.PathOf('A.pas'));
  Assert.IsTrue(FDouble.Step, 'planen');
  Assert.Contains(FLog, 'Vorschau');
  Assert.AreEqual('zwei', OnDisk('A.pas'), 'die Marke fehlt noch');
  Assert.IsTrue(FDouble.Step, 'Marke');
  Assert.AreEqual('eins', OnDisk('A.pas'));
end;

procedure TAtlasLocalHistoryActionsTests.CommandsWaitForTheRestore;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FActions.Restore('');
  Assert.IsTrue(FReader.View.Busy);
  Assert.AreEqual('Rücknahme wird vorbereitet …', Notice);
  FActions.Restore('');
  FDouble.Drain;
  Assert.AreEqual(2, Integer(Length(FLog.Split([#10]))), 'nur eine Vorschau');
end;

procedure TAtlasLocalHistoryActionsTests.CancelledPreviewChangesNothing;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FConfirmed := False;
  Restore('');
  Assert.AreEqual('zwei', OnDisk('A.pas'));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.Saved, Newest.Kind, 'keine Marke');
  Assert.AreEqual('', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.FailedMarkAsksAndStops;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FDouble.MarkError := 'Platte voll';
  Restore('');
  Assert.IsTrue(FLog.EndsWith('Frage Die Marke „vor Rücknahme“ ließ sich nicht setzen'), FLog);
  Assert.AreEqual('zwei', OnDisk('A.pas'));
  Assert.AreEqual('!Die Marke ließ sich nicht setzen (Platte voll).', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.FailedMarkAsksAndGoesOn;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FDouble.MarkError := 'Platte voll';
  FAnswer := True;
  FJournal := False;
  Restore('');
  Assert.AreEqual('eins', OnDisk('A.pas'));
  Assert.AreEqual('A.pas ist auf dem Stand ' + Stand(mStand) + '.', Notice, 'keine Marke, kein Weg zurück');
end;

procedure TAtlasLocalHistoryActionsTests.TextTheMarkCannotKeepStays;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  FFolder.Write('B.pas', 'b2'#0, 5);
  Show(mStand);
  Restore('');
  Assert.AreEqual('a2', OnDisk('A.pas'));
  Assert.AreEqual('b2'#0, OnDisk('B.pas'));
  Assert.AreEqual('!Der Verlauf konnte den jetzigen Inhalt nicht festhalten (gesperrt oder kein Text): B.pas. Atlas ' +
    'hat nichts zurückgenommen.', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.TextTypedMeanwhileStays;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  FEditor.TypeText('B.pas', 'b2');
  Show(mStand);
  FActions.Restore('');
  Assert.IsTrue(FDouble.Step);
  FEditor.TypeText('B.pas', 'b2 getippt');
  FDouble.Drain;
  Assert.AreEqual('a2', OnDisk('A.pas'));
  Assert.AreEqual('b2 getippt', FEditor.BufferText('B.pas'));
  Assert.AreEqual('!Inzwischen geändert: B.pas. Atlas hat nichts zurückgenommen; bitte noch einmal auslösen.', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.FormInTheDesignerStopsEverything;
var
  mStand: Integer;
begin
  mStand := Save('Haupt.dfm', 'object A: TA'#13#10'end', 1);
  Save('Haupt.dfm', 'object B: TB'#13#10'end', 2);
  FForm := FFolder.PathOf('Haupt.dfm');
  Show(mStand);
  Restore('');
  Assert.AreEqual('', FLog, 'weder Vorschau noch Marke');
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.Saved, Newest.Kind);
  Assert.IsTrue(Notice.StartsWith('!Im Designer offen: Haupt.dfm.'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.NothingToRestoreSaysSo;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('Neu.pas', 'neu', 2);
  Show(mStand);
  Restore('');
  Assert.AreEqual('', FLog);
  Assert.AreEqual('Zum Stand ' + Stand(mStand) + ' gibt es nichts zurückzunehmen.'#10 +
    'Seitdem neu, Atlas löscht nichts: Neu.pas', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.RemovedEntryIsReported;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Show(mStand);
  TDirectory.Delete(FFolder.Base, True);
  Restore('');
  Assert.AreEqual('', FLog);
  Assert.IsTrue(Notice.StartsWith('!'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.RefusedEditIsReported;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FApplyError := 'A.pas: schreibgeschützt';
  Restore('');
  Assert.AreEqual('!Nicht zurückgenommen: A.pas: schreibgeschützt', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.CrashingEditUnlocksTheCommands;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FApplyCrashes := True;
  Restore('');
  Assert.AreEqual('!Nicht zurückgenommen: Puffer weg', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.PartOfTheFilesIsReported;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  Save('B.pas', 'b1', 2);
  mStand := Save('C.pas', 'c1', 3);
  Save('A.pas', 'a2', 4);
  Save('B.pas', 'b2', 5);
  Save('C.pas', 'c2', 6);
  Show(mStand);
  FApplyError := 'B.pas: gesperrt';
  FApplyFiles := 2;
  Restore('');
  Assert.AreEqual('!Nur teilweise zurückgenommen (2 von 3 Dateien): B.pas: gesperrt'#10 +
    'Rückgängig mit „Letzte Atlas-Änderung zurücknehmen“.', Notice);
  Assert.AreEqual('unverändert', TAtlasLocalHistoryCells.Change(Row('C.pas')), 'die Liste ist neu gelesen');
end;

procedure TAtlasLocalHistoryActionsTests.OneFileOfSeveralGoesBackByTheMark;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  Show(mStand);
  FApplyError := 'A.pas: gesperrt';
  FApplyFiles := 1;
  Restore('');
  Assert.AreEqual('!Nur teilweise zurückgenommen (1 von 2 Dateien): A.pas: gesperrt'#10 +
    'Rückgängig über die Marke „vor Rücknahme“.', Notice);
end;

procedure TAtlasLocalHistoryActionsTests.PartOfTheFilesIsReportedAfterACrash;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  Save('A.pas', 'a2', 3);
  Save('B.pas', 'b2', 4);
  Show(mStand);
  FApplyCrashes := True;
  FApplyFiles := 1;
  Restore('');
  Assert.IsTrue(Notice.StartsWith('!Nur teilweise zurückgenommen (1 von 2 Dateien): Puffer weg'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.ExcludedFileIsNamed;
var
  mStand: Integer;
  mRules: TAtlasLocalHistoryRules;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  mRules := Default(TAtlasLocalHistoryRules);
  mRules.Exclude := TArray<string>.Create('A.pas');
  FFolder.History.UseRules(mRules);
  Restore('');
  Assert.AreEqual('zwei', OnDisk('A.pas'));
  Assert.IsTrue(Notice.EndsWith(#10'Unangetastet, vom Verlauf ausgenommen: A.pas'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.KeptFilesAreNamed;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Save('Neu.pas', 'neu', 3);
  Show(mStand);
  Restore('');
  Assert.AreEqual('Vorher setzt Atlas die Marke „vor Rücknahme“. Bleibt, wie es ist (1): Neu.pas.', FHint);
  Assert.IsTrue(Notice.EndsWith(#10'Seitdem neu, Atlas löscht nichts: Neu.pas'), Notice);
  Assert.AreEqual('neu', OnDisk('Neu.pas'));
end;

procedure TAtlasLocalHistoryActionsTests.ManyKeptFilesAreCounted;
var
  mStand, mFile: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  for mFile := 1 to 5 do
  begin
    Save('Neu' + mFile.ToString + '.pas', 'neu', 1 + mFile);
  end;
  Show(mStand);
  Restore('');
  Assert.IsTrue(Notice.EndsWith('Neu1.pas, Neu2.pas, Neu3.pas und 2 weitere'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.JournalIsNamedForSeveralFiles;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('B.pas', 'b1', 2);
  FEditor.TypeText('A.pas', 'a2');
  FEditor.TypeText('B.pas', 'b2');
  Show(mStand);
  Restore('');
  Assert.IsTrue(Notice.EndsWith('Rückgängig mit „Letzte Atlas-Änderung zurücknehmen“.'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.WithoutJournalTheMarkIsNamed;
var
  mStand: Integer;
begin
  Save('A.pas', 'a1', 1);
  mStand := Save('Haupt.dfm', 'object A: TA'#13#10'end', 2);
  Save('A.pas', 'a2', 3);
  Save('Haupt.dfm', 'object B: TB'#13#10'end', 4);
  FJournal := False;
  Show(mStand);
  Restore('');
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.WriteToDisk, FPolicy, 'mit Formular öffnet Atlas nichts');
  Assert.IsTrue(Notice.EndsWith('Rückgängig über die Marke „vor Rücknahme“.'), Notice);
end;

procedure TAtlasLocalHistoryActionsTests.OtherFolderDuringThePreviewStops;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FDuringConfirm :=
    procedure
    begin
      FDouble.Switch(FOther.History, TAtlasLocalHistoryAvailability.Ready);
    end;
  Restore('');
  Assert.AreEqual('zwei', OnDisk('A.pas'));
  Assert.AreEqual(0, Integer(Length(FOther.History.Index.Entries)), 'keine Marke im anderen Ordner');
end;

procedure TAtlasLocalHistoryActionsTests.ClosedActionsDoNothing;
var
  mStand: Integer;
begin
  mStand := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Show(mStand);
  FActions.Restore('');
  FActions.Compare(Row('A.pas'));
  FActions.Close;
  FDouble.Drain;
  FActions.Restore('');
  FActions.Compare(Row('A.pas'));
  FActions.SetMark;
  FDouble.Drain;
  Assert.AreEqual('', FLog);
  Assert.AreEqual('zwei', OnDisk('A.pas'));
end;

procedure TAtlasLocalHistoryActionsTests.WithoutHistoryNothingHappens;
begin
  Show(Save('A.pas', 'eins', 1));
  FName := 'Pause';
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Off);
  FActions.SetMark;
  FActions.Restore('');
  Assert.IsFalse(FReader.View.Busy);
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryActionsTests);

end.
