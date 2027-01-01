unit Core.RuntimeFiles.Tests;

// Tests der Laufzeitdateien im Host (#573): Dateien neben der exe, Begleitdateien bekannter Units, Fundort im
// Suchpfad, Ergänzungsdatei des Projekts (auch unlesbar), Projektgruppe, Fehler und die JSON-Antwort.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject,
  Core.RuntimeFiles;

type
  [TestFixture]
  TCoreRuntimeFilesTests = class
  private
    FProject: TSbomDiskProject;
    function Host: TCoreRuntimeFilesHost;
    function Run(const ATarget: string; out AEntries: TArray<TCoreRuntimeFilesEntry>; out AError: string): Boolean;
    procedure UseClientDataSet;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsLibrariesNextToTheExe;
    [Test]
    procedure AddsCompanionFileOfKnownUnit;
    [Test]
    procedure FindsCompanionOnTheSearchPath;
    [Test]
    procedure NoCompanionWithoutTheUnit;
    [Test]
    procedure ProjectExtensionAddsOwnEntries;
    [Test]
    procedure BrokenExtensionIsReportedAndBuiltinsStay;
    [Test]
    procedure GroupGivesOneEntryPerProject;
    [Test]
    procedure MissingTargetGivesError;
    [Test]
    procedure JsonHasAllFields;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Files,
  Core.Sbom;

const
  cClientUnit = 'unit MainForm; interface uses System.SysUtils, Datasnap.DBClient; implementation end.'#13#10;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

procedure TCoreRuntimeFilesTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TCoreRuntimeFilesTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TCoreRuntimeFilesTests.Host: TCoreRuntimeFilesHost;
var
  mTools: string;
begin
  mTools := FProject.Path('Tools');
  Result := Default(TCoreRuntimeFilesHost);
  Result.Sbom.Files := DiskFiles;
  Result.Search :=
    function(APlatform: string): TRuntimeSearch
    begin
      Result := Default(TRuntimeSearch);
      Result.PathFolders := [mTools];
    end;
end;

function TCoreRuntimeFilesTests.Run(const ATarget: string; out AEntries: TArray<TCoreRuntimeFilesEntry>;
  out AError: string): Boolean;
var
  mRequest: TCoreRuntimeFilesRequest;
begin
  mRequest := Default(TCoreRuntimeFilesRequest);
  mRequest.Target := ATarget;
  Result := TCoreRuntimeFiles.Run(mRequest, TServerSettings.Default, Host, AEntries, AError);
end;

procedure TCoreRuntimeFilesTests.UseClientDataSet;
begin
  FProject.Add('Kasse' + PathDelim + 'MainForm.pas', cClientUnit);
end;

function Names(const AEntry: TCoreRuntimeFilesEntry): string;
var
  mItem: TRuntimeReportItem;
begin
  Result := '';
  for mItem in AEntry.Items do
  begin
    Result := Result + '|' + mItem.Info.Name;
  end;
end;

procedure TCoreRuntimeFilesTests.ListsLibrariesNextToTheExe;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  FProject.Add('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release' + PathDelim + 'helper.dll',
    'x');
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('Release', mEntries[0].Config);
  Assert.AreEqual('Win32', mEntries[0].Platform);
  Assert.AreEqual(FProject.ExeFolder, mEntries[0].ExeFolder);
  Assert.AreEqual('|helper.dll', Names(mEntries[0]));
  Assert.IsTrue(mEntries[0].Items[0].Location = TRuntimeLocation.ProgramFolder);
  Assert.IsFalse(mEntries[0].Items[0].CanCopy);
  Assert.AreEqual('next to the exe', mEntries[0].Items[0].Info.Reason);
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.AddsCompanionFileOfKnownUnit;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  UseClientDataSet;
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.AreEqual('|midas.dll', Names(mEntries[0]));
  Assert.IsTrue(mEntries[0].Items[0].Location = TRuntimeLocation.NotFound);
  Assert.AreEqual('Datasnap.DBClient (TClientDataSet without MidasLib)', mEntries[0].Items[0].Info.Reason);
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.FindsCompanionOnTheSearchPath;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  UseClientDataSet;
  FProject.Add('Tools' + PathDelim + 'midas.dll', 'x');
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.IsTrue(mEntries[0].Items[0].Location = TRuntimeLocation.SearchPath);
  Assert.AreEqual(FProject.Path('Tools' + PathDelim + 'midas.dll'), mEntries[0].Items[0].Info.FileName);
  Assert.IsTrue(mEntries[0].Items[0].CanCopy);
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.NoCompanionWithoutTheUnit;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.AreEqual('', Names(mEntries[0]));
  Assert.AreEqual('', mEntries[0].TableError);
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.ProjectExtensionAddsOwnEntries;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  FProject.Add('Kasse' + PathDelim + 'atlas-runtimefiles.json',
    '{"companions":[{"unit":"Spring.*","files":["spring.dll"],"reason":"native part"}]}');
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.AreEqual('|spring.dll', Names(mEntries[0]));
  Assert.AreEqual('Spring.Collections (native part)', mEntries[0].Items[0].Info.Reason);
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.BrokenExtensionIsReportedAndBuiltinsStay;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  UseClientDataSet;
  FProject.Add('Kasse' + PathDelim + 'atlas-runtimefiles.json', '{"companions": [');
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  Assert.AreNotEqual('', mEntries[0].TableError);
  Assert.AreEqual('|midas.dll', Names(mEntries[0]));
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.GroupGivesOneEntryPerProject;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  Assert.IsTrue(Run(FProject.GroupFile, mEntries, mError), mError);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  mEntries := nil;
end;

procedure TCoreRuntimeFilesTests.MissingTargetGivesError;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  Assert.IsFalse(Run(FProject.Path('Gibt' + PathDelim + 'Es.dproj'), mEntries, mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual(0, Integer(Length(mEntries)));
end;

procedure TCoreRuntimeFilesTests.JsonHasAllFields;
var
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
  mRoot: TJSONValue;
  mEntry, mFile: TJSONObject;
begin
  UseClientDataSet;
  FProject.Add('Tools' + PathDelim + 'midas.dll', 'x');
  Assert.IsTrue(Run(FProject.ProjectFile, mEntries, mError), mError);
  mRoot := TJSONObject.ParseJSONValue(TCoreRuntimeFiles.ToJson(mEntries));
  try
    mEntry := ((mRoot as TJSONObject).GetValue('entries') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('Release', mEntry.GetValue<string>('config'));
    Assert.AreEqual('Win32', mEntry.GetValue<string>('platform'));
    Assert.AreEqual(FProject.ExeFolder, mEntry.GetValue<string>('exeFolder'));
    Assert.AreEqual('', mEntry.GetValue<string>('tableError'));
    mFile := (mEntry.GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('midas.dll', mFile.GetValue<string>('name'));
    Assert.AreEqual('library', mFile.GetValue<string>('kind'));
    Assert.AreEqual('searchPath', mFile.GetValue<string>('location'));
    Assert.IsTrue(mFile.GetValue<Boolean>('canCopy'));
    Assert.AreEqual(64, Integer(Length(mFile.GetValue<string>('sha256'))));
    Assert.Contains(mFile.GetValue<string>('reason'), 'DBClient');
  finally
    mRoot.Free;
  end;
  mEntries := nil;
end;

end.
