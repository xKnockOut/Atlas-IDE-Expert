unit Editing.Providers.Bookmarks.Tests;

// Lesezeichen über IEditingBookmarks: unveränderte Dateien nur einmal lesen, entfallene vergessen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEditingBookmarksProviderTests = class
  public
    [Test]
    procedure ReadsAgainOnlyAfterChange;
    [Test]
    procedure ForgetsFilesOutsideTheProject;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Uris,
  Editing.Contract.Bookmarks,
  Editing.Providers.Bookmarks;

const
  cFirst = '/tmp/atlas-lesezeichen/A.pas';
  cSecond = '/tmp/atlas-lesezeichen/B.pas';
  cText = '// @bookmark Marke'#10'unit A;'#10'end.'#10;

{ TEditingBookmarksProviderTests }

procedure TEditingBookmarksProviderTests.ReadsAgainOnlyAfterChange;
var
  mDocuments: IDocumentStore;
  mBookmarks: IEditingBookmarks;
  mReads: Integer;
begin
  mReads := 0;
  mDocuments := TDocumentStore.Create;
  mBookmarks := TEditingBookmarksProvider.Create(mDocuments,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mReads);
      AText := cText;
      Result := True;
    end);
  mBookmarks.Collect(TArray<string>.Create(cFirst));
  mBookmarks.Collect(TArray<string>.Create(cFirst));
  Assert.AreEqual(1, mReads);
  mDocuments.Open(TDocumentUris.FromPath(cFirst), 'pascal', 1, cText);
  mBookmarks.Collect(TArray<string>.Create(cFirst));
  Assert.AreEqual(2, mReads, 'im Editor geöffnet');
end;

procedure TEditingBookmarksProviderTests.ForgetsFilesOutsideTheProject;
var
  mDocuments: IDocumentStore;
  mBookmarks: IEditingBookmarks;
  mHits: TArray<TBookmarkHit>;
begin
  mDocuments := TDocumentStore.Create;
  mBookmarks := TEditingBookmarksProvider.Create(mDocuments,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cText;
      Result := True;
    end);
  Assert.AreEqual(2, Integer(Length(mBookmarks.Collect(TArray<string>.Create(cFirst, cSecond)))));
  mHits := mBookmarks.Collect(TArray<string>.Create(cSecond));
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual(cSecond, mHits[0].FileName);
  Assert.AreEqual('Marke', mHits[0].Bookmark.Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingBookmarksProviderTests);

end.
