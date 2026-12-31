unit Atlas.IDE.Base.Settings.Hosting.SnippetCatalog.Tests;

// Tests für das Datenmodell der Seite „Snippets“ (#51).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSnippetCatalogTests = class
  public
    [Test]
    procedure ListsAllWithOriginAndReplacement;
    [Test]
    procedure OnlyOwnAreEditable;
    [Test]
    procedure ValidatesOwnSnippets;
    [Test]
    procedure SavesChangedAndDeletesRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Settings.Hosting.SnippetCatalog;

function OwnSnippet(const APrefix, ABody: string): TAtlasSnippet;
begin
  Result := Default(TAtlasSnippet);
  Result.Prefix := APrefix;
  Result.Name := APrefix;
  Result.Body := ABody;
  Result.Origin := TAtlasSnippetOrigin.User;
end;

{ TAtlasSnippetCatalogTests }

procedure TAtlasSnippetCatalogTests.ListsAllWithOriginAndReplacement;
var
  mCatalog: TAtlasSnippetCatalog;
  mIde: TAtlasSnippet;
  mIndex: Integer;
begin
  mIde := OwnSnippet('forin', 'IDE;');
  mIde.Origin := TAtlasSnippetOrigin.Ide;
  mCatalog := TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, [mIde], [OwnSnippet('tryf', 'X;')]);
  try
    Assert.AreEqual(Integer(Length(TAtlasSnippets.BuiltIn)) + 2, mCatalog.Count);
    Assert.AreEqual<TAtlasSnippetOrigin>(TAtlasSnippetOrigin.User, mCatalog.Entry(0).Snippet.Origin);
    Assert.AreEqual<TAtlasSnippetOrigin>(TAtlasSnippetOrigin.Ide, mCatalog.Entry(1).Snippet.Origin);
    Assert.IsFalse(mCatalog.Replaced(0));
    Assert.IsFalse(mCatalog.Replaced(1));
    for mIndex := 2 to mCatalog.Count - 1 do
    begin
      if SameText(mCatalog.Entry(mIndex).Snippet.Prefix, 'tryf') or
        SameText(mCatalog.Entry(mIndex).Snippet.Prefix, 'forin') then
      begin
        Assert.IsTrue(mCatalog.Replaced(mIndex), mCatalog.Entry(mIndex).Snippet.Prefix);
      end
      else
      begin
        Assert.IsFalse(mCatalog.Replaced(mIndex), mCatalog.Entry(mIndex).Snippet.Prefix);
      end;
    end;
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasSnippetCatalogTests.OnlyOwnAreEditable;
var
  mCatalog: TAtlasSnippetCatalog;
  mChanged: TAtlasSnippet;
  mIndex, mLast: Integer;
begin
  mCatalog := TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, nil, nil);
  try
    mLast := mCatalog.Count - 1;
    Assert.IsFalse(mCatalog.Editable(mLast));
    mChanged := mCatalog.Entry(mLast).Snippet;
    mChanged.Body := 'geändert';
    mCatalog.Update(mLast, mChanged);
    Assert.AreNotEqual('geändert', mCatalog.Entry(mLast).Snippet.Body);
    Assert.IsFalse(mCatalog.Modified);
    // Kopie als eigene: steht vorn, gleiches Kürzel, ersetzt das Original.
    mIndex := mCatalog.CopyAsOwn(mLast);
    Assert.AreEqual(0, mIndex);
    Assert.IsTrue(mCatalog.Editable(0));
    Assert.AreEqual(mCatalog.Entry(mLast + 1).Snippet.Prefix, mCatalog.Entry(0).Snippet.Prefix);
    Assert.IsTrue(mCatalog.Replaced(mLast + 1));
    Assert.IsTrue(mCatalog.Modified);
    // Neue eigene: freies Kürzel, hinter den eigenen.
    mIndex := mCatalog.AddNew;
    Assert.AreEqual(1, mIndex);
    Assert.AreEqual('neu', mCatalog.Entry(1).Snippet.Prefix);
    Assert.AreEqual('neu2', mCatalog.Entry(mCatalog.AddNew).Snippet.Prefix);
    mCatalog.Delete(1);
    Assert.AreEqual('neu2', mCatalog.Entry(1).Snippet.Prefix);
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasSnippetCatalogTests.ValidatesOwnSnippets;
var
  mCatalog: TAtlasSnippetCatalog;
  mProblems: TArray<TAtlasSnippetProblem>;
begin
  mCatalog := TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, nil,
    [OwnSnippet('a', 'X;'), OwnSnippet('A', 'Y;'), OwnSnippet('', 'Z;'), OwnSnippet('b-c', ' '),
     OwnSnippet('tryf', 'W;')]);
  try
    Assert.IsFalse(mCatalog.Validate(mProblems));
    Assert.AreEqual(4, Integer(Length(mProblems)));
    Assert.AreEqual(1, mProblems[0].Index);
    Assert.AreEqual<TAtlasSnippetProblemKind>(TAtlasSnippetProblemKind.PrefixTwice, mProblems[0].Kind);
    Assert.AreEqual<TAtlasSnippetProblemKind>(TAtlasSnippetProblemKind.PrefixMissing, mProblems[1].Kind);
    Assert.AreEqual<TAtlasSnippetProblemKind>(TAtlasSnippetProblemKind.PrefixInvalid, mProblems[2].Kind);
    Assert.AreEqual<TAtlasSnippetProblemKind>(TAtlasSnippetProblemKind.BodyMissing, mProblems[3].Kind);
    // Gleiches Kürzel wie eine mitgelieferte ist erlaubt: die eigene ersetzt sie.
    Assert.AreEqual(3, mProblems[3].Index);
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasSnippetCatalogTests.SavesChangedAndDeletesRemoved;
var
  mFolder: string;
  mCatalog: TAtlasSnippetCatalog;
  mLoaded: TAtlasSnippetList;
  mErrors: TArray<string>;
  mChanged: TAtlasSnippet;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCatalog' + IntToStr(Random(1000000)));
  try
    mCatalog := TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, nil, nil);
    try
      mChanged := mCatalog.Entry(mCatalog.AddNew).Snippet;
      mChanged.Prefix := 'liste';
      mChanged.Description := 'Liste anlegen';
      mChanged.Body := '${1:L} := TStringList.Create;$0';
      mCatalog.Update(0, mChanged);
      mCatalog.AddNew;
      mCatalog.Save(mFolder);
      Assert.IsFalse(mCatalog.Modified);
    finally
      mCatalog.Free;
    end;
    mLoaded := TAtlasSnippets.LoadFolder(mFolder, mErrors);
    Assert.AreEqual(0, Integer(Length(mErrors)));
    Assert.AreEqual(2, Integer(Length(mLoaded)));
    Assert.IsTrue(FileExists(TPath.Combine(mFolder, 'liste.atlas-snippet')));
    // Löschen entfernt die Datei; das Umbenennen des Kürzels behält den Dateinamen.
    mCatalog := TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, nil, mLoaded);
    try
      mChanged := mCatalog.Entry(0).Snippet;
      mChanged.Prefix := 'liste2';
      mCatalog.Update(0, mChanged);
      mCatalog.Delete(1);
      mCatalog.Save(mFolder);
    finally
      mCatalog.Free;
    end;
    mLoaded := TAtlasSnippets.LoadFolder(mFolder, mErrors);
    Assert.AreEqual(1, Integer(Length(mLoaded)));
    Assert.AreEqual('liste2', mLoaded[0].Prefix);
    Assert.AreEqual('Liste anlegen', mLoaded[0].Description);
    Assert.AreEqual('${1:L} := TStringList.Create;$0', mLoaded[0].Body);
    Assert.IsTrue(FileExists(TPath.Combine(mFolder, 'liste.atlas-snippet')));
  finally
    if TDirectory.Exists(mFolder) then
    begin
      TDirectory.Delete(mFolder, True);
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSnippetCatalogTests);

end.
