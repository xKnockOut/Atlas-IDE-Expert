unit Atlas.IDE.Build.DeprecatedUsages.Providers.BuildMemory.Tests;

// Fenster „Veraltete Aufrufe“ (#568), Gedächtnis der Builds: nur Meldungen zu veralteten Symbolen, je Projekt der
// letzte Build, Hintergrundprüfungen zählen nicht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDeprecatedBuildMemoryTests = class
  private
    FMemory: IAtlasDeprecatedBuildMemory;
    /// <summary>Merkt einen Build von AProjectFile mit je einer Meldung zu ACodes.</summary>
    procedure Build(const AProjectFile: string; const ACodes: TArray<string>; ABackground: Boolean);
    /// <summary>Zahl der gemerkten Meldungen von AProjectFile.</summary>
    function CountOf(const AProjectFile: string): Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeepsOnlyDeprecatedMessages;
    [Test]
    procedure NewBuildReplacesTheOldOne;
    [Test]
    procedure ProjectsAreKeptApart;
    [Test]
    procedure BackgroundCheckChangesNothing;
  end;

implementation

uses
  Atlas.IDE.Build.DeprecatedUsages.Providers.BuildMemory,
  Atlas.IDE.Build.DeprecatedUsages.Providers.View;

const
  cApp = 'C:\P\App.dproj';
  cTool = 'C:\P\Tool.dproj';

{ TAtlasDeprecatedBuildMemoryTests }

procedure TAtlasDeprecatedBuildMemoryTests.SetUp;
var
  mLogic: IAtlasDeprecatedLogic;
begin
  mLogic := TAtlasDeprecatedUsagesReader.Create;
  FMemory := TAtlasDeprecatedBuildMemory.Create(mLogic);
end;

procedure TAtlasDeprecatedBuildMemoryTests.TearDown;
begin
  FMemory := nil;
end;

procedure TAtlasDeprecatedBuildMemoryTests.Build(const AProjectFile: string; const ACodes: TArray<string>;
  ABackground: Boolean);
var
  mProject: TAtlasCompileProject;
  mMessages: TArray<TAtlasCompilerMessage>;
  mIndex: Integer;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := AProjectFile;
  mProject.Background := ABackground;
  mMessages := nil;
  SetLength(mMessages, Length(ACodes));
  for mIndex := 0 to High(ACodes) do
  begin
    mMessages[mIndex].Code := ACodes[mIndex];
  end;
  FMemory.Remember(mMessages, mProject);
end;

function TAtlasDeprecatedBuildMemoryTests.CountOf(const AProjectFile: string): Integer;
begin
  Result := Length(FMemory.MessagesOf(AProjectFile));
end;

procedure TAtlasDeprecatedBuildMemoryTests.KeepsOnlyDeprecatedMessages;
var
  mMessages: TArray<TAtlasCompilerMessage>;
begin
  Build(cApp, TArray<string>.Create('H2443', 'W1000', 'E2003', 'W1006'), False);
  mMessages := FMemory.MessagesOf(cApp);
  Assert.AreEqual(2, Integer(Length(mMessages)));
  Assert.AreEqual('W1000', mMessages[0].Code);
  Assert.AreEqual('W1006', mMessages[1].Code);
end;

procedure TAtlasDeprecatedBuildMemoryTests.NewBuildReplacesTheOldOne;
begin
  Build(cApp, TArray<string>.Create('W1000', 'W1001'), False);
  Build(cApp, TArray<string>.Create('W1000'), False);
  Assert.AreEqual(1, CountOf(cApp));
  Build(cApp, nil, False);
  Assert.AreEqual(0, CountOf(cApp));
end;

procedure TAtlasDeprecatedBuildMemoryTests.ProjectsAreKeptApart;
begin
  Build(cApp, TArray<string>.Create('W1000'), False);
  Assert.AreEqual(0, CountOf(cTool));
  Build(cTool, TArray<string>.Create('W1000', 'W1001'), False);
  Assert.AreEqual(1, CountOf(cApp));
  Assert.AreEqual(2, CountOf(cTool));
end;

procedure TAtlasDeprecatedBuildMemoryTests.BackgroundCheckChangesNothing;
begin
  Build(cApp, TArray<string>.Create('W1000'), False);
  Build(cApp, nil, True);
  Assert.AreEqual(1, CountOf(cApp));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeprecatedBuildMemoryTests);

end.
