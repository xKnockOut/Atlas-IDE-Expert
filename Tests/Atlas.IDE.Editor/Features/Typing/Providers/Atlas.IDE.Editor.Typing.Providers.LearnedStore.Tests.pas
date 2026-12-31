unit Atlas.IDE.Editor.Typing.Providers.LearnedStore.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Typing.Contract.Learned;

type
  /// <summary>Ablage der Lernzähler (#1890): Zählen, Projektgruppe, Lesen und Schreiben der Datei.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasLearnedStoreTests = class
  private
    FFolder: string;
    FFile: string;
    FGroup: string;
    FGroupKnown: Boolean;
    FLearns: Boolean;
    function NewStore: IAtlasLearnedStore;
    function Points(const AStore: IAtlasLearnedStore): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CountsAcrossInstances;
    [Test]
    procedure CountsNothingWithoutLearning;
    [Test]
    procedure CountsPerCurrentGroup;
    [Test]
    procedure UnknownGroupKeepsTheLastOne;
    [Test]
    procedure SwitchAndForgetAreSavedWithoutLearning;
    [Test]
    procedure DefectFileStartsEmptyAndIsSetAside;
    [Test]
    procedure UnreadableFileIsNotOverwritten;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Editor.Typing.Providers.LearnedStore;

{ TAtlasLearnedStoreTests }

procedure TAtlasLearnedStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  FFile := TPath.Combine(FFolder, 'learned-suggestions.json');
  FGroup := 'C:\P\Eins.groupproj';
  FGroupKnown := True;
  FLearns := True;
end;

procedure TAtlasLearnedStoreTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  TAtlasDataFile.ForgetReports;
  FFolder := '';
  FFile := '';
  FGroup := '';
end;

function TAtlasLearnedStoreTests.NewStore: IAtlasLearnedStore;
begin
  Result := TAtlasLearnedStore.New(FFile,
    function(out AGroup: string): Boolean
    begin
      Result := FGroupKnown;
      AGroup := '';
      if Result then
      begin
        AGroup := FGroup;
      end;
    end,
    function: Boolean
    begin
      Result := FLearns;
    end);
end;

/// <summary>Summe der Zuschläge der aktuellen Gruppe.</summary>
function TAtlasLearnedStoreTests.Points(const AStore: IAtlasLearnedStore): Integer;
var
  mItem: TAtlasLearnedAdjust;
begin
  Result := 0;
  for mItem in AStore.AdjustList(True) do
  begin
    Inc(Result, mItem.By);
  end;
end;

procedure TAtlasLearnedStoreTests.CountsAcrossInstances;
var
  mStore: IAtlasLearnedStore;
  mAccepted, mRejected: Integer;
begin
  mStore := NewStore;
  mStore.Accepted('a');
  mStore.Accepted('a');
  mStore.Rejected('a');
  mStore := NewStore;
  mStore.UpdateGroup;
  mStore.Counts('a', mAccepted, mRejected);
  Assert.AreEqual(2, mAccepted);
  Assert.AreEqual(1, mRejected);
end;

procedure TAtlasLearnedStoreTests.CountsNothingWithoutLearning;
var
  mStore: IAtlasLearnedStore;
begin
  FLearns := False;
  mStore := NewStore;
  mStore.Accepted('a');
  mStore.Rejected('b');
  Assert.AreEqual(0, Points(mStore));
  Assert.IsFalse(TFile.Exists(FFile), 'nichts zu schreiben');
end;

procedure TAtlasLearnedStoreTests.CountsPerCurrentGroup;
var
  mStore: IAtlasLearnedStore;
begin
  mStore := NewStore;
  mStore.Rejected('a');
  FGroup := 'C:\P\Zwei.groupproj';
  Assert.AreEqual(0, Points(mStore), 'andere Gruppe');
  FGroup := 'C:\P\Eins.groupproj';
  Assert.IsTrue(Points(mStore) < 0);
end;

procedure TAtlasLearnedStoreTests.UnknownGroupKeepsTheLastOne;
var
  mStore: IAtlasLearnedStore;
begin
  mStore := NewStore;
  mStore.Rejected('a');
  FGroupKnown := False;
  Assert.IsTrue(Points(mStore) < 0);
end;

procedure TAtlasLearnedStoreTests.SwitchAndForgetAreSavedWithoutLearning;
var
  mStore: IAtlasLearnedStore;
  mAccepted, mRejected: Integer;
begin
  mStore := NewStore;
  mStore.Rejected('a');
  FLearns := False;
  mStore.SetOff('a', True);
  mStore.Forget('a');
  mStore := NewStore;
  mStore.UpdateGroup;
  Assert.IsTrue(mStore.IsOff('a'));
  mStore.Counts('a', mAccepted, mRejected);
  Assert.AreEqual(0, mRejected);
end;

procedure TAtlasLearnedStoreTests.DefectFileStartsEmptyAndIsSetAside;
var
  mStore: IAtlasLearnedStore;
begin
  TAtlasDataFile.Write(FFile, '[1, 2');
  mStore := NewStore;
  Assert.AreEqual(0, Points(mStore));
  Assert.IsTrue(TFile.Exists(FFile + TAtlasDataFile.cDefectExtension));
  mStore.Accepted('a');
  Assert.IsTrue(TFile.Exists(FFile), 'danach wird wieder geschrieben');
end;

procedure TAtlasLearnedStoreTests.UnreadableFileIsNotOverwritten;
var
  mStore: IAtlasLearnedStore;
  mLock: TFileStream;
begin
  TAtlasDataFile.Write(FFile, '{"groups": {}}');
  mLock := TFileStream.Create(FFile, fmOpenReadWrite or fmShareExclusive);
  try
    mStore := NewStore;
  finally
    mLock.Free;
  end;
  mStore.Accepted('a');
  Assert.IsTrue(Points(mStore) > 0, 'zählt im Speicher weiter');
  Assert.AreEqual('{"groups": {}}', TFile.ReadAllText(FFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLearnedStoreTests);

end.
