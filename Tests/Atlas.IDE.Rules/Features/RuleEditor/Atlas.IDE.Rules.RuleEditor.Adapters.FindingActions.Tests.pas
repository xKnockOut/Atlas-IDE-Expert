unit Atlas.IDE.Rules.RuleEditor.Adapters.FindingActions.Tests;

// Tests der Regel-Aktionen am Befund (#909, #1755): einstellen, für eine Zeile unterdrücken, abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasIdeRuleActionsTests = class
  public
    [Test]
    procedure ConfigureShowsTheRule;
    [Test]
    procedure SuppressJumpsAndAppliesTheCodeAction;
    [Test]
    procedure SuppressInTheActiveEditorDoesNotJump;
    [Test]
    procedure SuppressWithoutFixesDoesNothing;
    [Test]
    procedure DisableWritesTheProject;
    [Test]
    procedure DisableWithoutProjectWritesTheGlobalFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Adapters.FindingActions,
  Atlas.IDE.Rules.RuleEditor.Providers.Table;

type
  /// <summary>Hält fest, was die Aktionen von Base wollen, eine Zeile je Aufruf.</summary>
  TFakeBase = class(TInterfacedObject, IAtlasProblemFixes)
  public
    Calls: string;
    ProjectFile: string;
    procedure ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
    function Services(AWithFixes: Boolean): TAtlasRuleActionServices;
  end;

{ TFakeBase }

procedure TFakeBase.ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
begin
  Calls := Calls + Format('fix %s %d,%d-%d,%d;', [ATag, AProblem.StartLine, AProblem.StartCharacter,
    AProblem.EndLine, AProblem.EndCharacter]);
end;

function TFakeBase.Services(AWithFixes: Boolean): TAtlasRuleActionServices;
begin
  Result := Default(TAtlasRuleActionServices);
  Result.ProjectFile :=
    function: string
    begin
      Result := ProjectFile;
    end;
  Result.ProjectRules :=
    function: string
    begin
      Result := '{"no-with": {"severity": "error", "max": 1}}';
    end;
  Result.WriteProject :=
    function(const APath, AJson: string): Boolean
    begin
      Calls := Calls + 'project ' + APath + '=' + AJson + ';';
      Result := True;
    end;
  Result.GlobalFile :=
    function: string
    begin
      Result := 'settings.json';
    end;
  Result.GlobalRules :=
    function: string
    begin
      Result := '';
    end;
  Result.WriteGlobal :=
    function(const APath, AJson: string): Boolean
    begin
      Calls := Calls + 'global ' + APath + '=' + AJson + ';';
      Result := True;
    end;
  Result.ShowRule :=
    procedure(ARule: string)
    begin
      Calls := Calls + 'show ' + ARule + ';';
    end;
  Result.ProblemFixes :=
    function: IAtlasProblemFixes
    begin
      Result := nil;
      if AWithFixes then
      begin
        Result := Self;
      end;
    end;
  Result.JumpTo :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      Calls := Calls + Format('jump %s %d,%d;', [AFileName, ALine, ACharacter]);
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      Calls := Calls + 'message;';
    end;
end;

/// <summary>Aktion AAct gegen ABase ausführen und die Aufrufe zurückgeben.</summary>
function CallsOf(const AProjectFile: string; AWithFixes: Boolean; const AAct: TProc<IAtlasRuleActions>): string;
var
  mBase: TFakeBase;
  mKeep: IAtlasProblemFixes;
  mTable: IAtlasRuleTable;
  mActions: IAtlasRuleActions;
begin
  mBase := TFakeBase.Create;
  mKeep := mBase;
  mBase.ProjectFile := AProjectFile;
  mTable := TAtlasRuleTableProvider.Create;
  mActions := TAtlasIdeRuleActions.Create(mTable, mBase.Services(AWithFixes));
  AAct(mActions);
  Result := mBase.Calls;
  mActions := nil;
  mKeep := nil;
end;

/// <summary>Befund in AFileName, Zeile 4, Zeichen 2 bis 9.</summary>
function PlaceIn(const AFileName: string): TAtlasRuleFindingPlace;
begin
  Result := Default(TAtlasRuleFindingPlace);
  Result.FileName := AFileName;
  Result.StartLine := 4;
  Result.StartCharacter := 2;
  Result.EndLine := 4;
  Result.EndCharacter := 9;
end;

/// <summary>Aufrufe von „Für diese Zeile unterdrücken“ in AFileName.</summary>
function SuppressCalls(const AFileName: string; AWithFixes: Boolean): string;
begin
  Result := CallsOf('atlas.json', AWithFixes,
    procedure(AActions: IAtlasRuleActions)
    begin
      AActions.Suppress(PlaceIn(AFileName));
    end);
end;

/// <summary>Aufrufe von „Regel abschalten“ mit der Projektdatei AProjectFile.</summary>
function DisableCalls(const AProjectFile: string): string;
begin
  Result := CallsOf(AProjectFile, True,
    procedure(AActions: IAtlasRuleActions)
    begin
      AActions.Disable('no-with');
    end);
end;

{ TAtlasIdeRuleActionsTests }

procedure TAtlasIdeRuleActionsTests.ConfigureShowsTheRule;
begin
  Assert.AreEqual('show no-with;', CallsOf('atlas.json', True,
    procedure(AActions: IAtlasRuleActions)
    begin
      AActions.Configure('no-with');
    end));
end;

procedure TAtlasIdeRuleActionsTests.SuppressJumpsAndAppliesTheCodeAction;
begin
  Assert.AreEqual('jump A.pas 4,2;fix rule.suppressLine 4,2-4,9;', SuppressCalls('A.pas', True));
end;

procedure TAtlasIdeRuleActionsTests.SuppressInTheActiveEditorDoesNotJump;
begin
  Assert.AreEqual('fix rule.suppressLine 4,2-4,9;', SuppressCalls('', True));
end;

procedure TAtlasIdeRuleActionsTests.SuppressWithoutFixesDoesNothing;
begin
  Assert.AreEqual('', SuppressCalls('A.pas', False));
end;

procedure TAtlasIdeRuleActionsTests.DisableWritesTheProject;
begin
  // Die Regel hat Optionen: nur "severity" ändert sich.
  Assert.AreEqual('project rules.no-with.severity="off";message;', DisableCalls('atlas.json'));
end;

procedure TAtlasIdeRuleActionsTests.DisableWithoutProjectWritesTheGlobalFile;
begin
  Assert.AreEqual('global rules.no-with="off";message;', DisableCalls(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeRuleActionsTests);

end.
