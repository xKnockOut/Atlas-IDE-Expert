unit Lsp.Adapters.ConditionalOverview.Tests;

// Befehl atlas.server.conditionalSymbols (#572): Argumente, Antwort, Fehler und die Symbole von außen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspConditionalOverviewTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithTheReportOfTheNamedProject;
    [Test]
    procedure AllAndSymbolSelectSymbols;
    [Test]
    procedure WithoutArgumentsTheActiveProjectIsTaken;
    [Test]
    procedure ProgramFileMeansItsProject;
    [Test]
    procedure ExternalSymbolsComeFromTheCaller;
    [Test]
    procedure WithoutProjectTheCommandFails;
    [Test]
    procedure UnreadableProjectFails;
    [Test]
    procedure CommandIsNamed;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Tests.ConditionalProject,
  Lsp.Adapters.ConditionalOverview;

function Sources(const ADefault: string = ''): TLspConditionalSources;
begin
  Result := Default(TLspConditionalSources);
  Result.DefaultProject := ADefault;
  Result.External :=
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
    end;
  Result.FileExists := TConditionalProject.Exists();
  Result.ReadText := TConditionalProject.Reader();
end;

/// <summary>Antwort auf die Argumente AArguments (JSON-Array; '' = keine).</summary>
function Ask(const AArguments: string; const ASources: TLspConditionalSources): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := nil;
  if AArguments <> '' then
  begin
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  end;
  try
    Result := TLspConditionalOverview.Run(mArguments, ASources);
  finally
    mArguments.Free;
  end;
end;

function Names(const AAnswer: TJSONObject): string;
var
  mSymbols: TJSONArray;
  mIndex: Integer;
begin
  Result := ' ';
  mSymbols := AAnswer.GetValue<TJSONArray>('symbols');
  for mIndex := 0 to mSymbols.Count - 1 do
  begin
    Result := Result + (mSymbols.Items[mIndex] as TJSONObject).GetValue<string>('name') + ' ';
  end;
end;

{ TLspConditionalOverviewTests }

procedure TLspConditionalOverviewTests.Setup;
begin
  TProjectConditionals.Forget;
end;

procedure TLspConditionalOverviewTests.TearDown;
begin
  TProjectConditionals.Forget;
end;

procedure TLspConditionalOverviewTests.AnswersWithTheReportOfTheNamedProject;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj"}]', Sources);
  try
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('format'));
    Assert.AreEqual(cProjectFile, mAnswer.GetValue<string>('project'));
    Assert.AreEqual(4, mAnswer.GetValue<Integer>('issueCount'));
    Assert.AreEqual(' APP DEBGU FLAG_B NIE_GEFRAGT ', Names(mAnswer));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspConditionalOverviewTests.AllAndSymbolSelectSymbols;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj","all":true}]', Sources);
  try
    Assert.IsTrue(Pos(' MSWINDOWS ', Names(mAnswer)) > 0);
    Assert.IsTrue(Pos(' DEBUG ', Names(mAnswer)) > 0);
  finally
    mAnswer.Free;
  end;
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj","symbol":"produktion"}]', Sources);
  try
    Assert.AreEqual(' PRODUKTION ', Names(mAnswer));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspConditionalOverviewTests.WithoutArgumentsTheActiveProjectIsTaken;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('', Sources(cProjectFile));
  try
    Assert.AreEqual(cProjectFile, mAnswer.GetValue<string>('project'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspConditionalOverviewTests.ProgramFileMeansItsProject;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dpr"}]', Sources);
  try
    Assert.AreEqual(cProjectFile, mAnswer.GetValue<string>('project'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspConditionalOverviewTests.ExternalSymbolsComeFromTheCaller;
var
  mSources: TLspConditionalSources;
  mAnswer: TJSONObject;
  mAsked: string;
begin
  mSources := Sources;
  mAsked := '';
  mSources.External :=
    function(const AProject: string): TArray<string>
    begin
      mAsked := AProject;
      Result := ['CI_BUILD'];
    end;
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj","symbol":"ci_build"}]', mSources);
  try
    Assert.AreEqual(cProjectFile, mAsked, 'die Einstellungen gehören zum Projekt');
    Assert.AreEqual(' CI_BUILD ', Names(mAnswer));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspConditionalOverviewTests.WithoutProjectTheCommandFails;
begin
  Assert.WillRaise(
    procedure
    begin
      Ask('', Sources).Free;
    end, EJsonRpcError);
end;

procedure TLspConditionalOverviewTests.UnreadableProjectFails;
begin
  Assert.WillRaise(
    procedure
    begin
      Ask('[{"project":"C:\\P\\Fehlt.dproj"}]', Sources).Free;
    end, EJsonRpcError);
end;

procedure TLspConditionalOverviewTests.CommandIsNamed;
begin
  Assert.AreEqual('atlas.server.conditionalSymbols', TLspConditionalOverview.cCommand);
end;

end.
