unit Atlas.IDE.Rules.RuleEditor.Internals.Ignored.Tests;

// Tests der ignorierten Widersprüche je Einstellungsdatei (#2612): Format der Ablage, Schlüssel je Datei, Merken
// ohne Doppelte, unbrauchbare und unlesbare Ablage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasIgnoredConflictsTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParseReadsEachKeyOnce;
    [Test]
    procedure ParseRejectsUnusableText;
    [Test]
    procedure ToJsonRoundTripsWithFileAndFormat;
    [Test]
    procedure FileIsKeyedByTheSettingsFile;
    [Test]
    procedure AddRemembersPerFile;
    [Test]
    procedure AddKeepsEarlierEntriesAndSkipsDuplicates;
    [Test]
    procedure WithoutFolderOrFileNothingIsRemembered;
    [Test]
    procedure UnusableFileIsSetAsideAndReplaced;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Rules.RuleEditor.Internals.Ignored;

const
  cProject = 'C:\Projekte\App\atlas.json';
  cGlobal = 'C:\Users\Marco\AppData\Roaming\Atlas\atlas.json';
  cKey = 'method-order.placement';

{ TAtlasIgnoredConflictsTests }

procedure TAtlasIgnoredConflictsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIgnoredConflicts' + TGUID.NewGuid.ToString);
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasIgnoredConflictsTests.TearDown;
begin
  TAtlasDataFile.ForgetReports;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasIgnoredConflictsTests.ParseReadsEachKeyOnce;
var
  mIds: TArray<string>;
  mValid: Boolean;
begin
  mIds := TAtlasIgnoredConflicts.Parse('{"format": 1, "ignored": ["a.b", "c.d", "a.b", "", 7]}', mValid);
  Assert.IsTrue(mValid, 'gültig');
  Assert.AreEqual(2, Integer(Length(mIds)), 'je Schlüssel einmal, ohne leere und fremde Werte');
  Assert.AreEqual('a.b', mIds[0]);
  Assert.AreEqual('c.d', mIds[1]);
  mIds := TAtlasIgnoredConflicts.Parse('{"format": 1}', mValid);
  Assert.IsTrue(mValid, 'ohne ignored gültig');
  Assert.AreEqual(0, Integer(Length(mIds)));
end;

procedure TAtlasIgnoredConflictsTests.ParseRejectsUnusableText;
var
  mValid: Boolean;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIgnoredConflicts.Parse('kein JSON', mValid))));
  Assert.IsFalse(mValid, 'kein JSON');
  Assert.AreEqual(0, Integer(Length(TAtlasIgnoredConflicts.Parse('["a"]', mValid))));
  Assert.IsFalse(mValid, 'Liste statt Objekt');
end;

procedure TAtlasIgnoredConflictsTests.ToJsonRoundTripsWithFileAndFormat;
var
  mText: string;
  mRoot: TJSONValue;
  mValid: Boolean;
  mIds: TArray<string>;
begin
  mText := TAtlasIgnoredConflicts.ToJson(cProject, TArray<string>.Create(cKey, 'x.y'));
  mRoot := TJSONObject.ParseJSONValue(mText);
  try
    Assert.IsTrue(mRoot is TJSONObject, 'Objekt');
    Assert.AreEqual(cProject, TJSONObject(mRoot).GetValue<string>('file'), 'Datei zum Nachsehen');
    Assert.AreEqual(1, TJSONObject(mRoot).GetValue<Integer>('format'), 'Format');
  finally
    mRoot.Free;
  end;
  mIds := TAtlasIgnoredConflicts.Parse(mText, mValid);
  Assert.IsTrue(mValid, 'wieder lesbar');
  Assert.AreEqual(2, Integer(Length(mIds)));
  Assert.IsTrue(TAtlasIgnoredConflicts.Contains(mIds, 'X.Y'), 'ohne Groß-/Kleinschreibung');
end;

procedure TAtlasIgnoredConflictsTests.FileIsKeyedByTheSettingsFile;
var
  mProject, mGlobal: string;
begin
  mProject := TAtlasIgnoredConflicts.FileFor(FFolder, cProject);
  mGlobal := TAtlasIgnoredConflicts.FileFor(FFolder, cGlobal);
  Assert.AreNotEqual(mProject, mGlobal, 'je Datei eine Ablage');
  Assert.AreEqual(mProject, TAtlasIgnoredConflicts.FileFor(FFolder, cProject), 'stabil');
  Assert.AreEqual(FFolder, ExtractFileDir(mProject), 'im Ordner');
  Assert.AreEqual('.json', ExtractFileExt(mProject));
end;

procedure TAtlasIgnoredConflictsTests.AddRemembersPerFile;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIgnoredConflicts.Load(FFolder, cProject))), 'zuerst nichts');
  Assert.IsTrue(TAtlasIgnoredConflicts.Add(FFolder, cProject, cKey), 'gemerkt');
  Assert.IsTrue(TAtlasIgnoredConflicts.Contains(TAtlasIgnoredConflicts.Load(FFolder, cProject), cKey),
    'für die Projektdatei');
  Assert.IsFalse(TAtlasIgnoredConflicts.Contains(TAtlasIgnoredConflicts.Load(FFolder, cGlobal), cKey),
    'nicht für die globale Datei');
end;

procedure TAtlasIgnoredConflictsTests.AddKeepsEarlierEntriesAndSkipsDuplicates;
var
  mIds: TArray<string>;
begin
  Assert.IsTrue(TAtlasIgnoredConflicts.Add(FFolder, cProject, cKey));
  Assert.IsTrue(TAtlasIgnoredConflicts.Add(FFolder, cProject, cKey), 'zweimal ist kein Fehler');
  Assert.IsTrue(TAtlasIgnoredConflicts.Add(FFolder, cProject, 'x.y'));
  mIds := TAtlasIgnoredConflicts.Load(FFolder, cProject);
  Assert.AreEqual(2, Integer(Length(mIds)), 'je Schlüssel einmal');
  Assert.IsTrue(TAtlasIgnoredConflicts.Contains(mIds, cKey), 'früherer Eintrag bleibt');
  Assert.IsTrue(TAtlasIgnoredConflicts.Contains(mIds, 'x.y'), 'neuer Eintrag');
end;

procedure TAtlasIgnoredConflictsTests.WithoutFolderOrFileNothingIsRemembered;
begin
  Assert.IsFalse(TAtlasIgnoredConflicts.Add('', cProject, cKey), 'ohne Ordner');
  Assert.IsFalse(TAtlasIgnoredConflicts.Add(FFolder, '  ', cKey), 'ohne Datei');
  Assert.IsFalse(TAtlasIgnoredConflicts.Add(FFolder, cProject, ''), 'ohne Schlüssel');
  Assert.AreEqual(0, Integer(Length(TAtlasIgnoredConflicts.Load('', cProject))), 'Laden ohne Ordner');
  Assert.IsFalse(TDirectory.Exists(FFolder), 'nichts angelegt');
end;

procedure TAtlasIgnoredConflictsTests.UnusableFileIsSetAsideAndReplaced;
var
  mFile: string;
begin
  mFile := TAtlasIgnoredConflicts.FileFor(FFolder, cProject);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(mFile, 'halb geschrie', TEncoding.UTF8);
  Assert.IsTrue(TAtlasIgnoredConflicts.Add(FFolder, cProject, cKey), 'danach gemerkt');
  Assert.IsTrue(TFile.Exists(mFile + TAtlasDataFile.cDefectExtension), 'alter Inhalt liegt als .defekt daneben');
  Assert.IsTrue(TAtlasIgnoredConflicts.Contains(TAtlasIgnoredConflicts.Load(FFolder, cProject), cKey));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIgnoredConflictsTests);

end.
