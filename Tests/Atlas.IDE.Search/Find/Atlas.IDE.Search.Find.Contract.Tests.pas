unit Atlas.IDE.Search.Find.Contract.Tests;

// Werte der Suche (#893, #2287): Schlüssel der Suche über Dateien, Dateimasken, Quelle einer Datei, Vorschau
// beim Ersetzen und Bereich einer leeren Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchContractTests = class
  public
    [Test]
    procedure FilesKeyIgnoresWhatDoesNotChangeTheHits;
    [Test]
    procedure FilesKeyChangesWithTextOptionsScopeAndMasks;
    [Test]
    procedure FileMasksEmptyAndIncludes;
    [Test]
    procedure SourceFromDiskAndFromBuffer;
    [Test]
    procedure ReplacePreviewCaption;
    [Test]
    procedure WholeOfNoLinesIsEmpty;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Contract;

function Query: TAtlasSearchQuery;
begin
  Result := Default(TAtlasSearchQuery);
  Result.Text := 'Kunde';
  Result.Scope := TAtlasSearchScope.Project;
  Result.FileMasks := '*.pas';
end;

{ TAtlasSearchContractTests }

procedure TAtlasSearchContractTests.FilesKeyIgnoresWhatDoesNotChangeTheHits;
var
  mOther: TAtlasSearchQuery;
begin
  // Ebene, Bereich, Datei und „Groß-/Kleinschreibung erhalten“ betreffen nur die offene Datei bzw. das Ersetzen.
  mOther := Query;
  mOther.Level := 2;
  mOther.Area := TAtlasSearchArea.Create(1, 0, 4, 0);
  mOther.FileName := 'C:\P\Kunden.pas';
  mOther.Options.PreserveCase := True;
  Assert.AreEqual(Query.FilesKey, mOther.FilesKey);
end;

procedure TAtlasSearchContractTests.FilesKeyChangesWithTextOptionsScopeAndMasks;
var
  mKeys: TArray<string>;
  mQuery: TAtlasSearchQuery;
  mIndex, mOther: Integer;
begin
  mKeys := [Query.FilesKey];
  mQuery := Query;
  mQuery.Text := 'kunde';
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Options.CaseSensitive := True;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Options.WholeWord := True;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Options.Identifier := True;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Options.Regex := True;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Options.Value := True;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.Scope := TAtlasSearchScope.ProjectGroup;
  mKeys := mKeys + [mQuery.FilesKey];
  mQuery := Query;
  mQuery.FileMasks := '*.dfm';
  mKeys := mKeys + [mQuery.FilesKey];
  for mIndex := 0 to High(mKeys) do
  begin
    for mOther := mIndex + 1 to High(mKeys) do
    begin
      Assert.AreNotEqual(mKeys[mIndex], mKeys[mOther], 'Schlüssel ' + mKeys[mIndex]);
    end;
  end;
end;

procedure TAtlasSearchContractTests.FileMasksEmptyAndIncludes;
var
  mMasks: TAtlasFileMasks;
begin
  mMasks := Default(TAtlasFileMasks);
  Assert.IsTrue(mMasks.IsEmpty);
  Assert.IsFalse(mMasks.HasIncludes);
  mMasks.Excludes := TArray<string>.Create('Test\*');
  Assert.IsFalse(mMasks.IsEmpty, 'nur Ausschlüsse');
  Assert.IsFalse(mMasks.HasIncludes);
  mMasks.Includes := TArray<string>.Create('*.pas');
  Assert.IsFalse(mMasks.IsEmpty);
  Assert.IsTrue(mMasks.HasIncludes);
  mMasks.Excludes := nil;
  Assert.IsFalse(mMasks.IsEmpty, 'nur Einschlüsse');
end;

procedure TAtlasSearchContractTests.SourceFromDiskAndFromBuffer;
var
  mSource: TAtlasSearchSource;
begin
  // Ein leerer Puffer ist trotzdem Text aus dem Editor, nicht die Datei auf der Platte.
  mSource := TAtlasSearchSource.FromBuffer('C:\P\B.pas', '');
  Assert.AreEqual('C:\P\B.pas', mSource.FileName);
  Assert.IsTrue(mSource.HasText);
  mSource := TAtlasSearchSource.FromBuffer('C:\P\B.pas', 'unit B;');
  Assert.AreEqual('unit B;', mSource.Text);
  // Dieselbe Variable: von der Platte setzt Text und HasText zurück, statt den Puffer stehen zu lassen.
  mSource := TAtlasSearchSource.FromDisk('C:\P\A.pas');
  Assert.AreEqual('C:\P\A.pas', mSource.FileName);
  Assert.IsFalse(mSource.HasText);
  Assert.AreEqual('', mSource.Text);
end;

procedure TAtlasSearchContractTests.ReplacePreviewCaption;
var
  mPreview: TAtlasReplacePreview;
begin
  mPreview := Default(TAtlasReplacePreview);
  mPreview.Before := 'Kunde';
  mPreview.After := 'Client';
  Assert.AreEqual('Kunde → Client', mPreview.Caption);
end;

procedure TAtlasSearchContractTests.WholeOfNoLinesIsEmpty;
var
  mArea: TAtlasSearchArea;
begin
  mArea := TAtlasSearchArea.Whole(TArray<string>.Create('ab', 'cde'));
  Assert.AreEqual(1, mArea.Stop.Line);
  Assert.AreEqual(3, mArea.Stop.Character);
  Assert.IsFalse(mArea.IsEmpty);
  // Dieselbe Variable: ohne Zeilen ist der Bereich leer, nichts vom vorigen bleibt stehen.
  mArea := TAtlasSearchArea.Whole(nil);
  Assert.IsTrue(mArea.IsEmpty);
  Assert.AreEqual(0, mArea.Stop.Line);
  Assert.AreEqual(0, mArea.Stop.Character);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchContractTests);

end.
