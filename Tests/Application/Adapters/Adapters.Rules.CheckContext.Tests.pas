unit Adapters.Rules.CheckContext.Tests;

// Umfeld der Prüfregeln ohne Arbeitsbereich: Einstellungen ohne Ordner, eingebaute Regeln, Index, Formulardatei
// neben der Unit und die Prüfung im Editor.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract.CheckContext,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Adapters.Rules.CheckContext;

type
  [TestFixture]
  TRuleContextSourceTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FRuleContext: IRuleContextSource;
    FIndex: ISymbolIndex;
    FStore: IFindingsStore;
    /// <summary>Im Editor geöffnete Datei; '' = keine.</summary>
    FOpen: string;
    function ReadForm(const AFileName: string; out AText: string): Boolean;
    function NoUnit(const AUnitName: string): Boolean;
    /// <summary>Umfeld der Datei AFileName.</summary>
    function ContextOf(const AFileName: string): TRuleCheckContext;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich: Datei, Regeln, Index und Formular neben der Unit stehen im Umfeld.</summary>
    [Test]
    procedure ContextWithoutWorkspace;
    /// <summary>Die Prüfung im Editor behält die Regeln, solange ruleChecks.enabled an ist.</summary>
    [Test]
    procedure LiveContextKeepsRules;
    /// <summary>Befund-Cache der Projektprüfung (#3957) nur für nicht geöffnete Dateien.</summary>
    [Test]
    procedure StoreOnlyForClosedFiles;
    /// <summary>Ohne Index schweigen Regeln: Ihre Befunde gehören nicht in den Cache.</summary>
    [Test]
    procedure NoStoreWithoutIndex;
    /// <summary>Nach Expire rechnet dieselbe Datei mit demselben Text neu.</summary>
    [Test]
    procedure ExpireDropsKeptFindings;
  end;

  /// <summary>Ablage, die immer rechnet.</summary>
  TPlainStore = class(TInterfacedObject, IFindingsStore)
  public
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Query.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Providers.FolderFiles,
  Rules.Providers.RuleSelection,
  Rules.Providers.Settings,
  Atlas.Common.Documents.Uris;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoLanguage(const AUri: string): string;
begin
  Result := '';
end;

{ TPlainStore }

function TPlainStore.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
begin
  Result := ARun(TFindingsCacheHit.None);
end;

{ TRuleContextSourceTests }

function TRuleContextSourceTests.ContextOf(const AFileName: string): TRuleCheckContext;
begin
  Assert.IsTrue(FRuleContext.RuleContextFor(TDocumentUris.FromPath(AFileName), Result));
end;

function TRuleContextSourceTests.ReadForm(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dfm');
  AText := '';
  if Result then
  begin
    AText := 'object Form1: TForm1 end';
  end;
end;

function TRuleContextSourceTests.NoUnit(const AUnitName: string): Boolean;
begin
  Result := False;
end;

procedure TRuleContextSourceTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
  mServices: TRuleContextServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := ReadForm;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguage);
  FIndex := TSymbolIndex.Create;
  mServices := Default(TRuleContextServices);
  mServices.Logger := TLogger.Create;
  mServices.Workspaces := FRegistry;
  mServices.Settings := FSettings;
  mServices.Index :=
    function: ISymbolIndex
    begin
      Result := FIndex;
    end;
  mServices.Rules.Selection := TRuleSelection.Create;
  mServices.Rules.Settings := TRuleSettings.Create;
  mServices.Rules.FolderFiles := TRuleFolderFilesProvider.Create;
  mServices.ProjectFiles :=
    function(const AProjects: TArray<TGroupProject>; const AComplete: TProjectGroupComplete): IProjectGroupFiles
    begin
      Result := nil;
    end;
  mServices.Queries :=
    function: ICodeQueries
    begin
      Result := nil;
    end;
  mServices.EnsureUnit := NoUnit;
  mServices.ReadText := ReadForm;
  FStore := TPlainStore.Create;
  FOpen := '';
  mServices.Findings := FStore;
  mServices.IsOpen :=
    function(const AFileName: string): Boolean
    begin
      Result := SameText(AFileName, FOpen);
    end;
  mServices.Memo := TRuleFindingsMemo.Create;
  FRuleContext := TRuleContextSource.Create(mServices);
end;

procedure TRuleContextSourceTests.TearDown;
begin
  FRuleContext := nil;
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
  FIndex := nil;
  FStore := nil;
  FOpen := '';
end;

procedure TRuleContextSourceTests.ContextWithoutWorkspace;
var
  mContext: TRuleCheckContext;
  mFileName: string;
begin
  // Über die Adresse wird der Laufwerksbuchstabe klein.
  mFileName := TDocumentUris.ToPath(TDocumentUris.FromPath(ExpandFileName('Unit1.pas')));
  Assert.IsTrue(FRuleContext.RuleContextFor(TDocumentUris.FromPath(mFileName), mContext));
  Assert.AreEqual(mFileName, mContext.FileName);
  Assert.IsTrue(Length(mContext.Rules) > 0, 'Regeln');
  Assert.AreSame(FIndex, mContext.Services.Index, 'Index');
  Assert.IsTrue(mContext.Live);
  Assert.AreEqual(ChangeFileExt(mFileName, '.dfm'), mContext.FormFile);
  Assert.AreEqual('object Form1: TForm1 end', mContext.FormText);
  Assert.IsTrue(Assigned(mContext.ReadFile) and Assigned(mContext.FileExists));
end;

procedure TRuleContextSourceTests.LiveContextKeepsRules;
var
  mContext: TRuleCheckContext;
begin
  Assert.IsTrue(FRuleContext.LiveRuleContextFor(TDocumentUris.FromPath(ExpandFileName('Unit1.pas')), mContext));
  Assert.IsTrue(Length(mContext.Rules) > 0);
end;

procedure TRuleContextSourceTests.StoreOnlyForClosedFiles;
var
  mFileName: string;
begin
  mFileName := ExpandFileName('Unit1.pas');
  Assert.AreSame(FStore, ContextOf(mFileName).Store, 'nicht geöffnet');
  FOpen := mFileName;
  Assert.IsNull(ContextOf(mFileName).Store, 'geöffnet');
end;

procedure TRuleContextSourceTests.NoStoreWithoutIndex;
begin
  FIndex := nil;
  Assert.IsNull(ContextOf(ExpandFileName('Unit1.pas')).Store);
end;

procedure TRuleContextSourceTests.ExpireDropsKeptFindings;
var
  mFileName: string;
  mMemo: IRuleFindingsMemo;
  mRuns: Integer;
  mRun: TRuleFindingsRun;
begin
  mFileName := ExpandFileName('Unit1.pas');
  mMemo := ContextOf(mFileName).Memo;
  mRuns := 0;
  mRun :=
    function: TArray<TRuleFinding>
    begin
      Inc(mRuns);
      Result := nil;
    end;
  mMemo.Obtain(mFileName, 'unit Unit1;', mRun, nil);
  mMemo.Obtain(mFileName, 'unit Unit1;', mRun, nil);
  Assert.AreEqual(1, mRuns, 'gemerkt');
  FRuleContext.Expire;
  mMemo.Obtain(mFileName, 'unit Unit1;', mRun, nil);
  Assert.AreEqual(2, mRuns, 'nach Expire neu');
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleContextSourceTests);

end.
