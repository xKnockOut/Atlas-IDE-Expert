unit Core.Workspace.Tests;

// Reload nur im Thread der Nachrichtenschleife; Bereitschaft für
// Prüfungen ohne Projekt (#1220).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreWorkspaceTests = class
  public
    [Test]
    procedure ReloadOutsideLoopThreadRaises;
    /// <summary>Einheitliche Wahl des Arbeitsbereichs: Treffer, sonst der einzige, sonst keiner.</summary>
    [Test]
    procedure ChooseFallsBackToSingleWorkspace;
    /// <summary>Unit in mehreren Projekten (#1112): Gleiche Art bleibt, verschiedene Arten ergeben Unknown,
    /// Projekte ohne die Datei zählen nicht.</summary>
    [Test]
    procedure MergeRuleProjectsKeepsOnlyUnambiguousKind;
    /// <summary>Ordner ohne Projekt (#1220): Nach dem Aufbau wartet keine Prüfung mehr auf ein Projekt, vorher
    /// schon.</summary>
    [Test]
    procedure WorkspaceWithoutProjectIsRuleReady;
    /// <summary>Eine unlesbare .dproj hält die Regeln der übrigen Projekte nicht auf (#4586).</summary>
    [Test]
    procedure UnreadableProjectIsRuleReady;
    /// <summary>Projekt gesetzt, der Aufbau aber noch nicht begonnen (#2139): noch nicht bereit. Vorher galt der leere
    /// Index in dieser Lücke als fertig.</summary>
    [Test]
    procedure StartingIsNotReady;
    /// <summary>Andere Symbole gewählt (SelectBuild): Der Index zeigt danach die Zweige der neuen Wahl, auch wenn
    /// deren Defines-Schlüssel größer ist; zurück ebenso.</summary>
    [Test]
    procedure SelectBuildSwitchesBranches;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  System.Generics.Collections,
  Rules.Internals.Checker,
  Core.Workspace.Setup,
  Core.Workspace.RuleProjects,
  Atlas.Common.Localization.Texts,
  Core.Workspace,
  Core.Workspace.Listings,
  Shell.Composition.Platform,
  System.IOUtils,
  System.SyncObjs,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait,
  Atlas.Common.Index.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Projects.Contract.Group;

function NewWorkspace(const AName: string): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create('', AName, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
end;

{ TCoreWorkspaceTests }

procedure TCoreWorkspaceTests.ReloadOutsideLoopThreadRaises;
var
  mWorkspace: TCoreWorkspace;
  mWorker: TThread;
  mRaised: string;
begin
  mRaised := '';
  mWorkspace := NewWorkspace('Test');
  try
    mWorkspace.Setup.LoopThreadId := TThread.Current.ThreadID;
    mWorker := TThread.CreateAnonymousThread(
      procedure
      begin
        try
          mWorkspace.Reload;
        except
          on E: Exception do
            mRaised := E.ClassName;
        end;
      end);
    mWorker.FreeOnTerminate := False;
    try
      mWorker.Start;
      mWorker.WaitFor;
    finally
      mWorker.Free;
    end;
    Assert.AreEqual('EInvalidOpException', mRaised);
  finally
    mWorkspace.Free;
  end;
end;

procedure TCoreWorkspaceTests.ChooseFallsBackToSingleWorkspace;
var
  mAll: TObjectList<TCoreWorkspace>;
  A, B: TCoreWorkspace;
begin
  mAll := TObjectList<TCoreWorkspace>.Create(True);
  try
    Assert.IsNull(TCoreWorkspaces.Choose(nil, mAll), 'Ohne Arbeitsbereich keiner');
    Assert.IsNull(TCoreWorkspaces.Choose(nil, nil));
    A := NewWorkspace('A');
    mAll.Add(A);
    Assert.AreSame(A, TCoreWorkspaces.Choose(nil, mAll), 'Einziger Arbeitsbereich als Rückfall');
    B := NewWorkspace('B');
    mAll.Add(B);
    Assert.IsNull(TCoreWorkspaces.Choose(nil, mAll), 'Bei mehreren kein Rückfall');
    Assert.AreSame(B, TCoreWorkspaces.Choose(B, mAll), 'Treffer geht vor');
  finally
    mAll.Free;
  end;
end;

function Member(const AName: string; AKind: TApplicationKind): TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Application := AKind;
  Result.Name := AName;
  Result.ProjectMainSource := AName + '.dpr';
end;

procedure TCoreWorkspaceTests.MergeRuleProjectsKeepsOnlyUnambiguousKind;
var
  mOutside, mMerged: TCheckProject;
begin
  mOutside := Default(TCheckProject);
  mMerged := TCoreRuleProjects.MergeRuleProjects(nil, 'U.pas');
  Assert.AreEqual('U.pas', mMerged.FileName);
  Assert.AreEqual<TApplicationKind>(TApplicationKind.Unknown, mMerged.Application, 'Ohne Projekt unbekannt');
  mMerged := TCoreRuleProjects.MergeRuleProjects([mOutside, Member('Tests', TApplicationKind.Console)], 'U.pas');
  Assert.AreEqual<TApplicationKind>(TApplicationKind.Console,
    mMerged.Application, 'Projekt ohne die Datei zählt nicht');
  Assert.AreEqual('Tests', mMerged.Name);
  Assert.AreEqual('U.pas', mMerged.FileName);
  mMerged := TCoreRuleProjects.MergeRuleProjects([Member('A', TApplicationKind.Gui),
    Member('B', TApplicationKind.Gui)], 'U.pas');
  Assert.AreEqual<TApplicationKind>(TApplicationKind.Gui, mMerged.Application, 'Gleiche Art bleibt');
  Assert.AreEqual('A', mMerged.Name, 'Das erste Projekt liefert den Namen');
  mMerged := TCoreRuleProjects.MergeRuleProjects([Member('Tests', TApplicationKind.Console),
    Member('Plugin', TApplicationKind.Package), Member('Noch', TApplicationKind.Console)], 'U.pas');
  Assert.AreEqual<TApplicationKind>(TApplicationKind.Unknown,
    mMerged.Application, 'Verschiedene Arten ergeben Unknown');
  Assert.AreEqual('Tests', mMerged.Name);
end;

procedure TCoreWorkspaceTests.WorkspaceWithoutProjectIsRuleReady;
var
  mWorkspace: TCoreWorkspace;
  mReason: string;
  mSaved: TTextLanguage;
begin
  // Der Grund ist ein Text in der aktuellen Sprache: deutsch festlegen, statt sich auf die Testreihenfolge zu
  // verlassen (andere Tests stellen TAtlasLocale um).
  mSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  mWorkspace := NewWorkspace('Ohne');
  try
    mWorkspace.Setup.LoopThreadId := TThread.Current.ThreadID;
    Assert.IsFalse(mWorkspace.RuleReady(mReason), 'Vor dem ersten Aufbau ist offen, ob ein Projekt kommt');
    Assert.AreEqual('Projekte werden geladen', mReason);
    mWorkspace.Reload;
    Assert.IsTrue(mWorkspace.RuleReady(mReason), mReason);
    Assert.AreEqual('', mReason);
  finally
    mWorkspace.Free;
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TCoreWorkspaceTests.StartingIsNotReady;
var
  mWorkspace: TCoreWorkspace;
  mReason: string;
begin
  mWorkspace := NewWorkspace('Start');
  try
    mWorkspace.State.WithoutProject := True;
    mWorkspace.State.Starting := True;
    Assert.IsFalse(mWorkspace.RuleReady(mReason));
    Assert.AreNotEqual('', mReason);
    mWorkspace.State.Starting := False;
    Assert.IsTrue(mWorkspace.RuleReady(mReason), mReason);
  finally
    mWorkspace.Free;
  end;
end;

/// <summary>Wählt für AWorkspace die Symbole ADefine ('' = nur laden) und wartet, bis der Index danach fertig ist;
/// AFinished zählt die fertigen Aufbauten.</summary>
procedure BuildWith(AWorkspace: TCoreWorkspace; const ADefine: string; const AFinished: TFunc<Integer>);
var
  mBefore: Integer;
  mError: string;
begin
  mBefore := AFinished();
  if ADefine = '' then
  begin
    AWorkspace.Load;
  end
  else
  begin
    Assert.IsTrue(AWorkspace.SelectBuild('', '', TArray<string>.Create(ADefine), True, mError), mError);
  end;
  Assert.IsTrue(TTestWait.Reached(
    function: Boolean
    begin
      Result := AFinished() > mBefore;
    end, 60000), 'Index fertig');
end;

/// <summary>Namen der Symbole von AFileName im Index AIndex.</summary>
function SymbolNames(const AIndex: ISymbolIndex; const AFileName: string): string;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := '';
  Assert.IsTrue(AIndex.FindFile(AFileName, mUnit), AFileName);
  for mSymbol in mUnit.Symbols do
  begin
    Result := Trim(Result + ' ' + mSymbol.Name);
  end;
end;

procedure TCoreWorkspaceTests.SelectBuildSwitchesBranches;
const
  cProject = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource><DCC_Define>ALT</DCC_Define></PropertyGroup>' +
    '<ItemGroup><DCCReference Include="A.pas"/></ItemGroup></Project>';
  cUnit = 'unit A;'#10'interface'#10'{$IFDEF ALT}procedure NurAlt;{$ENDIF}'#10 +
    '{$IFDEF NEU}procedure NurNeu;{$ENDIF}'#10'implementation'#10'end.';
var
  mWorkspace: TCoreWorkspace;
  mFolder, mUnitFile: string;
  mFinished: Integer;
  mCount: TFunc<Integer>;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Workspace-' + TGUID.NewGuid.ToString);
  ForceDirectories(mFolder);
  mUnitFile := TPath.Combine(mFolder, 'A.pas');
  TFile.WriteAllText(TPath.Combine(mFolder, 'P.dpr'), 'program P;'#10'uses A in ''A.pas'';'#10'begin'#10'end.');
  TFile.WriteAllText(TPath.Combine(mFolder, 'P.dproj'), cProject);
  TFile.WriteAllText(mUnitFile, cUnit);
  mFinished := 0;
  mCount :=
    function: Integer
    begin
      Result := TInterlocked.CompareExchange(mFinished, 0, 0);
    end;
  mWorkspace := NewWorkspace('P');
  try
    mWorkspace.Setup.ProjectFile := TPath.Combine(mFolder, 'P.dproj');
    mWorkspace.Setup.CacheRoot := TPath.Combine(mFolder, 'Cache');
    mWorkspace.Events.OnIndexFinished :=
      procedure
      begin
        TInterlocked.Increment(mFinished);
      end;
    BuildWith(mWorkspace, '', mCount);
    Assert.AreEqual('NurAlt', SymbolNames(mWorkspace.Index, mUnitFile), 'nach dem Laden');
    BuildWith(mWorkspace, 'NEU', mCount);
    Assert.AreEqual('NurNeu', SymbolNames(mWorkspace.Index, mUnitFile), 'nach der Umschaltung');
    BuildWith(mWorkspace, 'ALT', mCount);
    Assert.AreEqual('NurAlt', SymbolNames(mWorkspace.Index, mUnitFile), 'zurückgeschaltet');
  finally
    mWorkspace.Free;
    TSharedUnitListings.Clear;
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TCoreWorkspaceTests.UnreadableProjectIsRuleReady;
var
  mFolder, mReason: string;
  mWorkspace: TCoreWorkspace;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Kaputt-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(mFolder);
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Kaputt.dproj'), '<Project><Offen');
    mWorkspace := TCoreWorkspace.Create(mFolder, 'Kaputt', TCoreWorkspaceServices.Create(TDocumentStore.Create,
      TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
      'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
    try
      mWorkspace.Setup.LoopThreadId := TThread.Current.ThreadID;
      mWorkspace.Reload;
      Assert.IsTrue(mWorkspace.RuleReady(mReason), mReason);
    finally
      mWorkspace.Free;
    end;
  finally
    TTestTempFolder.Remove(mFolder);
    TSharedUnitListings.Clear;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceTests);

end.
