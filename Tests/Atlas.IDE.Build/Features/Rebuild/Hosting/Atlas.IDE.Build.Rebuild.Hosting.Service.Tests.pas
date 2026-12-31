unit Atlas.IDE.Build.Rebuild.Hosting.Service.Tests;

// Sauberer Neubau (#569): Argumente und Antwort des Serverbefehls, Auswahl der zu löschenden .dcu, die Entscheidung vor
// dem Compile je Einstellung (ask, always, never), die Rückfrage nach dem Abbruch und das Speichern des Stands nach
// einem erfolgreichen Build, mit einem Server und einer IDE aus Methodenreferenzen.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Rebuild.Contract,
  Atlas.IDE.Build.Rebuild.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRebuildServiceTests = class
  private
    FService: TAtlasRebuildService;
    FMode: TAtlasRebuildMode;
    FAnswer: string;
    FRequests: TList<string>;
    FDeleted: TList<string>;
    FMessages: TList<string>;
    FStarted: Integer;
    FAsked: Integer;
    FYes: Boolean;
    FQuestion: string;
    FDeferred: TList<TProc>;
    function Project: TAtlasCompileProject;
    function Services: TAtlasRebuildServices;
    procedure Prepare(const AAnswer: string);
    procedure RunDeferred;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsNameProjectAndMode;
    [Test]
    procedure AdviceIsReadFromTheAnswer;
    [Test]
    procedure PendingOrUnknownAnswersGiveNoAdvice;
    [Test]
    procedure ReasonNamesTheFirstChangesAndTheRest;
    [Test]
    procedure SelectTakesOnlyDcusOfTheNamedUnits;
    [Test]
    procedure SelectTakesDcusWithSourceForTheWholeProject;
    [Test]
    procedure SelectTakesNothingForTheWholeProjectWithoutSourceList;
    [Test]
    procedure SelectFindsDottedNamesInLongSourceLists;
    [Test]
    procedure OldServerWithoutSourceListDeletesNothing;
    [Test]
    procedure QuestionNamesFolderAndCount;
    [Test]
    procedure NeverDoesNothing;
    [Test]
    procedure AlwaysDeletesBeforeTheCompile;
    [Test]
    procedure AskCancelsAndAsksAfterwards;
    [Test]
    procedure DeclinedAdviceIsNotAskedAgain;
    [Test]
    procedure BackgroundAndOrderedBuildsAreLeftAlone;
    /// <summary>Erzeugen übersetzt ohnehin alles: kein Abbruch, keine Rückfrage, nichts gelöscht.</summary>
    [Test]
    procedure FullBuildIsNeverCancelled;
    [Test]
    procedure SuccessfulBuildStoresTheState;
    [Test]
    procedure FailedBuildStoresNothing;
    [Test]
    procedure NoAdviceAsksTheServerForNextTime;
    /// <summary>Die Werte der Einstellung folgen der Reihenfolge des Modus (die Shell wandelt über den Index).</summary>
    [Test]
    procedure SettingNamesFollowTheModes;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Exchange;

const
  cUnits = '{"known":true,"pending":false,"scope":"units","units":["A","B"],"changeCount":1,' +
    '"changes":[{"kind":"fileChanged","name":"C:\\P\\A.pas","before":"1","after":"2"}]}';
  // C hat keinen Quelltext (nur als DCU geliefert): Der Server nennt nur A und B (F-12).
  cAll = '{"known":true,"pending":false,"scope":"all","units":[],"changeCount":1,' +
    '"changes":[{"kind":"defines","name":"TRACE","before":"","after":"TRACE"}],"sourceUnits":["A","B"]}';
  // Älterer Server: scope all ohne sourceUnits.
  cAllOld = '{"known":true,"pending":false,"scope":"all","units":[],"changeCount":1,' +
    '"changes":[{"kind":"defines","name":"TRACE","before":"","after":"TRACE"}]}';
  cNone = '{"known":true,"pending":false,"scope":"none","units":[],"changeCount":0,"changes":[]}';

{ TAtlasRebuildServiceTests }

function TAtlasRebuildServiceTests.Project: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\P.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Kind := TAtlasCompileKind.Make;
end;

function TAtlasRebuildServiceTests.Services: TAtlasRebuildServices;
begin
  Result := Default(TAtlasRebuildServices);
  Result.Mode :=
    function: TAtlasRebuildMode
    begin
      Result := FMode;
    end;
  Result.Compiler :=
    function: string
    begin
      Result := '37.0';
    end;
  Result.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      FRequests.Add(AArguments);
      if Assigned(ADone) then
      begin
        ADone(FAnswer);
      end;
      Result := True;
    end;
  Result.ListDcus :=
    function(const AProject: TAtlasCompileProject): TArray<string>
    begin
      Result := ['C:\P\Dcu\A.dcu', 'C:\P\Dcu\B.dcu', 'C:\P\Dcu\C.dcu', 'C:\P\Dcu\Readme.txt'];
    end;
  Result.DeleteFile :=
    function(const AFile: string): Boolean
    begin
      FDeleted.Add(AFile);
      Result := True;
    end;
  Result.Start :=
    function(const AProject: TAtlasCompileProject; out AReason: string): Boolean
    begin
      Inc(FStarted);
      AReason := '';
      Result := True;
    end;
  Result.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(FAsked);
      FQuestion := AQuestion;
      Result := FYes;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages.Add(AText);
    end;
  Result.Defer :=
    procedure(AAction: TProc)
    begin
      FDeferred.Add(AAction);
    end;
end;

procedure TAtlasRebuildServiceTests.Setup;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  FRequests := TList<string>.Create;
  FDeleted := TList<string>.Create;
  FMessages := TList<string>.Create;
  FDeferred := TList<TProc>.Create;
  FMode := TAtlasRebuildMode.Ask;
  FAnswer := cUnits;
  FYes := True;
  FStarted := 0;
  FAsked := 0;
  FService := TAtlasRebuildService.Create(Services);
end;

procedure TAtlasRebuildServiceTests.TearDown;
begin
  FreeAndNil(FService);
  FreeAndNil(FDeferred);
  FreeAndNil(FMessages);
  FreeAndNil(FDeleted);
  FreeAndNil(FRequests);
  FAnswer := '';
  FQuestion := '';
end;

/// <summary>Stellt die Antwort ein und holt sie einmal ab: Danach liegt der Befund vor.</summary>
procedure TAtlasRebuildServiceTests.Prepare(const AAnswer: string);
begin
  FAnswer := AAnswer;
  FService.Poll(Project);
  FRequests.Clear;
end;

procedure TAtlasRebuildServiceTests.RunDeferred;
var
  mAction: TProc;
begin
  for mAction in FDeferred.ToArray do
  begin
    mAction();
  end;
  FDeferred.Clear;
end;

procedure TAtlasRebuildServiceTests.ArgumentsNameProjectAndMode;
var
  mText: string;
begin
  mText := TAtlasRebuildService.Arguments(Project, '37.0', False);
  Assert.IsTrue(mText.Contains('"project":"C:\\P\\P.dproj"'));
  Assert.IsTrue(mText.Contains('"config":"Debug"'));
  Assert.IsTrue(mText.Contains('"platform":"Win32"'));
  Assert.IsTrue(mText.Contains('"compiler":"37.0"'));
  Assert.IsTrue(mText.Contains('"mode":"check"'));
  Assert.IsTrue(TAtlasRebuildService.Arguments(Project, '', True).Contains('"mode":"store"'));
end;

procedure TAtlasRebuildServiceTests.AdviceIsReadFromTheAnswer;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cUnits, mAdvice));
  Assert.IsTrue(mAdvice.Scope = TAtlasRebuildScope.Units);
  Assert.AreEqual(2, Integer(Length(mAdvice.Units)));
  Assert.AreEqual('fileChanged', mAdvice.Changes[0].Kind);
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cAll, mAdvice));
  Assert.IsTrue(mAdvice.Scope = TAtlasRebuildScope.All);
end;

procedure TAtlasRebuildServiceTests.PendingOrUnknownAnswersGiveNoAdvice;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsFalse(TAtlasRebuildService.ReadAdvice('', mAdvice));
  Assert.IsFalse(TAtlasRebuildService.ReadAdvice('{"pending":true,"known":false}', mAdvice));
  Assert.IsFalse(TAtlasRebuildService.ReadAdvice('{"pending":false,"known":false,"scope":"none"}', mAdvice));
end;

procedure TAtlasRebuildServiceTests.ReasonNamesTheFirstChangesAndTheRest;
var
  mAdvice: TAtlasRebuildAdvice;
  mReason: string;
begin
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cUnits, mAdvice));
  mReason := TAtlasRebuildService.Reason(mAdvice);
  Assert.IsTrue(mReason.Contains('A.pas'), 'nur der Dateiname, ohne Ordner');
  Assert.IsFalse(mReason.Contains('C:'));
  mAdvice.ChangeCount := 5;
  Assert.IsTrue(TAtlasRebuildService.Reason(mAdvice).Contains('4'), 'und 4 weitere');
end;

procedure TAtlasRebuildServiceTests.SelectTakesOnlyDcusOfTheNamedUnits;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cUnits, mAdvice));
  mFiles := TAtlasRebuildService.Select(['C:\D\a.dcu', 'C:\D\B.dcu', 'C:\D\C.dcu', 'C:\D\A.txt'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\a.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\B.dcu', mFiles[1]);
end;

procedure TAtlasRebuildServiceTests.SelectTakesDcusWithSourceForTheWholeProject;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cAll, mAdvice));
  // Zwei .dcu mit Quelltext, eine ohne (C), dazu keine andere Datei als .dcu (F-12).
  mFiles := TAtlasRebuildService.Select(['C:\D\A.dcu', 'C:\D\B.DCU', 'C:\D\C.dcu', 'C:\D\x.exe'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\A.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\B.DCU', mFiles[1]);
end;

procedure TAtlasRebuildServiceTests.SelectTakesNothingForTheWholeProjectWithoutSourceList;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cAllOld, mAdvice));
  Assert.IsFalse(mAdvice.HasSourceUnits);
  Assert.AreEqual(0, Integer(Length(TAtlasRebuildService.Select(['C:\D\A.dcu', 'C:\D\B.dcu'], mAdvice))));
end;

procedure TAtlasRebuildServiceTests.SelectFindsDottedNamesInLongSourceLists;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  // P-05: sourceUnits umfasst alle Units des Uses-Graphen, also schnell Tausende.
  Assert.IsTrue(TAtlasRebuildService.ReadAdvice(cAll, mAdvice));
  SetLength(mAdvice.SourceUnits, 5000);
  for mIndex := 0 to High(mAdvice.SourceUnits) do
  begin
    mAdvice.SourceUnits[mIndex] := 'Lib.Unit' + IntToStr(mIndex);
  end;
  mAdvice.SourceUnits[4999] := 'Vcl.Forms.Extra';
  mFiles := TAtlasRebuildService.Select(['C:\D\lib.unit17.dcu', 'C:\D\Vcl.Forms.dcu', 'C:\D\VCL.FORMS.EXTRA.dcu',
    'C:\D\Lib.Unit5000.dcu'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\lib.unit17.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\VCL.FORMS.EXTRA.dcu', mFiles[1]);
end;

procedure TAtlasRebuildServiceTests.OldServerWithoutSourceListDeletesNothing;
var
  mReason: string;
begin
  FMode := TAtlasRebuildMode.Always;
  Prepare(cAllOld);
  Assert.IsFalse(FService.CancelCompile(Project, mReason), 'kein Abbruch');
  Assert.AreEqual(0, Integer(FDeleted.Count), 'ohne Liste wird nichts gelöscht');
  Assert.AreEqual(1, Integer(FMessages.Count), 'Meldung statt Löschen');
  // Derselbe Befund meldet sich nicht bei jedem Build neu.
  Assert.IsFalse(FService.CancelCompile(Project, mReason));
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasRebuildServiceTests.QuestionNamesFolderAndCount;
var
  mReason: string;
begin
  Prepare(cAll);
  Assert.IsTrue(FService.CancelCompile(Project, mReason));
  FService.CompileCancelled(Project);
  RunDeferred;
  Assert.AreEqual(1, FAsked);
  Assert.IsTrue(FQuestion.Contains('2 .dcu'), FQuestion);
  Assert.IsTrue(FQuestion.Contains('C:\P\Dcu'), FQuestion);
end;

procedure TAtlasRebuildServiceTests.NeverDoesNothing;
var
  mReason: string;
begin
  FMode := TAtlasRebuildMode.Never;
  Assert.IsFalse(FService.CancelCompile(Project, mReason));
  FService.Finished(Project, True);
  Assert.AreEqual(0, Integer(FRequests.Count));
  Assert.AreEqual(0, Integer(FDeleted.Count));
end;

procedure TAtlasRebuildServiceTests.AlwaysDeletesBeforeTheCompile;
var
  mReason: string;
begin
  FMode := TAtlasRebuildMode.Always;
  Prepare(cUnits);
  Assert.IsTrue(FService.HasAdvice(Project));
  // Nach dem Löschen fragt der Dienst den Server für das nächste Mal: jetzt ohne Befund.
  FAnswer := cNone;
  Assert.IsFalse(FService.CancelCompile(Project, mReason), 'kein Abbruch, kein Dialog');
  Assert.AreEqual(2, Integer(FDeleted.Count), 'A.dcu und B.dcu');
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsFalse(FService.HasAdvice(Project));
end;

procedure TAtlasRebuildServiceTests.AskCancelsAndAsksAfterwards;
var
  mReason: string;
begin
  Prepare(cAll);
  Assert.IsTrue(FService.CancelCompile(Project, mReason));
  Assert.IsTrue(mReason.Contains('TRACE'), 'der Grund steht im Meldungsfenster');
  Assert.AreEqual(0, FAsked, 'noch keine Rückfrage im Compile-Ereignis');
  FService.CompileCancelled(Project);
  Assert.AreEqual(0, FAsked, 'die Frage kommt erst nach dem Ereignis');
  RunDeferred;
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(2, Integer(FDeleted.Count), 'A.dcu und B.dcu, nicht C.dcu ohne Quelltext und nicht die .txt');
  Assert.AreEqual(1, FStarted, 'danach startet ein Make');
end;

procedure TAtlasRebuildServiceTests.DeclinedAdviceIsNotAskedAgain;
var
  mReason: string;
begin
  FYes := False;
  Prepare(cAll);
  Assert.IsTrue(FService.CancelCompile(Project, mReason));
  FService.CompileCancelled(Project);
  RunDeferred;
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(0, Integer(FDeleted.Count));
  Assert.AreEqual(0, FStarted);
  // Derselbe Befund: Der Build läuft jetzt wie sonst.
  Assert.IsFalse(FService.CancelCompile(Project, mReason));
end;

procedure TAtlasRebuildServiceTests.BackgroundAndOrderedBuildsAreLeftAlone;
var
  mProject: TAtlasCompileProject;
  mReason: string;
begin
  Prepare(cAll);
  mProject := Project;
  mProject.Background := True;
  Assert.IsFalse(FService.CancelCompile(mProject, mReason));
  mProject := Project;
  mProject.RequestedBy := 'mcp';
  Assert.IsFalse(FService.CancelCompile(mProject, mReason));
  mProject := Project;
  mProject.Kind := TAtlasCompileKind.Check;
  Assert.IsFalse(FService.CancelCompile(mProject, mReason));
  Assert.AreEqual(0, Integer(FDeleted.Count));
end;

procedure TAtlasRebuildServiceTests.FullBuildIsNeverCancelled;
var
  mProject: TAtlasCompileProject;
  mReason: string;
begin
  Prepare(cUnits);
  mProject := Project;
  mProject.Kind := TAtlasCompileKind.Build;
  Assert.IsFalse(FService.CancelCompile(mProject, mReason));
  FMode := TAtlasRebuildMode.Always;
  Assert.IsFalse(FService.CancelCompile(mProject, mReason));
  FService.CompileCancelled(mProject);
  RunDeferred;
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual(0, Integer(FDeleted.Count));
end;

procedure TAtlasRebuildServiceTests.SuccessfulBuildStoresTheState;
begin
  Prepare(cAll);
  FService.Finished(Project, True);
  Assert.AreEqual(1, Integer(FRequests.Count));
  Assert.IsTrue(FRequests[0].Contains('"mode":"store"'));
  Assert.IsFalse(FService.HasAdvice(Project), 'der Befund gehört zum alten Stand');
end;

procedure TAtlasRebuildServiceTests.FailedBuildStoresNothing;
begin
  Prepare(cAll);
  FService.Finished(Project, False);
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasRebuildServiceTests.NoAdviceAsksTheServerForNextTime;
var
  mReason: string;
begin
  FAnswer := cNone;
  Assert.IsFalse(FService.CancelCompile(Project, mReason));
  Assert.AreEqual(1, Integer(FRequests.Count));
  Assert.IsTrue(FRequests[0].Contains('"mode":"check"'));
  Assert.IsFalse(FService.HasAdvice(Project));
end;

procedure TAtlasRebuildServiceTests.SettingNamesFollowTheModes;
begin
  Assert.AreEqual(Integer(Ord(High(TAtlasRebuildMode)) + 1), Integer(Length(cAutoRebuildNames)));
  Assert.AreEqual('ask', cAutoRebuildNames[Ord(TAtlasRebuildMode.Ask)]);
  Assert.AreEqual('always', cAutoRebuildNames[Ord(TAtlasRebuildMode.Always)]);
  Assert.AreEqual('never', cAutoRebuildNames[Ord(TAtlasRebuildMode.Never)]);
end;

end.
