unit Atlas.IDE.Base.Core.Modules.BaseServices.Tests;

// Verträge von Base für die Shell der Module: aus der Registry, sonst eine Ausnahme mit dem Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasBaseServicesTests = class
  public
    /// <summary>Angemeldet liefert der Zugriff genau dieses Objekt.</summary>
    [Test]
    procedure FindsProvidedContract;
    [Test]
    procedure MissingContractRaisesWithName;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  /// <summary>Programm mit festem Pfad.</summary>
  TFakeProgram = class(TInterfacedObject, IAtlasServerProgram)
  public
    function Path: string;
    function Run(const AArguments: string; out AOutput: string): string;
  end;

function TFakeProgram.Path: string;
begin
  Result := 'Test.exe';
end;

function TFakeProgram.Run(const AArguments: string; out AOutput: string): string;
begin
  AOutput := '';
  Result := '';
end;

{ TAtlasBaseServicesTests }

procedure TAtlasBaseServicesTests.FindsProvidedContract;
var
  mProgram: IAtlasServerProgram;
  mRegistration: IAtlasRegistration;
begin
  mProgram := TFakeProgram.Create;
  mRegistration := AtlasModuleRegistry.Provide(IAtlasServerProgram, mProgram);
  try
    Assert.AreEqual('Test.exe', TAtlasBaseServices.ServerProgram.Path);
  finally
    mRegistration.Revoke;
  end;
end;

procedure TAtlasBaseServicesTests.MissingContractRaisesWithName;
begin
  try
    TAtlasBaseServices.SettingsPages;
    Assert.Fail('ohne Anmeldung keine Ausnahme');
  except
    on E: EAtlasBaseContract do
    begin
      Assert.Contains(E.Message, 'IAtlasSettingsPages');
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaseServicesTests);

end.
