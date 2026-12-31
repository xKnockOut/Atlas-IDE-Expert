unit Atlas.IDE.Base.Adapters.ServerProgram.Tests;

// Jeder Aufruf des Vertrags kommt mit seinen Angaben am passenden Haken an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasServerProgramTests = class
  public
    [Test]
    procedure PassesCallsToHooks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Adapters.ServerProgram;

{ TAtlasServerProgramTests }

procedure TAtlasServerProgramTests.PassesCallsToHooks;
var
  mHooks: TAtlasServerProgramHooks;
  mItem: IAtlasServerProgram;
  mLog: string;
  mOutput: string;
begin
  mHooks.Path :=
    function: string
    begin
      Result := 'AtlasServer.exe';
    end;
  mHooks.Run :=
    function(const AArguments: string; out AOutput: string): string
    begin
      mLog := mLog + AArguments + ';';
      AOutput := 'Ausgabe';
      Result := 'Meldung';
    end;
  mItem := TAtlasIdeServerProgram.Create(mHooks);
  Assert.AreEqual('AtlasServer.exe', mItem.Path);
  Assert.AreEqual('Meldung', mItem.Run('--check', mOutput));
  Assert.AreEqual('Ausgabe', mOutput);
  Assert.AreEqual('--check;', mLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasServerProgramTests);

end.
