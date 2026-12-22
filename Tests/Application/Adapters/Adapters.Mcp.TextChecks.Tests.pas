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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Mcp.Contract.TextChecks,
  Rules.Contract.Api,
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
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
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
  mAdapter := TMcpTextChecksAdapter.Create(mRules);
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
  mAdapter := TMcpTextChecksAdapter.Create(mRules);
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
  mAdapter := TMcpTextChecksAdapter.Create(mRules);
  mIndex := TSymbolIndex.Create;
  mFindings := mAdapter.CheckOver(mIndex, TArray<string>.Create('a', 'b'), 'C:\P\U.pas', 'U.pas', 'unit U;', TServerSettings.Default);
  Assert.AreSame(mIndex, mFake.Index);
  Assert.AreEqual('a,b', mFake.Rules);
  Assert.AreEqual('U.pas', mFake.RelativePath);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('fake-rule', mFindings[0].RuleId);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTextChecksAdapterTests);

end.
