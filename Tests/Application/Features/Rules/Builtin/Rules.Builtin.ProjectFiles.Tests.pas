unit Rules.Builtin.ProjectFiles.Tests;

// Regel project-unit-not-listed (#3123): über uses erreichte Unit aus dem Projektordner, die weder in der .dpr
// noch in der .dproj steht; Erreichbarkeits-Hülle TProjectReach.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectUnitNotListedTests = class
  public
    [Test]
    procedure ReachedNotListed;
    [Test]
    procedure ListedOnlyInDprojNoFinding;
    [Test]
    procedure ListedOnlyInDprNoFinding;
    [Test]
    procedure OutsideProjectFolderNoFinding;
    [Test]
    procedure OnlyInInactiveIfdefNoFinding;
    [Test]
    procedure TwoStepChainMessage;
    [Test]
    procedure FixAddsToBothFiles;
    [Test]
    procedure LiveSilent;
    [Test]
    procedure PackageSilent;
    [Test]
    procedure IncompleteSilent;
    [Test]
    procedure ClosureChains;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Projects.Contract.Group,
  Rules.Contract,
  Rules.Builtin.ProjectFiles,
  Atlas.Tests.RuleAssert;

type
  /// <summary>Uses-Graph aus festen Kanten "Quelle -> Ziel" und Texte fester Dateien.</summary>
  TReachProjectFiles = class(TInterfacedObject, IProjectGroupFiles)
  private
    FEdges: TArray<TGroupUsesEdge>;
    FComplete: Boolean;
    FDproj: string;
    FDerived: IInterface;
  public
    constructor Create(const AEdges: array of string; const ADproj: string; AComplete: Boolean);
    function Complete(out AReason: string): Boolean;
    function ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
    function NameIn(const AFileName, AName: string): TNameAnswer;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function UsesPath(const AFromUnit, AToFile: string; AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
    function UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
    function UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
  end;

const
  cDprFile = 'C:\P\Kasse.dpr';
  cDprojFile = 'C:\P\Kasse.dproj';

/// <summary>Datei einer Unit: mit "Lib." vorn außerhalb des Projektordners (C:\Lib), sonst C:\P.</summary>
function FileOf(const AUnit: string): string;
begin
  if AUnit.StartsWith('Lib.') then
  begin
    Exit('C:\Lib\' + AUnit + '.pas');
  end;
  Result := 'C:\P\' + AUnit + '.pas';
end;

constructor TReachProjectFiles.Create(const AEdges: array of string; const ADproj: string; AComplete: Boolean);
var
  mEntry: string;
  mEdge: TGroupUsesEdge;
begin
  inherited Create;
  FComplete := AComplete;
  FDproj := ADproj;
  for mEntry in AEdges do
  begin
    mEdge := Default(TGroupUsesEdge);
    mEdge.SourceUnit := Trim(Copy(mEntry, 1, Pos('->', mEntry) - 1));
    mEdge.TargetUnit := Trim(Copy(mEntry, Pos('->', mEntry) + 2, MaxInt));
    mEdge.SourceFileName := FileOf(mEdge.SourceUnit);
    mEdge.TargetFileName := FileOf(mEdge.TargetUnit);
    FEdges := FEdges + [mEdge];
  end;
end;

function TReachProjectFiles.Complete(out AReason: string): Boolean;
begin
  AReason := 'busy';
  Result := FComplete;
end;

function TReachProjectFiles.ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
begin
  Result := nil;
end;

function TReachProjectFiles.NameIn(const AFileName, AName: string): TNameAnswer;
begin
  Result := TNameAnswer.Unknown;
end;

function TReachProjectFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := SameText(AFileName, cDprojFile) and (FDproj <> '');
  if Result then
  begin
    AText := FDproj;
  end;
end;

function TReachProjectFiles.UsesPath(const AFromUnit, AToFile: string;
  AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
begin
  Result := nil;
end;

function TReachProjectFiles.UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
begin
  AUsers := nil;
  Result := False;
end;

function TReachProjectFiles.UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
begin
  if FDerived = nil then
  begin
    FDerived := ADerive(FEdges);
  end;
  Result := FDerived;
end;

const
  cProgram =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    'begin'#13#10 +
    'end.';
  cDproj =
    '<Project>'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)">'#13#10 +
    '            <MainSource>MainSource</MainSource>'#13#10 +
    '        </DelphiCompile>'#13#10 +
    '        <DCCReference Include="Haupt.pas">'#13#10 +
    '            <Form>frmHaupt</Form>'#13#10 +
    '        </DCCReference>%s'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>';

/// <summary>Als Interface-Ergebnis, damit das Objekt nicht als const-Argument leckt.</summary>
function NewFiles(const AEdges: array of string; const ADproj: string; AComplete: Boolean): IProjectGroupFiles;
begin
  Result := TReachProjectFiles.Create(AEdges, ADproj, AComplete);
end;

function DprojWith(const AExtra: string): string;
begin
  Result := Format(cDproj, [AExtra]);
end;

function RunOn(const AFileName, AText: string; const AFiles: IProjectGroupFiles; ALive: Boolean): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.ProjectFiles := AFiles;
  mContext.Live := ALive;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  Result := TRuleAssert.ContextFindings(TProjectUnitNotListedRule.Create, mContext, '');
  mContext := Default(TRuleContext);
end;

function Run(const AText: string; const AFiles: IProjectGroupFiles): TArray<TRuleFinding>;
begin
  Result := RunOn(cDprFile, AText, AFiles, False);
end;

{ TProjectUnitNotListedTests }

procedure TProjectUnitNotListedTests.ReachedNotListed;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'], DprojWith(''), True));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Unit Kunden.Daten (Haupt → Kunden.Daten) steht nicht in der Projektdatei', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line, 'am uses-Eintrag von Haupt');
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(TProjectUnitNotListedRule.cRuleId, mFindings[0].RuleId);
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.ListedOnlyInDprojNoFinding;
begin
  Assert.AreEqual(0, Integer(Length(Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'],
    DprojWith(#13#10'        <DCCReference Include="Kunden.Daten.pas"/>'), True)))), 'meldet #3125');
end;

procedure TProjectUnitNotListedTests.ListedOnlyInDprNoFinding;
const
  cListed =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  Kunden.Daten in ''Kunden.Daten.pas'';'#13#10 +
    'begin'#13#10 +
    'end.';
begin
  Assert.AreEqual(0, Integer(Length(Run(cListed, NewFiles(['Haupt -> Kunden.Daten'],
    DprojWith(''), True)))), 'meldet #3125');
end;

procedure TProjectUnitNotListedTests.OutsideProjectFolderNoFinding;
begin
  Assert.AreEqual(0, Integer(Length(Run(cProgram, NewFiles(['Haupt -> Lib.Werkzeug'],
    DprojWith(''), True)))), 'Suchpfad außerhalb des Projektordners');
end;

procedure TProjectUnitNotListedTests.OnlyInInactiveIfdefNoFinding;
const
  cInactive =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt}'#13#10 +
    '  {$IFDEF NIE_DEFINIERT}, Extra.Start in ''Extra.Start.pas''{$ENDIF};'#13#10 +
    'begin'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Kunden.Daten ist nur über den inaktiven Eintrag Extra.Start erreichbar.
  mFindings := Run(cInactive, NewFiles(['Extra.Start -> Kunden.Daten', 'Haupt -> Vcl.Forms'],
    DprojWith(''), True));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectUnitNotListedTests.TwoStepChainMessage;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Ansicht', 'Kunden.Ansicht -> Kunden.Daten',
    'Kunden.Daten -> Lib.Werkzeug'], DprojWith(''), True));
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Unit Kunden.Ansicht (Haupt → Kunden.Ansicht) steht nicht in der Projektdatei',
    mFindings[0].Message);
  Assert.AreEqual('Unit Kunden.Daten (Haupt → Kunden.Ansicht → Kunden.Daten) steht nicht in der Projektdatei',
    mFindings[1].Message);
  Assert.AreEqual(3, mFindings[1].Range.StartPos.Line, 'am Eintrag der ersten Kettenunit');
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.FixAddsToBothFiles;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'], DprojWith(''), True));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.IsFalse(mFix.Safe);
  Assert.AreEqual('', mFix.FileName, 'Edits in der geprüften .dpr');
  Assert.AreEqual(1, Integer(Length(mFix.Edits)));
  Assert.AreEqual(','#13#10'  Kunden.Daten in ''Kunden.Daten.pas''', mFix.Edits[0].NewText);
  Assert.AreEqual(3, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFix.OtherFiles)));
  Assert.AreEqual(cDprojFile, mFix.OtherFiles[0].FileName);
  Assert.AreEqual(1, Integer(Length(mFix.OtherFiles[0].Edits)));
  Assert.AreEqual(#13#10'        <DCCReference Include="Kunden.Daten.pas"/>', mFix.OtherFiles[0].Edits[0].NewText);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.LiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunOn(cDprFile, cProgram, NewFiles(['Haupt -> Kunden.Daten'],
    DprojWith(''), True), True))), 'nur projektweit');
end;

procedure TProjectUnitNotListedTests.PackageSilent;
const
  cPackage =
    'package Kasse;'#13#10 +
    'requires'#13#10 +
    '  rtl;'#13#10 +
    'contains'#13#10 +
    '  Haupt in ''Haupt.pas'';'#13#10 +
    'end.';
begin
  Assert.AreEqual(0, Integer(Length(RunOn('C:\P\Kasse.dpk', cPackage,
    NewFiles(['Haupt -> Kunden.Daten'], DprojWith(''), True), False))), 'meldet W1033');
end;

procedure TProjectUnitNotListedTests.IncompleteSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'],
    DprojWith(''), False)))), 'Projekte nicht vollständig geladen');
  Assert.AreEqual(0, Integer(Length(Run(cProgram, nil))), 'ohne Projekte');
end;

procedure TProjectUnitNotListedTests.ClosureChains;
var
  mFiles: IProjectGroupFiles;
  mReached: TArray<TReachedUnit>;
begin
  mFiles := NewFiles(['Haupt -> A', 'A -> B', 'Haupt -> B', 'B -> A'], '', True);
  mReached := TProjectReach.Closure(mFiles, [TReachStart.Create('Haupt', ''), TReachStart.Create('Vcl.Forms', '')]);
  Assert.AreEqual(3, Integer(Length(mReached)), 'Anfang ohne Datei fällt weg, jede Datei einmal');
  Assert.AreEqual('Haupt', string.Join('/', mReached[0].Chain));
  Assert.AreEqual('Haupt/A', string.Join('/', mReached[1].Chain));
  Assert.AreEqual('Haupt/B', string.Join('/', mReached[2].Chain), 'kürzeste Kette');
  Assert.AreEqual('C:\P\B.pas', mReached[2].FileName);
  Assert.IsTrue(TProjectReach.InFolder('C:\P\', 'c:/p/Sub/X.pas'));
  Assert.IsFalse(TProjectReach.InFolder('C:\P\', 'C:\Lib\X.pas'));
  Assert.IsFalse(TProjectReach.InFolder('', 'C:\Lib\X.pas'));
  mReached := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectUnitNotListedTests);

end.
