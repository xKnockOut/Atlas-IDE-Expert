unit Adapters.Lsp.BaselineCheck.Tests;

// Prüfung einer Datei für die Baseline: nur Quelltexte mit Regelumfeld und Pfad im Ordner.

interface

uses
  DUnitX.TestFramework,
  Rules.Contract.CheckContext;

type
  [TestFixture]
  TLspBaselineCheckAdapterTests = class
  private
    FRelativePath: string;
    FContexts: Integer;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function ContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ChecksSourcesInTheFolder;
    /// <summary>Andere Endungen kosten kein Regelumfeld.</summary>
    [Test]
    procedure SkipsOtherFiles;
    [Test]
    procedure SkipsFilesOutsideTheFolder;
  end;

implementation

uses
  Lsp.Contract.Baseline,
  Rules.Providers.Checks,
  Adapters.Lsp.BaselineCheck;

{ TLspBaselineCheckAdapterTests }

function TLspBaselineCheckAdapterTests.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := 'unit A;'#10'interface'#10'implementation'#10'end.';
  Result := True;
end;

function TLspBaselineCheckAdapterTests.ContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  Inc(FContexts);
  AContext := Default(TRuleCheckContext);
  AContext.RelativePath := FRelativePath;
  Result := True;
end;

procedure TLspBaselineCheckAdapterTests.TearDown;
begin
  FRelativePath := '';
  FContexts := 0;
end;

procedure TLspBaselineCheckAdapterTests.ChecksSourcesInTheFolder;
var
  mSource: ILspBaselineCheckSource;
  mCheck: TLspBaselineCheck;
begin
  FRelativePath := 'Src/A.pas';
  mSource := TLspBaselineCheckAdapter.Create(ReadText, ContextFor, TRuleChecks.Create);
  Assert.IsTrue(mSource.CheckFor('/p/Src/A.PAS', mCheck));
  Assert.AreEqual('Src/A.pas', mCheck.RelativePath);
  Assert.AreNotEqual('', mCheck.Text);
end;

procedure TLspBaselineCheckAdapterTests.SkipsOtherFiles;
var
  mSource: ILspBaselineCheckSource;
  mCheck: TLspBaselineCheck;
begin
  FRelativePath := 'Src/A.dfm';
  mSource := TLspBaselineCheckAdapter.Create(ReadText, ContextFor, TRuleChecks.Create);
  Assert.IsFalse(mSource.CheckFor('/p/Src/A.dfm', mCheck));
  Assert.AreEqual(0, FContexts);
end;

procedure TLspBaselineCheckAdapterTests.SkipsFilesOutsideTheFolder;
var
  mSource: ILspBaselineCheckSource;
  mCheck: TLspBaselineCheck;
begin
  mSource := TLspBaselineCheckAdapter.Create(ReadText, ContextFor, TRuleChecks.Create);
  Assert.IsFalse(mSource.CheckFor('/x/A.pas', mCheck));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspBaselineCheckAdapterTests);

end.
