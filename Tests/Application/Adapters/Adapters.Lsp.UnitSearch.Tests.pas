unit Adapters.Lsp.UnitSearch.Tests;

// Quelle der Unit-Suche: Vorfahren und Datei aus dem Index, Zeilen aus „git status“ und ihr Fehlen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.Contract,
  Core.GitCall,
  Core.Workspace.Visits,
  Lsp.Contract.UnitSearch;

type
  [TestFixture]
  TUnitSearchSourceAdapterTests = class
  private
    FGit: TGitCall;
    procedure VisitNone(const AVisit: TCoreWorkspacesProc);
    function NoText(const AFileName: string; out AText: string): Boolean;
    function NoUses(const AUri: string; out AContext: TUsesContext): Boolean;
    function NewSource: IUnitSearchSource;
    /// <summary>Zeilen aus „git status“ zu dieser Datei, wenn git mit AStatus endet.</summary>
    function StatusWith(const AStatus: TToolResult; out ALines: TArray<string>): Boolean;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IndexAnswersAncestorsAndFile;
    [Test]
    procedure GitStatusNeedsRepository;
    /// <summary>Gefragt wird im Ordner der Datei, nur nach ihr (#4306).</summary>
    [Test]
    procedure GitRunsInFolderOfFile;
    /// <summary>Ohne Datei startet kein Prozess; ohne Git gibt es keinen Zustand.</summary>
    [Test]
    procedure GitStatusWithoutFileOrGit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.FakeGit,
  Atlas.VersionControl.Repository.Contract,
  Adapters.Lsp.UnitSearch;

{ TUnitSearchSourceAdapterTests }

procedure TUnitSearchSourceAdapterTests.VisitNone(const AVisit: TCoreWorkspacesProc);
begin
  AVisit(nil);
end;

function TUnitSearchSourceAdapterTests.NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TUnitSearchSourceAdapterTests.NoUses(const AUri: string; out AContext: TUsesContext): Boolean;
begin
  AContext := Default(TUsesContext);
  Result := False;
end;

function TUnitSearchSourceAdapterTests.NewSource: IUnitSearchSource;
var
  mServices: TUnitSearchSourceServices;
begin
  mServices := Default(TUnitSearchSourceServices);
  mServices.Logger := TLogger.Create;
  mServices.Index := TSymbolIndex.Create;
  mServices.Index.AddUnit(TIndexExtractor.ExtractText('unit A;'#10'interface'#10'type'#10'  TA = class(TBasis)'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\P\A.pas', nil));
  mServices.VisitWorkspaces := VisitNone;
  mServices.ReadText := NoText;
  mServices.UsesContextFor := NoUses;
  mServices.Git := FGit;
  Result := TUnitSearchSourceAdapter.Create(mServices);
end;

function TUnitSearchSourceAdapterTests.StatusWith(const AStatus: TToolResult; out ALines: TArray<string>): Boolean;
var
  mStatus: TToolResult;
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
begin
  mStatus := AStatus;
  FGit :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      Result := mStatus;
    end;
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Result := mContext.GitStatus(ParamStr(0), ALines);
end;

procedure TUnitSearchSourceAdapterTests.TearDown;
begin
  FGit := nil;
end;

procedure TUnitSearchSourceAdapterTests.IndexAnswersAncestorsAndFile;
var
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
begin
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Assert.AreEqual(1, Integer(Length(mContext.Units)));
  Assert.AreEqual(0, Integer(Length(mContext.Projects)));
  Assert.AreEqual('TBasis', string.Join(',', mContext.AncestorsOf('TA')));
  Assert.AreEqual('C:\P\A.pas', mContext.UnitFileOf('A'));
  Assert.AreEqual('', mContext.UnitFileOf('B'));
  Assert.IsFalse(mContext.Foreign('C:\P\A.pas'));
end;

procedure TUnitSearchSourceAdapterTests.GitStatusNeedsRepository;
var
  mLines: TArray<string>;
begin
  Assert.IsTrue(StatusWith(TFakeGit.Ended(0, ' M A.pas'#10), mLines));
  Assert.AreEqual(' M A.pas', mLines[0]);
  Assert.IsFalse(StatusWith(TFakeGit.Ended(TGitCalls.cFatal, 'fatal: not a git repository'), mLines));
  Assert.AreEqual(0, Integer(Length(mLines)));
end;

procedure TUnitSearchSourceAdapterTests.GitStatusWithoutFileOrGit;
var
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
  mLines: TArray<string>;
begin
  Assert.IsFalse(StatusWith(TToolResult.From(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.ToolMissing,
    TToolResult.cNoExitCode, nil), 'git', 0), mLines), 'ohne Git');
  FGit := nil;
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Assert.IsFalse(mContext.GitStatus('fehlt.pas', mLines), 'ohne Datei');
  Assert.AreEqual(0, Integer(Length(mLines)));
end;

procedure TUnitSearchSourceAdapterTests.GitRunsInFolderOfFile;
var
  mLines: TArray<string>;
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
  mFolder, mCommand: string;
begin
  FGit := TFakeGit.Call(
    function(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      mFolder := AFolder;
      mCommand := string.Join(' ', AArgs);
      AOutput := '';
      Result := True;
    end);
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Assert.IsTrue(mContext.GitStatus(ParamStr(0), mLines));
  Assert.AreEqual(ExtractFileDir(ParamStr(0)), mFolder);
  Assert.AreEqual('status --porcelain -- ' + ExtractFileName(ParamStr(0)), mCommand);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSearchSourceAdapterTests);

end.
