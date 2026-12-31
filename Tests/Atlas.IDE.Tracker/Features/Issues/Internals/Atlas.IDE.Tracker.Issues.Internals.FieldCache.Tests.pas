unit Atlas.IDE.Tracker.Issues.Internals.FieldCache.Tests;

// Zuletzt gelesene Felder je Issue auf der Platte (#2434): Rundreise mit allen Angaben, Ablage neben der Vorschau,
// Ablauf nach sieben Tagen, unlesbare und fremde Dateien, Aufräumen ohne die Dateien der Vorschau anzufassen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.FieldCache;

type
  /// <summary>Felder speichern, laden und aufräumen, in einem Ordner unter Temp.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldCacheTests = class
  private
    /// <summary>Ordner der Vorschau unter Temp.</summary>
    FFolder: string;
    /// <summary>Zugriff auf die Platte wie im Plugin.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Prüfling.</summary>
    FCache: TAtlasIssueFieldCache;
    /// <summary>Datei AName im Ordner des Trackers.</summary>
    function FileOf(const AName: string): string;
    /// <summary>Ist zum Issue AKey ein Stand gespeichert, der noch gilt?</summary>
    function Known(const AKey: string): Boolean;
    /// <summary>Wert AName der Datei zu AKey durch AText ersetzen.</summary>
    procedure Patch(const AKey, AName, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Angaben eines Blatts kommen zurück: Art, Werte, Übergänge, Schalter und Texte.</summary>
    [Test]
    procedure RoundTripKeepsEverything;
    /// <summary>Das Bild einer Person kommt ungekürzt zurück; eine Adresse ohne https in der Datei zählt nicht (#2455).
    /// </summary>
    [Test]
    procedure PicturesNeedHttps;
    /// <summary>Ein Feld, dessen Wert sich nicht lesen ließ, wird nicht gemerkt: Beim nächsten Mal sähe es leer aus.
    /// </summary>
    [Test]
    procedure UnreadFieldIsLeftOut;
    /// <summary>Die Datei liegt je Tracker und Kennung mit der Endung .fields; die Vorschau räumt sie nicht weg.
    /// </summary>
    [Test]
    procedure FileSitsBesideThePreview;
    /// <summary>Nach sieben Tagen und ohne lesbare Zeit gilt der Stand als fehlend.</summary>
    [Test]
    procedure ExpiresAfterMaxAge;
    /// <summary>Kaputte Dateien, andere Versionen und Dateien ohne Kennung gelten als fehlend.</summary>
    [Test]
    procedure RejectsBrokenAndOtherVersions;
    /// <summary>Eine Feldart, die diese Fassung nicht kennt, ist nur lesbar.</summary>
    [Test]
    procedure UnknownKindIsReadOnly;
    /// <summary>Aufräumen löscht abgelaufene und kaputte Stände, sonst nichts.</summary>
    [Test]
    procedure PruneDeletesOnlyOldSheets;
    /// <summary>Ohne Ordner, Server oder Kennung wird nichts gespeichert.</summary>
    [Test]
    procedure NothingWithoutFolderServerOrKey;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

/// <summary>Tracker der Tests.</summary>
function Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', 'ATL', '');
end;

/// <summary>Zustand mit Übergängen.</summary>
function StateField: TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := '82-1';
  Result.ProjectFieldId := '92-1';
  Result.Name := 'Status';
  Result.TypeName := 'StateMachineIssueCustomField';
  Result.Kind := TAtlasIssueFieldType.StateMachine;
  Result.Values := [TAtlasIssueFieldValue.Create('69-1', 'In Arbeit')];
  Result.Values[0].Color := '#ffcc00';
  Result.Events := [TAtlasTrackerTransition.Create('fertig', 'Fertigstellen')];
end;

/// <summary>Mehrere Personen, privat, darf leer sein.</summary>
function ReviewerField: TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := '82-2';
  Result.Name := 'Prüfer';
  Result.Kind := TAtlasIssueFieldType.User;
  Result.Multi := True;
  Result.CanBeEmpty := True;
  Result.EmptyText := 'Nicht zugewiesen';
  Result.Restricted := True;
  Result.Values := [TAtlasIssueFieldValue.Person('1-1', 'anna', 'Anna Beispiel'),
    TAtlasIssueFieldValue.Person('', 'bert', '')];
end;

/// <summary>Zeitraum mit Anzeige des Trackers.</summary>
function EstimateField: TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := '82-3';
  Result.Kind := TAtlasIssueFieldType.Period;
  Result.Raw := '150';
  Result.Shown := '2 Std. 30 Min.';
end;

/// <summary>Sprint auf einem Board.</summary>
function BoardField: TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := TAtlasIssueFieldIds.cBoards;
  Result.Kind := TAtlasIssueFieldType.Board;
  Result.Multi := True;
  Result.Values := [TAtlasIssueFieldValue.Create('110-3', 'Sprint 14')];
  Result.Values[0].Group := 'Atlas-Board';
end;

/// <summary>Blatt des Issues AKey mit einem Feld je Besonderheit.</summary>
function Sheet(const AKey: string): TAtlasIssueFieldSheet;
begin
  Result := Default(TAtlasIssueFieldSheet);
  Result.Key := AKey;
  Result.ProjectId := '0-1';
  Result.Project := 'ATL';
  Result.Fields := [StateField, ReviewerField, EstimateField, BoardField];
end;

{ TAtlasIssueFieldCacheTests }

procedure TAtlasIssueFieldCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasFieldCache-' + TGUID.NewGuid.ToString);
  FFiles := TAtlasTrackerLocalFiles.Create;
  FCache := TAtlasIssueFieldCache.Create(FFolder, FFiles);
end;

procedure TAtlasIssueFieldCacheTests.TearDown;
begin
  FreeAndNil(FCache);
  FFiles := nil;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TAtlasIssueFieldCacheTests.FileOf(const AName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, TAtlasTrackerIssueCache.TrackerId(Target)), AName);
end;

function TAtlasIssueFieldCacheTests.Known(const AKey: string): Boolean;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Result := FCache.TryLoad(Target, AKey, mSheet);
end;

procedure TAtlasIssueFieldCacheTests.Patch(const AKey, AName, AText: string);
var
  mRoot: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(TFile.ReadAllText(FileOf(AKey + '.fields'), TEncoding.UTF8));
  try
    mRoot.RemovePair(AName).Free;
    mRoot.AddPair(AName, AText);
    TFile.WriteAllText(FileOf(AKey + '.fields'), mRoot.ToJSON, TEncoding.UTF8);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasIssueFieldCacheTests.RoundTripKeepsEverything;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  FCache.Save(Target, Sheet('ATL-1'));
  Assert.IsTrue(FCache.TryLoad(Target, 'ATL-1', mSheet));
  Assert.AreEqual('ATL-1', mSheet.Key);
  Assert.AreEqual('0-1', mSheet.ProjectId);
  Assert.AreEqual('ATL', mSheet.Project);
  Assert.AreEqual(4, Integer(Length(mSheet.Fields)));
  Assert.AreEqual('92-1', mSheet.Fields[0].ProjectFieldId);
  Assert.AreEqual('StateMachineIssueCustomField', mSheet.Fields[0].TypeName);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.StateMachine, mSheet.Fields[0].Kind);
  Assert.AreEqual('#ffcc00', mSheet.Fields[0].Values[0].Color);
  Assert.AreEqual('Fertigstellen', mSheet.Fields[0].Events[0].Name);
  Assert.AreEqual('fertig', mSheet.Fields[0].Events[0].Id);
  Assert.IsFalse(mSheet.Fields[0].Multi or mSheet.Fields[0].CanBeEmpty or mSheet.Fields[0].Restricted);
  Assert.IsTrue(mSheet.Fields[1].Multi and mSheet.Fields[1].CanBeEmpty and mSheet.Fields[1].Restricted);
  Assert.AreEqual('Prüfer', mSheet.Fields[1].Name);
  Assert.AreEqual('Nicht zugewiesen', mSheet.Fields[1].EmptyText);
  Assert.AreEqual('anna', mSheet.Fields[1].Values[0].Login);
  Assert.AreEqual('bert', mSheet.Fields[1].Values[1].Name);
  Assert.AreEqual('150', mSheet.Fields[2].Raw);
  Assert.AreEqual('2 Std. 30 Min.', mSheet.Fields[2].Shown);
  Assert.AreEqual(TAtlasIssueFieldIds.cBoards, mSheet.Fields[3].Id);
  Assert.AreEqual('Atlas-Board', mSheet.Fields[3].Values[0].Group);
end;

procedure TAtlasIssueFieldCacheTests.PicturesNeedHttps;
const
  cPicture = 'https://beispiel.youtrack.cloud/hub/api/rest/avatar/7a?s=48';
var
  mSheet: TAtlasIssueFieldSheet;
begin
  mSheet := Sheet('ATL-1');
  mSheet.Fields[1].Values[0].Avatar := cPicture;
  mSheet.Fields[1].Values[1].Avatar := 'http://beispiel.youtrack.cloud/hub/1.png';
  FCache.Save(Target, mSheet);
  Assert.IsTrue(FCache.TryLoad(Target, 'ATL-1', mSheet));
  Assert.AreEqual(cPicture, mSheet.Fields[1].Values[0].Avatar);
  Assert.AreEqual('', mSheet.Fields[1].Values[1].Avatar, 'ohne https');
  Assert.AreEqual('', mSheet.Fields[0].Values[0].Avatar, 'keine Person');
end;

procedure TAtlasIssueFieldCacheTests.UnreadFieldIsLeftOut;
var
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  mSheet := Sheet('ATL-1');
  mSheet.Fields[3].Values := nil;
  mSheet.Fields[3].Problem := 'Kein Leserecht';
  FCache.Save(Target, mSheet);
  Assert.IsTrue(FCache.TryLoad(Target, 'ATL-1', mSheet));
  Assert.AreEqual(3, Integer(Length(mSheet.Fields)));
  Assert.IsFalse(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField));
end;

procedure TAtlasIssueFieldCacheTests.FileSitsBesideThePreview;
const
  cOneYear = 365;
var
  mPreview: TAtlasTrackerIssueCache;
begin
  FCache.Save(Target, Sheet('ATL-1'));
  Assert.IsTrue(TFile.Exists(FileOf('ATL-1.fields')));
  TTrackerTestEnvironment.Install(FFiles, nil);
  mPreview := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mPreview.Prune(Now + cOneYear);
  finally
    mPreview.Free;
    TTrackerTestEnvironment.Uninstall;
  end;
  Assert.IsTrue(Known('ATL-1'));
end;

procedure TAtlasIssueFieldCacheTests.ExpiresAfterMaxAge;
begin
  FCache.Save(Target, Sheet('ATL-1'));
  Patch('ATL-1', 'fetched', TJsonBuild.IsoTime(Now - TAtlasIssueFieldCache.cMaxAgeDays + 1));
  Assert.IsTrue(Known('ATL-1'), 'noch keine sieben Tage');
  Patch('ATL-1', 'fetched', TJsonBuild.IsoTime(Now - TAtlasIssueFieldCache.cMaxAgeDays - 1));
  Assert.IsFalse(Known('ATL-1'), 'abgelaufen');
  Patch('ATL-1', 'fetched', 'gestern');
  Assert.IsFalse(Known('ATL-1'), 'ohne lesbare Zeit');
  FCache.Save(Target, Sheet('ATL-1'));
  Assert.IsTrue(Known('ATL-1'), 'neuer Stand');
end;

procedure TAtlasIssueFieldCacheTests.RejectsBrokenAndOtherVersions;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Assert.IsFalse(Known('ATL-1'), 'nie gespeichert');
  FCache.Save(Target, Sheet('ATL-1'));
  Patch('ATL-1', 'version', '99');
  Assert.IsFalse(Known('ATL-1'));
  FCache.Save(Target, Sheet('ATL-1'));
  Patch('ATL-1', 'key', '');
  Assert.IsFalse(Known('ATL-1'));
  TFile.WriteAllText(FileOf('ATL-1.fields'), '{kaputt');
  Assert.IsFalse(FCache.TryLoad(Target, 'ATL-1', mSheet));
  Assert.AreEqual('', mSheet.Key);
  Assert.AreEqual(0, Integer(Length(mSheet.Fields)));
end;

procedure TAtlasIssueFieldCacheTests.UnknownKindIsReadOnly;
var
  mText: string;
  mSheet: TAtlasIssueFieldSheet;
begin
  FCache.Save(Target, Sheet('ATL-1'));
  mText := TFile.ReadAllText(FileOf('ATL-1.fields'), TEncoding.UTF8);
  TFile.WriteAllText(FileOf('ATL-1.fields'), mText.Replace('"period"', '"rating"'), TEncoding.UTF8);
  Assert.IsTrue(FCache.TryLoad(Target, 'ATL-1', mSheet));
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Unknown, mSheet.Fields[2].Kind);
end;

procedure TAtlasIssueFieldCacheTests.PruneDeletesOnlyOldSheets;
begin
  FCache.Prune;
  FCache.Save(Target, Sheet('ATL-1'));
  FCache.Save(Target, Sheet('ATL-2'));
  Patch('ATL-1', 'fetched', TJsonBuild.IsoTime(Now - TAtlasIssueFieldCache.cMaxAgeDays - 1));
  TFile.WriteAllText(FileOf('kaputt.fields'), '{');
  TFile.WriteAllText(FileOf('ATL-1.json'), '{');
  FCache.Prune;
  Assert.IsFalse(TFile.Exists(FileOf('ATL-1.fields')), 'alt');
  Assert.IsFalse(TFile.Exists(FileOf('kaputt.fields')), 'kaputt');
  Assert.IsTrue(TFile.Exists(FileOf('ATL-2.fields')), 'frisch');
  Assert.IsTrue(TFile.Exists(FileOf('ATL-1.json')), 'gehört der Vorschau');
end;

procedure TAtlasIssueFieldCacheTests.NothingWithoutFolderServerOrKey;
var
  mSheet: TAtlasIssueFieldSheet;
  mMemoryOnly: TAtlasIssueFieldCache;
begin
  FCache.Save(Target, Sheet(''));
  FCache.Save(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', ''), Sheet('ATL-1'));
  Assert.IsFalse(TDirectory.Exists(FFolder));
  mMemoryOnly := TAtlasIssueFieldCache.Create('', FFiles);
  try
    mMemoryOnly.Save(Target, Sheet('ATL-1'));
    Assert.IsFalse(mMemoryOnly.TryLoad(Target, 'ATL-1', mSheet));
    mMemoryOnly.Prune;
  finally
    mMemoryOnly.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldCacheTests);

end.
