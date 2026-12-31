unit Atlas.IDE.Bookmarks.Marks.Internals.NoteStore.Tests;

// Tests der persönlichen Notizen (#545): Notizbuch (Anlegen, Ändern, Löschen,
// Neuverankern, Liste mit verwaisten Notizen am Ende) und Ablage (Format,
// unbekannte Felder, höheres Format, Platte, alle Notizbücher ohne geöffnetes
// Projekt). Die Verankerung selbst testet Atlas.Text.Anchors.Line.Tests.
// Verankern über die Methode (#3334): gelöschte Zeile („Zeile geändert“),
// umgebaute Umgebung, Überladungen, umbenannte und verschobene Methode, neu
// anheften, alte Notizbücher.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteStoreTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AddFindChangeAndRemove;
    [Test]
    procedure RelocateFollowsAndOrphans;
    [Test]
    procedure OrphanFileMarksAllNotes;
    /// <summary>Akzeptanzkriterium: Die Liste zeigt alle Notizen des Projekts.</summary>
    [Test]
    procedure GroupsListEveryNoteWithOrphansLast;
    [Test]
    procedure TitleIsFirstLine;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure RemindRoundTripAndOldFiles;
    [Test]
    procedure SetRemindResetsReminded;
    [Test]
    procedure GroupsListDueNotesFirst;
    [Test]
    procedure ParsesDocumentedFormat;
    [Test]
    procedure KeepsUnknownFields;
    /// <summary>Notiz in einer Quelle der Installation (#3337): Nach dem Wechsel der Delphi-Version (andere
    /// BDS-Wurzel) zeigt sie auf dieselbe Datei der neuen.</summary>
    [Test]
    procedure IdeFilesFollowDelphiVersion;
    /// <summary>Ein Projekt unter einer Wurzel der IDE (Beispiele) wechselt nicht mit: Seine Dateien bleiben
    /// absolut.</summary>
    [Test]
    procedure ProjectFilesStayAbsoluteUnderVariable;
    /// <summary>Unbekannte Variable: verwaist, der Pfad bleibt, und „verwaist“ steht nicht in der Datei.</summary>
    [Test]
    procedure UnknownVariableOrphansAndKeepsPath;
    [Test]
    procedure RejectsInvalidAndNewerFormat;
    [Test]
    procedure SaveAndLoadOnDisk;
    [Test]
    procedure EmptyBookRemovesFile;
    [Test]
    procedure SaveKeepsNewerFormatFile;
    /// <summary>Unbrauchbare Datei liegt danach als .defekt daneben; eine beim Lesen gesperrte wird nicht
    /// überschrieben.</summary>
    [Test]
    procedure BrokenFileSetAsideLockedFileKept;
    [Test]
    procedure LoadAllWithoutOpenProject;
    /// <summary>Akzeptanzkriterium „git status zeigt nichts“: die Ablage liegt im Notizordner, nie beim
    /// Projekt.</summary>
    [Test]
    procedure StorageLivesOutsideTheProject;
    /// <summary>Akzeptanzkriterium #3334: Zeile gelöscht, die Notiz bleibt in der Methode mit „Zeile geändert“,
    /// bis man sie bestätigt.</summary>
    [Test]
    procedure DeletedLineStaysInMethod;
    [Test]
    procedure RebuiltSurroundingsAndOverloads;
    [Test]
    procedure MissingMethodOrphansRenamedMethodFound;
    /// <summary>Akzeptanzkriterium #3334: außerhalb von Methoden wie bisher.</summary>
    [Test]
    procedure OutsideMethodsAsBefore;
    /// <summary>Notizen ohne Methodenfelder bekommen sie beim nächsten Verankern.</summary>
    [Test]
    procedure OldNotesGainMethodFields;
    /// <summary>„An Cursorzeile heften“ (#3334).</summary>
    [Test]
    procedure PinAtAnchorsOrphanedNote;
    /// <summary>„Nach … umziehen“ (#3334): die Methode steht jetzt in einer anderen Unit.</summary>
    [Test]
    procedure MoveToFollowsMethodIntoOtherUnit;
    [Test]
    procedure JsonKeepsMethodAndLineChanged;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Anchors.Line,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.Plugin.Projects.Summary,
  Atlas.Tests.TempFolder,
  Atlas.Text.AppData;

const
  cProject = 'C:\Projekte\Demo.dproj';
  cUnitFile = 'C:\Projekte\Kunde.pas';

function Code: TArray<string>;
begin
  Result := ['unit Kunde;', '', 'interface', '', 'implementation', '', 'function Runde(X: Double): Double;',
    'begin', '  Result := Round(X * 100) / 100;', 'end;', '', 'end.'];
end;

/// <summary>Zwei Überladungen; "Schreibe(S);" (Zeile 13) steht drei Zeilen unter dem Kopf von Lade(string).
/// </summary>
function MethodCode: TArray<string>;
begin
  Result := ['unit Lader;', 'interface', 'implementation', 'procedure Lade(A: Integer);', 'begin', '  Pruefe(A);',
    '  Schreibe(A);', '  Melde;', 'end;', '', 'procedure Lade(const S: string);', 'begin', '  Pruefe(S);',
    '  Schreibe(S);', '  Melde;', 'end;', '', 'end.'];
end;

function Insert(const ALines: TArray<string>; AAt: Integer; const ANew: TArray<string>): TArray<string>;
begin
  Result := Copy(ALines, 0, AAt) + ANew + Copy(ALines, AAt, Length(ALines) - AAt);
end;

function Without(const ALines: TArray<string>; AAt, ACount: Integer): TArray<string>;
begin
  Result := Copy(ALines, 0, AAt) + Copy(ALines, AAt + ACount, Length(ALines) - AAt - ACount);
end;

/// <summary>ALines mit ANew ab AAt statt der gleichen Zahl Zeilen.</summary>
function Replaced(const ALines: TArray<string>; AAt: Integer; const ANew: TArray<string>): TArray<string>;
begin
  Result := Insert(Without(ALines, AAt, Length(ANew)), AAt, ANew);
end;

function At(AYear, AMonth, ADay, AHour, AMinute, ASecond: Word): TDateTime;
begin
  Result := EncodeDate(AYear, AMonth, ADay) + EncodeTime(AHour, AMinute, ASecond, 0);
end;

function SameTime(A, B: TDateTime): Boolean;
begin
  Result := Abs(A - B) < 1 / 86400 / 2;
end;

{ TAtlasNoteStoreTests }

procedure TAtlasNoteStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNotes' + IntToStr(Random(1000000)));
  // Ohne Variablen aus der Umgebung: jeder Test setzt seine eigenen.
  TAtlasMarkPaths.Use(nil);
end;

procedure TAtlasNoteStoreTests.TearDown;
begin
  TAtlasMarkPaths.Use(nil);
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasNoteStoreTests.AddFindChangeAndRemove;
var
  mBook: TAtlasNoteBook;
  mId: string;
  mIndex: Integer;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mId := mBook.Add(cUnitFile, Code, 8, 'hier noch Rundung prüfen', At(2026, 10, 15, 9, 0, 0));
  Assert.AreNotEqual('', mId);
  Assert.AreEqual(1, Integer(mBook.Count));
  mIndex := mBook.IndexAt('c:/projekte/kunde.pas', 8);
  Assert.AreEqual(0, mIndex, 'Pfad ohne Groß-/Kleinschreibung');
  Assert.AreEqual(-1, mBook.IndexAt(cUnitFile, 7));
  Assert.AreEqual(1, Integer(Length(mBook.AtLine(cUnitFile, 8))));
  Assert.AreEqual('Result := Round(X * 100) / 100;', mBook.Notes[0].Anchor.Text);
  Assert.IsTrue(SameTime(At(2026, 10, 15, 9, 0, 0), mBook.Notes[0].Created));
  Assert.IsTrue(mBook.SetText(mId, 'Rundung prüfen'#10'und testen', At(2026, 10, 15, 10, 0, 0)));
  Assert.AreEqual('Rundung prüfen'#10'und testen', mBook.Notes[0].Text);
  Assert.IsTrue(SameTime(At(2026, 10, 15, 10, 0, 0), mBook.Notes[0].Changed));
  Assert.IsFalse(mBook.SetText('gibt-es-nicht', 'x', Now));
  Assert.AreNotEqual(mId, mBook.Add(cUnitFile, Code, 2, 'zweite', Now), 'Kennungen eindeutig');
  Assert.AreEqual(1, Integer(Length(mBook.Files)), 'eine Datei');
  Assert.IsTrue(mBook.Remove(mId));
  Assert.IsFalse(mBook.Remove(mId));
  Assert.AreEqual(1, Integer(mBook.Count));
end;

procedure TAtlasNoteStoreTests.RelocateFollowsAndOrphans;
var
  mBook: TAtlasNoteBook;
  mChanged: TArray<string>;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'Rundung', Now);
  mBook.Add('C:\Projekte\Andere.pas', Code, 8, 'andere Datei', Now);
  Assert.IsFalse(mBook.Relocate(cUnitFile, Code), 'nichts geändert');
  mChanged := Insert(Code, 0, ['// 1', '// 2']);
  Assert.IsTrue(mBook.Relocate(cUnitFile, mChanged));
  Assert.AreEqual(10, mBook.Notes[0].Line);
  Assert.AreEqual(8, mBook.Notes[1].Line, 'andere Datei unberührt');
  Assert.IsTrue(mBook.Notes[0].Anchor.SameAs(TAtlasLineAnchors.Capture(mChanged, 10)), 'neuer Stand gemerkt');
  // Funktion gelöscht: verwaist; wieder eingefügt (Rückgängig): wieder zugeordnet.
  Assert.IsTrue(mBook.Relocate(cUnitFile, Without(mChanged, 8, 4)));
  Assert.IsTrue(mBook.Notes[0].Orphaned);
  Assert.AreEqual(-1, mBook.IndexAt(cUnitFile, 10), 'verwaiste Notizen hängen an keiner Zeile');
  Assert.IsFalse(mBook.Relocate(cUnitFile, Without(mChanged, 8, 4)), 'bleibt verwaist');
  Assert.IsTrue(mBook.Relocate(cUnitFile, mChanged));
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  Assert.AreEqual(10, mBook.Notes[0].Line);
end;

procedure TAtlasNoteStoreTests.OrphanFileMarksAllNotes;
var
  mBook: TAtlasNoteBook;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'a', Now);
  mBook.Add(cUnitFile, Code, 2, 'b', Now);
  Assert.IsTrue(mBook.OrphanFile(cUnitFile));
  Assert.AreEqual(2, mBook.OrphanCount);
  Assert.IsFalse(mBook.OrphanFile(cUnitFile));
end;

procedure TAtlasNoteStoreTests.GroupsListEveryNoteWithOrphansLast;
var
  mBook: TAtlasNoteBook;
  mGroups: TArray<TAtlasNoteGroup>;
  mTotal, mIndex: Integer;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add('C:\Projekte\Zahlung.pas', Code, 8, 'z', Now);
  mBook.Add(cUnitFile, Code, 9, 'k2', Now);
  mBook.Add(cUnitFile, Code, 2, 'k1', Now);
  mBook.Add('C:\Projekte\Alt.pas', Code, 4, 'verwaist', Now);
  mBook.OrphanFile('C:\Projekte\Alt.pas');
  mGroups := mBook.Groups;
  Assert.AreEqual(3, Integer(Length(mGroups)));
  Assert.AreEqual(cUnitFile, mGroups[0].FileName, 'nach Dateiname');
  Assert.AreEqual('k1', mGroups[0].Notes[0].Text, 'nach Zeile');
  Assert.AreEqual('k2', mGroups[0].Notes[1].Text);
  Assert.AreEqual('C:\Projekte\Zahlung.pas', mGroups[1].FileName);
  Assert.IsTrue(mGroups[2].Orphaned, 'verwaiste am Ende');
  Assert.AreEqual('verwaist', mGroups[2].Notes[0].Text);
  mTotal := 0;
  for mIndex := 0 to High(mGroups) do
  begin
    Inc(mTotal, Length(mGroups[mIndex].Notes));
  end;
  Assert.AreEqual(Integer(mBook.Count), mTotal, 'alle Notizen des Projekts');
end;

procedure TAtlasNoteStoreTests.TitleIsFirstLine;
var
  mNote: TAtlasNote;
begin
  mNote := Default(TAtlasNote);
  mNote.Text := #10'  Rundung prüfen  '#10'Details';
  Assert.AreEqual('Rundung prüfen …', mNote.Title);
  mNote.Text := 'einzeilig';
  Assert.AreEqual('einzeilig', mNote.Title);
  mNote.Text := '';
  Assert.AreEqual('', mNote.Title);
end;

procedure TAtlasNoteStoreTests.JsonRoundTrip;
var
  mBook, mRead: TAtlasNoteBook;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'Rundung'#10'prüfen "genau"', At(2026, 10, 15, 9, 30, 0));
  mBook.Add(cUnitFile, Code, 2, 'zweite', At(2026, 10, 15, 9, 31, 0));
  mBook.Notes[1].Orphaned := True;
  Assert.IsTrue(TAtlasNotes.Parse(TAtlasNotes.ToJson(mBook), mRead));
  Assert.AreEqual(cProject, mRead.Project);
  Assert.AreEqual(2, Integer(mRead.Count));
  Assert.AreEqual(mBook.Notes[0].Id, mRead.Notes[0].Id);
  Assert.AreEqual(cUnitFile, mRead.Notes[0].FileName);
  Assert.AreEqual('Rundung'#10'prüfen "genau"', mRead.Notes[0].Text);
  Assert.IsTrue(mBook.Notes[0].Anchor.SameAs(mRead.Notes[0].Anchor), 'Anker vollständig');
  Assert.IsTrue(SameTime(mBook.Notes[0].Created, mRead.Notes[0].Created));
  Assert.IsTrue(SameTime(mBook.Notes[0].Changed, mRead.Notes[0].Changed));
  Assert.IsFalse(mRead.Notes[0].Orphaned);
  Assert.IsTrue(mRead.Notes[1].Orphaned);
end;

procedure TAtlasNoteStoreTests.RemindRoundTripAndOldFiles;
var
  mBook, mRead: TAtlasNoteBook;
  mRemind: TAtlasNoteRemind;
  mJson: string;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'nach dem Release', At(2026, 10, 15, 9, 30, 0));
  mBook.Add(cUnitFile, Code, 2, 'ohne', At(2026, 10, 15, 9, 31, 0));
  mRemind := Default(TAtlasNoteRemind);
  mRemind.Kind := TAtlasNoteRemindKind.Issue;
  mRemind.Value := ' 1234 ';
  Assert.IsTrue(mBook.SetRemind(mBook.Notes[0].Id, mRemind));
  mBook.Notes[0].Remind.NotBefore := At(2026, 12, 4, 8, 0, 0);
  mBook.Notes[0].Reminded := At(2026, 12, 3, 8, 0, 0);
  mJson := TAtlasNotes.ToJson(mBook);
  Assert.IsTrue(TAtlasNotes.Parse(mJson, mRead));
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.Issue), Ord(mRead.Notes[0].Remind.Kind));
  Assert.AreEqual('#1234', mRead.Notes[0].Remind.Value, 'Nummer wird wie bei GitHub "#1234"');
  Assert.IsTrue(SameTime(At(2026, 12, 4, 8, 0, 0), mRead.Notes[0].Remind.NotBefore));
  Assert.IsTrue(SameTime(At(2026, 12, 3, 8, 0, 0), mRead.Notes[0].Reminded));
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.None), Ord(mRead.Notes[1].Remind.Kind));
  Assert.AreEqual(1, Integer(Length(mJson.Split(['"remind"']))) - 1, 'nur die Notiz mit Erinnerung hat das Feld');
  // Eine ältere Datei ohne die Felder liest sich wie bisher; eine unbekannte Art fällt weg.
  Assert.IsTrue(TAtlasNotes.Parse('{"format": 1, "project": "p", "notes": [{"id": "a", "file": "f.pas", "line": 3,' +
    ' "remind": {"kind": "version", "value": "2.4"}}]}', mRead));
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.None), Ord(mRead.Notes[0].Remind.Kind));
  Assert.IsTrue(Pos('"format":1', mJson) > 0, 'Format bleibt 1');
end;

procedure TAtlasNoteStoreTests.SetRemindResetsReminded;
var
  mBook: TAtlasNoteBook;
  mRemind: TAtlasNoteRemind;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'x', Now);
  mRemind := Default(TAtlasNoteRemind);
  mRemind.Kind := TAtlasNoteRemindKind.Date;
  mRemind.Value := '2026-12-24';
  mBook.SetRemind(mBook.Notes[0].Id, mRemind);
  mBook.Notes[0].Reminded := Now;
  mBook.Notes[0].Remind.NotBefore := Now + 1;
  // Gleiche Bedingung: nichts zurücksetzen.
  mBook.SetRemind(mBook.Notes[0].Id, mRemind);
  Assert.IsTrue(mBook.Notes[0].Reminded > 0);
  // Andere Bedingung: neu melden, „Später“ gilt nicht mehr.
  mRemind.Value := '2026-12-31';
  mBook.SetRemind(mBook.Notes[0].Id, mRemind);
  Assert.IsFalse(mBook.Notes[0].Reminded > 0);
  Assert.IsFalse(mBook.Notes[0].Remind.NotBefore > 0);
  Assert.IsFalse(mBook.SetRemind('fehlt', mRemind));
end;

procedure TAtlasNoteStoreTests.GroupsListDueNotesFirst;
var
  mBook: TAtlasNoteBook;
  mGroups: TArray<TAtlasNoteGroup>;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add('C:\Projekte\Alpha.pas', Code, 8, 'a', Now);
  mBook.Add(cUnitFile, Code, 9, 'fällig', Now);
  mBook.Notes[1].Due := True;
  mGroups := mBook.Groups;
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Due, 'fällige vorn');
  Assert.AreEqual('fällig', mGroups[0].Notes[0].Text);
  Assert.AreEqual('C:\Projekte\Alpha.pas', mGroups[1].FileName, 'nicht doppelt in der Datei');
end;

procedure TAtlasNoteStoreTests.ParsesDocumentedFormat;
var
  mBook: TAtlasNoteBook;
begin
  Assert.IsTrue(TAtlasNotes.Parse(
    '{"format": 1, "project": "C:\\Projekte\\Demo.dproj", "notes": [' +
    '{"id": "a1", "file": "C:\\Projekte\\Kunde.pas", "line": 42, "text": "hier noch Rundung prüfen",' +
    ' "lineText": "Result := Round(X);", "before": ["begin", "var X: Double;"], "after": ["end;"],' +
    ' "created": "2026-10-15T09:30:00Z", "changed": "2026-10-15T10:00:00Z"},' +
    '{"file": "ohne Kennung"}, 7]}', mBook));
  Assert.AreEqual(1, Integer(mBook.Count), 'unvollständige Einträge übergangen');
  Assert.AreEqual(41, mBook.Notes[0].Line, '"line" zählt ab 1');
  Assert.AreEqual('Result := Round(X);', mBook.Notes[0].Anchor.Text);
  Assert.AreEqual('var X: Double;', mBook.Notes[0].Anchor.Before[1]);
  Assert.AreEqual(1, Integer(Length(mBook.Notes[0].Anchor.After)));
  Assert.IsTrue(SameTime(At(2026, 10, 15, 9, 30, 0), mBook.Notes[0].Created));
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  // Ohne "format" gilt 1.
  Assert.IsTrue(TAtlasNotes.Parse('{"project": "x", "notes": []}', mBook));
end;

procedure TAtlasNoteStoreTests.KeepsUnknownFields;
var
  mBook: TAtlasNoteBook;
  mRoot, mNote: TJSONObject;
begin
  Assert.IsTrue(TAtlasNotes.Parse('{"format": 1, "project": "p", "zukunft": {"a": 1}, "notes": [' +
    '{"id": "a1", "file": "f.pas", "line": 1, "text": "t", "farbe": "gelb"}]}', mBook));
  mBook.SetText('a1', 'neu', Now);
  mRoot := TJSONObject.ParseJSONValue(TAtlasNotes.ToJson(mBook)) as TJSONObject;
  try
    Assert.IsTrue(mRoot.GetValue('zukunft') is TJSONObject, 'oben');
    mNote := (mRoot.GetValue('notes') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('gelb', mNote.GetValue('farbe').Value, 'je Notiz');
    Assert.AreEqual('neu', mNote.GetValue('text').Value);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasNoteStoreTests.IdeFilesFollowDelphiVersion;
var
  mBook, mBack: TAtlasNoteBook;
  mOld, mNew, mSource: string;
begin
  mOld := TPath.Combine(FFolder, '23.0');
  mNew := TPath.Combine(FFolder, '37.0');
  mSource := TPath.Combine('source', 'Vcl.Controls.pas');
  TAtlasMarkPaths.Use([TPair<string, string>.Create('BDS', mOld)]);
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(TPath.Combine(mOld, mSource), Code, 8, 'VCL', At(2026, 10, 15, 9, 0, 0));
  // Gespeichert unter der alten Version, gelesen unter der neuen.
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook));
  TAtlasMarkPaths.Use([TPair<string, string>.Create('BDS', mNew)]);
  Assert.IsTrue(TAtlasNotes.Load(FFolder, cProject, mBack));
  Assert.AreEqual(TPath.Combine(mNew, mSource), mBack.Notes[0].FileName);
  Assert.IsFalse(mBack.Notes[0].Orphaned);
end;

procedure TAtlasNoteStoreTests.ProjectFilesStayAbsoluteUnderVariable;
var
  mBook, mBack: TAtlasNoteBook;
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'Kunde.pas');
  TAtlasMarkPaths.Use([TPair<string, string>.Create('BDSCOMMONDIR', FFolder)]);
  mBook := TAtlasNoteBook.Create(TPath.Combine(FFolder, 'Demo.dproj'));
  mBook.Add(mFile, Code, 8, 'Beispiel', At(2026, 10, 15, 9, 0, 0));
  Assert.DoesNotContain(TAtlasNotes.ToJson(mBook), '$(');
  TAtlasMarkPaths.Use([TPair<string, string>.Create('BDSCOMMONDIR', FFolder + '2')]);
  Assert.IsTrue(TAtlasNotes.Parse(TAtlasNotes.ToJson(mBook), mBack));
  Assert.AreEqual(mFile, mBack.Notes[0].FileName);
end;

procedure TAtlasNoteStoreTests.UnknownVariableOrphansAndKeepsPath;
var
  mBook, mBack: TAtlasNoteBook;
begin
  Assert.IsTrue(TAtlasNotes.Parse('{"format": 1, "project": "p", "notes": [{"id": "a1", "text": "t", ' +
    '"file": "$(SPRING)\\Source\\Spring.pas", "line": 3}]}', mBook));
  Assert.IsTrue(mBook.Notes[0].Orphaned);
  Assert.IsTrue(mBook.Notes[0].FileName.StartsWith('$(SPRING)'), mBook.Notes[0].FileName);
  TAtlasMarkPaths.Use([TPair<string, string>.Create('SPRING', FFolder)]);
  Assert.IsTrue(TAtlasNotes.Parse(TAtlasNotes.ToJson(mBook), mBack));
  Assert.AreEqual(TPath.Combine(FFolder, TPath.Combine('Source', 'Spring.pas')), mBack.Notes[0].FileName);
  Assert.IsFalse(mBack.Notes[0].Orphaned, 'nur hier unbekannt: nicht gespeichert');
end;

procedure TAtlasNoteStoreTests.RejectsInvalidAndNewerFormat;
var
  mBook: TAtlasNoteBook;
begin
  Assert.IsFalse(TAtlasNotes.Parse('', mBook));
  Assert.IsFalse(TAtlasNotes.Parse('kein JSON', mBook));
  Assert.IsFalse(TAtlasNotes.Parse('[1, 2]', mBook));
  Assert.IsFalse(TAtlasNotes.Parse('{"format": 2, "project": "p", "notes": []}', mBook));
  Assert.AreEqual(0, Integer(mBook.Count));
end;

procedure TAtlasNoteStoreTests.SaveAndLoadOnDisk;
var
  mBook, mRead: TAtlasNoteBook;
begin
  Assert.IsFalse(TAtlasNotes.Load(FFolder, cProject, mRead), 'noch keine Datei');
  Assert.AreEqual(cProject, mRead.Project);
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'Rundung', Now);
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook), 'legt den Ordner an');
  Assert.IsTrue(FileExists(TAtlasNotes.FileFor(FFolder, cProject)));
  Assert.IsFalse(FileExists(TAtlasNotes.FileFor(FFolder, cProject) + '.tmp'));
  Assert.IsTrue(TAtlasNotes.Load(FFolder, 'c:/projekte/DEMO.dproj', mRead));
  Assert.AreEqual(1, Integer(mRead.Count));
  Assert.AreEqual('Rundung', mRead.Notes[0].Text);
end;

procedure TAtlasNoteStoreTests.EmptyBookRemovesFile;
var
  mBook: TAtlasNoteBook;
  mId: string;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mId := mBook.Add(cUnitFile, Code, 8, 'Rundung', Now);
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook));
  mBook.Remove(mId);
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook));
  Assert.IsFalse(FileExists(TAtlasNotes.FileFor(FFolder, cProject)));
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook), 'auch ohne Datei');
end;

procedure TAtlasNoteStoreTests.SaveKeepsNewerFormatFile;
var
  mBook: TAtlasNoteBook;
  mFileName, mNewer: string;
begin
  mFileName := TAtlasNotes.FileFor(FFolder, cProject);
  ForceDirectories(FFolder);
  mNewer := '{"format": 2, "project": "C:\\Projekte\\Demo.dproj"}';
  TFile.WriteAllText(mFileName, mNewer);
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'x', Now);
  Assert.IsFalse(TAtlasNotes.Save(FFolder, mBook));
  Assert.AreEqual(mNewer, TFile.ReadAllText(mFileName, TEncoding.UTF8));
end;

procedure TAtlasNoteStoreTests.BrokenFileSetAsideLockedFileKept;
var
  mBook: TAtlasNoteBook;
  mFileName: string;
  mLock: TFileStream;
begin
  mFileName := TAtlasNotes.FileFor(FFolder, cProject);
  ForceDirectories(FFolder);
  TFile.WriteAllText(mFileName, '{"notes": [');
  Assert.IsFalse(TAtlasNotes.Load(FFolder, cProject, mBook));
  Assert.AreEqual(cProject, mBook.Project);
  Assert.IsTrue(FileExists(mFileName + TAtlasDataFile.cDefectExtension), 'beiseitegelegt');
  mBook.Add(cUnitFile, Code, 8, 'Rundung', Now);
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook));
  mLock := TFileStream.Create(mFileName, fmOpenRead or fmShareExclusive);
  try
    Assert.IsFalse(TAtlasNotes.Load(FFolder, cProject, mBook));
  finally
    mLock.Free;
  end;
  Assert.AreEqual(0, Integer(mBook.Count));
  Assert.AreEqual(mFileName, mBook.KeptFile);
  mBook.Add(cUnitFile, Code, 8, 'Ersatz', Now);
  Assert.IsFalse(TAtlasNotes.Save(FFolder, mBook), 'beim Laden gesperrt: nicht überschreiben');
  Assert.Contains(TFile.ReadAllText(mFileName, TEncoding.UTF8), 'Rundung');
  Assert.DoesNotContain(TFile.ReadAllText(mFileName, TEncoding.UTF8), 'Ersatz');
  // Gemeldete Datendateien vergessen: Das Register bliebe sonst als Leck stehen.
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasNoteStoreTests.LoadAllWithoutOpenProject;
var
  mBook: TAtlasNoteBook;
  mBooks: TArray<TAtlasNoteBook>;
begin
  mBook := TAtlasNoteBook.Create('C:\Projekte\Zweites.dproj');
  mBook.Add(cUnitFile, Code, 2, 'b', Now);
  TAtlasNotes.Save(FFolder, mBook);
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, Code, 8, 'a', Now);
  TAtlasNotes.Save(FFolder, mBook);
  // Kaputte Datei stört nicht.
  TFile.WriteAllText(TPath.Combine(FFolder, 'kaputt.json'), '{');
  mBooks := TAtlasNotes.LoadAll(FFolder);
  Assert.AreEqual(2, Integer(Length(mBooks)));
  Assert.AreEqual(cProject, mBooks[0].Project, 'nach Projektpfad');
  Assert.AreEqual('a', mBooks[0].Notes[0].Text);
  Assert.AreEqual('C:\Projekte\Zweites.dproj', mBooks[1].Project);
  Assert.AreEqual(0, Integer(Length(TAtlasNotes.LoadAll(TPath.Combine(FFolder, 'fehlt')))));
end;

procedure TAtlasNoteStoreTests.StorageLivesOutsideTheProject;
begin
  // Derselbe Schlüssel wie die Projekt-Zusammenfassung (#592); nur der Ordner unterscheidet sich.
  Assert.AreEqual(IncludeTrailingPathDelimiter(FFolder) + TAtlasProjectSummaries.KeyOf(cProject) + '.json',
    TAtlasNotes.FileFor(FFolder, cProject));
  Assert.AreEqual(IncludeTrailingPathDelimiter(FFolder) + 'cea7b8ab83412c7a.json',
    TAtlasNotes.FileFor(FFolder, cProject));
  // Nie relativ (#4068): TAppData.Local fällt ohne LOCALAPPDATA auf einen absoluten Ordner zurück.
  Assert.AreEqual(IncludeTrailingPathDelimiter(IncludeTrailingPathDelimiter(TAppData.Local) + 'Atlas') + 'Notes',
    TAtlasNotes.DefaultFolder);
end;

procedure TAtlasNoteStoreTests.DeletedLineStaysInMethod;
var
  mBook: TAtlasNoteBook;
  mId: string;
  mDeleted: TArray<string>;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mId := mBook.Add(cUnitFile, MethodCode, 13, 'Schreiben prüfen', Now);
  Assert.AreEqual('Lade', mBook.Notes[0].Method);
  Assert.AreEqual('string', mBook.Notes[0].Signature);
  Assert.AreEqual(3, mBook.Notes[0].Offset);
  mDeleted := Without(MethodCode, 13, 1);
  Assert.IsTrue(mBook.Relocate(cUnitFile, mDeleted));
  Assert.IsFalse(mBook.Notes[0].Orphaned, 'bleibt in der Methode');
  Assert.AreEqual(13, mBook.Notes[0].Line, 'Kopfzeile plus Abstand');
  Assert.IsTrue(mBook.Notes[0].LineChanged, 'Zeile geändert');
  Assert.IsTrue(mBook.Notes[0].View.LineChanged, 'auch in Rinne und Tooltip');
  Assert.AreEqual(0, mBook.IndexAt(cUnitFile, 13));
  Assert.IsFalse(mBook.Relocate(cUnitFile, mDeleted), 'stabil');
  // Rückgängig: Die Zeile ist wieder da, der Zusatz entfällt.
  Assert.IsTrue(mBook.Relocate(cUnitFile, MethodCode));
  Assert.AreEqual(13, mBook.Notes[0].Line);
  Assert.IsFalse(mBook.Notes[0].LineChanged);
  // Bestätigen: Die Notiz gehört jetzt zur neuen Zeile.
  mBook.Relocate(cUnitFile, mDeleted);
  Assert.IsTrue(mBook.ConfirmLine(mId, mDeleted));
  Assert.IsFalse(mBook.Notes[0].LineChanged);
  Assert.AreEqual('Melde;', mBook.Notes[0].Anchor.Text);
  Assert.IsFalse(mBook.Relocate(cUnitFile, mDeleted));
  Assert.IsFalse(mBook.ConfirmLine('fehlt', mDeleted));
end;

procedure TAtlasNoteStoreTests.RebuiltSurroundingsAndOverloads;
var
  mBook: TAtlasNoteBook;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, MethodCode, 13, 'umgebaut', Now);
  mBook.Add(cUnitFile, MethodCode, 14, 'Überladung', Now);
  // Zeile und Nachbarn neu geschrieben.
  Assert.IsTrue(mBook.Relocate(cUnitFile, Replaced(MethodCode, 12, ['  Lies(S);', '  Rechne(S);', '  Zeige(S);'])));
  Assert.AreEqual(13, mBook.Notes[0].Line);
  Assert.IsTrue(mBook.Notes[0].LineChanged);
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  // "Melde;" aus Lade(string) gelöscht: Lade(Integer) hat dieselbe Zeile, die Notiz bleibt trotzdem in
  // Lade(string).
  mBook.Relocate(cUnitFile, Without(MethodCode, 14, 1));
  Assert.AreEqual(14, mBook.Notes[1].Line);
  Assert.IsTrue(mBook.Notes[1].LineChanged);
  Assert.AreEqual('string', mBook.Notes[1].Signature);
end;

procedure TAtlasNoteStoreTests.MissingMethodOrphansRenamedMethodFound;
var
  mBook: TAtlasNoteBook;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, MethodCode, 13, 'n', Now);
  Assert.IsTrue(mBook.Relocate(cUnitFile, Without(MethodCode, 10, 6)));
  Assert.IsTrue(mBook.Notes[0].Orphaned, 'Methode fehlt: verwaist');
  Assert.IsFalse(mBook.Notes[0].LineChanged);
  // Umbenannt, Zeile unverändert: wie bisher über die ganze Datei gefunden.
  Assert.IsTrue(mBook.Relocate(cUnitFile, Replaced(MethodCode, 10, ['procedure Hole(const S: string);'])));
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  Assert.AreEqual(13, mBook.Notes[0].Line);
  Assert.AreEqual('Hole', mBook.Notes[0].Method);
  Assert.IsFalse(mBook.Notes[0].LineChanged);
end;

procedure TAtlasNoteStoreTests.OutsideMethodsAsBefore;
var
  mBook: TAtlasNoteBook;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, MethodCode, 1, 'interface-Teil', Now);
  Assert.AreEqual('', mBook.Notes[0].Method);
  Assert.IsTrue(mBook.Relocate(cUnitFile, Insert(MethodCode, 0, ['// neu'])));
  Assert.AreEqual(2, mBook.Notes[0].Line);
  Assert.IsTrue(mBook.Relocate(cUnitFile, Without(MethodCode, 1, 1)));
  Assert.IsTrue(mBook.Notes[0].Orphaned);
  Assert.IsFalse(mBook.Notes[0].LineChanged);
end;

procedure TAtlasNoteStoreTests.OldNotesGainMethodFields;
var
  mBook: TAtlasNoteBook;
begin
  Assert.IsTrue(TAtlasNotes.Parse('{"format": 1, "project": "p", "notes": [{"id": "a", "file": "' +
    'C:\\Projekte\\Kunde.pas", "line": 14, "text": "alt", "lineText": "Schreibe(S);", "before": ["Pruefe(S);",' +
    ' "begin"], "after": ["Melde;", "end;"]}]}', mBook));
  Assert.AreEqual('', mBook.Notes[0].Method);
  Assert.IsTrue(mBook.Relocate(cUnitFile, MethodCode), 'Methodenfelder dazu');
  Assert.AreEqual('Lade', mBook.Notes[0].Method);
  Assert.AreEqual('string', mBook.Notes[0].Signature);
  Assert.AreEqual(3, mBook.Notes[0].Offset);
  Assert.AreEqual(13, mBook.Notes[0].Line);
end;

procedure TAtlasNoteStoreTests.PinAtAnchorsOrphanedNote;
var
  mBook: TAtlasNoteBook;
  mId: string;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mId := mBook.Add(cUnitFile, Code, 8, 'n', Now);
  mBook.OrphanFile(cUnitFile);
  Assert.IsTrue(mBook.PinAt(mId, 'C:\Projekte\Lader.pas', MethodCode, 6));
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  Assert.AreEqual('C:\Projekte\Lader.pas', mBook.Notes[0].FileName);
  Assert.AreEqual(6, mBook.Notes[0].Line);
  Assert.AreEqual('Schreibe(A);', mBook.Notes[0].Anchor.Text);
  Assert.AreEqual('integer', mBook.Notes[0].Signature);
  Assert.AreEqual(0, mBook.IndexAt('C:\Projekte\Lader.pas', 6));
  Assert.IsFalse(mBook.PinAt('fehlt', cUnitFile, MethodCode, 6));
end;

procedure TAtlasNoteStoreTests.MoveToFollowsMethodIntoOtherUnit;
const
  cOther = 'C:\Projekte\Schreiber.pas';
var
  mBook: TAtlasNoteBook;
  mId, mOutside: string;
  mOther: TArray<string>;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mId := mBook.Add(cUnitFile, MethodCode, 13, 'n', Now);
  mOutside := mBook.Add(cUnitFile, MethodCode, 1, 'interface-Teil', Now);
  mBook.Relocate(cUnitFile, Without(MethodCode, 1, 15));
  Assert.IsTrue(mBook.Notes[0].Orphaned);
  mOther := ['unit Schreiber;', 'interface', 'implementation', '', '', 'procedure Lade(const S: string);', 'begin',
    '  Pruefe(S);', '  Schreibe(S);', '  Melde;', 'end;', 'end.'];
  Assert.IsFalse(mBook.MoveTo(mId, cOther, Code), 'Methode dort nicht vorhanden');
  Assert.IsTrue(mBook.Notes[0].Orphaned);
  Assert.IsTrue(mBook.MoveTo(mId, cOther, mOther));
  Assert.AreEqual(cOther, mBook.Notes[0].FileName);
  Assert.AreEqual(8, mBook.Notes[0].Line, 'passende Zeile der Methode');
  Assert.IsFalse(mBook.Notes[0].Orphaned);
  Assert.IsFalse(mBook.Notes[0].LineChanged);
  Assert.IsFalse(mBook.MoveTo(mOutside, cOther, mOther), 'ohne Methode kein Umzug');
  Assert.IsFalse(mBook.MoveTo('fehlt', cOther, mOther));
end;

procedure TAtlasNoteStoreTests.JsonKeepsMethodAndLineChanged;
var
  mBook, mRead: TAtlasNoteBook;
  mJson: string;
begin
  mBook := TAtlasNoteBook.Create(cProject);
  mBook.Add(cUnitFile, MethodCode, 13, 'in Methode', Now);
  mBook.Add(cUnitFile, MethodCode, 1, 'außerhalb', Now);
  mBook.Relocate(cUnitFile, Without(MethodCode, 13, 1));
  mJson := TAtlasNotes.ToJson(mBook);
  Assert.IsTrue(TAtlasNotes.Parse(mJson, mRead));
  Assert.IsTrue(mRead.Notes[0].MethodAnchor.SameAs(mBook.Notes[0].MethodAnchor), 'Anker samt Methode');
  Assert.IsTrue(mRead.Notes[0].LineChanged);
  Assert.AreEqual('', mRead.Notes[0].Extra, 'keine doppelten Felder');
  Assert.AreEqual('', mRead.Notes[1].Method);
  Assert.IsFalse(mRead.Notes[1].LineChanged);
  Assert.AreEqual(1, Integer(Length(mJson.Split(['"method"']))) - 1, 'nur die Notiz in einer Methode');
  Assert.AreEqual(1, Integer(Length(mJson.Split(['"lineChanged"']))) - 1);
  Assert.IsTrue(Pos('"format":1', mJson) > 0, 'Format bleibt 1');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteStoreTests);

end.
