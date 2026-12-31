unit Adapters.Lsp.UnitSearch.Tests;

// Quelle der Unit-Suche: Vorfahren und Datei aus dem Index, Zeilen aus „git status“ und ihr Fehlen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Semantics.Contract,
  Core.Workspace.Visits,
  Lsp.Contract.UnitSearch;

type
  [TestFixture]
  TUnitSearchSourceAdapterTests = class
  private
    FProcess: ICompilerProcess;
    procedure VisitNone(const AVisit: TCoreWorkspacesProc);
    function NoText(const AFileName: string; out AText: string): Boolean;
    function NoUses(const AUri: string; out AContext: TUsesContext): Boolean;
    function NewSource: IUnitSearchSource;
    /// <summary>Zeilen aus „git status“ zu dieser Datei mit einem Prozess, der AExitCode liefert.</summary>
    function StatusWith(AExitCode: Integer; out ALines: TArray<string>): Boolean;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IndexAnswersAncestorsAndFile;
    [Test]
    procedure GitStatusNeedsRepository;
    /// <summary>Gesucht wird „git“; die Endung ergänzt die Suche im Suchpfad selbst (#4592).</summary>
    [Test]
    procedure GitIsFoundInSearchPath;
    /// <summary>Ohne Datei startet kein Prozess; ohne Git (Ausnahme) gibt es keinen Zustand.</summary>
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
  Adapters.Lsp.UnitSearch,
  Core.VersionControlChanges;

type
  /// <summary>Meldet eine Zeile und den Exit-Code; ein negativer löst eine Ausnahme aus.</summary>
  TFixedProcess = class(TInterfacedObject, ICompilerProcess)
  private
    FExitCode: Integer;
  public
    /// <summary>Programm des letzten Aufrufs.</summary>
    Executable: string;
    constructor Create(AExitCode: Integer);
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    procedure Cancel;
  end;

{ TFixedProcess }

constructor TFixedProcess.Create(AExitCode: Integer);
begin
  inherited Create;
  FExitCode := AExitCode;
end;

function TFixedProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  Executable := ARequest.Executable;
  if FExitCode < 0 then
  begin
    raise EOSError.CreateFmt('kein Git', []);
  end;
  AOnLine(' M ' + ARequest.Arguments[High(ARequest.Arguments)]);
  Result := FExitCode;
end;

procedure TFixedProcess.Cancel;
begin
  FExitCode := -1;
end;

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
  mServices.Process :=
    function: ICompilerProcess
    begin
      Result := FProcess;
    end;
  Result := TUnitSearchSourceAdapter.Create(mServices);
end;

function TUnitSearchSourceAdapterTests.StatusWith(AExitCode: Integer; out ALines: TArray<string>): Boolean;
var
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
begin
  FProcess := TFixedProcess.Create(AExitCode);
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Result := mContext.GitStatus(ParamStr(0), ALines);
end;

procedure TUnitSearchSourceAdapterTests.TearDown;
begin
  FProcess := nil;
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
  Assert.IsTrue(StatusWith(0, mLines));
  Assert.AreEqual(' M ' + ExtractFileName(ParamStr(0)), string.Join(',', mLines));
  Assert.IsFalse(StatusWith(128, mLines));
end;

procedure TUnitSearchSourceAdapterTests.GitStatusWithoutFileOrGit;
var
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
  mLines: TArray<string>;
begin
  Assert.IsFalse(StatusWith(-1, mLines), 'ohne Git');
  FProcess := nil;
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Assert.IsFalse(mContext.GitStatus('fehlt.pas', mLines), 'ohne Datei');
  Assert.AreEqual(0, Integer(Length(mLines)));
end;

procedure TUnitSearchSourceAdapterTests.GitIsFoundInSearchPath;
var
  mLines: TArray<string>;
  mProcess: TFixedProcess;
  mSource: IUnitSearchSource;
  mContext: TUnitSearchContext;
begin
  mProcess := TFixedProcess.Create(0);
  FProcess := mProcess;
  mSource := NewSource;
  Assert.IsTrue(mSource.Read(mContext));
  Assert.IsTrue(mContext.GitStatus(ParamStr(0), mLines));
  Assert.AreEqual(TVcsChanges.FindProgram('git'), mProcess.Executable);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSearchSourceAdapterTests);

end.
