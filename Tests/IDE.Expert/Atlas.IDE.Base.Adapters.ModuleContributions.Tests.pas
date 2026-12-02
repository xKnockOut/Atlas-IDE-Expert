unit Atlas.IDE.Base.Adapters.ModuleContributions.Tests;

// Tests zu TAtlasModuleContributionsAdapter (#3093): Der Vertrag fragt bei jedem Aufruf die Registry der Shell,
// Beiträge kommen und gehen mit dem Modul.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModuleContributionsAdapterTests = class
  public
    /// <summary>Befehle und First folgen dem angemeldeten Modul.</summary>
    [Test]
    procedure CommandsFollowTheRegistry;
    /// <summary>Liefert die Shell keine Registry, ist alles leer.</summary>
    [Test]
    procedure WithoutRegistryNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleContributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Adapters.ModuleContributions;

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  TFakeCommands = class(TInterfacedObject, IAtlasCommandSource)
  public
    function Commands: TArray<TAtlasModuleCommand>;
  end;

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'atlas.fake';
end;

procedure TFakeModule.Start;
begin
end;

procedure TFakeModule.Stop;
begin
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := True;
end;

function TFakeCommands.Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := 'fake.run';
  mCommand.Caption := 'Fake';
  SetLength(Result, 1);
  Result[0] := mCommand;
end;

function RegistryOf(const ARegistry: IAtlasModuleRegistry): TFunc<IAtlasModuleRegistry>;
begin
  Result :=
    function: IAtlasModuleRegistry
    begin
      Result := ARegistry;
    end;
end;

procedure TModuleContributionsAdapterTests.CommandsFollowTheRegistry;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mSource: IInterface;
  mContributions: IAtlasModuleContributions;
  mCommand: TAtlasModuleCommand;
  mFirst: IAtlasCommandSource;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(mRegistry));
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)), 'vor der Anmeldung');
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mSource := TFakeCommands.Create as IAtlasCommandSource;
  mScope.Provide(IAtlasCommandSource, mSource);
  Assert.AreEqual(1, Integer(Length(mContributions.Commands)));
  Assert.IsTrue(mContributions.FindCommand('FAKE.RUN', mCommand), 'ohne Groß/klein');
  Assert.AreEqual('Fake', mCommand.Caption);
  Assert.IsTrue(mContributions.Offers('fake.run'));
  Assert.IsTrue(mContributions.First(IAtlasCommandSource, mFirst));
  Assert.IsTrue(mFirst = mSource as IAtlasCommandSource, 'derselbe Beitrag');
  mFirst := nil;
  mScope := nil;
  mRegistry.UnregisterModule('atlas.fake');
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)), 'mit dem Modul weg');
  mSource := nil;
  mContributions := nil;
  mRegistry := nil;
end;

procedure TModuleContributionsAdapterTests.WithoutRegistryNothing;
var
  mContributions: IAtlasModuleContributions;
  mCommand: TAtlasModuleCommand;
begin
  mContributions := TAtlasModuleContributionsAdapter.Create(nil);
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)));
  Assert.IsFalse(mContributions.FindCommand('fake.run', mCommand));
  Assert.AreEqual(0, Integer(Length(mContributions.Keys)));
  Assert.AreEqual('', mContributions.HoverValue('x', nil, ''));
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(nil));
  Assert.AreEqual(0, Integer(Length(mContributions.MenuEntries(TAtlasMenuPlace.AtlasMenu))));
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleContributionsAdapterTests);

end.
