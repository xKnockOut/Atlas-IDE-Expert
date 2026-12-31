unit Rules.Internals.Builtin.UndefinedConditional.Tests;

// Regel undefined-conditional (#572): Abfragen bedingter Symbole, die nirgends gesetzt werden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUndefinedConditionalTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TypoGetsSuggestionAndFix;
    [Test]
    procedure CompilerSymbolsAreKnown;
    [Test]
    procedure ProjectOptionsOfAnyConfigurationAreKnown;
    [Test]
    procedure ExternalSymbolsAreKnown;
    [Test]
    procedure DefineInFileOrIncludeIsKnown;
    [Test]
    procedure DefineInOtherUnitDoesNotCount;
    [Test]
    procedure DefinedInExpressionsIsChecked;
    [Test]
    procedure QueriesInIncludeFilesAreNotReported;
    [Test]
    procedure UnreadableIncludeKeepsTheRuleSilent;
    [Test]
    procedure WithoutProjectTheRuleIsSilent;
    [Test]
    procedure WithoutConditionsNothingIsRead;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Common.Projects.Contract.Group,
  Rules.Contract,
  Rules.Internals.Builtin.UndefinedConditional,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  cCrLf = #13#10;
  cProjectFile = 'C:\P\App.dproj';

  // Aufbau wie von RAD Studio geschrieben, mit Debug und Release; nur Release setzt PRODUKTION.
  cProject =
    '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '    <Cfg_1>true</Cfg_1>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '    <Cfg_2>true</Cfg_2>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_Define>APP;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '    <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    <DCC_Define>PRODUKTION;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '</Project>';

type
  /// <summary>Projektgruppe mit einem Projekt App.dproj; liefert nur dessen Text.</summary>
  TOneProject = class(TInterfacedObject, IProjectGroupFiles)
  private
    FHasText: Boolean;
  public
    constructor Create(AHasText: Boolean);
    function Complete(out AReason: string): Boolean;
    function ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
    function NameIn(const AFileName, AName: string): TNameAnswer;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function UsesPath(const AFromUnit, AToFile: string; AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
    function UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
    function UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
  end;

constructor TOneProject.Create(AHasText: Boolean);
begin
  inherited Create;
  FHasText := AHasText;
end;

function TOneProject.Complete(out AReason: string): Boolean;
begin
  AReason := '';
  Result := True;
end;

function TOneProject.ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
var
  mProject: TGroupProject;
begin
  mProject := Default(TGroupProject);
  mProject.FileName := cProjectFile;
  Result := [mProject];
end;

function TOneProject.NameIn(const AFileName, AName: string): TNameAnswer;
begin
  Result := TNameAnswer.Unknown;
end;

function TOneProject.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cProject;
  Result := FHasText and SameText(AFileName, cProjectFile);
end;

function TOneProject.UsesPath(const AFromUnit, AToFile: string; AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
begin
  Result := nil;
end;

function TOneProject.UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
begin
  AUsers := nil;
  Result := False;
end;

function TOneProject.UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
begin
  Result := nil;
end;

/// <summary>Treffer für die Unit AText mit den Include-Dateien AIncludes (Paare aus Name und Text).</summary>
function Run(const AText, AConfig: string; const AIncludes: TArray<string>; AGroup: Boolean = True;
  AHasProjectText: Boolean = True): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := 'C:\P\Kasse.pas';
  mContext.RelativePath := 'Kasse.pas';
  mContext.Text := AText;
  if AGroup then
  begin
    mContext.ProjectFiles := TOneProject.Create(AHasProjectText);
  end;
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mIndex: Integer;
    begin
      Result := False;
      for mIndex := 0 to Length(AIncludes) div 2 - 1 do
      begin
        if SameText(ExtractFileName(AName), AIncludes[mIndex * 2]) then
        begin
          AData := TEncoding.UTF8.GetBytes(AIncludes[mIndex * 2 + 1]);
          Result := True;
        end;
      end;
    end;
  mContext.FileExists :=
    function(const AName: string): Boolean
    var
      mIndex: Integer;
    begin
      Result := False;
      for mIndex := 0 to Length(AIncludes) div 2 - 1 do
      begin
        Result := Result or SameText(ExtractFileName(AName), AIncludes[mIndex * 2]);
      end;
    end;
  Result := TRuleAssert.ContextFindings(TUndefinedConditionalRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Unit_(const ABody: string): string;
begin
  Result := 'unit Kasse;' + cCrLf + 'interface' + cCrLf + ABody + cCrLf + 'implementation' + cCrLf + 'end.';
end;

{ TUndefinedConditionalTests }

procedure TUndefinedConditionalTests.Setup;
begin
  TProjectConditionals.Forget;
end;

procedure TUndefinedConditionalTests.TearDown;
begin
  TProjectConditionals.Forget;
end;

procedure TUndefinedConditionalTests.TypoGetsSuggestionAndFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Unit_('{$IFDEF DEBGU}' + cCrLf + '{$ENDIF}'), '', nil);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cUndefinedConditionalRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.IsTrue(mFindings[0].Message.StartsWith('DEBGU ist weder'), mFindings[0].Message);
  Assert.IsTrue(mFindings[0].Message.EndsWith('Meinten Sie DEBUG?'), mFindings[0].Message);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('DEBGU durch DEBUG ersetzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('DEBUG', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
end;

procedure TUndefinedConditionalTests.CompilerSymbolsAreKnown;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$IFDEF MSWINDOWS}{$ENDIF}{$IFNDEF Linux64}{$ENDIF}' +
    '{$IF Defined(CPUX64) and Defined(VER370)}{$IFEND}'), '', nil))));
end;

procedure TUndefinedConditionalTests.ProjectOptionsOfAnyConfigurationAreKnown;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$IFDEF DEBUG}{$ENDIF}{$IFDEF Produktion}{$ENDIF}{$IFDEF APP}{$ENDIF}'),
    '', nil))), 'PRODUKTION gilt nur in Release und ist beim Prüfen von Debug trotzdem bekannt');
end;

procedure TUndefinedConditionalTests.ExternalSymbolsAreKnown;
begin
  Assert.AreEqual(1, Integer(Length(Run(Unit_('{$IFDEF CI_BUILD}{$ENDIF}'), '', nil))));
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$IFDEF CI_BUILD}{$ENDIF}'),
    '{"conditionals":{"external":["ci_build"]}}', nil))));
end;

procedure TUndefinedConditionalTests.DefineInFileOrIncludeIsKnown;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$DEFINE LOKAL}{$IFDEF LOKAL}{$ENDIF}'), '', nil))));
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$I common.inc}{$IFDEF AUS_INC}{$ENDIF}'), '',
    ['common.inc', '{$DEFINE AUS_INC}']))));
end;

procedure TUndefinedConditionalTests.DefineInOtherUnitDoesNotCount;
begin
  Assert.AreEqual(1, Integer(Length(Run(Unit_('{$IFDEF NUR_ANDERSWO}{$ENDIF}'), '', nil))));
end;

procedure TUndefinedConditionalTests.DefinedInExpressionsIsChecked;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Unit_('{$IF Defined(DEBGU) and Defined(DEBUG)}{$IFEND}' + cCrLf +
    '{$IF not Defined(MSWINDOWS)}{$ELSEIF Defined(WIN65)}{$IFEND}'), '', nil);
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(13, mFindings[0].Range.StartPos.Character, 'hinter {$IF Defined(');
  Assert.AreEqual(3, mFindings[1].Range.StartPos.Line);
  mFindings := nil;
end;

procedure TUndefinedConditionalTests.QueriesInIncludeFilesAreNotReported;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$I common.inc}'), '', ['common.inc', '{$IFDEF TIPPFEHLER}{$ENDIF}']))),
    'Befunde der Include-Datei gehören in ihre eigene Prüfung');
end;

procedure TUndefinedConditionalTests.UnreadableIncludeKeepsTheRuleSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$I jedi.inc}{$IFDEF DEBGU}{$ENDIF}'), '', nil))),
    'was jedi.inc setzt, ist unbekannt');
end;

procedure TUndefinedConditionalTests.WithoutProjectTheRuleIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$IFDEF DEBGU}{$ENDIF}'), '', nil, False))), 'keine Projektgruppe');
  Assert.AreEqual(0, Integer(Length(Run(Unit_('{$IFDEF DEBGU}{$ENDIF}'), '', nil, True, False))), 'keine .dproj');
end;

procedure TUndefinedConditionalTests.WithoutConditionsNothingIsRead;
begin
  Assert.AreEqual(0, Integer(Length(Run(Unit_('const cA = 1;'), '', nil))));
end;

procedure TUndefinedConditionalTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cUndefinedConditionalRuleId));
end;

end.
