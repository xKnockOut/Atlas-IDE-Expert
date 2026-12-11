unit Atlas.IDE.Editor.Adapters.EditorKeys.Tests;

// Test der Anbindung der Tastengruppen (Atlas.IDE.Editor.Adapters.EditorKeys): Gruppe und Aufnehmer kommen bei der
// gegebenen Prozedur an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorKeyGroupsAdapterTests = class
  public
    /// <summary>AddKeys reicht Gruppe und Aufnehmer unverändert weiter, je Aufruf einmal.</summary>
    [Test]
    procedure GroupAndSinkReachTheProcedure;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Editor.Adapters.EditorKeys;

procedure TAtlasEditorKeyGroupsAdapterTests.GroupAndSinkReachTheProcedure;
var
  mGroups: IAtlasEditorKeyGroups;
  mGroup: TAtlasEditorKeyGroup;
  mCalls: Integer;
begin
  mCalls := 0;
  mGroup := TAtlasEditorKeyGroup.Basics;
  mGroups := TAtlasEditorKeyGroupsAdapter.Create(
    procedure(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink)
    begin
      Inc(mCalls);
      mGroup := AGroup;
      Assert.IsTrue(AKeys = nil, 'der Aufnehmer kommt unverändert an');
    end);
  mGroups.AddKeys(TAtlasEditorKeyGroup.Search, nil);
  Assert.AreEqual(1, mCalls);
  Assert.AreEqual(Ord(TAtlasEditorKeyGroup.Search), Ord(mGroup));
  mGroups.AddKeys(TAtlasEditorKeyGroup.Jumps, nil);
  Assert.AreEqual(2, mCalls);
  Assert.AreEqual(Ord(TAtlasEditorKeyGroup.Jumps), Ord(mGroup));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorKeyGroupsAdapterTests);

end.
