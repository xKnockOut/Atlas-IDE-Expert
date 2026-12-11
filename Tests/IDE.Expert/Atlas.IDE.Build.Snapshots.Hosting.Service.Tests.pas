unit Atlas.IDE.Build.Snapshots.Hosting.Service.Tests;

// „Was hat den Build kaputt gemacht?“ (#555) gegen gefälschte Dienste der IDE und einen gefälschten Server: Merken nach
// Erfolg, Meldung nach Fehler mit den Dateien mit Fehlern vorn, Auswahl und Vergleich, Fälle, in denen nichts passiert.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Snapshots.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSnapshotServiceTests = class
  private
    FMessages: TList<string>;
    FRequests: TList<string>;
    FAnswers: TDictionary<string, string>;
    FKeep: Integer;
    FServer: Boolean;
    FChoose: string;
    FOffered: TArray<TAtlasSnapshotChange>;
    FDiffFile: string;
    FDiffOld: string;
    FDiffCurrent: string;
    FDiffs: Integer;
    FStoredCount: Integer;
    FStoredKnown: Boolean;
    FStoredChanges: TArray<TAtlasSnapshotChange>;
    function Services: TAtlasSnapshotServices;
    procedure FillListeners(var AServices: TAtlasSnapshotServices);
    function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
    function Failure(const AFile: string): TArray<TAtlasCompilerMessage>;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SuccessfulBuildStoresTheState;
    [Test]
    procedure StoreReportsWhatChangedSinceThePreviousState;
    [Test]
    procedure UnreachableServerReportsUnknownState;
    [Test]
    procedure BackgroundAndAssistantBuildsAreIgnored;
    [Test]
    procedure TurnedOffStoresAndReportsNothing;
    [Test]
    procedure FailedBuildReportsChangedFilesWithErrorsFirst;
    [Test]
    procedure FailedBuildWithoutEarlierSnapshotIsSilent;
    [Test]
    procedure FailedBuildWithoutChangesNamesTheEnvironment;
    [Test]
    procedure CommandOffersTheFilesAndComparesTheChosen;
    [Test]
    procedure AddedFileIsComparedAgainstNothing;
    [Test]
    procedure CommandWithoutSnapshotSaysSo;
    [Test]
    procedure CommandWithoutProjectIsReported;
    [Test]
    procedure MissingServerIsReportedByTheCommand;
    [Test]
    procedure ErrorFilesAreCollectedOnce;
    [Test]
    procedure SummaryShortensTheList;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Snapshots.Hosting.Service;

const
  cProject = 'C:\P\App.dproj';
  cTwo = '{"known":true,"number":3,"time":"2026-12-10T09:00:00Z","pending":false,"changes":[' +
    '{"kind":"changed","file":"C:\\P\\Core.pas"},{"kind":"changed","file":"C:\\P\\Main.pas"}]}';

  cAdded = '{"known":true,"pending":false,"changes":[{"kind":"added","file":"C:\\P\\New.pas"}]}';

procedure TAtlasSnapshotServiceTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FRequests := TList<string>.Create;
  FAnswers := TDictionary<string, string>.Create;
  FAnswers.Add('changes', cTwo);
  FAnswers.Add('store', '{"stored":2}');
  FAnswers.Add('file', '{"found":true,"text":"alt"}');
  FKeep := 5;
  FServer := True;
  FChoose := '';
  FDiffs := 0;
  FStoredCount := 0;
  FStoredKnown := False;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasSnapshotServiceTests.TearDown;
begin
  FreeAndNil(FMessages);
  FreeAndNil(FRequests);
  FreeAndNil(FAnswers);
  FOffered := nil;
  FStoredChanges := nil;
  FChoose := '';
  FDiffFile := '';
  FDiffOld := '';
  FDiffCurrent := '';
end;

function ModeOf(const AArguments: string): string;
var
  mStart: Integer;
begin
  mStart := Pos('"mode":"', AArguments) + Length('"mode":"');
  Result := Copy(AArguments, mStart, Pos('"', Copy(AArguments, mStart, MaxInt)) - 1);
end;

function TAtlasSnapshotServiceTests.Services: TAtlasSnapshotServices;
begin
  Result := Default(TAtlasSnapshotServices);
  Result.Keep :=
    function: Integer
    begin
      Result := FKeep;
    end;
  Result.Active :=
    function: TAtlasSnapshotTarget
    begin
      Result := Default(TAtlasSnapshotTarget);
      Result.Project := cProject;
      Result.Configuration := 'Debug';
      Result.Platform := 'Win32';
    end;
  Result.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    var
      mAnswer: string;
    begin
      Result := FServer;
      if Result then
      begin
        FRequests.Add(AArguments);
        FAnswers.TryGetValue(ModeOf(AArguments), mAnswer);
        ADone(mAnswer);
      end;
    end;
  Result.Choose :=
    function(const AChanges: TArray<TAtlasSnapshotChange>; const ATime: string): string
    begin
      FOffered := AChanges;
      Result := FChoose;
    end;
  Result.ShowDiff :=
    procedure(const AFileName, AOld, ACurrent: string)
    begin
      FDiffFile := AFileName;
      FDiffOld := AOld;
      FDiffCurrent := ACurrent;
      Inc(FDiffs);
    end;
  FillListeners(Result);
end;

procedure TAtlasSnapshotServiceTests.FillListeners(var AServices: TAtlasSnapshotServices);
begin
  AServices.Stored :=
    procedure(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; AKnown: Boolean;
      const AChanges: TArray<TAtlasSnapshotChange>)
    begin
      Inc(FStoredCount);
      FStoredKnown := AKnown;
      FStoredChanges := AChanges;
    end;
  AServices.CurrentText :=
    function(AFile: string): string
    begin
      Result := 'neu:' + ExtractFileName(AFile);
    end;
  AServices.Message :=
    procedure(AText: string)
    begin
      FMessages.Add(AText);
    end;
  AServices.Defer :=
    procedure(AAction: TProc)
    begin
      AAction();
    end;
end;

function TAtlasSnapshotServiceTests.Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := AKind;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
end;

function TAtlasSnapshotServiceTests.Failure(const AFile: string): TArray<TAtlasCompilerMessage>;
begin
  SetLength(Result, 2);
  Result[0] := Default(TAtlasCompilerMessage);
  Result[0].FileName := AFile;
  Result[0].Severity := TAtlasCompilerSeverity.Error;
  Result[1] := Default(TAtlasCompilerMessage);
  Result[1].FileName := 'C:\P\Other.pas';
  Result[1].Severity := TAtlasCompilerSeverity.Warning;
end;

{ Tests }

procedure TAtlasSnapshotServiceTests.SuccessfulBuildStoresTheState;
var
  mService: TAtlasSnapshotService;
begin
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(nil, Project(TAtlasCompileKind.Make), True);
    Assert.AreEqual(1, Integer(FRequests.Count));
    Assert.AreEqual('store', ModeOf(FRequests[0]));
    Assert.IsTrue(Pos('"keep":5', FRequests[0]) > 0);
    Assert.IsTrue(Pos('"config":"Debug"', FRequests[0]) > 0);
    Assert.AreEqual(0, Integer(FMessages.Count));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.StoreReportsWhatChangedSinceThePreviousState;
var
  mService: TAtlasSnapshotService;
begin
  FAnswers.AddOrSetValue('store', cTwo);
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(nil, Project(TAtlasCompileKind.Make), True);
    Assert.AreEqual(1, FStoredCount);
    Assert.IsTrue(FStoredKnown);
    Assert.AreEqual(2, Integer(Length(FStoredChanges)));
    Assert.AreEqual('C:\P\Core.pas', FStoredChanges[0].FileName);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.UnreachableServerReportsUnknownState;
var
  mService: TAtlasSnapshotService;
begin
  FServer := False;
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(nil, Project(TAtlasCompileKind.Make), True);
    Assert.AreEqual(1, FStoredCount);
    Assert.IsFalse(FStoredKnown);
    Assert.AreEqual(0, Integer(Length(FStoredChanges)));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.BackgroundAndAssistantBuildsAreIgnored;
var
  mService: TAtlasSnapshotService;
  mProject: TAtlasCompileProject;
begin
  mService := TAtlasSnapshotService.Create(Services);
  try
    mProject := Project(TAtlasCompileKind.Make);
    mProject.Background := True;
    mService.CompileFinished(nil, mProject, True);
    mProject := Project(TAtlasCompileKind.Make);
    mProject.RequestedBy := 'mcp';
    mService.CompileFinished(nil, mProject, True);
    mService.CompileFinished(nil, Project(TAtlasCompileKind.Check), True);
    Assert.AreEqual(0, Integer(FRequests.Count));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.TurnedOffStoresAndReportsNothing;
var
  mService: TAtlasSnapshotService;
begin
  FKeep := 0;
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(nil, Project(TAtlasCompileKind.Make), True);
    mService.CompileFinished(Failure('C:\P\Core.pas'), Project(TAtlasCompileKind.Make), False);
    Assert.AreEqual(0, Integer(FRequests.Count));
    Assert.AreEqual(0, Integer(FMessages.Count));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.FailedBuildReportsChangedFilesWithErrorsFirst;
var
  mService: TAtlasSnapshotService;
begin
  mService := TAtlasSnapshotService.Create(Services);
  try
    // Der Fehler steht in Main.pas, auch mit anderer Schreibweise und / im Pfad.
    mService.CompileFinished(Failure('c:/p/MAIN.pas'), Project(TAtlasCompileKind.Build), False);
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.AreEqual('Atlas: Seit dem letzten erfolgreichen Build geändert (2): Main.pas (Fehler), Core.pas; ' +
      'Befehl „Was hat den Build kaputt gemacht?“', FMessages[0]);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.FailedBuildWithoutEarlierSnapshotIsSilent;
var
  mService: TAtlasSnapshotService;
begin
  FAnswers.AddOrSetValue('changes', '{"known":false,"pending":false,"changes":[]}');
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(Failure('C:\P\Core.pas'), Project(TAtlasCompileKind.Make), False);
    Assert.AreEqual(0, Integer(FMessages.Count));
    FAnswers.AddOrSetValue('changes', '{"known":true,"pending":true,"changes":[]}');
    mService.CompileFinished(Failure('C:\P\Core.pas'), Project(TAtlasCompileKind.Make), False);
    Assert.AreEqual(0, Integer(FMessages.Count));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.FailedBuildWithoutChangesNamesTheEnvironment;
var
  mService: TAtlasSnapshotService;
begin
  FAnswers.AddOrSetValue('changes', '{"known":true,"number":3,"pending":false,"changes":[]}');
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(Failure('C:\P\Core.pas'), Project(TAtlasCompileKind.Make), False);
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsTrue(Pos('keine Datei', FMessages[0]) > 0);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.CommandOffersTheFilesAndComparesTheChosen;
var
  mService: TAtlasSnapshotService;
begin
  FChoose := 'C:\P\Main.pas';
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.CompileFinished(Failure('C:\P\Main.pas'), Project(TAtlasCompileKind.Make), False);
    mService.Show;
    Assert.AreEqual(2, Integer(Length(FOffered)));
    Assert.AreEqual('C:\P\Main.pas', FOffered[0].FileName);
    Assert.IsTrue(FOffered[0].HasError);
    Assert.IsFalse(FOffered[1].HasError);
    Assert.AreEqual(1, FDiffs);
    Assert.AreEqual('C:\P\Main.pas', FDiffFile);
    Assert.AreEqual('alt', FDiffOld);
    Assert.AreEqual('neu:Main.pas', FDiffCurrent);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.AddedFileIsComparedAgainstNothing;
var
  mService: TAtlasSnapshotService;
begin
  FAnswers.AddOrSetValue('changes', cAdded);
  FChoose := 'C:\P\New.pas';
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.Show;
    Assert.AreEqual(1, FDiffs);
    Assert.AreEqual('', FDiffOld);
    Assert.AreEqual('neu:New.pas', FDiffCurrent);
    Assert.AreEqual(1, Integer(FRequests.Count), 'nur die Frage nach den Änderungen');
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.CommandWithoutSnapshotSaysSo;
var
  mService: TAtlasSnapshotService;
begin
  FAnswers.AddOrSetValue('changes', '{"known":false,"pending":false,"changes":[]}');
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.Show;
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsTrue(Pos('noch kein erfolgreicher Build', FMessages[0]) > 0);
    Assert.AreEqual(0, FDiffs);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.CommandWithoutProjectIsReported;
var
  mServices: TAtlasSnapshotServices;
  mService: TAtlasSnapshotService;
begin
  mServices := Services;
  mServices.Active :=
    function: TAtlasSnapshotTarget
    begin
      Result := Default(TAtlasSnapshotTarget);
    end;
  mService := TAtlasSnapshotService.Create(mServices);
  try
    mService.Show;
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsTrue(Pos('kein Projekt', FMessages[0]) > 0);
    Assert.AreEqual(0, Integer(FRequests.Count));
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.MissingServerIsReportedByTheCommand;
var
  mService: TAtlasSnapshotService;
begin
  FServer := False;
  mService := TAtlasSnapshotService.Create(Services);
  try
    mService.Show;
    mService.CompileFinished(Failure('C:\P\Core.pas'), Project(TAtlasCompileKind.Make), False);
    Assert.AreEqual(1, Integer(FMessages.Count), 'nur der Befehl meldet es, der Hörer bleibt still');
    Assert.IsTrue(Pos('nicht erreichbar', FMessages[0]) > 0);
  finally
    mService.Free;
  end;
end;

procedure TAtlasSnapshotServiceTests.ErrorFilesAreCollectedOnce;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mFiles: TArray<string>;
begin
  mMessages := Failure('C:\P\Core.pas') + Failure('c:/p/core.pas');
  mMessages[2].Severity := TAtlasCompilerSeverity.Fatal;
  mFiles := TAtlasSnapshotService.ErrorFiles(mMessages);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Core.pas', mFiles[0]);
  mFiles := nil;
  mMessages := nil;
end;

procedure TAtlasSnapshotServiceTests.SummaryShortensTheList;
var
  mChanges: TArray<TAtlasSnapshotChange>;
  mIndex: Integer;
begin
  SetLength(mChanges, 4);
  for mIndex := 0 to 3 do
  begin
    mChanges[mIndex].Kind := TAtlasSnapshotKind.Changed;
    mChanges[mIndex].FileName := 'C:\P\U' + IntToStr(mIndex) + '.pas';
    mChanges[mIndex].HasError := mIndex = 0;
  end;
  Assert.AreEqual('U0.pas (Fehler), U1.pas, … und 2 weitere', TAtlasSnapshotService.Summary(mChanges, 2));
  mChanges := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSnapshotServiceTests);

end.
