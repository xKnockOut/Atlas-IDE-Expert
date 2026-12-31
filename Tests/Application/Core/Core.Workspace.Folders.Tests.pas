unit Core.Workspace.Folders.Tests;

// Arbeitsbereiche anlegen und entfernen ohne Ordner: keine Unit ladbar, unbekannter Eintrag ändert nichts,
// Datei ohne Projekt darüber legt keinen Arbeitsbereich an.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Core.Workspace.Folders;

type
  [TestFixture]
  TCoreWorkspaceFoldersTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FFolders: TCoreWorkspaceFolders;
    FLoaded: Integer;
    FTempDir: string;
    procedure ProjectLoaded;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich lässt sich keine Unit laden, auch nicht über die Methodenreferenz.</summary>
    [Test]
    procedure EnsureUnitWithoutWorkspaces;
    /// <summary>Ein Eintrag, der keinen Arbeitsbereich erzeugt hat, meldet kein Projekt als geladen.</summary>
    [Test]
    procedure RemoveUnknownFolder;
    /// <summary>Datei ohne Projektdatei darüber: kein Arbeitsbereich (#175).</summary>
    [Test]
    procedure DeriveWithoutProject;
    /// <summary>Die Reihenfolge der Indexaufbauten besteht ab dem Anlegen (#648).</summary>
    [Test]
    procedure SchedulerExists;
    /// <summary>Wartende Projekte einer Gruppe kommen in Reihenfolge; ein entfernter Eintrag verwirft seine.
    /// </summary>
    [Test]
    procedure PendingProjectsInOrderAndRemovedByOrigin;
    /// <summary>Eine Datei im Ordner eines wartenden Projekts (auch darunter) gilt als abgedeckt, eine daneben
    /// nicht.</summary>
    [Test]
    procedure PendingProjectsCoverFilesBelowRoot;
    /// <summary>Datei eines noch ladenden Projekts: kein abgeleiteter Arbeitsbereich, auch mit .dproj im Ordner.
    /// </summary>
    [Test]
    procedure DeriveSkipsFileOfPendingProject;
    /// <summary>Remove verwirft noch nicht geladene Projekte des Eintrags.</summary>
    [Test]
    procedure RemoveDropsPendingProjects;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Framework.WorkspaceFolders,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Providers.Logger;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoLanguageLevel(const AUri: string): string;
begin
  Result := '';
end;

{ TCoreWorkspaceFoldersTests }

procedure TCoreWorkspaceFoldersTests.ProjectLoaded;
begin
  Inc(FLoaded);
end;

procedure TCoreWorkspaceFoldersTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
  mServices: TCoreFoldersServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguageLevel);
  mServices := Default(TCoreFoldersServices);
  mServices.HasRules :=
    function(const ASettings: TServerSettings): Boolean
    begin
      Result := False;
    end;
  mServices.Logger := mRegistry.Logger;
  mServices.Workspaces := FRegistry;
  mServices.Settings := FSettings;
  mServices.ProjectLoaded := ProjectLoaded;
  FFolders := TCoreWorkspaceFolders.Create(mServices);
  FLoaded := 0;
  FTempDir := TPath.Combine(TPath.GetTempPath, 'AtlasFolders' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FTempDir);
end;

procedure TCoreWorkspaceFoldersTests.TearDown;
begin
  FreeAndNil(FFolders);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
  if TDirectory.Exists(FTempDir) then
  begin
    TDirectory.Delete(FTempDir, True);
  end;
  FTempDir := '';
end;

procedure TCoreWorkspaceFoldersTests.EnsureUnitWithoutWorkspaces;
begin
  Assert.IsFalse(FFolders.EnsureUnit('System.SysUtils'));
  Assert.IsFalse(FFolders.EnsureUnitFunc()('System.SysUtils'));
end;

procedure TCoreWorkspaceFoldersTests.RemoveUnknownFolder;
begin
  FFolders.Remove(TWorkspaceFolder.Create(FTempDir, 'Unbekannt'));
  Assert.AreEqual(0, FLoaded);
  Assert.AreEqual(0, Integer(FRegistry.Items.Count));
end;

procedure TCoreWorkspaceFoldersTests.DeriveWithoutProject;
var
  mFile: string;
begin
  mFile := TPath.Combine(FTempDir, 'Einzeln.pas');
  TFile.WriteAllText(mFile, 'unit Einzeln; interface implementation end.');
  FFolders.Derive(mFile);
  Assert.AreEqual(0, Integer(FRegistry.Items.Count));
  Assert.AreEqual(0, FLoaded);
end;

procedure TCoreWorkspaceFoldersTests.SchedulerExists;
begin
  Assert.IsNotNull(FFolders.Scheduler);
end;

function Pending(const ARoot, AProjectFile, AOrigin: string): TCorePendingProject;
begin
  Result := Default(TCorePendingProject);
  Result.Root := ARoot;
  Result.Name := ChangeFileExt(ExtractFileName(AProjectFile), '');
  Result.ProjectFile := AProjectFile;
  Result.Origin := AOrigin;
  Result.Deferred := True;
end;

procedure TCoreWorkspaceFoldersTests.PendingProjectsInOrderAndRemovedByOrigin;
var
  mPending: TCorePendingProjects;
  mProject: TCorePendingProject;
begin
  mPending := TCorePendingProjects.Create;
  try
    mPending.Add(Pending('C:\G\A', 'C:\G\A\A.dproj', 'gruppe'));
    mPending.Add(Pending('C:\H\B', 'C:\H\B\B.dproj', 'andere'));
    mPending.Add(Pending('C:\G\C', 'C:\G\C\C.dproj', 'gruppe'));
    mPending.MarkDerived('andere');
    Assert.IsTrue(mPending.TakeNext(mProject));
    Assert.AreEqual('C:\G\A\A.dproj', mProject.ProjectFile);
    Assert.IsFalse(mProject.Derived);
    mPending.RemoveOrigin('GRUPPE');
    Assert.AreEqual(1, Integer(mPending.Count));
    Assert.IsTrue(mPending.TakeNext(mProject));
    Assert.AreEqual('B', mProject.Name);
    Assert.IsTrue(mProject.Derived);
    Assert.IsFalse(mPending.TakeNext(mProject));
  finally
    mPending.Free;
  end;
end;

/// <summary>Windows-Pfad AWindowsPath mit dem Trenner der Plattform: Unter Linux kennt ExtractFileDir den
/// Backslash nicht (#3990).</summary>
function Native(const AWindowsPath: string): string;
begin
  Result := AWindowsPath.Replace('\', PathDelim);
end;

procedure TCoreWorkspaceFoldersTests.PendingProjectsCoverFilesBelowRoot;
var
  mPending: TCorePendingProjects;
begin
  mPending := TCorePendingProjects.Create;
  try
    Assert.IsFalse(mPending.Covers(Native('C:\G\A\Haupt.pas')));
    mPending.Add(Pending(Native('C:\G\A'), Native('C:\G\A\A.dproj'), 'gruppe'));
    Assert.IsTrue(mPending.Covers(Native('C:\G\A\Haupt.pas')));
    Assert.IsTrue(mPending.Covers('c:/g/a/Source/Teil.pas'));
    Assert.IsFalse(mPending.Covers(Native('C:\G\AB\Haupt.pas')));
    Assert.IsFalse(mPending.Covers(Native('C:\G\Haupt.pas')));
    mPending.Clear;
    Assert.IsFalse(mPending.Covers(Native('C:\G\A\Haupt.pas')));
  finally
    mPending.Free;
  end;
end;

procedure TCoreWorkspaceFoldersTests.DeriveSkipsFileOfPendingProject;
var
  mFile: string;
begin
  // Ohne den Vorbehalt legte Derive für den Ordner mit .dproj einen Arbeitsbereich an, und das wartende Projekt
  // käme ein zweites Mal dazu.
  TFile.WriteAllText(TPath.Combine(FTempDir, 'Teil.dproj'), '<Project/>');
  mFile := TPath.Combine(FTempDir, 'Teil.pas');
  TFile.WriteAllText(mFile, 'unit Teil; interface implementation end.');
  FFolders.Pending.Add(Pending(FTempDir, TPath.Combine(FTempDir, 'Teil.dproj'), 'gruppe'));
  FFolders.Derive(mFile);
  Assert.AreEqual(0, Integer(FRegistry.Items.Count));
  Assert.AreEqual(0, FLoaded);
end;

procedure TCoreWorkspaceFoldersTests.RemoveDropsPendingProjects;
var
  mFolder: TWorkspaceFolder;
begin
  mFolder := TWorkspaceFolder.Create(FTempDir, 'Gruppe');
  FFolders.Pending.Add(Pending(FTempDir, TPath.Combine(FTempDir, 'Teil.dproj'), mFolder.Key));
  FFolders.Remove(mFolder);
  Assert.AreEqual(0, Integer(FFolders.Pending.Count));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceFoldersTests);

end.
