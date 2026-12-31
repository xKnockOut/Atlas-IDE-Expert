unit Rules.Internals.Builtin.ProjectUnits.Tests;

// Tests der Regel project-unit-not-listed (#3123): Units aus dem Projektordner,
// die das Programm über uses erreicht, die aber weder in der .dpr noch in der
// .dproj stehen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Contract;

type
  [TestFixture]
  TProjectUnitsRuleTests = class
  public
    [Test]
    procedure ReachedUnitNotListed;
    [Test]
    procedure FixAddsToBothFiles;
    [Test]
    procedure ListedInOneFileIsSilent;
    [Test]
    procedure UnitOutsideProjectFolderIsSilent;
    [Test]
    procedure ChainOverSeveralSteps;
    [Test]
    procedure EntryWithoutPathFoundByName;
    [Test]
    procedure UnindexedUnitsReadFromDisk;
    [Test]
    procedure InactiveEntryOfIndexedUnitIsSilent;
    [Test]
    procedure SilentLiveIncompleteAndForPackages;
    [Test]
    procedure OrphanFilesReported;
    [Test]
    procedure OrphanScopeAndIgnore;
    [Test]
    procedure RuleIsRegistered;
  end;

type
  /// <summary>Uses-Graph aus Kanten "Quelle -> Ziel"; Units mit "Lib." vorn liegen in C:\Lib, mit "Lib2." in
  /// C:\Lib2, alle übrigen im Projektordner C:\P (mit "Sub." vorn in C:\P\Sub).</summary>
  TGraphFiles = class(TInterfacedObject, IProjectGroupFiles)
  private
    FEdges: TArray<TGroupUsesEdge>;
    FComplete: Boolean;
    FTexts: TArray<string>;
    FProjects: TArray<string>;
    FTestProject: Boolean;
  public
    constructor Create(const AEdges: TArray<string>; AComplete: Boolean);
    /// <summary>Texte als "Unit=Quelltext"; ReadText liefert sie für die Datei der Unit.</summary>
    property Texts: TArray<string> read FTexts write FTexts;
    /// <summary>Quelltexte eines weiteren Projekts der Gruppe.</summary>
    property Projects: TArray<string> read FProjects write FProjects;
    /// <summary>Das Projekt aus Projects ist ein Testprojekt.</summary>
    property TestProject: Boolean read FTestProject write FTestProject;
    function Complete(out AReason: string): Boolean;
    function ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
    function NameIn(const AFileName, AName: string): TNameAnswer;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function UsesPath(const AFromUnit, AToFile: string; AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
    function UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
    function UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
  end;

const
  /// <summary>Die .dpr Kasse.dpr im Projektordner C:\P.</summary>
  cProgram =
    'program Kasse;'#10 +
    'uses'#10 +
    '  Vcl.Forms,'#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#10 +
    '{$R *.res}'#10 +
    'begin'#10 +
    'end.';
  /// <summary>DCCReference von Haupt.pas in der Kasse.dproj.</summary>
  cHaupt = '        <DCCReference Include="Haupt.pas"><Form>frmHaupt</Form></DCCReference>'#10;

type
  /// <summary>Ändert den Kontext, bevor die Regeln laufen (Dienste der Regel, weitere Dateien).</summary>
  TAdjustContext = reference to procedure(var AContext: TRuleContext);

/// <summary>Datei der Unit im Modell von TGraphFiles.</summary>
function UnitFile(const AUnit: string): string;
/// <summary>Läuft ARules über die .dpr ASource (Datei AFileName in C:\P), die .dproj AProject und den Uses-Graphen
/// AFiles; AAdjust (nil = keine) ändert den Kontext vorher.</summary>
function RunRulesWith(const ARules: TArray<IRule>; const ASource, AFileName, AProject: string;
  const AFiles: IProjectGroupFiles; ALive: Boolean; const AAdjust: TAdjustContext): TArray<TRuleFinding>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Rules.Internals.Trees,
  Rules.Internals.Engine,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.ProjectUnits,
  Rules.Internals.Builtin.ProjectFiles.Tests,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Severity.Contract;

function UnitFile(const AUnit: string): string;
begin
  if AUnit.EndsWith('.json') then
  begin
    Exit('C:\P\' + AUnit);
  end;
  if AUnit.StartsWith('Lib.') then
  begin
    Exit('C:\Lib\' + AUnit + '.pas');
  end;
  if AUnit.StartsWith('Lib2.') then
  begin
    Exit('C:\Lib2\' + AUnit + '.pas');
  end;
  if AUnit.StartsWith('Sub.') then
  begin
    Exit('C:\P\Sub\' + AUnit + '.pas');
  end;
  Result := 'C:\P\' + AUnit + '.pas';
end;

constructor TGraphFiles.Create(const AEdges: TArray<string>; AComplete: Boolean);
var
  mEntry: string;
  mEdge: TGroupUsesEdge;
begin
  inherited Create;
  FComplete := AComplete;
  for mEntry in AEdges do
  begin
    mEdge := Default(TGroupUsesEdge);
    mEdge.SourceUnit := Trim(Copy(mEntry, 1, Pos('->', mEntry) - 1));
    mEdge.TargetUnit := Trim(Copy(mEntry, Pos('->', mEntry) + 2, MaxInt));
    mEdge.SourceFileName := UnitFile(mEdge.SourceUnit);
    mEdge.TargetFileName := UnitFile(mEdge.TargetUnit);
    FEdges := FEdges + [mEdge];
  end;
end;

function TGraphFiles.Complete(out AReason: string): Boolean;
begin
  AReason := 'Index läuft';
  Result := FComplete;
end;

function TGraphFiles.ProjectsOf(const AFileName: string; AWholeGroup: Boolean): TArray<TGroupProject>;
var
  mProject: TGroupProject;
begin
  Result := nil;
  if FProjects <> nil then
  begin
    mProject := Default(TGroupProject);
    mProject.Sources := FProjects;
    mProject.IsTest := FTestProject;
    Result := [mProject];
  end;
end;

function TGraphFiles.NameIn(const AFileName, AName: string): TNameAnswer;
begin
  Result := TNameAnswer.Unknown;
end;

function TGraphFiles.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mEntry: string;
begin
  for mEntry in FTexts do
  begin
    if SameText(UnitFile(Copy(mEntry, 1, Pos('=', mEntry) - 1)), AFileName) then
    begin
      AText := Copy(mEntry, Pos('=', mEntry) + 1, MaxInt);
      Exit(True);
    end;
  end;
  AText := '';
  Result := False;
end;

function TGraphFiles.UsesPath(const AFromUnit, AToFile: string; AInterfaceOnly: Boolean): TArray<TGroupUsesStep>;
begin
  Result := nil;
end;

function TGraphFiles.UsedBy(const AFileName: string; out AUsers: TArray<TGroupUsesStep>): Boolean;
begin
  AUsers := nil;
  Result := False;
end;

function TGraphFiles.UsesDerived(const AKey: string; const ADerive: TGroupUsesDerive): IInterface;
begin
  Result := ADerive(FEdges);
end;

function RunRulesWith(const ARules: TArray<IRule>; const ASource, AFileName, AProject: string;
  const AFiles: IProjectGroupFiles; ALive: Boolean; const AAdjust: TAdjustContext): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(ASource);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := AFileName;
    mContext.UnitName := ChangeFileExt(AFileName, '');
    mContext.Text := ASource;
    mContext.Tree := mTree;
    mContext.FileName := 'C:\P\' + AFileName;
    mContext.Live := ALive;
    mContext.ProjectFiles := AFiles;
    mContext.FileExists :=
      function(const AName: string): Boolean
      begin
        Result := not AName.Contains('System.') and not AName.EndsWith('Fehlt.pas');
      end;
    mContext.ReadFile :=
      function(const AName: string; out AData: TBytes): Boolean
      begin
        Result := SameText(AName, ChangeFileExt(AFileName, '.dproj'));
        AData := TEncoding.UTF8.GetBytes(AProject);
      end;
    if Assigned(AAdjust) then
    begin
      AAdjust(mContext);
    end;
    Result := TRuleEngine.Run(ARules, TServerSettings.Default, mContext);
  finally
    mTree.Free;
  end;
end;

function RunWith(const ASource, AFileName, AProject: string; const AFiles: IProjectGroupFiles;
  ALive: Boolean): TArray<TRuleFinding>;
begin
  Result := RunRulesWith(TArray<IRule>.Create(TProjectUnitNotListedRule.Create), ASource, AFileName, AProject, AFiles,
    ALive, nil);
end;

function Run(const ASource, AProject: string; const AEdges: TArray<string>): TArray<TRuleFinding>;
var
  mFiles: IProjectGroupFiles;
begin
  mFiles := TGraphFiles.Create(AEdges, True);
  Result := RunWith(ASource, 'Kasse.dpr', AProject, mFiles, False);
end;

function RunOrphans(const AFiles: IProjectGroupFiles; const AOptions: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mIssues: TArray<TConfigurationIssue>;
  mProject: string;
begin
  mProject := KasseProject(cHaupt + '        <DCCReference Include="Eingetragen.pas"/>'#10);
  mTree := TPascalParser.Parse(cProgram);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Kasse.dpr';
    mContext.UnitName := 'Kasse';
    mContext.Text := cProgram;
    mContext.Tree := mTree;
    mContext.FileName := 'C:\P\Kasse.dpr';
    mContext.ProjectFiles := AFiles;
    mContext.ReadFile :=
      function(const AName: string; out AData: TBytes): Boolean
      begin
        Result := SameText(AName, 'Kasse.dproj');
        AData := TEncoding.UTF8.GetBytes(mProject);
      end;
    mContext.ListUnits :=
      function(const AFolder: string): TArray<string>
      begin
        Result := TArray<string>.Create('C:\P\Haupt.pas', 'C:\P\Kunden.pas', 'C:\P\Eingetragen.pas',
          'C:\P\Alt.pas', 'C:\P\Fremd\Lib.pas', 'C:\P\Haupt.Tests.pas', 'C:\P\Hilfe.pas');
      end;
    Result := TRuleEngine.Run([IRule(TProjectUnitOrphanRule.Create)], TConfigurationParser.Parse(
      '{"rules": {"project-unit-orphan": {"severity": "hint"' + AOptions + '}}}', mIssues), mContext);
  finally
    mTree.Free;
  end;
end;

{ TProjectUnitsRuleTests }

procedure TProjectUnitsRuleTests.ReachedUnitNotListed;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(cProgram, KasseProject(cHaupt), TArray<string>.Create('Haupt -> Kunden.Daten',
    'Haupt -> Lib.Werkzeug'));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(1, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('3:2 "Kunden.Daten" (Kunden.Daten.pas) wird über Haupt → Kunden.Daten erreicht, ' +
    'steht aber weder in Kasse.dpr noch in Kasse.dproj.'), mText);
  Assert.AreEqual(cProjectUnitNotListedRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
end;

procedure TProjectUnitsRuleTests.FixAddsToBothFiles;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
  mText: string;
begin
  mFindings := Run(cProgram, KasseProject(cHaupt), TArray<string>.Create('Haupt -> Sub.Kunden'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('', mFix.FileName);
  mText := TTestEdits.Apply(cProgram, mFix.Edits);
  Assert.IsTrue(mText.Contains('  Haupt in ''Haupt.pas'' {frmHaupt},'#10'  Sub.Kunden in ''Sub\Sub.Kunden.pas'';'), mText);
  Assert.AreEqual(1, Integer(Length(mFix.OtherFiles)));
  Assert.AreEqual('C:\P\Kasse.dproj', mFix.OtherFiles[0].FileName);
  Assert.AreEqual(KasseProject(cHaupt), mFix.OtherFiles[0].BaseText);
  mText := TTestEdits.Apply(KasseProject(cHaupt), mFix.OtherFiles[0].Edits);
  Assert.IsTrue(mText.Contains('</DCCReference>'#10'        <DCCReference Include="Sub\Sub.Kunden.pas"/>'#10'    </ItemGroup>'), mText);
end;

procedure TProjectUnitsRuleTests.ListedInOneFileIsSilent;
begin
  // Nur in der .dproj bzw. nur in der .dpr: das meldet project-files-out-of-sync.
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram,
    KasseProject(cHaupt + '        <DCCReference Include="Kunden.Daten.pas"/>'#10),
    TArray<string>.Create('Haupt -> Kunden.Daten'))));
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram.Replace('{frmHaupt};',
    '{frmHaupt},'#10'  Kunden.Daten in ''Kunden.Daten.pas'';'), KasseProject(cHaupt),
    TArray<string>.Create('Haupt -> Kunden.Daten'))));
end;

procedure TProjectUnitsRuleTests.UnitOutsideProjectFolderIsSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram, KasseProject(cHaupt),
    TArray<string>.Create('Haupt -> Lib.Werkzeug', 'Lib.Werkzeug -> Lib.Basis'))));
end;

procedure TProjectUnitsRuleTests.ChainOverSeveralSteps;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  // Auch über eine Unit außerhalb des Projektordners: der Compiler sucht die nächste wieder im Projekt.
  mFindings := Run(cProgram, KasseProject(cHaupt), TArray<string>.Create('Haupt -> Kunden', 'Kunden -> Lib.Werkzeug',
    'Lib.Werkzeug -> Druck', 'Druck -> Haupt'));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('3:2 "Kunden" (Kunden.pas) wird über Haupt → Kunden erreicht'), mText);
  Assert.IsTrue(mText.Contains('3:2 "Druck" (Druck.pas) wird über Haupt → Kunden → Lib.Werkzeug → Druck erreicht'),
    mText);
end;

procedure TProjectUnitsRuleTests.EntryWithoutPathFoundByName;
var
  mText: string;
begin
  // "Haupt" ohne in: die Datei aus dem Graphen; die Unit selbst steht in der .dpr.
  mText := TRuleAssert.PositionMessages(Run(cProgram.Replace(' in ''Haupt.pas'' {frmHaupt}', ''), KasseProject(''),
    TArray<string>.Create('Haupt -> Kunden')));
  Assert.IsTrue(mText.Contains('"Kunden" (Kunden.pas) wird über Haupt → Kunden erreicht'), mText);
  Assert.IsFalse(mText.Contains('"Haupt"'), mText);
end;

procedure TProjectUnitsRuleTests.UnindexedUnitsReadFromDisk;
var
  mFiles: TGraphFiles;
  mHold: IProjectGroupFiles;
  mText: string;
begin
  // Kunden und Druck stehen nicht im Index (kein Eintrag im Projekt): uses aus dem Text, Datei im Projektordner.
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Lib.Werkzeug'), True);
  mHold := mFiles;
  mFiles.Texts := TArray<string>.Create(
    'Haupt=unit Haupt; interface uses System.SysUtils, Lib.Werkzeug, Kunden; implementation end.',
    'Kunden=unit Kunden; interface implementation uses Druck, Fehlt; end.');
  mText := TRuleAssert.PositionMessages(RunWith(cProgram, 'Kasse.dpr', KasseProject(cHaupt), mHold, False));
  Assert.IsTrue(mText.Contains('"Kunden" (Kunden.pas) wird über Haupt → Kunden erreicht'), mText);
  Assert.IsTrue(mText.Contains('"Druck" (Druck.pas) wird über Haupt → Kunden → Druck erreicht'), mText);
  Assert.IsFalse(mText.Contains('SysUtils'), mText);
  Assert.IsFalse(mText.Contains('Fehlt'), mText);
  Assert.IsFalse(mText.Contains('Werkzeug"'), mText);
end;

procedure TProjectUnitsRuleTests.InactiveEntryOfIndexedUnitIsSilent;
var
  mFiles: TGraphFiles;
  mHold: IProjectGroupFiles;
begin
  // Der Graph kennt Haupt und Kunden, verbindet sie aber nicht: der Eintrag steht in einem inaktiven Zweig.
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Lib.Werkzeug', 'Kunden -> Lib.Werkzeug'), True);
  mHold := mFiles;
  mFiles.Texts := TArray<string>.Create(
    'Haupt=unit Haupt; interface uses Lib.Werkzeug {$IFDEF LINUX}, Kunden{$ENDIF}; implementation end.');
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunWith(cProgram, 'Kasse.dpr', KasseProject(cHaupt), mHold, False)));
end;

procedure TProjectUnitsRuleTests.SilentLiveIncompleteAndForPackages;
var
  mFiles: IProjectGroupFiles;
begin
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Kunden'), True);
  Assert.AreEqual(0, Integer(Length(RunWith(cProgram, 'Kasse.dpr', KasseProject(cHaupt), mFiles, True))));
  Assert.AreEqual(0, Integer(Length(RunWith(cProgram, 'Kasse.dpr', KasseProject(cHaupt), nil, False))));
  Assert.AreEqual(0, Integer(Length(RunWith('package Kasse;'#10'contains'#10'  Haupt in ''Haupt.pas'';'#10'end.',
    'Kasse.dpk', KasseProject(cHaupt).Replace('Kasse.dpr', 'Kasse.dpk'), mFiles, False))));
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Kunden'), False);
  Assert.AreEqual(0, Integer(Length(RunWith(cProgram, 'Kasse.dpr', KasseProject(cHaupt), mFiles, False))));
end;

procedure TProjectUnitsRuleTests.OrphanFilesReported;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
  mFiles: TGraphFiles;
  mHold: IProjectGroupFiles;
begin
  // Haupt erreicht Kunden; Eingetragen steht nur in der .dproj (unbenutzt: das wäre unused-unit); das Testprojekt
  // der Gruppe nennt Haupt.Tests, das Hilfe verwendet.
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Kunden', 'Haupt.Tests -> Hilfe'), True);
  mHold := mFiles;
  mFiles.Projects := TArray<string>.Create('C:\P\Haupt.Tests.pas');
  mFindings := RunOrphans(mHold, '');
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('0:8 "Alt.pas" im Projektordner wird nicht erreicht und steht weder in Kasse.dpr ' +
    'noch in Kasse.dproj.'), mText);
  Assert.IsTrue(mText.Contains('"Fremd\Lib.pas"'), mText);
  Assert.AreEqual(cProjectUnitOrphanRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
end;

procedure TProjectUnitsRuleTests.OrphanScopeAndIgnore;
var
  mText: string;
  mFiles: TGraphFiles;
  mHold: IProjectGroupFiles;
begin
  mFiles := TGraphFiles.Create(TArray<string>.Create('Haupt -> Kunden', 'Haupt.Tests -> Hilfe'), True);
  mHold := mFiles;
  mFiles.Projects := TArray<string>.Create('C:\P\Haupt.Tests.pas');
  // Nur das eigene Projekt: die Dateien des Testprojekts zählen dann als verwaist.
  mText := TRuleAssert.PositionMessages(RunOrphans(mHold, ', "scope": "project", "ignore": ["Fremd/**"]'));
  Assert.IsTrue(mText.Contains('"Haupt.Tests.pas"'), mText);
  Assert.IsTrue(mText.Contains('"Hilfe.pas"'), mText);
  Assert.IsTrue(mText.Contains('"Alt.pas"'), mText);
  Assert.IsFalse(mText.Contains('Fremd'), mText);
  Assert.IsFalse(mText.Contains('Kunden'), mText);
end;

procedure TProjectUnitsRuleTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound, mOrphan: Boolean;
begin
  mFound := False;
  mOrphan := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cProjectUnitNotListedRuleId);
    mOrphan := mOrphan or (mRule.Descriptor.Id = cProjectUnitOrphanRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(mOrphan);
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectUnitsRuleTests);

end.
