/// <summary>Umsetzung von IEditingBookmarks über TBookmarkStore.</summary>
unit Editing.Providers.Bookmarks;

interface

uses
  Atlas.Common.Documents.Contract,
  Editing.Contract.Bookmarks,
  Editing.Internals.Bookmarks;

type
  /// <summary>Hält die Fundstellen je Datei; geöffnete Dokumente gehen vor der Platte.</summary>
  TEditingBookmarksProvider = class(TInterfacedObject, IEditingBookmarks)
  private
    FDocuments: IDocumentStore;
    FReadText: TDocumentReadText;
    FStore: TBookmarkStore;
    /// <summary>Stand von AFileName: geöffnete Dateien nach Version (negativ), sonst nach Änderungszeit; 0 ohne
    /// Datei.</summary>
    function StampOf(const AFileName: string): Int64;
  public
    /// <summary>Lesezeichen über den Dokumentspeicher ADocuments; AReadText liest eine Datei nach ihrem Pfad.</summary>
    constructor Create(const ADocuments: IDocumentStore; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Collect(const AFileNames: TArray<string>): TArray<TBookmarkHit>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Uris;

{ TEditingBookmarksProvider }

constructor TEditingBookmarksProvider.Create(const ADocuments: IDocumentStore; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FDocuments := ADocuments;
  FReadText := AReadText;
  FStore := TBookmarkStore.Create;
end;

destructor TEditingBookmarksProvider.Destroy;
begin
  FreeAndNil(FStore);
  inherited;
end;

function TEditingBookmarksProvider.StampOf(const AFileName: string): Int64;
var
  mDocument: ITextDocument;
begin
  if FDocuments.TryGet(TDocumentUris.FromPath(AFileName), mDocument) then
  begin
    Result := -1 - mDocument.Version;
  end
  else if FileExists(AFileName) then
  begin
    Result := Trunc(TFile.GetLastWriteTimeUtc(AFileName) * MSecsPerDay);
  end
  else
  begin
    Result := 0;
  end;
end;

function TEditingBookmarksProvider.Collect(const AFileNames: TArray<string>): TArray<TBookmarkHit>;
var
  mFileName: string;
begin
  for mFileName in AFileNames do
  begin
    FStore.Update(mFileName, StampOf(mFileName), FReadText);
  end;
  FStore.Retain(AFileNames);
  Result := FStore.All;
end;

end.
