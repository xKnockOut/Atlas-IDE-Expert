unit Atlas.IDE.Editor.Adapters.StickyHeader.Tests;

// Tests der Anbindung des mitlaufenden Kopfs an den CodeInsight-Manager (Atlas.IDE.Editor.Adapters.StickyHeader):
// Treffer und Fundstelle des Kopfs kommen aus der Quelle, die Arten werden auf die von Base abgebildet, ohne
// Quelle gibt es keinen Treffer und keinen Klick.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorStickyHeaderAdapterTests = class
  public
    /// <summary>Ohne Funktionen: kein Treffer, Zeile 0, Index -1, kein Strg+Klick.</summary>
    [Test]
    procedure WithoutSourceThereIsNoHit;
    /// <summary>Quelltext-Treffer und verdeckter Kopf werden auf die Arten von Base abgebildet; Zeile und Index
    /// kommen mit.</summary>
    [Test]
    procedure HitKindsAndPlaceAreForwarded;
    /// <summary>Ein Strg+Klick gilt, wenn die Quelle ihn meldet, für die gefragte Datei.</summary>
    [Test]
    procedure CtrlClickAsksTheSourceWithTheFile;
  end;

implementation

uses
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Editor.Adapters.StickyHeader;

procedure TAtlasEditorStickyHeaderAdapterTests.WithoutSourceThereIsNoHit;
var
  mAdapter: IAtlasStickyHeader;
  mLine, mIndex: Integer;
begin
  mAdapter := TAtlasStickyHeaderAdapter.Create(Default(Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHeaderSource));
  mLine := 5;
  mIndex := 7;
  Assert.AreEqual(Ord(TAtlasStickyHit.None), Ord(mAdapter.MouseSourceAt(3, mLine, mIndex)));
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(-1, mIndex);
  Assert.IsFalse(mAdapter.TakeCtrlClick('A.pas'));
end;

procedure TAtlasEditorStickyHeaderAdapterTests.HitKindsAndPlaceAreForwarded;
var
  mSource: Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHeaderSource;
  mAdapter: IAtlasStickyHeader;
  mHit: Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit;
  mLine, mIndex: Integer;
begin
  mHit := Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit.Source;
  mSource := Default(Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHeaderSource);
  mSource.MouseSourceAt :=
    function(AColumn: Integer; out ALine, AIndex: Integer): Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit
    begin
      ALine := AColumn * 10;
      AIndex := 2;
      Result := mHit;
    end;
  mAdapter := TAtlasStickyHeaderAdapter.Create(mSource);
  Assert.AreEqual(Ord(TAtlasStickyHit.Source), Ord(mAdapter.MouseSourceAt(4, mLine, mIndex)));
  Assert.AreEqual(40, mLine);
  Assert.AreEqual(2, mIndex);
  mHit := Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit.Covered;
  Assert.AreEqual(Ord(TAtlasStickyHit.Covered), Ord(mAdapter.MouseSourceAt(1, mLine, mIndex)));
  mHit := Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit.None;
  Assert.AreEqual(Ord(TAtlasStickyHit.None), Ord(mAdapter.MouseSourceAt(1, mLine, mIndex)));
end;

procedure TAtlasEditorStickyHeaderAdapterTests.CtrlClickAsksTheSourceWithTheFile;
var
  mSource: Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHeaderSource;
  mAdapter: IAtlasStickyHeader;
begin
  mSource := Default(Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHeaderSource);
  mSource.TakeCtrlClick :=
    function(const AFileName: string): Boolean
    begin
      Result := AFileName = 'A.pas';
    end;
  mAdapter := TAtlasStickyHeaderAdapter.Create(mSource);
  Assert.IsTrue(mAdapter.TakeCtrlClick('A.pas'));
  Assert.IsFalse(mAdapter.TakeCtrlClick('B.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorStickyHeaderAdapterTests);

end.
