unit Atlas.IDE.Bookmarks.Marks.Internals.Store.Tests;

// Tests der benannten Lesezeichen (#622): Wiederfinden (Methode verschoben,
// Zeile in der Methode verschoben, Methode gelöscht, Datei ohne die Methode
// ausgetauscht, Überladungen, außerhalb jeder Methode), Liste (Umbenennen,
// Löschen, Ziehen, Filter), Namensvorschlag und Ablage (Format, relative
// Pfade, unbekannte Felder, höheres Format, lokal und für das Team,
// .git/info/exclude).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkFindTests = class
  public
    /// <summary>Akzeptanzkriterium: Das Lesezeichen überlebt das Verschieben der Methode um 50 Zeilen.</summary>
    [Test]
    procedure FollowsMethodMovedByFiftyLines;
    /// <summary>Akzeptanzkriterium (DUnitX): Zeile innerhalb der Methode verschoben.</summary>
    [Test]
    procedure FollowsLineMovedInsideMethod;
    /// <summary>Akzeptanzkriterium (DUnitX): Methode gelöscht.</summary>
    [Test]
    procedure MethodDeletedIsLost;
    /// <summary>Gleicher Zeilentext in einer anderen Methode zählt nicht: zuerst die Methode.</summary>
    [Test]
    procedure IgnoresSameLineInOtherMethod;
    /// <summary>Akzeptanzkriterium: Datei extern ohne die Methode ausgetauscht – „nicht gefunden“, bleibt in der
    /// Liste; kommt die Methode zurück, gilt es wieder.</summary>
    [Test]
    procedure ReplacedFileKeepsLostBookmark;
    [Test]
    procedure MissingFileLosesBookmarks;
    [Test]
    procedure OverloadPrefersSameParameters;
    [Test]
    procedure ChangedLineStaysAndLearnsText;
    [Test]
    procedure OutsideMethodSearchesWholeFile;
    [Test]
    procedure CaptureRemembersMethodAndOffset;
    [Test]
    procedure RepeatedLineKeepsItsPlace;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkListTests = class
  public
    [Test]
    procedure AddRenameAndRemove;
    [Test]
    procedure GroupsAreFoundByIdAndNamed;
    [Test]
    procedure AddGroupedMarksEveryLine;
    [Test]
    procedure ViewsCountGroupProgress;
    [Test]
    procedure MoveBeforeReorders;
    [Test]
    procedure FilterMatchesEveryWord;
    [Test]
    procedure AtLineSkipsLostBookmarks;
    [Test]
    procedure FilesAndLostCount;
    [Test]
    procedure SuggestsMethodAndLineStart;
    [Test]
    procedure SuggestionOutsideMethod;
    [Test]
    procedure LocationNamesFileLineAndMethod;
    /// <summary>„Gehe zu Lesezeichen…“: unscharfe Suche der Befehlspalette über Name und Ort.</summary>
    /// <summary>#3337: Gleichnamige Dateien sind in der Spalte „Datei“ unterscheidbar.</summary>
    [Test]
    procedure ViewsLabelSameNamedFilesWithFolder;
    [Test]
    procedure ViewNamesUnknownVariable;
    [Test]
    procedure PaletteFindsByNameAndLocation;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkStorageTests = class
  private
    FFolder: string;
    function Project: string;
    function UnitFile: string;
    /// <summary>Ordner einer Delphi-Installation neben dem Projektordner, etwa …Bds/23.0.</summary>
    function BdsRoot(const AVersion: string): string;
    /// <summary>Legt Packages\D12 unter FFolder an; AMarker (.git, .svn) macht FFolder zum Repository.</summary>
    function PackageFolder(const AMarker: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FileForLiesNextToProject;
    [Test]
    procedure JsonRoundTripWithRelativePaths;
    /// <summary>Akzeptanzkriterium (#3337): Datei unter $(BDS) wird mit $(BDS)/… gespeichert und nach Wechsel der
    /// Delphi-Version (andere BDS-Wurzel) wiedergefunden.</summary>
    [Test]
    procedure BdsFileIsStoredWithVariable;
    /// <summary>Dateien unter dem Projektordner bleiben relativ, auch wenn eine Variable darüber liegt.</summary>
    [Test]
    procedure ProjectFilesStayRelativeUnderVariable;
    /// <summary>Datei neben dem Projektordner im selben Repository: relativ, auch wenn eine Variable des
    /// Bibliothekspfads auf das Repository zeigt. Kollegen kennen sie nicht.</summary>
    [Test]
    [TestCase('Git', '.git')]
    [TestCase('Subversion', '.svn')]
    procedure RepositoryFilesStayRelativeUnderLibraryVariable(const AMarker: string);
    /// <summary>Dateien außerhalb des Repositorys stehen mit der Variablen aus dem Bibliothekspfad.</summary>
    [Test]
    procedure FilesOutsideRepositoryUseLibraryVariable;
    /// <summary>Wurzeln der IDE gelten auch im Repository: Sie kennt jede IDE.</summary>
    [Test]
    procedure IdeRootsApplyInsideRepository;
    /// <summary>Ein Eintrag mit der Variablen wird beim nächsten Speichern relativ.</summary>
    [Test]
    procedure StoredLibraryVariableBecomesRelative;
    /// <summary>Gespeicherte absolute Pfade lesen sich unverändert; das nächste Speichern setzt $(BDS) ein.</summary>
    [Test]
    procedure ReadsStoredAbsolutePaths;
    /// <summary>Unbekannte Variable: „nicht gefunden“, der Pfad bleibt beim Speichern erhalten.</summary>
    [Test]
    procedure UnknownVariableIsLostAndKept;
    /// <summary>Ein verlorenes Lesezeichen mit auflösbarem Pfad behält „lost“ in der Datei.</summary>
    [Test]
    procedure LostSurvivesRoundTrip;
    [Test]
    procedure ParsesDocumentedFormat;
    [Test]
    procedure KeepsUnknownFields;
    [Test]
    procedure GroupsSurviveRoundTrip;
    [Test]
    procedure ParsesGroupsAndSkipsBrokenOnes;
    [Test]
    procedure RejectsInvalidAndNewerFormat;
    /// <summary>Akzeptanzkriterium „überlebt einen IDE-Neustart“: Speichern und wieder Laden.</summary>
    [Test]
    procedure SaveAndLoadLocal;
    [Test]
    procedure SharedFallsBackToLocalUntilCreated;
    [Test]
    procedure EmptyListRemovesFile;
    [Test]
    procedure SaveKeepsNewerFormatFile;
    /// <summary>Unbrauchbare Datei liegt danach als .defekt daneben; eine beim Lesen gesperrte wird nicht
    /// überschrieben.</summary>
    [Test]
    procedure BrokenFileSetAsideLockedFileKept;
    [Test]
    procedure LoadWithoutFileIsEmpty;
    [Test]
    procedure LocalFileIsExcludedFromGit;
    [Test]
    procedure WorktreeUsesCommonExclude;
    [Test]
    procedure SharedFileIsNotExcluded;
    [Test]
    procedure WithoutRepositoryNothingIsExcluded;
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
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Tests.TempFolder;

/// <summary>Variable AName mit dem Wert AValue.</summary>
function PathVariable(const AName, AValue: string): TArray<TPair<string, string>>;
begin
  Result := [TPair<string, string>.Create(AName, AValue)];
end;

/// <summary>"file" des ersten Lesezeichens in AJson.</summary>
function StoredFileOf(const AJson: string): string;
var
  mRoot: TJSONValue;
begin
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    Result := TJSONObject(TJSONArray(TJSONObject(mRoot).GetValue('bookmarks')).Items[0]).GetValue('file').Value;
  finally
    mRoot.Free;
  end;
end;

const
  cKundeFile = 'C:\Projekte\Source\Kunde.pas';
  cKundeProject = 'C:\Projekte\Demo.dproj';
  cRoundLine = '  Result := Round(X * Faktor) / Faktor;';

procedure WriteText(const AFileName, AText: string);
begin
  TFile.WriteAllBytes(AFileName, TEncoding.UTF8.GetBytes(AText));
end;

function GroupOf(const AId, AName, ASearch: string): TAtlasBookmarkGroup;
begin
  Result := Default(TAtlasBookmarkGroup);
  Result.Id := AId;
  Result.Name := AName;
  Result.Search := ASearch;
end;

function Join(const ALines: TArray<string>): string;
begin
  Result := string.Join(#13#10, ALines);
end;

function Insert(const ALines: TArray<string>; AAt: Integer; const ANew: TArray<string>): TArray<string>;
begin
  Result := Copy(ALines, 0, AAt) + ANew + Copy(ALines, AAt, Length(ALines) - AAt);
end;

function Without(const ALines: TArray<string>; AAt, ACount: Integer): TArray<string>;
begin
  Result := Copy(ALines, 0, AAt) + Copy(ALines, AAt + ACount, Length(ALines) - AAt - ACount);
end;

function IndexOfLine(const ALines: TArray<string>; const AText: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ALines) do
  begin
    if ALines[mIndex] = AText then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Kleine Unit mit zwei Methoden; Runde enthält RoundLine.</summary>
function Code: TArray<string>;
begin
  Result := ['unit Kunde;', '', 'interface', '', 'type', '  TKunde = class', '  public',
    '    function Runde(X: Double): Double;', '    procedure Laden;', '  end;', '', 'implementation', '',
    'function TKunde.Runde(X: Double): Double;', 'var', '  Faktor: Double;', 'begin', '  Faktor := 100;',
    cRoundLine, '  if Result < 0 then', '    Result := 0;', 'end;', '', 'procedure TKunde.Laden;', 'begin',
    '  Pruefen;', 'end;', '', 'end.'];
end;

/// <summary>Eine Methode mit ACount Zeilen (Kopf bis end).</summary>
function Filler(const AName: string; ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := ['procedure ' + AName + ';', 'begin'];
  for mIndex := 1 to ACount - 3 do
  begin
    Result := Result + ['  Schritt' + IntToStr(mIndex) + ';'];
  end;
  Result := Result + ['end;'];
end;

function NewMark(const ALines: TArray<string>; ALine: Integer): TAtlasBookmark;
begin
  Result := Default(TAtlasBookmark);
  Result.Id := 'a';
  Result.Name := 'Rundung';
  Result.FileName := cKundeFile;
  TAtlasBookmarks.Capture(Join(ALines), ALine, Result);
end;

{ TAtlasBookmarkFindTests }

procedure TAtlasBookmarkFindTests.FollowsMethodMovedByFiftyLines;
var
  mLines, mMoved: TArray<string>;
  mList: TAtlasBookmarkList;
  mLine, mOld, mStart: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, cRoundLine);
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(mLines), mOld, 'Rundung', 0);
  // 50 Zeilen (eine neue Methode) vor TKunde.Runde.
  mStart := IndexOfLine(mLines, 'function TKunde.Runde(X: Double): Double;');
  mMoved := Insert(mLines, mStart, Filler('Vorher', 50));
  Assert.AreEqual(Ord(TAtlasLineMatch.Moved), Ord(TAtlasBookmarks.Find(Join(mMoved), mList.Bookmarks[0], mLine)));
  Assert.AreEqual(mOld + 50, mLine);
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(mMoved)));
  Assert.AreEqual(mOld + 50, mList.Bookmarks[0].Line);
  Assert.IsFalse(mList.Bookmarks[0].Lost);
  Assert.AreEqual('TKunde.Runde', mList.Bookmarks[0].Method);
  // Und zurück: die Methode wieder 50 Zeilen nach oben.
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(mLines)));
  Assert.AreEqual(mOld, mList.Bookmarks[0].Line);
  Assert.IsFalse(mList.Relocate(cKundeFile, Join(mLines)), 'Unverändert: nichts zu speichern');
end;

procedure TAtlasBookmarkFindTests.FollowsLineMovedInsideMethod;
var
  mLines, mMoved: TArray<string>;
  mMark: TAtlasBookmark;
  mLine, mOld, mAssign: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, cRoundLine);
  mMark := NewMark(mLines, mOld);
  // Zeile vor "Faktor := 100;" gezogen und zwei Zeilen dazwischen eingefügt.
  mMoved := Without(mLines, mOld, 1);
  mAssign := IndexOfLine(mMoved, '  Faktor := 100;');
  mMoved := Insert(mMoved, mAssign, [cRoundLine, '  // Erst runden', '  Pruefen;']);
  Assert.AreEqual(Ord(TAtlasLineMatch.Moved), Ord(TAtlasBookmarks.Find(Join(mMoved), mMark, mLine)));
  Assert.AreEqual(mAssign, mLine);
  Assert.AreEqual(cRoundLine, mMoved[mLine]);
end;

procedure TAtlasBookmarkFindTests.MethodDeletedIsLost;
var
  mLines, mGone: TArray<string>;
  mList: TAtlasBookmarkList;
  mLine, mOld, mStart: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, cRoundLine);
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(mLines), mOld, 'Rundung', 0);
  // TKunde.Runde samt Leerzeile entfernen (Kopf bis end;).
  mStart := IndexOfLine(mLines, 'function TKunde.Runde(X: Double): Double;');
  mGone := Without(mLines, mStart, 10);
  Assert.AreEqual(-1, IndexOfLine(mGone, cRoundLine));
  Assert.AreEqual(Ord(TAtlasLineMatch.Orphaned), Ord(TAtlasBookmarks.Find(Join(mGone), mList.Bookmarks[0], mLine)));
  Assert.AreEqual(mOld, mLine, 'Letzte bekannte Zeile');
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(mGone)));
  Assert.AreEqual(1, Integer(mList.Count), 'Bleibt in der Liste');
  Assert.IsTrue(mList.Bookmarks[0].Lost);
  Assert.AreEqual(mOld, mList.Bookmarks[0].Line);
  Assert.AreEqual(1, mList.LostCount);
  Assert.IsFalse(mList.Relocate(cKundeFile, Join(mGone)), 'Schon „nicht gefunden“');
end;

procedure TAtlasBookmarkFindTests.IgnoresSameLineInOtherMethod;
var
  mLines, mChanged: TArray<string>;
  mMark: TAtlasBookmark;
  mLine, mStart: Integer;
begin
  mLines := Code;
  mMark := NewMark(mLines, IndexOfLine(mLines, cRoundLine));
  // Runde heißt jetzt Runden; dieselbe Zeile steht zusätzlich in Laden.
  mChanged := Copy(mLines);
  mStart := IndexOfLine(mChanged, 'function TKunde.Runde(X: Double): Double;');
  mChanged[mStart] := 'function TKunde.Runden(X: Double): Double;';
  mChanged := Insert(mChanged, IndexOfLine(mChanged, '  Pruefen;'), [cRoundLine]);
  Assert.AreEqual(Ord(TAtlasLineMatch.Orphaned), Ord(TAtlasBookmarks.Find(Join(mChanged), mMark, mLine)));
end;

procedure TAtlasBookmarkFindTests.ReplacedFileKeepsLostBookmark;
var
  mLines: TArray<string>;
  mList: TAtlasBookmarkList;
  mOld: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, cRoundLine);
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(mLines), mOld, 'Rundung', 0);
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(['unit Kunde;', '', 'interface', '', 'implementation', '', 'end.'])));
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.IsTrue(mList.Bookmarks[0].Lost);
  Assert.AreEqual('Rundung', mList.Bookmarks[0].Name);
  Assert.AreEqual('TKunde.Runde', mList.Bookmarks[0].Method, 'Die Methode bleibt gemerkt');
  // Die Methode kommt zurück (z. B. Datei wiederhergestellt): wieder gültig.
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(mLines)));
  Assert.IsFalse(mList.Bookmarks[0].Lost);
  Assert.AreEqual(mOld, mList.Bookmarks[0].Line);
end;

procedure TAtlasBookmarkFindTests.MissingFileLosesBookmarks;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Rundung', 0);
  mList.Add('C:\Projekte\Source\Andere.pas', Join(Code), 18, 'Andere', 0);
  Assert.IsTrue(mList.LoseFile('c:/projekte/source/KUNDE.pas'));
  Assert.IsTrue(mList.Bookmarks[0].Lost);
  Assert.IsFalse(mList.Bookmarks[1].Lost);
  Assert.IsFalse(mList.LoseFile(cKundeFile), 'Schon „nicht gefunden“');
end;

procedure TAtlasBookmarkFindTests.OverloadPrefersSameParameters;
var
  mLines, mSwapped: TArray<string>;
  mMark: TAtlasBookmark;
  mLine: Integer;
begin
  mLines := ['unit Werte;', '', 'interface', '', 'implementation', '', 'procedure Zeige(A: Integer); overload;',
    'begin', '  Ausgeben(A);', 'end;', '', 'procedure Zeige(const A: string); overload;', 'begin', '  Ausgeben(A);',
    'end;', '', 'end.'];
  mMark := NewMark(mLines, 13);
  Assert.AreEqual('Zeige', mMark.Method);
  Assert.AreEqual('string', mMark.Signature);
  Assert.AreEqual(2, mMark.Offset);
  // Die Überladungen tauschen die Plätze: das Lesezeichen geht mit der string-Fassung.
  mSwapped := ['unit Werte;', '', 'interface', '', 'implementation', '', 'procedure Zeige(const A: string); overload;',
    'begin', '  Ausgeben(A);', 'end;', '', 'procedure Zeige(A: Integer); overload;', 'begin', '  Ausgeben(A);',
    'end;', '', 'end.'];
  Assert.AreEqual(Ord(TAtlasLineMatch.Moved), Ord(TAtlasBookmarks.Find(Join(mSwapped), mMark, mLine)));
  Assert.AreEqual(8, mLine);
end;

procedure TAtlasBookmarkFindTests.ChangedLineStaysAndLearnsText;
var
  mLines, mEdited: TArray<string>;
  mList: TAtlasBookmarkList;
  mLine, mOld: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, cRoundLine);
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(mLines), mOld, 'Rundung', 0);
  mEdited := Copy(mLines);
  mEdited[mOld] := '  Result := Round(X * Faktor + 0.5) / Faktor;';
  Assert.AreEqual(Ord(TAtlasLineMatch.Changed), Ord(TAtlasBookmarks.Find(Join(mEdited), mList.Bookmarks[0], mLine)));
  Assert.AreEqual(mOld, mLine);
  Assert.IsTrue(mList.Relocate(cKundeFile, Join(mEdited)));
  Assert.AreEqual('Result := Round(X * Faktor + 0.5) / Faktor;', mList.Bookmarks[0].Preview);
  Assert.IsFalse(mList.Bookmarks[0].Lost);
end;

procedure TAtlasBookmarkFindTests.OutsideMethodSearchesWholeFile;
var
  mLines, mMoved: TArray<string>;
  mMark: TAtlasBookmark;
  mLine, mOld: Integer;
begin
  mLines := Code;
  mOld := IndexOfLine(mLines, '  TKunde = class');
  mMark := NewMark(mLines, mOld);
  Assert.AreEqual('', mMark.Method);
  mMoved := Insert(mLines, 2, ['// Kopf', '// noch mehr', '']);
  Assert.AreEqual(Ord(TAtlasLineMatch.Moved), Ord(TAtlasBookmarks.Find(Join(mMoved), mMark, mLine)));
  Assert.AreEqual(mOld + 3, mLine);
end;

procedure TAtlasBookmarkFindTests.CaptureRemembersMethodAndOffset;
var
  mLines: TArray<string>;
  mMark: TAtlasBookmark;
  mStart: Integer;
begin
  mLines := Code;
  mStart := IndexOfLine(mLines, 'function TKunde.Runde(X: Double): Double;');
  mMark := NewMark(mLines, IndexOfLine(mLines, cRoundLine));
  Assert.AreEqual('TKunde.Runde', mMark.Method);
  Assert.AreEqual('double', mMark.Signature);
  Assert.AreEqual(IndexOfLine(mLines, cRoundLine) - mStart, mMark.Offset);
  Assert.AreEqual('Result := Round(X * Faktor) / Faktor;', mMark.Preview);
  Assert.AreEqual(2, Integer(Length(mMark.Anchor.Before)));
  // Auf der Kopfzeile: Abstand 0.
  mMark := NewMark(mLines, mStart);
  Assert.AreEqual('TKunde.Runde', mMark.Method);
  Assert.AreEqual(0, mMark.Offset);
end;

procedure TAtlasBookmarkFindTests.RepeatedLineKeepsItsPlace;
var
  mLines, mMoved: TArray<string>;
  mMark: TAtlasBookmark;
  mLine: Integer;
begin
  // Zweimal "Inc(N);" in der Methode: es gilt die Stelle mit dem passenden Umfeld, nicht die erste.
  mLines := ['unit Zaehler;', '', 'implementation', '', 'procedure Zaehle;', 'begin', '  A;', '  Inc(N);', '  B;',
    '  C;', '  D;', '  Inc(N);', '  E;', 'end;', '', 'end.'];
  mMark := NewMark(mLines, 11);
  Assert.AreEqual(7, mMark.Offset);
  mMoved := Insert(mLines, 4, Filler('Davor', 20));
  Assert.AreEqual(Ord(TAtlasLineMatch.Moved), Ord(TAtlasBookmarks.Find(Join(mMoved), mMark, mLine)));
  Assert.AreEqual(31, mLine);
end;

{ TAtlasBookmarkListTests }

procedure TAtlasBookmarkListTests.AddRenameAndRemove;
var
  mList: TAtlasBookmarkList;
  mId, mOther: string;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mId := mList.Add(cKundeFile, Join(Code), 18, '  Rundung  ', EncodeDate(2026, 10, 15));
  mOther := mList.Add(cKundeFile, Join(Code), 25, 'Laden', 0);
  Assert.AreNotEqual('', mId);
  Assert.AreNotEqual(mId, mOther);
  Assert.AreEqual(2, Integer(mList.Count));
  Assert.AreEqual('Rundung', mList.Bookmarks[0].Name);
  Assert.AreEqual<TDateTime>(EncodeDate(2026, 10, 15), mList.Bookmarks[0].Created);
  Assert.AreEqual(0, mList.IndexOf(UpperCase(mId)));
  Assert.IsTrue(mList.Rename(mId, 'Rundung prüfen'));
  Assert.AreEqual('Rundung prüfen', mList.Bookmarks[0].Name);
  Assert.IsFalse(mList.Rename(mId, '   '), 'Leerer Name');
  Assert.IsFalse(mList.Rename('unbekannt', 'X'));
  Assert.IsTrue(mList.Remove(mId));
  Assert.IsFalse(mList.Remove(mId));
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.AreEqual(mOther, mList.Bookmarks[0].Id);
end;

procedure TAtlasBookmarkListTests.GroupsAreFoundByIdAndNamed;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  Assert.AreEqual(-1, mList.IndexOfGroup('g1'), 'ohne Gruppen');
  Assert.AreEqual('', mList.GroupName('g1'));
  mList.Groups := TArray<TAtlasBookmarkGroup>.Create(
    GroupOf('g1', 'Treffer: Runde', 'Runde'), GroupOf('g2', 'Zwei', ''));
  Assert.AreEqual(0, mList.IndexOfGroup('G1'), 'Groß- und Kleinschreibung zählt nicht');
  Assert.AreEqual(1, mList.IndexOfGroup('g2'));
  Assert.AreEqual(-1, mList.IndexOfGroup('g3'), 'unbekannt');
  Assert.AreEqual('Treffer: Runde', mList.GroupName('g1'));
  Assert.AreEqual('Zwei', mList.GroupName('G2'));
  Assert.AreEqual('', mList.GroupName('g3'), 'unbekannt ohne Namen');
end;

procedure TAtlasBookmarkListTests.AddGroupedMarksEveryLine;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  Assert.AreEqual(0, mList.AddGrouped(cKundeFile, Join(Code), nil, 'g1', 0), 'ohne Zeilen nichts');
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.AreEqual(2, mList.AddGrouped(cKundeFile, Join(Code), TArray<Integer>.Create(5, 18), 'g1',
    EncodeDate(2026, 10, 15)));
  Assert.AreEqual(2, Integer(mList.Count));
  Assert.AreEqual('g1', mList.Bookmarks[0].Group);
  Assert.AreEqual('g1', mList.Bookmarks[1].Group);
  Assert.AreEqual(5, mList.Bookmarks[0].Line);
  Assert.AreEqual(18, mList.Bookmarks[1].Line);
  Assert.AreNotEqual(mList.Bookmarks[0].Id, mList.Bookmarks[1].Id, 'eigene Kennungen');
  Assert.AreEqual<TDateTime>(EncodeDate(2026, 10, 15), mList.Bookmarks[0].Created);
end;

procedure TAtlasBookmarkListTests.ViewsCountGroupProgress;
var
  mList: TAtlasBookmarkList;
  mViews: TArray<TAtlasBookmarkView>;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Groups := TArray<TAtlasBookmarkGroup>.Create(GroupOf('g1', 'Treffer', 'Runde'));
  mList.AddGrouped(cKundeFile, Join(Code), TArray<Integer>.Create(5, 18, 25), 'g1', 0);
  mList.Add(cKundeFile, Join(Code), 7, 'Einzeln', 0);
  mList.Bookmarks[1].Done := True;
  mViews := mList.Views;
  Assert.AreEqual(4, Integer(Length(mViews)));
  Assert.AreEqual('Treffer', mViews[0].GroupName);
  Assert.AreEqual(3, mViews[0].GroupTotal);
  Assert.AreEqual(1, mViews[0].GroupDone);
  Assert.AreEqual(3, mViews[2].GroupTotal);
  Assert.AreEqual('', mViews[3].GroupName, 'ohne Gruppe');
  Assert.AreEqual(0, mViews[3].GroupTotal);
end;

procedure TAtlasBookmarkListTests.MoveBeforeReorders;
var
  mList: TAtlasBookmarkList;
  A, C: string;

  function Order: string;
  var
    mMark: TAtlasBookmark;
  begin
    Result := '';
    for mMark in mList.Bookmarks do
    begin
      Result := Result + mMark.Name;
    end;
  end;

begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  A := mList.Add(cKundeFile, Join(Code), 18, 'A', 0);
  mList.Add(cKundeFile, Join(Code), 19, 'B', 0);
  C := mList.Add(cKundeFile, Join(Code), 20, 'C', 0);
  Assert.IsTrue(mList.MoveBefore(C, A));
  Assert.AreEqual('CAB', Order);
  Assert.IsTrue(mList.MoveBefore(C, ''));
  Assert.AreEqual('ABC', Order);
  Assert.IsTrue(mList.MoveBefore(A, C));
  Assert.AreEqual('BAC', Order);
  Assert.IsFalse(mList.MoveBefore(A, C), 'Steht schon davor');
  Assert.IsFalse(mList.MoveBefore(C, ''), 'Steht schon am Ende');
  Assert.IsFalse(mList.MoveBefore(A, A));
  Assert.IsFalse(mList.MoveBefore(A, 'unbekannt'));
  Assert.IsFalse(mList.MoveBefore('unbekannt', A));
  Assert.AreEqual('BAC', Order);
end;

procedure TAtlasBookmarkListTests.FilterMatchesEveryWord;
var
  mList: TAtlasBookmarkList;
  mFound: TArray<Integer>;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Rundung', 0);
  mList.Add('C:\Projekte\Source\Lager.pas', Join(Code), 25, 'Laden prüfen', 0);
  Assert.AreEqual(2, Integer(Length(mList.Filter(''))));
  mFound := mList.Filter('kunde round');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, mFound[0]);
  mFound := mList.Filter('LAGER laden');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, mFound[0]);
  // Methode zählt mit, der Ordner nicht.
  Assert.AreEqual(1, Integer(Length(mList.Filter('TKunde.Runde'))));
  Assert.AreEqual(0, Integer(Length(mList.Filter('projekte'))));
  Assert.AreEqual(0, Integer(Length(mList.Filter('rundung lager'))));
end;

procedure TAtlasBookmarkListTests.AtLineSkipsLostBookmarks;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Eins', 0);
  mList.Add(cKundeFile, Join(Code), 18, 'Zwei', 0);
  Assert.AreEqual(2, Integer(Length(mList.AtLine('c:/projekte/source/kunde.pas', 18))));
  Assert.AreEqual(0, Integer(Length(mList.AtLine(cKundeFile, 17))));
  mList.Bookmarks[1].Lost := True;
  Assert.AreEqual(1, Integer(Length(mList.AtLine(cKundeFile, 18))));
  Assert.AreEqual(2, Integer(Length(mList.ForFile(cKundeFile))));
end;

procedure TAtlasBookmarkListTests.FilesAndLostCount;
var
  mList: TAtlasBookmarkList;
  mFiles: TArray<string>;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Eins', 0);
  mList.Add('C:\Projekte\Source\Lager.pas', Join(Code), 18, 'Zwei', 0);
  mList.Add('c:\projekte\source\KUNDE.pas', Join(Code), 25, 'Drei', 0);
  mFiles := mList.Files;
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual(cKundeFile, mFiles[0]);
  Assert.AreEqual(0, mList.LostCount);
  mList.LoseFile(cKundeFile);
  Assert.AreEqual(2, mList.LostCount);
end;

procedure TAtlasBookmarkListTests.SuggestsMethodAndLineStart;
var
  mLines: TArray<string>;
begin
  mLines := Code;
  Assert.AreEqual('Runde: Result := Round(X * Faktor) / Faktor;',
    TAtlasBookmarks.SuggestName(cKundeFile, Join(mLines), IndexOfLine(mLines, cRoundLine)));
  mLines[IndexOfLine(mLines, cRoundLine)] := '  Result := Round(X * Faktor) / Faktor + Zuschlag(Kunde, Datum, Waehrung);';
  Assert.AreEqual('Runde: Result := Round(X * Faktor) / Faktor + Z…',
    TAtlasBookmarks.SuggestName(cKundeFile, Join(mLines), 18));
  // Leere Zeile in der Methode: nur der Methodenname.
  mLines[18] := '';
  Assert.AreEqual('Runde', TAtlasBookmarks.SuggestName(cKundeFile, Join(mLines), 18));
end;

procedure TAtlasBookmarkListTests.SuggestionOutsideMethod;
begin
  Assert.AreEqual('TKunde = class', TAtlasBookmarks.SuggestName(cKundeFile, Join(Code), 5));
  Assert.AreEqual('Kunde.pas:2', TAtlasBookmarks.SuggestName(cKundeFile, Join(Code), 1));
end;

procedure TAtlasBookmarkListTests.LocationNamesFileLineAndMethod;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Rundung', 0);
  mList.Add(cKundeFile, Join(Code), 5, 'Klasse', 0);
  Assert.AreEqual(cKundeFile + ':19 › TKunde.Runde', TAtlasBookmarks.Location(mList.Bookmarks[0]));
  Assert.AreEqual(cKundeFile + ':6', TAtlasBookmarks.Location(mList.Bookmarks[1]));
end;

procedure TAtlasBookmarkListTests.ViewsLabelSameNamedFilesWithFolder;
var
  mList: TAtlasBookmarkList;
  mViews: TArray<TAtlasBookmarkView>;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add('C:\Projekte\Neu\Kunde.pas', Join(Code), 18, 'Rundung', 0);
  mList.Add('C:\Projekte\Alt\Kunde.pas', Join(Code), 5, 'Klasse', 0);
  mList.Add('C:\Projekte\Alt\Lager.pas', Join(Code), 5, 'Lager', 0);
  mViews := mList.Views;
  Assert.AreEqual('Neu\Kunde.pas', mViews[0].FileLabel);
  Assert.AreEqual('Alt\Kunde.pas', mViews[1].FileLabel);
  Assert.AreEqual('Lager.pas', mViews[2].FileLabel);
  Assert.AreEqual(1, Integer(Length(mList.Filter('neu\kunde'))), 'Filter findet die Spalte „Datei“');
end;

procedure TAtlasBookmarkListTests.ViewNamesUnknownVariable;
var
  mList: TAtlasBookmarkList;
begin
  TAtlasMarkPaths.Use(nil);
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add('$(SPRING)\Source\Spring.pas', Join(Code), 5, 'Lib', 0);
  Assert.AreEqual('', mList.Views[0].LostReason, 'gefunden');
  mList.Bookmarks[0].Lost := True;
  Assert.IsTrue(mList.Views[0].LostReason.Contains('$(SPRING)'), mList.Views[0].LostReason);
end;

procedure TAtlasBookmarkListTests.PaletteFindsByNameAndLocation;
var
  mList: TAtlasBookmarkList;
  mCommands: TArray<TAtlasCommand>;
  mCommand: TAtlasCommand;
  mMark: TAtlasBookmark;
  mOrder: TArray<Integer>;
begin
  mList := TAtlasBookmarkList.Create(cKundeProject);
  mList.Add(cKundeFile, Join(Code), 18, 'Rundung prüfen', 0);
  mList.Add('C:\Projekte\Source\Lager.pas', Join(Code), 25, 'Bestand laden', 0);
  mList.Add(cKundeFile, Join(Code), 5, 'Klasse aufteilen', 0);
  // Wie TAtlasIdeBookmarks.GoToBookmark: Name als Beschriftung, Ort als Pfad.
  mCommands := nil;
  for mMark in mList.Bookmarks do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := mMark.Id;
    mCommand.Caption := mMark.Name;
    mCommand.Path := TAtlasBookmarks.Location(mMark);
    mCommands := mCommands + [mCommand];
  end;
  // Ohne Eingabe: Reihenfolge der Liste.
  mOrder := TAtlasCommandPalette.Order(mCommands, '', nil, True);
  Assert.AreEqual(3, Integer(Length(mOrder)));
  Assert.AreEqual(0, mOrder[0]);
  Assert.AreEqual(2, mOrder[2]);
  // Unscharf über den Namen: Wortanfänge.
  mOrder := TAtlasCommandPalette.Order(mCommands, 'rp', nil, True);
  Assert.IsTrue(Length(mOrder) > 0);
  Assert.AreEqual(0, mOrder[0]);
  // Über den Ort: Dateiname, der im Namen nicht vorkommt.
  mOrder := TAtlasCommandPalette.Order(mCommands, 'lager', nil, True);
  Assert.IsTrue(Length(mOrder) > 0);
  Assert.AreEqual(1, mOrder[0]);
end;

{ TAtlasBookmarkStorageTests }

function TAtlasBookmarkStorageTests.Project: string;
begin
  Result := TPath.Combine(FFolder, 'Demo.dproj');
end;

function TAtlasBookmarkStorageTests.UnitFile: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Source'), 'Kunde.pas');
end;

function TAtlasBookmarkStorageTests.BdsRoot(const AVersion: string): string;
begin
  Result := TPath.Combine(ExcludeTrailingPathDelimiter(FFolder) + 'Bds', AVersion);
end;

procedure TAtlasBookmarkStorageTests.Setup;
begin
  // Ohne Variablen aus der Umgebung: jeder Test setzt seine eigenen.
  TAtlasMarkPaths.Use(nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBookmarks' + IntToStr(Random(1000000)));
  ForceDirectories(TPath.Combine(FFolder, 'Source'));
end;

procedure TAtlasBookmarkStorageTests.TearDown;
begin
  TAtlasMarkPaths.Use(nil);
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasBookmarkStorageTests.FileForLiesNextToProject;
begin
  Assert.AreEqual(TPath.Combine(FFolder, '.atlas-bookmarks.json'), TAtlasBookmarks.FileFor(Project, False));
  Assert.AreEqual(TPath.Combine(FFolder, 'atlas-bookmarks.json'), TAtlasBookmarks.FileFor(Project, True));
  Assert.AreEqual('', TAtlasBookmarks.FileFor('  ', False));
end;

procedure TAtlasBookmarkStorageTests.JsonRoundTripWithRelativePaths;
var
  mList, mBack: TAtlasBookmarkList;
  mJson: string;
  mRoot: TJSONValue;
  mMark: TJSONObject;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', EncodeDate(2026, 10, 15) + EncodeTime(9, 30, 0, 0));
  mList.Add(UnitFile, Join(Code), 5, 'Klasse', 0);
  mList.Bookmarks[1].Lost := True;
  mJson := TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder));
  mRoot := TJSONObject.ParseJSONValue(mJson);
  try
    Assert.AreEqual('Demo.dproj', TJSONObject(mRoot).GetValue('project').Value);
    mMark := TJSONObject(TJSONArray(TJSONObject(mRoot).GetValue('bookmarks')).Items[0]);
    Assert.AreEqual('Source/Kunde.pas', mMark.GetValue('file').Value);
    Assert.AreEqual('19', mMark.GetValue('line').Value, '1-basiert');
    Assert.AreEqual('TKunde.Runde', mMark.GetValue('method').Value);
    Assert.AreEqual('2026-10-15T09:30:00Z', mMark.GetValue('created').Value);
    Assert.IsNull(mMark.GetValue('lost'));
  finally
    mRoot.Free;
  end;
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson, IncludeTrailingPathDelimiter(FFolder), mBack));
  Assert.AreEqual(2, Integer(mBack.Count));
  Assert.AreEqual(Project, mBack.Project);
  Assert.IsTrue(TPathKeys.Same(UnitFile, mBack.Bookmarks[0].FileName));
  Assert.AreEqual(mList.Bookmarks[0].Id, mBack.Bookmarks[0].Id);
  Assert.AreEqual('Rundung', mBack.Bookmarks[0].Name);
  Assert.AreEqual('TKunde.Runde', mBack.Bookmarks[0].Method);
  Assert.AreEqual('double', mBack.Bookmarks[0].Signature);
  Assert.AreEqual(mList.Bookmarks[0].Offset, mBack.Bookmarks[0].Offset);
  Assert.IsTrue(mList.Bookmarks[0].Anchor.SameAs(mBack.Bookmarks[0].Anchor));
  Assert.IsTrue(Abs(mList.Bookmarks[0].Created - mBack.Bookmarks[0].Created) < 1 / 86400);
  Assert.IsFalse(mBack.Bookmarks[0].Lost);
  Assert.IsTrue(mBack.Bookmarks[1].Lost);
  Assert.AreEqual('', mBack.Bookmarks[1].Method);
end;

procedure TAtlasBookmarkStorageTests.BdsFileIsStoredWithVariable;
var
  mList, mBack: TAtlasBookmarkList;
  mJson: string;
begin
  TAtlasMarkPaths.Use(PathVariable('BDS', BdsRoot('23.0')));
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(TPath.Combine(BdsRoot('23.0'), TPath.Combine('source', 'Kunde.pas')), Join(Code), 18, 'VCL', 0);
  mJson := TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder));
  Assert.AreEqual('$(BDS)/source/Kunde.pas', StoredFileOf(mJson));
  // Andere Delphi-Version: dieselbe Datei unter der neuen Wurzel.
  TAtlasMarkPaths.Use(PathVariable('BDS', IncludeTrailingPathDelimiter(BdsRoot('37.0'))));
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson, IncludeTrailingPathDelimiter(FFolder), mBack));
  Assert.AreEqual(TPath.Combine(BdsRoot('37.0'), TPath.Combine('source', 'Kunde.pas')), mBack.Bookmarks[0].FileName);
  Assert.IsFalse(mBack.Bookmarks[0].Lost);
end;

procedure TAtlasBookmarkStorageTests.ProjectFilesStayRelativeUnderVariable;
var
  mList: TAtlasBookmarkList;
begin
  TAtlasMarkPaths.Use(PathVariable('BDS', FFolder));
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.AreEqual('Source/Kunde.pas', StoredFileOf(TAtlasBookmarks.ToJson(mList,
    IncludeTrailingPathDelimiter(FFolder))));
end;

function TAtlasBookmarkStorageTests.PackageFolder(const AMarker: string): string;
begin
  ForceDirectories(TPath.Combine(FFolder, AMarker));
  Result := IncludeTrailingPathDelimiter(TPath.Combine(TPath.Combine(FFolder, 'Packages'), 'D12'));
  ForceDirectories(Result);
end;

procedure TAtlasBookmarkStorageTests.RepositoryFilesStayRelativeUnderLibraryVariable(const AMarker: string);
var
  mList, mBack: TAtlasBookmarkList;
  mFolder, mJson: string;
begin
  mFolder := PackageFolder(AMarker);
  TAtlasMarkPaths.Use(PathVariable('BDS', BdsRoot('37.0')) + PathVariable('MYLIB', FFolder));
  mList := TAtlasBookmarkList.Create(mFolder + 'Demo.dproj');
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  mJson := TAtlasBookmarks.ToJson(mList, mFolder);
  Assert.AreEqual('../../Source/Kunde.pas', StoredFileOf(mJson));
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson, mFolder, mBack));
  Assert.AreEqual(UnitFile, mBack.Bookmarks[0].FileName);
end;

procedure TAtlasBookmarkStorageTests.FilesOutsideRepositoryUseLibraryVariable;
var
  mList: TAtlasBookmarkList;
  mFolder: string;
begin
  mFolder := PackageFolder('.git');
  // „…Lib“ neben dem Repository: gleicher Anfang des Namens, anderer Ordner.
  TAtlasMarkPaths.Use(PathVariable('MYLIB', ExcludeTrailingPathDelimiter(FFolder) + 'Lib'));
  mList := TAtlasBookmarkList.Create(mFolder + 'Demo.dproj');
  mList.Add(TPath.Combine(ExcludeTrailingPathDelimiter(FFolder) + 'Lib', 'Grid.pas'), Join(Code), 18, 'Lib', 0);
  Assert.AreEqual('$(MYLIB)/Grid.pas', StoredFileOf(TAtlasBookmarks.ToJson(mList, mFolder)));
end;

procedure TAtlasBookmarkStorageTests.IdeRootsApplyInsideRepository;
var
  mList: TAtlasBookmarkList;
  mFolder: string;
begin
  mFolder := PackageFolder('.git');
  TAtlasMarkPaths.Use(PathVariable('BDSCOMMONDIR', FFolder) +
    PathVariable('MYLIB', TPath.Combine(FFolder, 'Source')));
  mList := TAtlasBookmarkList.Create(mFolder + 'Demo.dproj');
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.AreEqual('$(BDSCOMMONDIR)/Source/Kunde.pas', StoredFileOf(TAtlasBookmarks.ToJson(mList, mFolder)));
end;

procedure TAtlasBookmarkStorageTests.StoredLibraryVariableBecomesRelative;
var
  mList: TAtlasBookmarkList;
  mFolder: string;
begin
  mFolder := PackageFolder('.git');
  TAtlasMarkPaths.Use(PathVariable('MYLIB', FFolder));
  Assert.IsTrue(TAtlasBookmarks.Parse('{"format": 2, "bookmarks": [{"id": "a1", "name": "Rundung", ' +
    '"file": "$(MYLIB)/Source/Kunde.pas", "line": 3}]}', mFolder, mList));
  Assert.IsFalse(mList.Bookmarks[0].Lost);
  Assert.AreEqual('../../Source/Kunde.pas', StoredFileOf(TAtlasBookmarks.ToJson(mList, mFolder)));
end;

procedure TAtlasBookmarkStorageTests.ReadsStoredAbsolutePaths;
var
  mList: TAtlasBookmarkList;
  mFile: string;
begin
  mFile := TPath.Combine(BdsRoot('23.0'), TPath.Combine('source', 'Kunde.pas'));
  TAtlasMarkPaths.Use(PathVariable('BDS', BdsRoot('23.0')));
  Assert.IsTrue(TAtlasBookmarks.Parse('{"format": 2, "bookmarks": [{"id": "a1", "name": "VCL", "file": "' +
    StringReplace(mFile, '\', '/', [rfReplaceAll]) + '", "line": 3}]}', IncludeTrailingPathDelimiter(FFolder), mList));
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.AreEqual(mFile, mList.Bookmarks[0].FileName);
  Assert.IsFalse(mList.Bookmarks[0].Lost);
  Assert.AreEqual('$(BDS)/source/Kunde.pas', StoredFileOf(TAtlasBookmarks.ToJson(mList,
    IncludeTrailingPathDelimiter(FFolder))), 'beim nächsten Speichern mit Variable');
end;

procedure TAtlasBookmarkStorageTests.UnknownVariableIsLostAndKept;
var
  mList: TAtlasBookmarkList;
  mJson: string;
begin
  TAtlasMarkPaths.Use(PathVariable('BDS', BdsRoot('37.0')));
  Assert.IsTrue(TAtlasBookmarks.Parse('{"format": 2, "bookmarks": [{"id": "a1", "name": "Lib", ' +
    '"file": "$(SPRING)/Source/Spring.pas", "line": 3}]}', IncludeTrailingPathDelimiter(FFolder), mList));
  Assert.AreEqual(1, Integer(mList.Count), 'nichts wird gelöscht');
  Assert.IsTrue(mList.Bookmarks[0].Lost);
  Assert.IsTrue(mList.Bookmarks[0].FileName.StartsWith('$(SPRING)'), mList.Bookmarks[0].FileName);
  mJson := TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder));
  Assert.AreEqual('$(SPRING)/Source/Spring.pas', StoredFileOf(mJson));
  Assert.IsFalse(mJson.Contains('"lost"'), 'nur auf diesem Rechner unbekannt: ' + mJson);
  // Was ein Kollege mit der Variablen festgestellt hat, bleibt stehen.
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson.Replace('"line":', '"lost": true, "line":'),
    IncludeTrailingPathDelimiter(FFolder), mList));
  Assert.IsTrue(TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder)).Contains('"lost"'));
end;

procedure TAtlasBookmarkStorageTests.LostSurvivesRoundTrip;
var
  mList, mBack: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(mList.LoseFile(UnitFile), 'Vorbedingung: verloren');
  Assert.IsTrue(TAtlasBookmarks.Parse(TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder)),
    IncludeTrailingPathDelimiter(FFolder), mBack));
  Assert.IsTrue(mBack.Bookmarks[0].Lost);
end;

procedure TAtlasBookmarkStorageTests.ParsesDocumentedFormat;
const
  cJson = '{"format": 1, "project": "Demo.dproj", "bookmarks": [' +
    '{"id": "5f0c", "name": "Rundung prüfen", "file": "Source/Kunde.pas", "method": "TKunde.Runde",' +
    ' "signature": "double", "offset": 5, "line": 19, "lineText": "Result := Round(X * Faktor) / Faktor;",' +
    ' "before": ["Faktor := 100;", "begin"], "after": ["if Result < 0 then", "Result := 0;"],' +
    ' "created": "2026-10-15T09:30:00Z", "lost": true},' +
    '{"id": "", "file": "Source/Kunde.pas"}, {"id": "ohne-datei"}, 7,' +
    '{"id": "ohne-name", "file": "Source/Kunde.pas", "line": 3}]}';
var
  mList: TAtlasBookmarkList;
  mLine: Integer;
begin
  Assert.IsTrue(TAtlasBookmarks.Parse(cJson, IncludeTrailingPathDelimiter(FFolder), mList));
  Assert.AreEqual(2, Integer(mList.Count), 'Einträge ohne Kennung oder Datei fallen weg');
  Assert.AreEqual('Rundung prüfen', mList.Bookmarks[0].Name);
  Assert.AreEqual(18, mList.Bookmarks[0].Line);
  Assert.AreEqual(5, mList.Bookmarks[0].Offset);
  Assert.IsTrue(mList.Bookmarks[0].Lost);
  Assert.AreEqual('Faktor := 100;', mList.Bookmarks[0].Anchor.Before[0]);
  Assert.AreEqual('Kunde.pas:3', mList.Bookmarks[1].Name, 'Ohne Namen: Datei und Zeile');
  // Das gelesene Lesezeichen findet sich im Code wieder.
  Assert.AreEqual(Ord(TAtlasLineMatch.Same), Ord(TAtlasBookmarks.Find(Join(Code), mList.Bookmarks[0], mLine)));
  Assert.AreEqual(18, mLine);
end;

procedure TAtlasBookmarkStorageTests.GroupsSurviveRoundTrip;
var
  mList, mBack: TAtlasBookmarkList;
  mJson: string;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Groups := TArray<TAtlasBookmarkGroup>.Create(GroupOf('g1', 'Treffer: Runde', 'Runde'),
    GroupOf('g2', 'Ohne Suche', ''));
  mList.AddGrouped(UnitFile, Join(Code), TArray<Integer>.Create(5, 18), 'g1', 0);
  mJson := TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder));
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson, IncludeTrailingPathDelimiter(FFolder), mBack));
  Assert.AreEqual(2, Integer(Length(mBack.Groups)));
  Assert.AreEqual('g1', mBack.Groups[0].Id);
  Assert.AreEqual('Treffer: Runde', mBack.Groups[0].Name);
  Assert.AreEqual('Runde', mBack.Groups[0].Search);
  Assert.AreEqual('', mBack.Groups[1].Search, 'ohne Suche bleibt leer');
  Assert.IsFalse(mJson.Contains('"search": ""') or mJson.Contains('"search":""'),
    'leere Suche wird nicht geschrieben');
  Assert.AreEqual('g1', mBack.Bookmarks[0].Group, 'Lesezeichen behalten ihre Gruppe');
  Assert.AreEqual(2, Integer(mBack.Count));
end;

procedure TAtlasBookmarkStorageTests.ParsesGroupsAndSkipsBrokenOnes;
const
  cJson = '{"format": 1, "project": "Demo.dproj", "bookmarks": [], "groups": [' +
    '{"id": "a", "name": "Eins", "search": "x"}, 5, {"id": "", "name": "ohne Kennung"}, {"id": "b"}]}';
var
  mList: TAtlasBookmarkList;
begin
  Assert.IsTrue(TAtlasBookmarks.Parse(cJson, IncludeTrailingPathDelimiter(FFolder), mList));
  Assert.AreEqual(2, Integer(Length(mList.Groups)), 'Einträge ohne Objekt oder Kennung fallen weg');
  Assert.AreEqual('a', mList.Groups[0].Id);
  Assert.AreEqual('x', mList.Groups[0].Search);
  Assert.AreEqual('b', mList.Groups[1].Id);
  Assert.AreEqual('', mList.Groups[1].Name);
end;

procedure TAtlasBookmarkStorageTests.KeepsUnknownFields;
const
  cJson = '{"format": 1, "project": "Demo.dproj", "team": {"owner": "Marco"}, "bookmarks": [' +
    '{"id": "a", "name": "A", "file": "Source/Kunde.pas", "line": 1, "lineText": "unit Kunde;", "color": "red"}]}';
var
  mList: TAtlasBookmarkList;
  mJson2: string;
  mRoot: TJSONObject;
  mMark: TJSONObject;
begin
  Assert.IsTrue(TAtlasBookmarks.Parse(cJson, IncludeTrailingPathDelimiter(FFolder), mList));
  mList.Rename('a', 'B');
  mJson2 := TAtlasBookmarks.ToJson(mList, IncludeTrailingPathDelimiter(FFolder));
  mRoot := TJSONObject(TJSONObject.ParseJSONValue(mJson2));
  try
    Assert.IsNotNull(mRoot.GetValue('team'));
    mMark := TJSONObject(TJSONArray(mRoot.GetValue('bookmarks')).Items[0]);
    Assert.AreEqual('red', mMark.GetValue('color').Value);
    Assert.AreEqual('B', mMark.GetValue('name').Value);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasBookmarkStorageTests.RejectsInvalidAndNewerFormat;
var
  mList: TAtlasBookmarkList;
begin
  Assert.IsFalse(TAtlasBookmarks.Parse('', FFolder, mList));
  Assert.IsFalse(TAtlasBookmarks.Parse('kein json', FFolder, mList));
  Assert.IsFalse(TAtlasBookmarks.Parse('[1, 2]', FFolder, mList));
  Assert.IsFalse(TAtlasBookmarks.Parse('{"format": 3, "bookmarks": []}', FFolder, mList));
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.IsTrue(TAtlasBookmarks.Parse('{"bookmarks": []}', FFolder, mList), 'Ohne format gilt 1');
end;

procedure TAtlasBookmarkStorageTests.SaveAndLoadLocal;
var
  mList, mBack: TAtlasBookmarkList;
  mBytes: TBytes;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  Assert.IsTrue(FileExists(TPath.Combine(FFolder, '.atlas-bookmarks.json')));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, 'atlas-bookmarks.json')));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, '.atlas-bookmarks.json.tmp')));
  mBytes := TFile.ReadAllBytes(TPath.Combine(FFolder, '.atlas-bookmarks.json'));
  Assert.AreEqual(Ord('{'), Integer(mBytes[0]), 'Ohne BOM');
  // „IDE-Neustart“: frisch laden, Lesezeichen und Methode sind wieder da.
  Assert.IsTrue(TAtlasBookmarks.Load(Project, False, mBack));
  Assert.AreEqual(1, Integer(mBack.Count));
  Assert.AreEqual(Project, mBack.Project);
  Assert.AreEqual('Rundung', mBack.Bookmarks[0].Name);
  Assert.IsTrue(TPathKeys.Same(UnitFile, mBack.Bookmarks[0].FileName));
  Assert.AreEqual('TKunde.Runde', mBack.Bookmarks[0].Method);
  // Auch ein anderes Projekt im selben Ordner liest dieselbe Datei.
  Assert.IsTrue(TAtlasBookmarks.Load(TPath.Combine(FFolder, 'Zweites.dproj'), False, mBack));
  Assert.AreEqual(1, Integer(mBack.Count));
  Assert.AreEqual(TPath.Combine(FFolder, 'Zweites.dproj'), mBack.Project);
end;

procedure TAtlasBookmarkStorageTests.SharedFallsBackToLocalUntilCreated;
var
  mList, mBack: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Lokal', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  // Team-Ablage eingeschaltet: zunächst die lokalen Lesezeichen.
  Assert.IsTrue(TAtlasBookmarks.Load(Project, True, mBack));
  Assert.AreEqual('Lokal', mBack.Bookmarks[0].Name);
  mBack.Rename(mBack.Bookmarks[0].Id, 'Team');
  Assert.IsTrue(TAtlasBookmarks.Save(mBack, True));
  Assert.IsTrue(FileExists(TPath.Combine(FFolder, 'atlas-bookmarks.json')));
  // Ab jetzt gilt die Datei des Teams.
  Assert.IsTrue(TAtlasBookmarks.Load(Project, True, mBack));
  Assert.AreEqual('Team', mBack.Bookmarks[0].Name);
  Assert.IsTrue(TAtlasBookmarks.Load(Project, False, mBack));
  Assert.AreEqual('Lokal', mBack.Bookmarks[0].Name, 'Die lokale Datei bleibt unberührt');
end;

procedure TAtlasBookmarkStorageTests.EmptyListRemovesFile;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  mList.Remove(mList.Bookmarks[0].Id);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, '.atlas-bookmarks.json')));
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False), 'Ohne Datei nichts zu tun');
end;

procedure TAtlasBookmarkStorageTests.SaveKeepsNewerFormatFile;
var
  mList: TAtlasBookmarkList;
  mFileName: string;
begin
  mFileName := TPath.Combine(FFolder, '.atlas-bookmarks.json');
  WriteText(mFileName, '{"format": 3, "bookmarks": []}');
  Assert.IsFalse(TAtlasBookmarks.Load(Project, False, mList));
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.AreEqual(Project, mList.Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsFalse(TAtlasBookmarks.Save(mList, False));
  Assert.AreEqual(3, TJsonRead.FormatOf(TFile.ReadAllText(mFileName, TEncoding.UTF8)));
end;

procedure TAtlasBookmarkStorageTests.BrokenFileSetAsideLockedFileKept;
var
  mList: TAtlasBookmarkList;
  mFileName: string;
  mLock: TFileStream;
begin
  mFileName := TPath.Combine(FFolder, '.atlas-bookmarks.json');
  WriteText(mFileName, '{"bookmarks": [');
  Assert.IsFalse(TAtlasBookmarks.Load(Project, False, mList));
  Assert.AreEqual(Project, mList.Project);
  Assert.IsTrue(FileExists(mFileName + TAtlasDataFile.cDefectExtension), 'beiseitegelegt');
  Assert.IsFalse(FileExists(mFileName));
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  mLock := TFileStream.Create(mFileName, fmOpenRead or fmShareExclusive);
  try
    Assert.IsFalse(TAtlasBookmarks.Load(Project, False, mList));
  finally
    mLock.Free;
  end;
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.AreEqual(mFileName, mList.KeptFile);
  mList.Add(UnitFile, Join(Code), 18, 'Ersatz', 0);
  Assert.IsFalse(TAtlasBookmarks.Save(mList, False), 'beim Laden gesperrt: nicht überschreiben');
  Assert.Contains(TFile.ReadAllText(mFileName, TEncoding.UTF8), 'Rundung');
  Assert.DoesNotContain(TFile.ReadAllText(mFileName, TEncoding.UTF8), 'Ersatz');
  // Gemeldete Datendateien vergessen: Das Register bliebe sonst als Leck stehen.
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasBookmarkStorageTests.LoadWithoutFileIsEmpty;
var
  mList: TAtlasBookmarkList;
begin
  Assert.IsFalse(TAtlasBookmarks.Load(Project, False, mList));
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.AreEqual(Project, mList.Project);
  Assert.IsFalse(TAtlasBookmarks.Load(Project, True, mList));
  Assert.IsFalse(TAtlasBookmarks.Load('', False, mList));
end;

procedure TAtlasBookmarkStorageTests.LocalFileIsExcludedFromGit;
var
  mList: TAtlasBookmarkList;
  mExclude, mText: string;
  mSub: string;
begin
  // Repository eine Ebene über dem Projekt: Muster mit Unterordner.
  ForceDirectories(TPath.Combine(TPath.Combine(FFolder, '.git'), 'info'));
  mExclude := TPath.Combine(TPath.Combine(TPath.Combine(FFolder, '.git'), 'info'), 'exclude');
  WriteText(mExclude, '# vorhanden' + #10 + '*.bak');
  mSub := TPath.Combine(FFolder, 'App');
  ForceDirectories(mSub);
  mList := TAtlasBookmarkList.Create(TPath.Combine(mSub, 'App.dproj'));
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  mText := TFile.ReadAllText(mExclude, TEncoding.UTF8);
  Assert.IsTrue(mText.StartsWith('# vorhanden' + #10 + '*.bak' + #10), mText);
  Assert.IsTrue(mText.Contains(#10 + '/App/.atlas-bookmarks.json' + #10), mText);
  // Zweites Speichern trägt nicht noch einmal ein.
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False));
  Assert.AreEqual(mText, TFile.ReadAllText(mExclude, TEncoding.UTF8));
  Assert.IsTrue(TAtlasBookmarks.ExcludeFromGit(TAtlasBookmarks.FileFor(mList.Project, False)));
end;

procedure TAtlasBookmarkStorageTests.WorktreeUsesCommonExclude;
var
  mMain, mTree, mAdmin, mExclude: string;
begin
  // Hauptrepository in Main, Worktree in Tree mit ".git"-Datei und commondir.
  mMain := TPath.Combine(FFolder, 'Main');
  mTree := TPath.Combine(FFolder, 'Tree');
  mAdmin := TPath.Combine(TPath.Combine(TPath.Combine(mMain, '.git'), 'worktrees'), 'Tree');
  ForceDirectories(mAdmin);
  ForceDirectories(mTree);
  WriteText(TPath.Combine(mTree, '.git'), 'gitdir: ' + mAdmin.Replace('\', '/') + #10);
  WriteText(TPath.Combine(mAdmin, 'commondir'), '../..' + #10);
  Assert.IsTrue(TAtlasBookmarks.ExcludeFromGit(TPath.Combine(mTree, '.atlas-bookmarks.json')));
  mExclude := TPath.Combine(TPath.Combine(TPath.Combine(mMain, '.git'), 'info'), 'exclude');
  Assert.IsTrue(FileExists(mExclude));
  Assert.IsTrue(TFile.ReadAllText(mExclude, TEncoding.UTF8).Contains('/.atlas-bookmarks.json' + #10));
end;

procedure TAtlasBookmarkStorageTests.SharedFileIsNotExcluded;
var
  mList: TAtlasBookmarkList;
begin
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, True));
  Assert.IsFalse(FileExists(TPath.Combine(TPath.Combine(TPath.Combine(FFolder, '.git'), 'info'), 'exclude')));
end;

procedure TAtlasBookmarkStorageTests.WithoutRepositoryNothingIsExcluded;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(Project);
  mList.Add(UnitFile, Join(Code), 18, 'Rundung', 0);
  Assert.IsTrue(TAtlasBookmarks.Save(mList, False), 'Speichern klappt auch ohne Git');
  Assert.IsFalse(DirectoryExists(TPath.Combine(FFolder, '.git')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBookmarkFindTests);
  TDUnitX.RegisterTestFixture(TAtlasBookmarkListTests);
  TDUnitX.RegisterTestFixture(TAtlasBookmarkStorageTests);

end.
