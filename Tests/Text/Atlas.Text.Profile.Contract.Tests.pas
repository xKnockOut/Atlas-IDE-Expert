unit Atlas.Text.Profile.Contract.Tests;

// Tests der Werttypen des Profils (#2057, #3093): Schlüssel eines Rahmens.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProfileContractTests = class
  public
    [Test]
    procedure KeyJoinsRoutineFileAndLine;
    [Test]
    procedure KeyIgnoresUnitAndLibrary;
  end;

implementation

uses
  Atlas.Text.Profile.Contract;

function Frame(const ARoutine, AUnitName, AFileName: string; ALine: Integer; AIsLibrary: Boolean):
  TAtlasProfileFrame;
begin
  Result := Default(TAtlasProfileFrame);
  Result.Routine := ARoutine;
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.IsLibrary := AIsLibrary;
end;

procedure TAtlasProfileContractTests.KeyJoinsRoutineFileAndLine;
begin
  Assert.AreEqual('Unit1.Laden'#1'C:\P\Unit1.pas'#1'12', Frame('Unit1.Laden', 'Unit1', 'C:\P\Unit1.pas', 12,
    False).Key);
  Assert.AreNotEqual(Frame('A', '', 'a.pas', 1, False).Key, Frame('A', '', 'a.pas', 2, False).Key);
end;

procedure TAtlasProfileContractTests.KeyIgnoresUnitAndLibrary;
begin
  Assert.AreEqual(Frame('A', 'U1', 'a.pas', 3, False).Key, Frame('A', 'U2', 'a.pas', 3, True).Key);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProfileContractTests);

end.
