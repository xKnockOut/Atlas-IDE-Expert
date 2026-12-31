unit Atlas.IDE.SelfTest.Scenarios.Hosting.Sets.Tests;

// Tests für die Szenariensätze des Selbsttests (#3638): Lesen aus dem Ordner, Wahl behalten, Wählen, Suchen nach
// Kennung und die Beschriftungen für die Auswahl.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestSetsTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Sätze ist nichts gewählt, Wählen scheitert, die Auswahl ist leer.</summary>
    [Test]
    procedure EmptyFolderHasNoCurrent;
    /// <summary>Die Sätze stehen nach Dateinamen, der erste ist gewählt.</summary>
    [Test]
    procedure LoadsSetsInFileOrderAndSelectsFirst;
    /// <summary>Ein Szenario „je Modul“ wird beim Lesen auf die Module der IDE aufgeteilt.</summary>
    [Test]
    procedure SplitsPerModule;
    /// <summary>Neu lesen behält die Wahl, wenn es den Satz noch gibt, sonst fällt sie auf den ersten.</summary>
    [Test]
    procedure ReloadKeepsChosenSetWhileItExists;
    /// <summary>Wählen gilt nur für andere, vorhandene Sätze.</summary>
    [Test]
    procedure SelectRejectsSameAndOutOfRange;
    /// <summary>Die Kennung wird ohne Groß- und Kleinschreibung gesucht, unbekannte geben -1.</summary>
    [Test]
    procedure IndexOfIgnoresCase;
    /// <summary>Die Beschriftung nennt Titel und Zahl der Szenarien; Szenarien sind die des gewählten Satzes.</summary>
    [Test]
    procedure CaptionsAndScenariosFollowTheSets;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.SelfTest.Scenarios.TestHost,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Sets;

var
  GSavedLanguage: TAtlasLanguage;

const
  cScenario = '{"id":"%s","title":"%s","area":"Hover","file":"Main.pas",' +
    '"expect":[{"probe":"hover.text","contains":"X"}]}';

/// <summary>Satzdatei AName.json mit Satzkennung AId und Szenarien der Kennungen AIds im Ordner AFolder.</summary>
procedure WriteSet(const AFolder, AName, AId: string; const AIds: array of string);
var
  mBody: string;
  mId: string;
begin
  mBody := '';
  for mId in AIds do
  begin
    if mBody <> '' then
    begin
      mBody := mBody + ',';
    end;
    mBody := mBody + Format(cScenario, [mId, mId]);
  end;
  TDirectory.CreateDirectory(AFolder);
  TFile.WriteAllText(TPath.Combine(AFolder, AName + '.json'),
    '{"set":"' + AId + '","title":"Set ' + AId + '","scenarios":[' + mBody + ']}', TEncoding.UTF8);
end;

{ TAtlasSelfTestSetsTests }

procedure TAtlasSelfTestSetsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Sets-' + IntToStr(Random(MaxInt)));
  GSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasSelfTestSetsTests.TearDown;
begin
  TAtlasStrings.Language := GSavedLanguage;
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasSelfTestSetsTests.EmptyFolderHasNoCurrent;
var
  mSets: TAtlasSelfTestSets;
begin
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.AreEqual(-1, mSets.Index);
    Assert.IsFalse(mSets.HasCurrent);
    Assert.AreEqual('', mSets.Current.Id);
    Assert.AreEqual(0, Integer(Length(mSets.Scenarios)));
    Assert.AreEqual(0, Integer(Length(mSets.Captions)));
    Assert.IsFalse(mSets.Select(0));
    Assert.AreEqual(-1, mSets.IndexOf('smoke'));
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.SplitsPerModule;
var
  mSets: TAtlasSelfTestSets;
begin
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'unload.json'), '{"set":"unload","scenarios":[{"id":"unload",' +
    '"title":"Unload {module}","area":"Modules","file":"x.pas","forEachModule":{},"steps":[{"unload":"{module}"}],' +
    '"expect":[{"probe":"module.state","argument":"{module}","empty":true}]}]}', TEncoding.UTF8);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, TArray<string>.Create('atlas.notes', 'atlas.bookmarks'));
    Assert.AreEqual(2, Integer(Length(mSets.Scenarios)));
    Assert.AreEqual('unload.atlas.bookmarks', mSets.Scenarios[1].Id);
    Assert.AreEqual('Unload atlas.bookmarks', mSets.Scenarios[1].Title);
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.LoadsSetsInFileOrderAndSelectsFirst;
var
  mSets: TAtlasSelfTestSets;
begin
  WriteSet(FFolder, 'smoke', 'smoke', ['a.one', 'a.two']);
  WriteSet(FFolder, 'other', 'other', ['b.one']);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.AreEqual(2, Integer(Length(mSets.Items)));
    Assert.AreEqual(0, mSets.Index);
    Assert.AreEqual('other', mSets.Current.Id);
    Assert.AreEqual('smoke', mSets.Items[1].Id);
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.ReloadKeepsChosenSetWhileItExists;
var
  mSets: TAtlasSelfTestSets;
begin
  WriteSet(FFolder, 'smoke', 'smoke', ['a.one']);
  WriteSet(FFolder, 'other', 'other', ['b.one']);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.IsTrue(mSets.Select(mSets.IndexOf('smoke')));
    WriteSet(FFolder, 'aaa', 'aaa', ['c.one']);
    mSets.Load(FFolder, nil);
    Assert.AreEqual('smoke', mSets.Current.Id, 'die Wahl wandert mit, auch wenn sich die Plätze verschieben');
    Assert.AreEqual(2, mSets.Index);
    TFile.Delete(TPath.Combine(FFolder, 'smoke.json'));
    mSets.Load(FFolder, nil);
    Assert.AreEqual(0, mSets.Index, 'ohne den Satz fällt die Wahl auf den ersten');
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.SelectRejectsSameAndOutOfRange;
var
  mSets: TAtlasSelfTestSets;
begin
  WriteSet(FFolder, 'smoke', 'smoke', ['a.one']);
  WriteSet(FFolder, 'other', 'other', ['b.one']);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.IsFalse(mSets.Select(0), 'schon gewählt');
    Assert.IsFalse(mSets.Select(-1));
    Assert.IsFalse(mSets.Select(2));
    Assert.IsTrue(mSets.Select(1));
    Assert.AreEqual(1, mSets.Index);
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.IndexOfIgnoresCase;
var
  mSets: TAtlasSelfTestSets;
begin
  WriteSet(FFolder, 'smoke', 'Smoke', ['a.one']);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.AreEqual(0, mSets.IndexOf('smoke'));
    Assert.AreEqual(0, mSets.IndexOf('SMOKE'));
    Assert.AreEqual(-1, mSets.IndexOf('nope'));
  finally
    mSets.Free;
  end;
end;

procedure TAtlasSelfTestSetsTests.CaptionsAndScenariosFollowTheSets;
var
  mSets: TAtlasSelfTestSets;
begin
  WriteSet(FFolder, 'smoke', 'smoke', ['a.one', 'a.two']);
  WriteSet(FFolder, 'other', 'other', ['b.one']);
  mSets := TAtlasSelfTestSets.Create(TestScenarioService);
  try
    mSets.Load(FFolder, nil);
    Assert.AreEqual(2, Integer(Length(mSets.Captions)));
    Assert.AreEqual('Set other (1)', mSets.Captions[0]);
    Assert.AreEqual('Set smoke (2)', mSets.Captions[1]);
    Assert.AreEqual(1, Integer(Length(mSets.Scenarios)));
    mSets.Select(1);
    Assert.AreEqual(2, Integer(Length(mSets.Scenarios)));
    Assert.AreEqual('a.two', mSets.Scenarios[1].Id);
  finally
    mSets.Free;
  end;
end;

end.
