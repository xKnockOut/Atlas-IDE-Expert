unit Atlas.IDE.Base.Adapters.ProjectSettings.Tests;

// Jeder Aufruf des Vertrags kommt mit seinen Angaben am passenden Haken an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasProjectSettingsTests = class
  public
    [Test]
    procedure PassesCallsToHooks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ProjectSettings,
  Atlas.IDE.Base.Adapters.ProjectSettings;

{ TAtlasProjectSettingsTests }

procedure TAtlasProjectSettingsTests.PassesCallsToHooks;
var
  mHooks: TAtlasProjectSettingsHooks;
  mItem: IAtlasProjectSettings;
  mLog: string;
begin
  mHooks.FileName :=
    function: string
    begin
      Result := 'atlas.json';
    end;
  mHooks.Text :=
    function: string
    begin
      Result := '{}';
    end;
  mHooks.WriteValue :=
    function(const APath, AJson: string): Boolean
    begin
      mLog := mLog + Format('%s=%s;', [APath, AJson]);
      Result := APath <> '';
    end;
  mHooks.Edit :=
    procedure
    begin
      mLog := mLog + 'Projekt;';
    end;
  mHooks.EditGlobal :=
    procedure
    begin
      mLog := mLog + 'global;';
    end;
  mHooks.ShowRule :=
    procedure(const ARuleId: string)
    begin
      mLog := mLog + ARuleId + ';';
    end;
  mItem := TAtlasIdeProjectSettings.Create(mHooks);
  Assert.AreEqual('atlas.json', mItem.FileName);
  Assert.AreEqual('{}', mItem.Text);
  Assert.IsTrue(mItem.WriteValue('rules', '1'));
  Assert.IsFalse(mItem.WriteValue('', '2'));
  mItem.Edit;
  mItem.EditGlobal;
  mItem.ShowRule('dead-code');
  Assert.AreEqual('rules=1;=2;Projekt;global;dead-code;', mLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectSettingsTests);

end.
