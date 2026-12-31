unit Atlas.IDE.Rules.CustomRule.Providers.Command.Tests;

// Tests des Assistenten „Eigene Prüfregel“ (#1821) über die Dienste der Shell: ohne Projekt nur die Meldung, sonst
// neue Schicht schreiben, melden und den Regel-Editor bei forbidden-uses öffnen; scheitert das Schreiben, nur die
// Meldung.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Rules.CustomRule.Contract,
  Atlas.IDE.Rules.CustomRule.Providers.Command;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasCustomRuleCommandTests = class
  private
    FCommand: IAtlasCustomRuleCommand;
    FSettingsFile: string;
    FWriteResult: Boolean;
    FWrittenPath: string;
    FWrittenJson: string;
    FShownRule: string;
    FMessages: TArray<string>;
    function Services: TAtlasCustomRuleServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoProjectOnlyTellsSo;
    [Test]
    procedure AddsLayerAndShowsRule;
    [Test]
    procedure FailedWriteOnlyTellsSo;
    [Test]
    procedure NamespaceOfAUnitIsAPattern;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasCustomRuleCommandTests }

procedure TAtlasCustomRuleCommandTests.Setup;
begin
  FCommand := TAtlasCustomRuleCommand.Create;
  FSettingsFile := 'C:\Projekt\atlas.json';
  FWriteResult := True;
  FWrittenPath := '';
  FWrittenJson := '';
  FShownRule := '';
  FMessages := nil;
end;

procedure TAtlasCustomRuleCommandTests.TearDown;
begin
  FCommand := nil;
  FSettingsFile := '';
  FWrittenPath := '';
  FWrittenJson := '';
  FShownRule := '';
  FMessages := nil;
end;

function TAtlasCustomRuleCommandTests.Services: TAtlasCustomRuleServices;
begin
  Result := Default(TAtlasCustomRuleServices);
  Result.SettingsFile :=
    function: string
    begin
      Result := FSettingsFile;
    end;
  Result.ProjectRules :=
    function: string
    begin
      Result := '';
    end;
  Result.ActiveUnit :=
    function: string
    begin
      Result := 'Kunden.Logik.Engine';
    end;
  Result.Write :=
    function(const APath, AJson: string): Boolean
    begin
      FWrittenPath := APath;
      FWrittenJson := AJson;
      Result := FWriteResult;
    end;
  Result.ShowRule :=
    procedure(ARule: string)
    begin
      FShownRule := ARule;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
end;

procedure TAtlasCustomRuleCommandTests.NoProjectOnlyTellsSo;
begin
  FSettingsFile := '';
  FCommand.Run(Services);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.AreEqual('', FWrittenPath);
  Assert.AreEqual('', FShownRule);
end;

procedure TAtlasCustomRuleCommandTests.AddsLayerAndShowsRule;
begin
  FCommand.Run(Services);
  Assert.AreEqual('rules.forbidden-uses', FWrittenPath);
  Assert.AreEqual('{"layers":[{"from":"Kunden.Logik.*","deny":[],"allow":[]}]}', FWrittenJson);
  Assert.AreEqual('forbidden-uses', FShownRule);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.IsTrue(FMessages[0].Contains('Kunden.Logik.*'));
  Assert.IsTrue(FMessages[0].Contains('atlas.json'));
end;

procedure TAtlasCustomRuleCommandTests.FailedWriteOnlyTellsSo;
begin
  FWriteResult := False;
  FCommand.Run(Services);
  Assert.AreEqual('rules.forbidden-uses', FWrittenPath);
  Assert.AreEqual('', FShownRule);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.IsTrue(FMessages[0].Contains('atlas.json'));
end;

procedure TAtlasCustomRuleCommandTests.NamespaceOfAUnitIsAPattern;
begin
  Assert.AreEqual('Kunden.Logik.*', FCommand.NamespaceOf('Kunden.Logik.Engine'));
  Assert.AreEqual('*', FCommand.NamespaceOf(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCustomRuleCommandTests);

end.
