unit Rules.Builtin.ProjectFiles.Tests;

// Regel project-unit-not-listed (#3123): über uses erreichte Unit aus dem Projektordner, die weder in der .dpr
// noch in der .dproj steht; Erreichbarkeits-Hülle TProjectReach. Dazu project-files-out-of-sync (#3125),
// project-source-layout (#3126) und search-path-invalid (#3127).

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
    [Test]
    procedure ConditionTrueCounts;
    [Test]
    procedure ReachedThroughUnitText;
    [Test]
    procedure InactiveIfdefInIntermediateUnitNoFinding;
    [Test]
    procedure FixTitleWithoutDproj;
  end;

  [TestFixture]
  TProjectUnitOrphanTests = class
  public
    [Test]
    procedure OrphanFound;
    [Test]
    procedure UsedByTestProjectNoFinding;
    [Test]
    procedure ScopeProjectReportsTestOnly;
    [Test]
    procedure ExcludeGlob;
    [Test]
    procedure ListedButUnusedNoFinding;
    [Test]
    procedure SilentCases;
    [Test]
    procedure ExcludeRelativeToProjectFolder;
    [Test]
    procedure FolderFilesWithoutUses;
  end;

  [TestFixture]
  TProjectFilesOutOfSyncTests = class
  public
    [Test]
    procedure MissingReference;
    [Test]
    procedure ReferencePresent;
    [Test]
    procedure ReferenceWithoutDprEntry;
    [Test]
    procedure ReferenceFileMissing;
    [Test]
    procedure ReferenceFileMissingButInDpr;
    [Test]
    procedure FormCommentMismatch;
    [Test]
    procedure FormMissingInDproj;
    [Test]
    procedure FormOnlyInDproj;
    [Test]
    procedure MainSourceOther;
    [Test]
    procedure RequiresMismatch;
    [Test]
    procedure RequiresMatch;
    [Test]
    procedure PathSpellingsEqual;
    [Test]
    procedure ConditionFalseIgnored;
    [Test]
    procedure NoDprojSilent;
    [Test]
    procedure ConditionTrueCounts;
    [Test]
    procedure NoFileExistsNoEntryFix;
  end;

  [TestFixture]
  TProjectSourceLayoutTests = class
  public
    [Test]
    procedure NameDiffers;
    [Test]
    procedure NameEqualCaseInsensitive;
    [Test]
    procedure ResourceMissing;
    [Test]
    procedure ResourcePresent;
    [Test]
    procedure InitializeAfterCreateForm;
    [Test]
    procedure InitializeMissing;
    [Test]
    procedure ConsoleNoInitializeCheck;
    [Test]
    procedure EntryInSecondUses;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure DunitxRunnerOnlyBasicCases;
    [Test]
    procedure LiveSilent;
    [Test]
    procedure NameFromInvalidFileNameSilent;
    [Test]
    procedure RegionWithResTextNotResource;
  end;

  [TestFixture]
  TSearchPathInvalidTests = class
  public
    [Test]
    procedure DuplicateInGroup;
    [Test]
    procedure DuplicateViaInheritance;
    [Test]
    procedure SpellingsCountAsDuplicate;
    [Test]
    procedure MissingFolder;
    [Test]
    procedure UnresolvedMacroSilent;
    [Test]
    procedure InheritedTokenSilent;
    [Test]
    procedure FixRemovesEntry;
    [Test]
    procedure PathsOption;
    [Test]
    procedure PathsOptionResourceAndObjPath;
    [Test]
    procedure NoDprojOrLiveSilent;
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
    /// <summary>Projekte der Gruppe für ProjectsOf (eigenes zuerst).</summary>
    Projects: TArray<TGroupProject>;
    /// <summary>Weitere lesbare Dateien als "Datei|Text".</summary>
    Texts: TArray<string>;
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
  Result := Copy(Projects);
end;

function TReachProjectFiles.NameIn(const AFileName, AName: string): TNameAnswer;
begin
  Result := TNameAnswer.Unknown;
end;

function TReachProjectFiles.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mEntry: string;
begin
  AText := '';
  Result := SameText(AFileName, cDprojFile) and (FDproj <> '');
  if Result then
  begin
    AText := FDproj;
    Exit;
  end;
  for mEntry in Texts do
  begin
    if SameText(Copy(mEntry, 1, Pos('|', mEntry) - 1), AFileName) then
    begin
      AText := Copy(mEntry, Pos('|', mEntry) + 1, MaxInt);
      Exit(True);
    end;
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

/// <summary>Haupt hat keine Kanten im Uses-Graphen (der Index führt Units, die nur über uses nachgeladen werden,
/// als Bibliothek); sein Text nennt AUses. Hilfe.pas liegt im Projektordner.</summary>
function TextFiles(const AUses: string): IProjectGroupFiles;
var
  mFiles: TReachProjectFiles;
begin
  mFiles := TReachProjectFiles.Create([], DprojWith(''), True);
  mFiles.Texts := TArray<string>.Create(
    'C:\P\Haupt.pas|unit Haupt;'#13#10'interface'#13#10'uses'#13#10'  ' + AUses + ';'#13#10'implementation'#13#10'end.',
    'C:\P\Hilfe.pas|unit Hilfe;'#13#10'interface'#13#10'implementation'#13#10'end.');
  Result := mFiles;
end;

procedure TProjectUnitNotListedTests.ReachedThroughUnitText;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(cProgram, TextFiles('System.SysUtils, Hilfe'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Unit Hilfe (Haupt → Hilfe) steht nicht in der Projektdatei', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.InactiveIfdefInIntermediateUnitNoFinding;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Kanten des Graphen kommen aus dem Index (ohne inaktive Zweige); hier der Weg über den Text der Zwischenunit.
  mFindings := Run(cProgram, TextFiles('System.SysUtils{$IFDEF NIE_DEFINIERT}, Hilfe{$ENDIF}'));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.FixTitleWithoutDproj;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'], DprojWith(''), True));
  Assert.AreEqual('Kunden.Daten in .dpr und .dproj eintragen', mFindings[0].Fixes[0].Title);
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'], '', True));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Kunden.Daten in die .dpr eintragen', mFindings[0].Fixes[0].Title, 'ohne lesbare .dproj');
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes[0].OtherFiles)));
  mFindings := nil;
end;

{ TProjectUnitOrphanTests }

const
  cOrphanOn = '{"rules": {"project-unit-orphan": {"severity": "hint"%s}}}';
  cTestDpr = 'C:\P\Tests\KasseTests.dpr';

/// <summary>Projekt mit Datei und Units (Dateien wie FileOf).</summary>
function GroupProject(const AFileName: string; AIsTest: Boolean; const AUnits: array of string): TGroupProject;
var
  mUnit: string;
begin
  Result := Default(TGroupProject);
  Result.FileName := AFileName;
  Result.Kind := TGroupProjectKind.Application;
  Result.IsTest := AIsTest;
  Result.Sources := TArray<string>.Create(AFileName);
  for mUnit in AUnits do
  begin
    Result.Sources := Result.Sources + [FileOf(mUnit)];
  end;
end;

/// <summary>Prüft cProgram mit project-unit-orphan; AOptions wird an die Regelkonfiguration angehängt.</summary>
function RunOrphan(const AFiles: IProjectGroupFiles; const AOptions: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := cDprFile;
  mContext.RelativePath := ExtractFileName(cDprFile);
  mContext.Text := cProgram;
  mContext.ProjectFiles := AFiles;
  mContext.InactiveRanges := TInactiveRegions.Ranges(cProgram, nil);
  Result := TRuleAssert.ContextFindings(TProjectUnitOrphanRule.Create, mContext, Format(cOrphanOn, [AOptions]));
  mContext := Default(TRuleContext);
end;

/// <summary>Wie RunOrphan; die Aufzählung des Projektordners liefert AFolderFiles.</summary>
function RunOrphanIn(const AFiles: IProjectGroupFiles; const AOptions: string;
  const AFolderFiles: TArray<string>): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mRule: TProjectUnitOrphanRule;
  mIntf: IRule;
  mList: TArray<string>;
begin
  mRule := TProjectUnitOrphanRule.Create;
  mIntf := mRule;
  mList := AFolderFiles;
  mRule.FolderFiles :=
    function(AFolder: string): TArray<string>
    begin
      Result := Copy(mList);
    end;
  mContext := Default(TRuleContext);
  mContext.FileName := cDprFile;
  mContext.RelativePath := ExtractFileName(cDprFile);
  mContext.Text := cProgram;
  mContext.ProjectFiles := AFiles;
  mContext.InactiveRanges := TInactiveRegions.Ranges(cProgram, nil);
  Result := TRuleAssert.ContextFindings(mIntf, mContext, Format(cOrphanOn, [AOptions]));
  mContext := Default(TRuleContext);
end;

/// <summary>Gruppe: Kasse (Haupt) und Testprojekt, das Tests.Pruefung einträgt; Tests.Pruefung nutzt Druckhilfe.
/// AlteDruckroutinen nutzt nur Lib.Werkzeug und wird von niemandem erreicht.</summary>
function OrphanGroup: IProjectGroupFiles;
var
  mFiles: TReachProjectFiles;
begin
  mFiles := TReachProjectFiles.Create(['Haupt -> Kunden', 'AlteDruckroutinen -> Lib.Werkzeug',
    'Tests.Pruefung -> Druckhilfe', 'Ungenutzt -> Lib.Werkzeug'],
    DprojWith(#13#10'        <DCCReference Include="Ungenutzt.pas"/>'), True);
  mFiles.Projects := TArray<TGroupProject>.Create(GroupProject(cDprojFile, False, ['Haupt', 'Ungenutzt']),
    GroupProject(cTestDpr, True, ['Tests.Pruefung']));
  Result := mFiles;
end;

function Messages(const AFindings: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    Result := Result + mFinding.Message + '|';
  end;
end;

procedure TProjectUnitOrphanTests.OrphanFound;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunOrphan(OrphanGroup, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('AlteDruckroutinen.pas im Projektordner wird nicht verwendet und steht nicht im Projekt',
    mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line, 'am Kopf der .dpr');
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(TProjectUnitOrphanRule.cRuleId, mFindings[0].RuleId);
  mFindings := nil;
end;

procedure TProjectUnitOrphanTests.UsedByTestProjectNoFinding;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Tests.Pruefung trägt das Testprojekt ein, Druckhilfe erreicht es: beide kein Treffer.
  mFindings := RunOrphan(OrphanGroup, ', "scope": "projectGroup"');
  Assert.AreEqual('AlteDruckroutinen.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|',
    Messages(mFindings));
  mFindings := nil;
end;

procedure TProjectUnitOrphanTests.ScopeProjectReportsTestOnly;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunOrphan(OrphanGroup, ', "scope": "project"');
  Assert.AreEqual('AlteDruckroutinen.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|' +
    'Druckhilfe.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|' +
    'Tests.Pruefung.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|', Messages(mFindings));
  mFindings := nil;
end;

procedure TProjectUnitOrphanTests.ExcludeGlob;
begin
  Assert.AreEqual(0, Integer(Length(RunOrphan(OrphanGroup, ', "exclude": ["Alte*.pas"]'))), 'Glob');
  Assert.AreEqual(0, Integer(Length(RunOrphan(OrphanGroup, ', "exclude": ["**/alte*"]'))), 'ohne Groß/klein');
  Assert.AreEqual(1, Integer(Length(RunOrphan(OrphanGroup, ', "exclude": ["Fremd/**"]'))), 'Gegenprobe');
end;

procedure TProjectUnitOrphanTests.ListedButUnusedNoFinding;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ungenutzt steht als DCCReference, Haupt in der .dpr: das meldet unused-unit bzw. niemand.
  mFindings := RunOrphan(OrphanGroup, '');
  Assert.AreEqual(0, Pos('Ungenutzt', Messages(mFindings)), Messages(mFindings));
  Assert.AreEqual(0, Pos('Haupt', Messages(mFindings)), Messages(mFindings));
  Assert.AreEqual(0, Pos('Werkzeug', Messages(mFindings)), 'außerhalb des Projektordners');
  mFindings := nil;
end;

procedure TProjectUnitOrphanTests.SilentCases;
var
  mFiles: TReachProjectFiles;
  mIntf: IProjectGroupFiles;
begin
  mFiles := TReachProjectFiles.Create(['AlteDruckroutinen -> Lib.Werkzeug'], DprojWith(''), False);
  mIntf := mFiles;
  Assert.AreEqual(0, Integer(Length(RunOrphan(mIntf, ''))), 'Gruppe nicht vollständig');
  Assert.AreEqual(0, Integer(Length(RunOrphan(nil, ''))), 'ohne Projekte');
  mIntf := nil;
end;

procedure TProjectUnitOrphanTests.ExcludeRelativeToProjectFolder;
var
  mFindings: TArray<TRuleFinding>;
  mFolder: TArray<string>;
begin
  mFolder := TArray<string>.Create('C:\P\Alt\Druck.pas');
  // exclude gilt gegen den Pfad relativ zum Ordner der .dpr, nicht gegen den Konfigurationsordner.
  mFindings := RunOrphanIn(OrphanGroup, ', "exclude": ["Alt/**", "Alte*.pas"]', mFolder);
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := RunOrphanIn(OrphanGroup, ', "exclude": ["P/Alt/**", "Alte*.pas"]', mFolder);
  Assert.AreEqual('Alt\Druck.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|',
    Messages(mFindings));
  mFindings := nil;
end;

procedure TProjectUnitOrphanTests.FolderFilesWithoutUses;
var
  mFiles: TReachProjectFiles;
  mIntf: IProjectGroupFiles;
  mFindings: TArray<TRuleFinding>;
begin
  // OhneUses kennt der Uses-Graph nicht (keine Kante), Hilfe erreicht Haupt nur über seinen Text.
  mFiles := TReachProjectFiles.Create([], DprojWith(''), True);
  mIntf := mFiles;
  mFiles.Texts := TArray<string>.Create(
    'C:\P\Haupt.pas|unit Haupt;'#13#10'interface'#13#10'uses'#13#10'  Hilfe;'#13#10'implementation'#13#10'end.',
    'C:\P\Hilfe.pas|unit Hilfe;'#13#10'interface'#13#10'implementation'#13#10'end.');
  mFiles.Projects := TArray<TGroupProject>.Create(GroupProject(cDprojFile, False, ['Haupt']));
  mFindings := RunOrphanIn(mIntf, '', TArray<string>.Create('C:\P\Haupt.pas', 'C:\P\Hilfe.pas',
    'C:\P\OhneUses.pas', 'C:\P\Kasse.dpr'));
  Assert.AreEqual('OhneUses.pas im Projektordner wird nicht verwendet und steht nicht im Projekt|',
    Messages(mFindings));
  // Nur im Zweig einer anderen Plattform genannt (Adapters.VersionControl.LinuxRunner): keine Waise.
  mFiles.Texts[0] := 'C:\P\Haupt.pas|unit Haupt;'#13#10'interface'#13#10'uses'#13#10 +
    '  System.SysUtils{$IFDEF LINUX}, Hilfe{$ENDIF};'#13#10'implementation'#13#10'end.';
  mFindings := RunOrphanIn(mIntf, '', TArray<string>.Create('C:\P\Haupt.pas', 'C:\P\Hilfe.pas'));
  Assert.AreEqual('', Messages(mFindings), 'inaktiver Zweig zählt für Waisen');
  mFindings := nil;
  mIntf := nil;
end;

{ TProjectFilesOutOfSyncTests }

const
  cSyncProgram =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  Kunden in ''Kunden.pas'';'#13#10 +
    'begin'#13#10 +
    'end.';
  cHauptReference =
    '        <DCCReference Include="Haupt.pas">'#13#10 +
    '            <Form>frmHaupt</Form>'#13#10 +
    '        </DCCReference>';
  cKundenReference = #13#10'        <DCCReference Include="Kunden.pas"/>';
  // Zeile 1-8 Kopf, ab Zeile 9 die Referenz auf Haupt (3 Zeilen), Zusätze ab Zeile 12.
  cSyncDproj =
    '<Project>'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>%s</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)">'#13#10 +
    '            <MainSource>MainSource</MainSource>'#13#10 +
    '        </DelphiCompile>'#13#10 +
    '%s%s'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>';

function SyncDproj(const AMain, AHaupt, AExtra: string): string;
begin
  Result := Format(cSyncDproj, [AMain, AHaupt, AExtra]);
end;

function SyncDprojWith(const AExtra: string): string;
begin
  Result := SyncDproj('Kasse.dpr', cHauptReference, AExtra);
end;

/// <summary>Prüft AText als AFileName gegen ADproj ('' = keine .dproj); Dateien mit "Druck" gibt es nicht.</summary>
function RunSync(const AFileName, AText, ADproj: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.ProjectFiles := NewFiles([], ADproj, True);
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  mContext.FileExists :=
    function(const AName: string): Boolean
    begin
      Result := Pos('druck', LowerCase(AName)) = 0;
    end;
  Result := TRuleAssert.ContextFindings(TProjectFilesOutOfSyncRule.Create, mContext, '');
  mContext := Default(TRuleContext);
end;

function Sync(const AText, ADproj: string): TArray<TRuleFinding>;
begin
  Result := RunSync(cDprFile, AText, ADproj);
end;

procedure TProjectFilesOutOfSyncTests.MissingReference;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Sync(cSyncProgram, SyncDprojWith(''));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Unit Kunden (Kunden.pas) fehlt als DCCReference in der .dproj', mFindings[0].Message);
  Assert.AreEqual(4, mFindings[0].Range.StartPos.Line, 'am uses-Eintrag');
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(TProjectFilesOutOfSyncRule.cRuleId, mFindings[0].RuleId);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(cDprojFile, mFix.FileName);
  Assert.AreEqual(1, Integer(Length(mFix.Edits)));
  Assert.AreEqual(cKundenReference, mFix.Edits[0].NewText);
  Assert.AreEqual(10, mFix.Edits[0].Range.StartPos.Line, 'hinter dem letzten DCCReference');
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.ReferencePresent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSyncProgram, SyncDprojWith(cKundenReference));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectFilesOutOfSyncTests.ReferenceWithoutDprEntry;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Sync(cSyncProgram, SyncDprojWith(cKundenReference + #13#10'        <DCCReference Include="Extra.pas"/>'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 13: DCCReference Extra.pas fehlt in der .dpr', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line, 'am Kopf der .dpr');
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('', mFix.FileName, 'Eintrag in der geprüften .dpr');
  Assert.AreEqual(','#13#10'  Extra in ''Extra.pas''', mFix.Edits[0].NewText);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.ReferenceFileMissing;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSyncProgram, SyncDprojWith(cKundenReference + #13#10'        <DCCReference Include="Druck.pas"/>'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 13: DCCReference Druck.pas nennt eine Datei, die es nicht gibt',
    mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.ReferenceFileMissingButInDpr;
const
  cWithDruck =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  Druck in ''Druck.pas'';'#13#10 +
    'begin'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cWithDruck, SyncDprojWith(#13#10'        <DCCReference Include="Druck.pas"/>'));
  Assert.AreEqual(0, Integer(Length(mFindings)), 'meldet F1026: ' + TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectFilesOutOfSyncTests.FormCommentMismatch;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Sync(cSyncProgram, SyncDproj('Kasse.dpr', StringReplace(cHauptReference, 'frmHaupt', 'frmAlt', []),
    cKundenReference));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Formular von Haupt: frmHaupt in der Projektdatei, frmAlt in der .dproj', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(cDprojFile, mFix.FileName);
  Assert.AreEqual('frmHaupt', mFix.Edits[0].NewText);
  Assert.AreEqual(9, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(18, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual(24, mFix.Edits[0].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.FormMissingInDproj;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Sync(cSyncProgram, SyncDproj('Kasse.dpr', '        <DCCReference Include="Haupt.pas"/>',
    cKundenReference));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Formular von Haupt: frmHaupt in der Projektdatei, – in der .dproj', mFindings[0].Message);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(cDprojFile, mFix.FileName);
  Assert.AreEqual('>'#13#10'            <Form>frmHaupt</Form>'#13#10'        </DCCReference>', mFix.Edits[0].NewText);
  Assert.AreEqual(8, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(41, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual(43, mFix.Edits[0].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.FormOnlyInDproj;
const
  cNoForm =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Haupt in ''Haupt.pas'','#13#10 +
    '  Kunden in ''Kunden.pas'';'#13#10 +
    'begin'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Sync(cNoForm, SyncDprojWith(cKundenReference));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Formular von Haupt: – in der Projektdatei, frmHaupt in der .dproj', mFindings[0].Message);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('', mFix.Edits[0].NewText, 'Form-Zeile entfernen');
  Assert.AreEqual(8, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(9, mFix.Edits[0].Range.EndPos.Line);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.MainSourceOther;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSyncProgram, SyncDproj('Anders.dpr', cHauptReference, cKundenReference));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 3: MainSource nennt Anders.dpr statt Kasse.dpr', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  mFindings := nil;
end;

const
  cSyncPackage =
    'package Kasse;'#13#10 +
    'requires'#13#10 +
    '  rtl,'#13#10 +
    '  vcl;'#13#10 +
    'contains'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    'end.';

procedure TProjectFilesOutOfSyncTests.RequiresMismatch;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunSync('C:\P\Kasse.dpk', cSyncPackage, SyncDproj('Kasse.dpk', cHauptReference,
    #13#10'        <DCCReference Include="rtl.dcp"/>'#13#10'        <DCCReference Include="dbrtl.dcp"/>'));
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  if mFindings[0].Range.StartPos.Line = 0 then
  begin
    mFindings := TArray<TRuleFinding>.Create(mFindings[1], mFindings[0]);
  end;
  Assert.AreEqual('Package vcl aus requires fehlt als DCCReference in der .dproj', mFindings[0].Message);
  Assert.AreEqual(1, mFindings[0].Range.StartPos.Line, 'am Wort requires');
  Assert.AreEqual('.dproj Zeile 13: DCCReference dbrtl.dcp fehlt in requires', mFindings[1].Message);
  Assert.AreEqual(0, mFindings[1].Range.StartPos.Line, 'am Kopf der .dpk');
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.RequiresMatch;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunSync('C:\P\Kasse.dpk', cSyncPackage, SyncDproj('Kasse.dpk', cHauptReference,
    #13#10'        <DCCReference Include="rtl.dcp"/>'#13#10'        <DCCReference Include="VCL.dcp"/>'));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectFilesOutOfSyncTests.PathSpellingsEqual;
const
  cSub =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  Kunden in ''Sub\Kunden.pas'';'#13#10 +
    'begin'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSub, SyncDprojWith(#13#10'        <DCCReference Include="sub/KUNDEN.pas"/>'));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectFilesOutOfSyncTests.ConditionFalseIgnored;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSyncProgram, SyncDprojWith(
    #13#10'        <DCCReference Include="Kunden.pas" Condition="''$(Config)''==''Nie''"/>' +
    #13#10'        <DCCReference Include="Extra.pas" Condition="''$(Config)''==''Nie''"/>'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Unit Kunden (Kunden.pas) fehlt als DCCReference in der .dproj', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectFilesOutOfSyncTests.NoDprojSilent;
begin
  Assert.AreEqual(0, Integer(Length(Sync(cSyncProgram, ''))), 'ohne .dproj');
  Assert.AreEqual(0, Integer(Length(RunSync('C:\P\Kasse.dpr', cSyncProgram, 'kein xml'))), 'ungültige .dproj');
end;

/// <summary>Vorgaben der .dproj wie von der IDE geschrieben: Config Debug, Platform Win32.</summary>
function WithConfigDefaults(const ADproj: string): string;
begin
  Result := StringReplace(ADproj, '    <PropertyGroup>'#13#10,
    '    <PropertyGroup>'#13#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10, []);
end;

procedure TProjectFilesOutOfSyncTests.ConditionTrueCounts;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Sync(cSyncProgram, WithConfigDefaults(SyncDprojWith(
    #13#10'        <DCCReference Include="Kunden.pas" Condition="''$(Config)''==''Debug''"/>')));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectFilesOutOfSyncTests.NoFileExistsNoEntryFix;
var
  mContext: TRuleContext;
  mFindings: TArray<TRuleFinding>;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := cDprFile;
  mContext.RelativePath := ExtractFileName(cDprFile);
  mContext.Text := cSyncProgram;
  mContext.ProjectFiles := NewFiles([], SyncDprojWith(cKundenReference +
    #13#10'        <DCCReference Include="Extra.pas"/>'), True);
  mContext.InactiveRanges := TInactiveRegions.Ranges(cSyncProgram, nil);
  mFindings := TRuleAssert.ContextFindings(TProjectFilesOutOfSyncRule.Create, mContext, '');
  mContext := Default(TRuleContext);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), 'ohne FileExists kein Eintrag in die .dpr');
  mFindings := nil;
end;

procedure TProjectUnitNotListedTests.ConditionTrueCounts;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(cProgram, NewFiles(['Haupt -> Kunden.Daten'], WithConfigDefaults(DprojWith(
    #13#10'        <DCCReference Include="Kunden.Daten.pas" Condition="''$(Config)''==''Debug''"/>')), True));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

{ TProjectSourceLayoutTests }

const
  cLayoutGood =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';

function RunLayout(const AFileName, AText, AConfig: string; ALive: Boolean): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.Live := ALive;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  Result := TRuleAssert.ContextFindings(TProjectSourceLayoutRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Layout(const AText: string): TArray<TRuleFinding>;
begin
  Result := RunLayout(cDprFile, AText, '', False);
end;

procedure TProjectSourceLayoutTests.NameDiffers;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := RunLayout('C:\P\Kassensystem.dpr', cLayoutGood, '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projektname Kasse weicht vom Dateinamen Kassensystem ab', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(TProjectSourceLayoutRule.cRuleId, mFindings[0].RuleId);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Kassensystem', mFix.Edits[0].NewText);
  Assert.AreEqual(8, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFix.Edits[0].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.NameEqualCaseInsensitive;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunLayout('C:\P\KASSE.dpr', cLayoutGood, '', False);
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := RunLayout('C:\P\Atlas.Tests.dpr', StringReplace(cLayoutGood, 'program Kasse;',
    'program Atlas.Tests;', []), '', False);
  Assert.AreEqual(0, Integer(Length(mFindings)), 'Punkte im Namen: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := RunLayout('C:\P\Atlas.Tests.dpr', StringReplace(cLayoutGood, 'program Kasse;',
    'program Atlas.Test;', []), '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projektname Atlas.Test weicht vom Dateinamen Atlas.Tests ab', mFindings[0].Message);
  Assert.AreEqual(18, mFindings[0].Range.EndPos.Character, 'ganzer Name mit Punkt');
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ResourceMissing;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '{$R *.res}'#13#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('{$R *.res} fehlt: keine Versionsinfo und kein Symbol', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line, 'am Kopf');
  mFix := mFindings[0].Fixes[0];
  Assert.IsTrue(mFix.Safe);
  Assert.AreEqual('{$R *.res}'#13#10#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(4, mFix.Edits[0].Range.StartPos.Line, 'vor begin');
  Assert.AreEqual(0, mFix.Edits[0].Range.StartPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ResourcePresent;
begin
  Assert.AreEqual(0, Integer(Length(Layout(cLayoutGood))));
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$RESOURCE *.RES}', [])))));
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}',
    '{$R ''..\Res\Symbol.res''}', [])))), 'eigene .res');
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$R Kasse.dfm}', [])))));
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}',
    '{$IFDEF NIE}{$R *.res}{$ENDIF}', [])))), 'inaktiver Zweig zählt nicht');
end;

procedure TProjectSourceLayoutTests.InitializeAfterCreateForm;
const
  cLate =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(cLate);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Application.Initialize steht nach dem ersten Application.CreateForm', mFindings[0].Message);
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(2, Integer(Length(mFix.Edits)), 'Zeile verschieben');
  Assert.AreEqual('  Application.Initialize;'#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(6, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual('', mFix.Edits[1].NewText);
  Assert.AreEqual(7, mFix.Edits[1].Range.StartPos.Line);
  Assert.AreEqual(8, mFix.Edits[1].Range.EndPos.Line);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.InitializeMissing;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '  Application.Initialize;'#13#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Application.Initialize fehlt', mFindings[0].Message);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line, 'am Hauptblock');
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('  Application.Initialize;'#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(6, mFix.Edits[0].Range.StartPos.Line, 'vor dem ersten CreateForm');
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ConsoleNoInitializeCheck;
const
  cConsole =
    'program Werkzeug;'#13#10 +
    '{$APPTYPE CONSOLE}'#13#10 +
    'uses'#13#10 +
    '  System.SysUtils;'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Writeln(''x'');'#13#10 +
    'end.';
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Werkzeug.dpr', cConsole, '', False))));
end;

procedure TProjectSourceLayoutTests.EntryInSecondUses;
const
  cTwo =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    'uses'#13#10 +
    '  Kunden in ''Kunden.pas'';'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Layout(cTwo);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projekteintrag Kunden steht in einer zweiten uses-Klausel; die IDE pflegt nur die erste',
    mFindings[0].Message);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.CasesOptionLimits;
const
  cBad =
    'program Anders;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms;'#13#10 +
    'begin'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  Assert.AreEqual(3, Integer(Length(Layout(cBad))), 'name, resource, initialize');
  mFindings := RunLayout(cDprFile, cBad, '{"rules": {"project-source-layout": {"cases": ["resource"]}}}', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('{$R *.res} fehlt: keine Versionsinfo und kein Symbol', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.DunitxRunnerOnlyBasicCases;
const
  cRunner =
    'program Tests;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  DUnitX.TestFramework;'#13#10 +
    'begin'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunLayout('C:\P\Tests.dpr', cRunner, '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('{$R *.res} fehlt: keine Versionsinfo und kein Symbol', mFindings[0].Message);
  mFindings := RunLayout('C:\P\Dienst.dpr', StringReplace(StringReplace(cRunner, 'DUnitX.TestFramework',
    'Vcl.SvcMgr', []), 'program Tests', 'program Dienst', []), '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'Dienst: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.LiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Anders.dpr', cLayoutGood, '', True))), 'nur projektweit');
end;

procedure TProjectSourceLayoutTests.NameFromInvalidFileNameSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Mein-Tool.dpr', cLayoutGood, '', False))), 'Bindestrich');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\1Kasse.dpr', cLayoutGood, '', False))), 'Ziffer vorn');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Meine Kasse.dpr', cLayoutGood, '', False))), 'Leerzeichen');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Kasse..Neu.dpr', cLayoutGood, '', False))), 'leerer Teil');
  Assert.AreEqual(1, Integer(Length(RunLayout('C:\P\Kasse.Neu.dpr', cLayoutGood, '', False))), 'Punkte erlaubt');
end;

procedure TProjectSourceLayoutTests.RegionWithResTextNotResource;
begin
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$REGION ''x.res''}'#13#10 +
    '{$ENDREGION}', [])))), 'REGION');
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$RANGECHECKS ON} // a.res',
    [])))), 'RANGECHECKS');
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$R'#9'*.res}', [])))),
    'Tabulator');
end;

{ TSearchPathInvalidTests }

const
  // Zeile 21: Suchpfad der Basis, 22: Include-Pfad der Basis, 25: Suchpfad von Debug (Cfg_1).
  cPathDproj =
    '<Project>'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '        <Cfg_1>true</Cfg_1>'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '        <Cfg_2>true</Cfg_2>'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '        <DCC_UnitSearchPath>%s</DCC_UnitSearchPath>'#13#10 +
    '        <DCC_IncludePath>%s</DCC_IncludePath>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '        <DCC_UnitSearchPath>%s</DCC_UnitSearchPath>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)">'#13#10 +
    '            <MainSource>MainSource</MainSource>'#13#10 +
    '        </DelphiCompile>'#13#10 +
    '        <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '    <ProjectExtensions><BorlandProject><Platforms><Platform value="Win32">True</Platform></Platforms>' +
    '</BorlandProject></ProjectExtensions>'#13#10 +
    '</Project>';

function PathDproj(const ABase, AInclude, ADebug: string): string;
begin
  Result := Format(cPathDproj, [ABase, AInclude, ADebug]);
end;

/// <summary>Prüft cProgram gegen ADproj ('' = keine .dproj); Ordner mit "alt" gibt es nicht.</summary>
function RunPaths(const ADproj, AConfig: string; ALive: Boolean): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mRule: TSearchPathInvalidRule;
  mIntf: IRule;
begin
  mRule := TSearchPathInvalidRule.Create;
  mIntf := mRule;
  mRule.DirectoryExists :=
    function(AName: string): Boolean
    begin
      Result := Pos('alt', LowerCase(AName)) = 0;
    end;
  mContext := Default(TRuleContext);
  mContext.FileName := cDprFile;
  mContext.RelativePath := ExtractFileName(cDprFile);
  mContext.Text := cProgram;
  mContext.ProjectFiles := NewFiles([], ADproj, True);
  mContext.Live := ALive;
  mContext.InactiveRanges := TInactiveRegions.Ranges(cProgram, nil);
  Result := TRuleAssert.ContextFindings(mIntf, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Paths(const ABase, AInclude, ADebug: string): TArray<TRuleFinding>;
begin
  Result := RunPaths(PathDproj(ABase, AInclude, ADebug), '', False);
end;

procedure TSearchPathInvalidTests.DuplicateInGroup;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('..\Common;..\Lib;..\Common;$(DCC_UnitSearchPath)', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 21: DCC_UnitSearchPath nennt ..\Common doppelt (wie Zeile 21; Debug Win32, ' +
    'Release Win32)', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line, 'am Kopf der .dpr');
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(TSearchPathInvalidRule.cRuleId, mFindings[0].RuleId);
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.DuplicateViaInheritance;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('..\Common;$(DCC_UnitSearchPath)', '', '..\Common;$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 25: DCC_UnitSearchPath nennt ..\Common doppelt (wie Zeile 21; Debug Win32)',
    mFindings[0].Message);
  mFindings := Paths('..\Common;$(DCC_UnitSearchPath)', '', '..\Common');
  Assert.AreEqual(0, Integer(Length(mFindings)), 'ohne geerbten Wert ersetzt Debug die Liste: ' +
    TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.SpellingsCountAsDuplicate;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('..\Common;..\common\;../Common;C:\Common;Src;.\Src\Neu\..', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(4, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(mFindings[0].Message, '..\common\ doppelt');
  Assert.Contains(mFindings[3].Message, '.\Src\Neu\.. doppelt');
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.MissingFolder;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('..\Lib;..\Alt\Lib', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('.dproj Zeile 21: DCC_UnitSearchPath nennt ..\Alt\Lib, den Ordner C:\Alt\Lib gibt es nicht ' +
    '(Debug Win32, Release Win32)', mFindings[0].Message);
  mFindings := Paths('..\Alt\$(Platform)\$(Config)\Dcu;..\Alt\$(Config)', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(0, Integer(Length(mFindings)), 'Bauausgabe entsteht erst beim Bau: ' +
    TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.UnresolvedMacroSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('$(BDS)\Alt;$(Fehlt)\Alt;$(Fehlt)\Alt', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TSearchPathInvalidTests.InheritedTokenSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('$(DCC_UnitSearchPath);Src', '$(DCC_IncludePath)', '$(DCC_UnitSearchPath);$(DCC_UnitSearchPath)');
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TSearchPathInvalidTests.FixRemovesEntry;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Paths('..\Common;..\Lib;..\Common;$(DCC_UnitSearchPath)', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(cDprojFile, mFix.FileName);
  Assert.AreEqual(1, Integer(Length(mFix.Edits)));
  Assert.AreEqual('', mFix.Edits[0].NewText);
  Assert.AreEqual(20, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(45, mFix.Edits[0].Range.StartPos.Character, 'zweites ..\Common');
  Assert.AreEqual(55, mFix.Edits[0].Range.EndPos.Character, 'samt folgendem ;');
  mFindings := Paths('..\Lib;..\Alt\Lib', '', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(34, mFix.Edits[0].Range.StartPos.Character, 'letzter Eintrag samt vorigem ;');
  Assert.AreEqual(45, mFix.Edits[0].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.PathsOption;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('Src', 'Alt', '$(DCC_UnitSearchPath)');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(mFindings[0].Message, 'Zeile 22: DCC_IncludePath');
  mFindings := RunPaths(PathDproj('Src', 'Alt', '$(DCC_UnitSearchPath)'),
    '{"rules": {"search-path-invalid": {"paths": ["DCC_UnitSearchPath"]}}}', False);
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
end;

procedure TSearchPathInvalidTests.PathsOptionResourceAndObjPath;
const
  cExtra = 'Src</DCC_IncludePath><DCC_ResourcePath>AltRes</DCC_ResourcePath><DCC_ObjPath>AltObj</DCC_ObjPath>' +
    '<DCC_IncludePath>Inc';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Paths('Src', cExtra, '$(DCC_UnitSearchPath)');
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(TRuleAssert.LineMessages(mFindings), 'DCC_ResourcePath nennt AltRes');
  Assert.Contains(TRuleAssert.LineMessages(mFindings), 'DCC_ObjPath nennt AltObj');
  mFindings := RunPaths(PathDproj('Src', cExtra, '$(DCC_UnitSearchPath)'),
    '{"rules": {"search-path-invalid": {"paths": ["DCC_ObjPath"]}}}', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(mFindings[0].Message, 'DCC_ObjPath nennt AltObj');
  mFindings := nil;
end;

procedure TSearchPathInvalidTests.NoDprojOrLiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunPaths('', '', False))), 'ohne .dproj');
  Assert.AreEqual(0, Integer(Length(RunPaths(PathDproj('Alt', '', ''), '', True))), 'Live');
  Assert.AreEqual(1, Integer(Length(RunPaths(PathDproj('Alt', '', ''), '', False))), 'Gegenprobe');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectUnitNotListedTests);
  TDUnitX.RegisterTestFixture(TProjectUnitOrphanTests);
  TDUnitX.RegisterTestFixture(TProjectFilesOutOfSyncTests);
  TDUnitX.RegisterTestFixture(TProjectSourceLayoutTests);
  TDUnitX.RegisterTestFixture(TSearchPathInvalidTests);

end.
