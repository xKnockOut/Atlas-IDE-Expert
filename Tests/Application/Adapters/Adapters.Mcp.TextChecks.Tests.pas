unit Adapters.Mcp.TextChecks.Tests;

// Tests für den Host-Adapter zwischen Mcp und Rules (Prüfung eines Textes): Datei, relativer Pfad, Text und
// Einstellungen gehen unverändert durch, die Treffer zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpTextChecksAdapterTests = class
  public
    [Test]
    procedure PassesArgumentsAndFindings;
    [Test]
    procedure PassesActions;
    /// <summary>CheckOver reicht den Index, die Regeln und die Treffer durch (#3637).</summary>
    [Test]
    procedure PassesIndexOfCheckOver;
    /// <summary>Ein Lauf über das Projekt öffnet und schließt den Befund-Cache und prüft über ihn (#3957).</summary>
    [Test]
    procedure ProjectRunFramesTheFindingsCache;
    /// <summary>Ohne Befund-Cache prüft der Lauf jede Datei wie einzeln.</summary>
    [Test]
    procedure ProjectRunWorksWithoutCache;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Mcp.Contract.TextChecks,
  Rules.Contract.Api,
  Adapters.Checks.ProjectFindings,
  Adapters.Mcp.TextChecks;

type
  /// <summary>Merkt die Eingaben und meldet einen festen Treffer.</summary>
  TFakeTextChecks = class(TInterfacedObject, IRuleTextChecks)
  public
    FileName: string;
    RelativePath: string;
    Text: string;
    Project: string;
    StartLine: Integer;
    Index: ISymbolIndex;
    Rules: string;
    /// <summary>Zahl der Prüfungen über CheckStored.</summary>
    Stored: Integer;
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function CheckStored(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

  /// <summary>Befund-Cache, der die Aufrufe mitschreibt.</summary>
  TFakeFindings = class(TInterfacedObject, IFindingsStore, IProjectFindingsCache)
  public
    Calls: string;
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
    procedure BeginRun(ARun: Integer);
    procedure Invalidate;
    procedure Prepare;
    procedure EndRun(ARun: Integer);
    procedure Forget;
    procedure Cancel;
    procedure Close;
  end;

function TFakeFindings.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
begin
  Calls := Calls + 'obtain ';
  Result := ARun(TFindingsCacheHit.None);
end;

procedure TFakeFindings.BeginRun(ARun: Integer);
begin
  Calls := Calls + 'begin' + IntToStr(ARun) + ' ';
end;

procedure TFakeFindings.Invalidate;
begin
  Calls := Calls + 'invalidate ';
end;

procedure TFakeFindings.Prepare;
begin
  Calls := Calls + 'prepare ';
end;

procedure TFakeFindings.EndRun(ARun: Integer);
begin
  Calls := Calls + 'end' + IntToStr(ARun) + ' ';
end;

procedure TFakeFindings.Forget;
begin
  Calls := Calls + 'forget ';
end;

procedure TFakeFindings.Cancel;
begin
  Calls := Calls + 'cancel ';
end;

procedure TFakeFindings.Close;
begin
  Calls := Calls + 'close ';
end;

function TFakeTextChecks.CheckStored(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Inc(Stored);
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

function TFakeTextChecks.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  FileName := AFileName;
  RelativePath := ARelativePath;
  Text := AText;
  Project := ASettings.Project;
  SetLength(Result, 1);
  Result[0] := Default(TRuleFinding);
  Result[0].RuleId := 'fake-rule';
  Result[0].Message := 'Treffer';
end;

function TFakeTextChecks.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName,
  ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Index := AIndex;
  Rules := string.Join(',', ARules);
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

function TFakeTextChecks.Actions(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings; const ARange: TTextRange): TArray<TCodeAction>;
begin
  FileName := AFileName;
  StartLine := ARange.StartPos.Line;
  SetLength(Result, 1);
  Result[0] := Default(TCodeAction);
  Result[0].Title := 'Korrektur';
end;

{ TMcpTextChecksAdapterTests }

procedure TMcpTextChecksAdapterTests.PassesArgumentsAndFindings;
var
  mFake: TFakeTextChecks;
  mRules: IRuleTextChecks;
  mAdapter: IMcpTextChecks;
  mSettings: TServerSettings;
  mFindings: TArray<TRuleFinding>;
begin
  mFake := TFakeTextChecks.Create;
  mRules := mFake;
  mAdapter := TMcpTextChecksAdapter.Create(mRules, nil);
  mSettings := TServerSettings.Default;
  mSettings.Project := 'P.dproj';
  mFindings := mAdapter.Check('C:\P\U.pas', 'U.pas', 'unit U;', mSettings);
  Assert.AreEqual('C:\P\U.pas', mFake.FileName);
  Assert.AreEqual('U.pas', mFake.RelativePath);
  Assert.AreEqual('unit U;', mFake.Text);
  Assert.AreEqual('P.dproj', mFake.Project);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('fake-rule', mFindings[0].RuleId);
  Assert.AreEqual('Treffer', mFindings[0].Message);
end;

procedure TMcpTextChecksAdapterTests.PassesActions;
var
  mFake: TFakeTextChecks;
  mRules: IRuleTextChecks;
  mAdapter: IMcpTextChecks;
  mActions: TArray<TCodeAction>;
begin
  mFake := TFakeTextChecks.Create;
  mRules := mFake;
  mAdapter := TMcpTextChecksAdapter.Create(mRules, nil);
  mActions := mAdapter.Actions('C:\P\U.pas', 'U.pas', 'unit U;', TServerSettings.Default,
    TTextRange.Create(3, 0, 3, 10));
  Assert.AreEqual('C:\P\U.pas', mFake.FileName);
  Assert.AreEqual(3, mFake.StartLine);
  Assert.AreEqual(1, Integer(Length(mActions)));
  Assert.AreEqual('Korrektur', mActions[0].Title);
end;

procedure TMcpTextChecksAdapterTests.PassesIndexOfCheckOver;
var
  mFake: TFakeTextChecks;
  mRules: IRuleTextChecks;
  mAdapter: IMcpTextChecks;
  mIndex: ISymbolIndex;
  mFindings: TArray<TRuleFinding>;
begin
  mFake := TFakeTextChecks.Create;
  mRules := mFake;
  mAdapter := TMcpTextChecksAdapter.Create(mRules, nil);
  mIndex := TSymbolIndex.Create;
  mFindings := mAdapter.CheckOver(mIndex, TArray<string>.Create('a', 'b'), 'C:\P\U.pas', 'U.pas', 'unit U;',
    TServerSettings.Default);
  Assert.AreSame(mIndex, mFake.Index);
  Assert.AreEqual('a,b', mFake.Rules);
  Assert.AreEqual('U.pas', mFake.RelativePath);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('fake-rule', mFindings[0].RuleId);
end;

procedure TMcpTextChecksAdapterTests.ProjectRunFramesTheFindingsCache;
var
  mFake: TFakeTextChecks;
  mRules: IRuleTextChecks;
  mCalls: TFakeFindings;
  mFindings: IProjectFindingsCache;
  mAdapter: IMcpTextChecks;
  mRun: Integer;
begin
  mFake := TFakeTextChecks.Create;
  mRules := mFake;
  mCalls := TFakeFindings.Create;
  mFindings := mCalls;
  mAdapter := TMcpTextChecksAdapter.Create(mRules, mFindings);
  mRun := mAdapter.BeginProject;
  Assert.AreEqual(1, Integer(Length(mAdapter.CheckInProject('C:\P\U.pas', 'U.pas', 'unit U;',
    TServerSettings.Default))));
  mAdapter.EndProject(mRun);
  mAdapter.EndProject(mAdapter.BeginProject);
  Assert.AreEqual('begin1 prepare end1 begin2 end2 ', mCalls.Calls);
  Assert.AreEqual(1, mFake.Stored);
  mAdapter.Check('C:\P\U.pas', 'U.pas', 'unit U;', TServerSettings.Default);
  Assert.AreEqual(1, mFake.Stored, 'einzelne Dateien nie über den Befund-Cache');
end;

procedure TMcpTextChecksAdapterTests.ProjectRunWorksWithoutCache;
var
  mRules: IRuleTextChecks;
  mAdapter: IMcpTextChecks;
  mRun: Integer;
begin
  mRules := TFakeTextChecks.Create;
  mAdapter := TMcpTextChecksAdapter.Create(mRules, nil);
  mRun := mAdapter.BeginProject;
  Assert.AreEqual(1, Integer(Length(mAdapter.CheckInProject('C:\P\U.pas', 'U.pas', 'unit U;',
    TServerSettings.Default))));
  mAdapter.EndProject(mRun);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTextChecksAdapterTests);

end.
