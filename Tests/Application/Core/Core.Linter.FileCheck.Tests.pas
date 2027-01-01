unit Core.Linter.FileCheck.Tests;

// Prüfung einer Datei, gemeinsam für --check und die Prüfung der Änderungen (#2585): Pfade für Regeln und Baseline,
// Projekt und Gedächtnis der Regeln, Treffer ohne die der Baseline.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Pascal.Contract,
  Core.Linter.FileCheck,
  Core.Linter.Host;

type
  [TestFixture]
  TLinterFileCheckTests = class
  private
    FFolder: string;
    /// <summary>Was die nachgestellte Regelprüfung zuletzt bekam.</summary>
    FRulePath: string;
    FProject: TCheckProject;
    FSource: TPascalSource;
    /// <summary>Voller Pfad zu AName (mit "/") unter dem Ordner des Tests.</summary>
    function Path(const AName: string): string;
    /// <summary>Legt AName mit AText an.</summary>
    procedure WriteFile(const AName, AText: string);
    /// <summary>Regelprüfung, die sich ihre Eingaben merkt und einen Treffer in Zeile 1 meldet.</summary>
    function Rules: TCoreLinterCheckText;
    /// <summary>Übernimmt die Eingaben der Regelprüfung.</summary>
    procedure Remember(const ARulePath: string; const AProject: TCheckProject; const ASource: TPascalSource);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PathsAreRelativeToTheRoot;
    /// <summary>Regeln bekommen den Pfad relativ zur atlas.json, das Projekt mit dem Gedächtnis des Laufs und die
    /// Symbole der Quelle.</summary>
    [Test]
    procedure RulesSeePathProjectAndMemory;
    /// <summary>Package und Formulare kommen aus den Dateien des Ziels, Index und Projekt aus Projects.</summary>
    [Test]
    procedure ProjectComesFromFilesAndIndex;
    /// <summary>Den Leser für Formulare bekommt das Projekt der Datei; ohne ihn gilt die Platte.</summary>
    [Test]
    procedure FormReaderGoesToTheProject;
    [Test]
    procedure WithoutBaselineAllFindingsAreNew;
    [Test]
    procedure BaselineHidesKnownFindings;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Checks.Memory,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Tests.TempFolder,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Findings.Contract.Scopes;

/// <summary>Treffer der Regel ARuleId in Zeile ALine (ab 0).</summary>
function FindingAt(const ARuleId: string; ALine: Integer): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Message := 'Treffer ' + ARuleId;
  Result.Severity := TRuleSeverity.Warning;
  Result.Range.StartPos.Line := ALine;
  Result.Range.EndPos.Line := ALine;
  Result.Range.EndPos.Character := 1;
end;

{ TLinterFileCheckTests }

function TLinterFileCheckTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TLinterFileCheckTests.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText, TEncoding.UTF8);
end;

procedure TLinterFileCheckTests.Remember(const ARulePath: string; const AProject: TCheckProject;
  const ASource: TPascalSource);
begin
  FRulePath := ARulePath;
  FProject := AProject;
  FSource := ASource;
end;

function TLinterFileCheckTests.Rules: TCoreLinterCheckText;
begin
  Result :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      AScopes := TFindingScopeReader.FromTree(nil);
      Remember(ARelativePath, AProject, ASource);
      Result := [FindingAt('probe', 0)];
    end;
end;

procedure TLinterFileCheckTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-file-check-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TLinterFileCheckTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FRulePath := '';
  FProject := Default(TCheckProject);
  FSource := Default(TPascalSource);
end;

procedure TLinterFileCheckTests.PathsAreRelativeToTheRoot;
var
  mCheck: TLinterFileCheck;
begin
  mCheck := Default(TLinterFileCheck);
  mCheck.Root := FFolder;
  Assert.AreEqual(StringReplace('Src/A.pas', '/', PathDelim, []), mCheck.PathOf(Path('Src/A.pas')));
end;

procedure TLinterFileCheckTests.RulesSeePathProjectAndMemory;
var
  mCheck: TLinterFileCheck;
  mScopes: TFindingScopes;
  mFindings: TArray<TRuleFinding>;
begin
  mCheck := Default(TLinterFileCheck);
  // Ziel ist ein Unterordner, die atlas.json liegt darüber.
  mCheck.Root := Path('Src');
  mCheck.RulesRoot := FFolder;
  mCheck.Settings := TServerSettings.Default;
  mCheck.Memory := TCheckRunMemory.Create;
  mFindings := mCheck.Findings(Rules(), Path('Src/A.pas'), 'unit A;',
    TPascalSource.Create(Path('Src/A.pas'), ['PROBE'], nil), mScopes);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(StringReplace('Src/A.pas', '/', PathDelim, []), FRulePath);
  Assert.AreEqual(FRulePath, mCheck.RulePathOf(Path('Src/A.pas')));
  Assert.AreEqual(Path('Src/A.pas'), FProject.FileName);
  Assert.AreSame(mCheck.Memory, FProject.Services.Memory);
  Assert.AreEqual('PROBE', FSource.Defines[0]);
end;

procedure TLinterFileCheckTests.ProjectComesFromFilesAndIndex;
var
  mCheck: TLinterFileCheck;
  mScopes: TFindingScopes;
  mAsked: string;
begin
  WriteFile('Kern.dpk', 'package Kern;'#10'contains'#10'  A in ''A.pas'';'#10'end.');
  WriteFile('Kasse.dpr', 'program Kasse;'#10'uses Vcl.Forms, Haupt in ''Haupt.pas'' {Form1};'#10'begin'#10 +
    '  Application.CreateForm(TForm1, Form1);'#10'end.');
  mCheck := Default(TLinterFileCheck);
  mCheck.Root := FFolder;
  mCheck.RulesRoot := FFolder;
  mCheck.TakeFiles([Path('A.pas'), Path('Kern.dpk'), Path('Kasse.dpr')], nil);
  mCheck.Findings(Rules(), Path('A.pas'), '', Default(TPascalSource), mScopes);
  Assert.AreEqual('Kern', FProject.Name);
  Assert.IsTrue(Assigned(FProject.ReadForm), 'Formulare kommen von der Platte');
  mCheck.Findings(Rules(), Path('Haupt.pas'), '', Default(TPascalSource), mScopes);
  Assert.AreEqual('Form1', FProject.AutoCreateForms[0]);
  mCheck.Projects :=
    function(const AFileName: string): TCheckProject
    begin
      mAsked := AFileName;
      Result := Default(TCheckProject);
      Result.Application := TApplicationKind.Console;
      Result.Name := 'Dienst';
    end;
  mCheck.Findings(Rules(), Path('A.pas'), '', Default(TPascalSource), mScopes);
  Assert.AreEqual(Path('A.pas'), mAsked);
  Assert.AreEqual('Dienst', FProject.Name);
  mCheck := Default(TLinterFileCheck);
  mAsked := '';
end;

procedure TLinterFileCheckTests.FormReaderGoesToTheProject;
var
  mCheck: TLinterFileCheck;
  mScopes: TFindingScopes;
  mText: string;
begin
  mCheck := Default(TLinterFileCheck);
  mCheck.Root := FFolder;
  mCheck.RulesRoot := FFolder;
  mCheck.Findings(Rules(), Path('A.pas'), '', Default(TPascalSource), mScopes);
  Assert.IsFalse(Assigned(FProject.ReadForm));
  mCheck.ReadForm :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := 'Editor ' + ExtractFileName(AFileName);
      Result := True;
    end;
  mCheck.Findings(Rules(), Path('A.pas'), '', Default(TPascalSource), mScopes);
  Assert.IsTrue(FProject.ReadForm(Path('A.dfm'), mText));
  Assert.AreEqual('Editor A.dfm', mText);
end;

procedure TLinterFileCheckTests.WithoutBaselineAllFindingsAreNew;
var
  mCheck: TLinterFileCheck;
  mMarks: TArray<TBaselineMark>;
begin
  mCheck := Default(TLinterFileCheck);
  Assert.AreEqual(1, Integer(Length(mCheck.NewFindings('A.pas', 'unit A;', TFindingScopeReader.FromTree(nil),
    [FindingAt('probe', 0)], mMarks))));
  Assert.AreEqual(0, Integer(Length(mMarks)));
end;

procedure TLinterFileCheckTests.BaselineHidesKnownFindings;
var
  mCheck: TLinterFileCheck;
  mMarks: TArray<TBaselineMark>;
  mSource: TBaselineSource;
  mNew: TArray<TRuleFinding>;
begin
  mSource := Default(TBaselineSource);
  mSource.Path := 'A.pas';
  mSource.Text := 'unit A;'#10'neu';
  mSource.Findings := [FindingAt('probe', 0)];
  mCheck := Default(TLinterFileCheck);
  mCheck.Baseline := TRuleBaseline.FromJson(TRuleBaseline.Build([mSource]));
  mNew := mCheck.NewFindings('A.pas', mSource.Text, TFindingScopeReader.FromTree(nil),
    [FindingAt('probe', 0), FindingAt('probe', 1)], mMarks);
  Assert.AreEqual(1, Integer(Length(mNew)));
  Assert.AreEqual(1, mNew[0].Range.StartPos.Line);
  Assert.AreEqual(2, Integer(Length(mMarks)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterFileCheckTests);

end.
