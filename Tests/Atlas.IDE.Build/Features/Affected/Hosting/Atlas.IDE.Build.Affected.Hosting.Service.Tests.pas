unit Atlas.IDE.Build.Affected.Hosting.Service.Tests;

// „Betroffene bauen“ (#565) gegen gefälschte Dienste der IDE und einen gefälschten Server: Auswahl, Reihenfolge,
// „nichts zu tun“, Fehlerfälle.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Affected.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasAffectedServiceTests = class
  private
    FMessages: TList<string>;
    FRequests: TList<string>;
    FAnswer: string;
    FGroup: string;
    FServer: Boolean;
    FChoose: TArray<string>;
    FOffered: TArray<TAtlasAffectedProject>;
    FBuilt: TArray<string>;
    FBuildStarts: Boolean;
    function Services: TAtlasAffectedServices;
    procedure Run;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffersTheProjectsInServerOrderAndBuildsTheChosen;
    [Test]
    procedure NothingAffectedReportsNothingToDo;
    [Test]
    procedure NothingAffectedWithPendingProjectsSaysNotReady;
    [Test]
    procedure CancelledChoiceBuildsNothing;
    [Test]
    procedure NoGroupIsReported;
    [Test]
    procedure MissingServerIsReported;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure BuildThatDoesNotStartIsReported;
    [Test]
    procedure RequestCarriesGroupCompilerAndTargets;
    [Test]
    procedure ReasonsReadAsText;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Affected.Providers.View,
  Atlas.IDE.Build.Affected.Hosting.Service;

const
  cTwo = '{"group":"G","total":3,"pending":[],"affected":[' +
    '{"file":"C:\\G\\Core.dproj","include":"Core.dproj","name":"Core","reason":"units","detail":"Core.Utils"},' +
    '{"file":"C:\\G\\App.dproj","include":"App.dproj","name":"App","reason":"dependsOn","detail":"Core"}]}';

procedure TAtlasAffectedServiceTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FRequests := TList<string>.Create;
  FAnswer := cTwo;
  FGroup := 'C:\G\G.groupproj';
  FServer := True;
  FChoose := ['C:\G\Core.dproj', 'C:\G\App.dproj'];
  FBuildStarts := True;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasAffectedServiceTests.TearDown;
begin
  FreeAndNil(FMessages);
  FreeAndNil(FRequests);
  FChoose := nil;
  FOffered := nil;
  FBuilt := nil;
  FAnswer := '';
  FGroup := '';
end;

function TAtlasAffectedServiceTests.Services: TAtlasAffectedServices;
begin
  Result := Default(TAtlasAffectedServices);
  Result.Logic := TAtlasAffectedReader.Create;
  Result.GroupFile :=
    function: string
    begin
      Result := FGroup;
    end;
  Result.Compiler :=
    function: string
    begin
      Result := '37.0';
    end;
  Result.Targets :=
    function: string
    begin
      Result := '[{"file":"C:\\G\\Core.dproj","config":"Release","platform":"Win64"}]';
    end;
  Result.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      if Result then
      begin
        FRequests.Add(AArguments);
        ADone(FAnswer);
      end;
    end;
  Result.Choose :=
    function(const AProjects: TArray<TAtlasAffectedProject>): TArray<string>
    begin
      FOffered := AProjects;
      Result := FChoose;
    end;
  Result.Build :=
    function(AFiles: TArray<string>): Boolean
    begin
      FBuilt := AFiles;
      Result := FBuildStarts;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages.Add(AText);
    end;
  Result.Defer :=
    procedure(AAction: TProc)
    begin
      AAction();
    end;
end;

procedure TAtlasAffectedServiceTests.Run;
var
  mService: TAtlasAffectedService;
begin
  mService := TAtlasAffectedService.Create(Services);
  try
    mService.Run;
  finally
    mService.Free;
  end;
end;

procedure TAtlasAffectedServiceTests.OffersTheProjectsInServerOrderAndBuildsTheChosen;
begin
  Run;
  Assert.AreEqual(2, Integer(Length(FOffered)));
  Assert.AreEqual('Core', FOffered[0].Name);
  Assert.AreEqual('App', FOffered[1].Name);
  Assert.IsTrue(FOffered[1].Reason = TAtlasAffectedReason.DependsOn);
  Assert.AreEqual('C:\G\Core.dproj', FBuilt[0]);
  Assert.AreEqual('C:\G\App.dproj', FBuilt[1]);
  Assert.IsTrue(FMessages[0].Contains('2 von 3'));
  Assert.IsTrue(FMessages[0].Contains('Core, App'));
end;

procedure TAtlasAffectedServiceTests.NothingAffectedReportsNothingToDo;
begin
  FAnswer := '{"group":"G","total":3,"pending":[],"affected":[]}';
  Run;
  Assert.AreEqual(0, Integer(Length(FOffered)));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(FMessages[0].Contains('Nichts zu tun'));
end;

procedure TAtlasAffectedServiceTests.NothingAffectedWithPendingProjectsSaysNotReady;
begin
  FAnswer := '{"group":"G","total":3,"pending":["Core"],"affected":[]}';
  Run;
  Assert.IsTrue(FMessages[0].Contains('noch nicht fertig'));
  Assert.IsTrue(FMessages[0].Contains('Core'));
end;

procedure TAtlasAffectedServiceTests.CancelledChoiceBuildsNothing;
begin
  FChoose := nil;
  Run;
  Assert.AreEqual(0, Integer(Length(FBuilt)));
  Assert.AreEqual(0, Integer(FMessages.Count));
end;

procedure TAtlasAffectedServiceTests.NoGroupIsReported;
begin
  FGroup := '';
  Run;
  Assert.AreEqual(0, Integer(FRequests.Count));
  Assert.IsTrue(FMessages[0].Contains('keine Projektgruppe'));
end;

procedure TAtlasAffectedServiceTests.MissingServerIsReported;
begin
  FServer := False;
  Run;
  Assert.IsTrue(FMessages[0].Contains('nicht erreichbar'));
end;

procedure TAtlasAffectedServiceTests.UnreadableAnswerIsReported;
begin
  FAnswer := 'kein json';
  Run;
  Assert.IsTrue(FMessages[0].Contains('nicht lesbar'));
  Assert.AreEqual(0, Integer(Length(FOffered)));
end;

procedure TAtlasAffectedServiceTests.BuildThatDoesNotStartIsReported;
begin
  FBuildStarts := False;
  Run;
  Assert.IsTrue(FMessages[0].Contains('startete nicht'));
end;

procedure TAtlasAffectedServiceTests.RequestCarriesGroupCompilerAndTargets;
begin
  Run;
  Assert.IsTrue(FRequests[0].Contains('"groupFile":"C:\\G\\G.groupproj"'));
  Assert.IsTrue(FRequests[0].Contains('"compiler":"37.0"'));
  Assert.IsTrue(FRequests[0].Contains('"config":"Release"'));
end;

procedure TAtlasAffectedServiceTests.ReasonsReadAsText;
var
  mProject: TAtlasAffectedProject;
begin
  mProject := Default(TAtlasAffectedProject);
  mProject.Reason := TAtlasAffectedReason.UnitsChanged;
  mProject.Detail := 'Core.Utils';
  Assert.AreEqual('Core.Utils geändert', TAtlasAffectedService.ReasonText(mProject));
  mProject.Reason := TAtlasAffectedReason.DependsOn;
  mProject.Detail := 'Core';
  Assert.AreEqual('hängt von Core ab', TAtlasAffectedService.ReasonText(mProject));
  mProject.Reason := TAtlasAffectedReason.NeverBuilt;
  Assert.AreEqual('noch nie gebaut', TAtlasAffectedService.ReasonText(mProject));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAffectedServiceTests);

end.
