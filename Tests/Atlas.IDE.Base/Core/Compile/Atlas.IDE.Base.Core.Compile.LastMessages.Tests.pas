unit Atlas.IDE.Base.Core.Compile.LastMessages.Tests;

// Compilermeldungen des letzten Builds: je Projekt (ohne Groß-/Kleinschreibung), nur Warnungen und Hinweise mit
// Datei und Compilercode gehen in die Basislinie.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasLastBuildMessagesTests = class
  private
    function Msg(ASeverity: TAtlasCompilerSeverity; const AFileName, ACode: string): TAtlasCompilerMessage;
  public
    [Test]
    procedure UnknownProjectHasNothing;
    [Test]
    procedure KeepsOnlyBaselinableMessages;
    [Test]
    procedure ProjectNameIgnoresCase;
    [Test]
    procedure LaterBuildReplacesEarlier;
    [Test]
    procedure ModulesFindItUntilRevoked;
  end;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildMessages,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Compile.LastMessages;

{ TAtlasLastBuildMessagesTests }

function TAtlasLastBuildMessagesTests.Msg(ASeverity: TAtlasCompilerSeverity; const AFileName,
  ACode: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.FileName := AFileName;
  Result.Line := 1;
  Result.Code := ACode;
  Result.Text := 'Text';
end;

procedure TAtlasLastBuildMessagesTests.UnknownProjectHasNothing;
var
  mStore: TAtlasIdeLastBuildMessages;
begin
  mStore := TAtlasIdeLastBuildMessages.Create;
  try
    Assert.AreEqual(0, Integer(Length(mStore.Baselinable('C:\P\Demo.dproj'))));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasLastBuildMessagesTests.KeepsOnlyBaselinableMessages;
var
  mStore: TAtlasIdeLastBuildMessages;
  mResult: TArray<TAtlasCompilerMessage>;
begin
  mStore := TAtlasIdeLastBuildMessages.Create;
  try
    mStore.Remember('C:\P\Demo.dproj', [Msg(TAtlasCompilerSeverity.Warning, 'C:\P\A.pas', 'W1000'),
      Msg(TAtlasCompilerSeverity.Hint, 'C:\P\B.pas', 'H2443'), Msg(TAtlasCompilerSeverity.Error, 'C:\P\C.pas', 'E2003'),
      Msg(TAtlasCompilerSeverity.Warning, '', 'W1000'), Msg(TAtlasCompilerSeverity.Hint, 'C:\P\D.pas', '')]);
    mResult := mStore.Baselinable('C:\P\Demo.dproj');
    Assert.AreEqual(2, Integer(Length(mResult)));
    Assert.AreEqual('W1000', mResult[0].Code);
    Assert.AreEqual('H2443', mResult[1].Code);
  finally
    mStore.Free;
  end;
end;

procedure TAtlasLastBuildMessagesTests.ProjectNameIgnoresCase;
var
  mStore: TAtlasIdeLastBuildMessages;
begin
  mStore := TAtlasIdeLastBuildMessages.Create;
  try
    mStore.Remember('C:\P\Demo.dproj', [Msg(TAtlasCompilerSeverity.Warning, 'C:\P\A.pas', 'W1000')]);
    Assert.AreEqual(1, Integer(Length(mStore.Baselinable('c:\p\DEMO.DPROJ'))));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasLastBuildMessagesTests.LaterBuildReplacesEarlier;
var
  mStore: TAtlasIdeLastBuildMessages;
begin
  mStore := TAtlasIdeLastBuildMessages.Create;
  try
    mStore.Remember('C:\P\Demo.dproj', [Msg(TAtlasCompilerSeverity.Warning, 'C:\P\A.pas', 'W1000')]);
    mStore.Remember('C:\P\Demo.dproj', nil);
    Assert.AreEqual(0, Integer(Length(mStore.Baselinable('C:\P\Demo.dproj'))));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasLastBuildMessagesTests.ModulesFindItUntilRevoked;
var
  mRegistry: IAtlasModuleRegistry;
  mRegistration: IAtlasRegistration;
  mStore: TAtlasIdeLastBuildMessages;
  mFound: IAtlasLastBuildMessages;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mStore := TAtlasIdeLastBuildMessages.Create;
  mRegistration := mStore.ProvideIn(mRegistry);
  mStore.Remember('C:\P\Demo.dproj', [Msg(TAtlasCompilerSeverity.Warning, 'C:\P\A.pas', 'W1000')]);
  Assert.IsTrue(TAtlasModuleContributions.First(mRegistry, IAtlasLastBuildMessages, mFound), 'bereitgestellt');
  Assert.AreEqual(1, Integer(Length(mFound.Baselinable('C:\P\Demo.dproj'))));
  mFound := nil;
  mRegistration.Revoke;
  Assert.IsFalse(TAtlasModuleContributions.First(mRegistry, IAtlasLastBuildMessages, mFound), 'nach dem Widerruf');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLastBuildMessagesTests);

end.
