unit Atlas.IDE.Bookmarks.Marks.NoteService.Tests;

// Befehle an Notizen (TAtlasIdeNotes) mit Editor, Dialog und Notizordner als Ersatz: Speichern im Dialog bestätigt
// „Zeile geändert“ an der jetzigen Stelle (#3334), und was während eines offenen Dialogs am Notizbuch geschieht
// (Antwort des Trackers nach dem Weitergeben, #3336), bleibt erhalten.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.NoteStore,
  Atlas.Tests.MarksIde;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteServiceTests = class
  private
    FFolder: string;
    FSource: TAtlasSettingsSource;
    FTexts: TDictionary<string, string>;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
    /// <summary>Dienste der Tests: Texte aus FTexts, alles gehört zu Demo.dproj.</summary>
    function Base: TAtlasMarksBase;
    /// <summary>Legt das Notizbuch mit je einer Notiz an den Zeilen ALines (0-basiert) von Kunde.pas ab, startet den
    /// Dienst und zeigt die Liste; liefert die Kennungen.</summary>
    function StartWith(const ALines: TArray<Integer>): TArray<string>;
    /// <summary>Notizbuch, wie es auf der Platte liegt.</summary>
    function Stored: TAtlasNoteBook;
    /// <summary>Löscht die Notiz AId, während ein Dialog offen ist.</summary>
    procedure DeleteWhileOpen(const AId: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Datei ist seit der Anzeige gewachsen: Speichern bestätigt die Zeile dort, wo sie jetzt steht.
    /// </summary>
    [Test]
    procedure SavingConfirmsLineAtItsNewPlace;
    /// <summary>Ohne lesbare Datei bleiben Anker, Methode und „Zeile geändert“.</summary>
    [Test]
    procedure SavingWithoutFileKeepsAnchor;
    /// <summary>Bearbeiten in der Liste: Eine während des Dialogs gelöschte Notiz kommt nicht zurück.</summary>
    [Test]
    procedure EditedNoteKeepsOtherChanges;
    /// <summary>Wie EditedNoteKeepsOtherChanges beim Anlegen einer Notiz.</summary>
    [Test]
    procedure NewNoteKeepsOtherChanges;
    /// <summary>Wie EditedNoteKeepsOtherChanges beim Bearbeiten an der Zeile.</summary>
    [Test]
    procedure EditAtLineKeepsOtherChanges;
    /// <summary>Wie EditedNoteKeepsOtherChanges für die Rückfrage beim Löschen, in der Liste und an der Zeile.
    /// </summary>
    [Test]
    procedure DeletedNotesStayDeleted;
    /// <summary>Die Notiz selbst ist weg, bevor der Dialog schließt: Sie kommt nicht zurück.</summary>
    [Test]
    procedure VanishedNoteStaysAway;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Bookmarks.Marks.NoteService,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

const
  cProject = 'C:\Projekte\Demo.dproj';
  cFile = 'C:\Projekte\Kunde.pas';
  /// <summary>Unit mit TKunde.Runde; die Notiz steht an cNoteLine.</summary>
  cCode = 'unit Kunde;'#10'interface'#10'implementation'#10'function TKunde.Runde(X: Double): Double;'#10'begin'#10 +
    '  Pruefe(X);'#10'  Result := Round(X);'#10'  Melde;'#10'end;'#10'end.'#10;
  cNoteLine = 6;
  cOtherLine = 5;
  /// <summary>Der Rumpf ist umgebaut: weder die Zeile der Notiz noch ihre Nachbarn gibt es noch.</summary>
  cRebuilt = 'unit Kunde;'#10'interface'#10'implementation'#10'function TKunde.Runde(X: Double): Double;'#10'begin'#10 +
    '  if X > 0 then'#10'    Exit(X);'#10'  Result := 0;'#10'end;'#10'end.'#10;

{ TAtlasNoteServiceTests }

procedure TAtlasNoteServiceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNoteService' + IntToStr(Random(1000000)));
  FSource := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FTexts := TDictionary<string, string>.Create;
  FTexts.Add(cFile, cCode);
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FFake.Active(cFile, cNoteLine);
end;

procedure TAtlasNoteServiceTests.TearDown;
begin
  TAtlasIdeNotes.Release;
  TAtlasIdeNotes.Folder := '';
  FFake := nil;
  FIde := nil;
  FreeAndNil(FTexts);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TAtlasNoteServiceTests.Base: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.CurrentText :=
    function(AFileName: string): string
    var
      mText: string;
    begin
      Result := '';
      if FTexts.TryGetValue(AFileName, mText) then
      begin
        Result := mText;
      end;
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := cProject;
    end;
end;

function TAtlasNoteServiceTests.StartWith(const ALines: TArray<Integer>): TArray<string>;
var
  mBook: TAtlasNoteBook;
  mLine: Integer;
begin
  Result := nil;
  mBook := TAtlasNoteBook.Create(cProject);
  for mLine in ALines do
  begin
    Result := Result + TArray<string>.Create(mBook.Add(cFile, TAtlasLineAnchors.Lines(cCode), mLine,
      'Notiz ' + IntToStr(mLine), Now));
  end;
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook), 'Vorbedingung: Notizbuch geschrieben');
  TAtlasIdeNotes.Folder := FFolder;
  TAtlasIdeNotes.Start(Base, FIde, nil);
  TAtlasIdeNotes.ShowList;
end;

function TAtlasNoteServiceTests.Stored: TAtlasNoteBook;
begin
  TAtlasNotes.Load(FFolder, cProject, Result);
end;

procedure TAtlasNoteServiceTests.DeleteWhileOpen(const AId: string);
var
  mId: string;
begin
  mId := AId;
  FFake.WhileOpen :=
    procedure
    begin
      TAtlasIdeNotes.DeleteNote(mId);
    end;
end;

procedure TAtlasNoteServiceTests.SavingConfirmsLineAtItsNewPlace;
const
  cAdded = 10;
var
  mIds: TArray<string>;
  mBook: TAtlasNoteBook;
begin
  FTexts[cFile] := cRebuilt;
  mIds := StartWith([cNoteLine]);
  Assert.IsTrue(Stored.Notes[0].LineChanged, 'Vorbedingung: Zeile geändert');
  FTexts[cFile] := string.Join(#10, TArray<string>.Create('// 1', '// 2', '// 3', '// 4', '// 5', '// 6', '// 7',
    '// 8', '// 9', '// 10', cRebuilt));
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neuer Text';
  TAtlasIdeNotes.EditNote(mIds[0]);
  mBook := Stored;
  Assert.AreEqual('neuer Text', mBook.Notes[0].Text);
  Assert.IsFalse(mBook.Notes[0].LineChanged, 'bestätigt');
  Assert.AreEqual(cNoteLine + cAdded, mBook.Notes[0].Line);
  Assert.AreEqual('Exit(X);', mBook.Notes[0].Anchor.Text);
  Assert.AreEqual('TKunde.Runde', mBook.Notes[0].Method);
end;

procedure TAtlasNoteServiceTests.SavingWithoutFileKeepsAnchor;
var
  mIds: TArray<string>;
  mBook: TAtlasNoteBook;
begin
  FTexts[cFile] := cRebuilt;
  mIds := StartWith([cNoteLine]);
  FTexts.Clear;
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neuer Text';
  TAtlasIdeNotes.EditNote(mIds[0]);
  mBook := Stored;
  Assert.AreEqual('neuer Text', mBook.Notes[0].Text);
  Assert.AreEqual('Result := Round(X);', mBook.Notes[0].Anchor.Text);
  Assert.AreEqual('TKunde.Runde', mBook.Notes[0].Method);
  Assert.IsTrue(mBook.Notes[0].LineChanged);
end;

procedure TAtlasNoteServiceTests.EditedNoteKeepsOtherChanges;
var
  mIds: TArray<string>;
  mBook: TAtlasNoteBook;
begin
  mIds := StartWith([cOtherLine, cNoteLine]);
  DeleteWhileOpen(mIds[0]);
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neuer Text';
  TAtlasIdeNotes.EditNote(mIds[1]);
  mBook := Stored;
  Assert.AreEqual(1, Integer(mBook.Count), 'die gelöschte Notiz kommt nicht zurück');
  Assert.AreEqual(mIds[1], mBook.Notes[0].Id);
  Assert.AreEqual('neuer Text', mBook.Notes[0].Text);
end;

procedure TAtlasNoteServiceTests.NewNoteKeepsOtherChanges;
var
  mIds: TArray<string>;
  mBook: TAtlasNoteBook;
begin
  mIds := StartWith([cOtherLine]);
  DeleteWhileOpen(mIds[0]);
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neue Notiz';
  TAtlasIdeNotes.AddOrEdit;
  mBook := Stored;
  Assert.AreEqual(1, Integer(mBook.Count));
  Assert.AreEqual('neue Notiz', mBook.Notes[0].Text);
  Assert.AreEqual(cNoteLine, mBook.Notes[0].Line);
end;

procedure TAtlasNoteServiceTests.EditAtLineKeepsOtherChanges;
var
  mIds: TArray<string>;
  mBook: TAtlasNoteBook;
begin
  mIds := StartWith([cOtherLine, cNoteLine]);
  DeleteWhileOpen(mIds[0]);
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neuer Text';
  TAtlasIdeNotes.AddOrEdit;
  mBook := Stored;
  Assert.AreEqual(1, Integer(mBook.Count));
  Assert.AreEqual(mIds[1], mBook.Notes[0].Id);
  Assert.AreEqual('neuer Text', mBook.Notes[0].Text);
end;

procedure TAtlasNoteServiceTests.DeletedNotesStayDeleted;
var
  mIds: TArray<string>;
begin
  mIds := StartWith([cOtherLine, cNoteLine, cNoteLine + 1, cNoteLine - 2]);
  DeleteWhileOpen(mIds[0]);
  TAtlasIdeNotes.DeleteNote(mIds[3]);
  Assert.AreEqual(2, Integer(Stored.Count), 'Löschen in der Liste');
  DeleteWhileOpen(mIds[2]);
  TAtlasIdeNotes.DeleteAtLine;
  Assert.AreEqual(0, Integer(Stored.Count), 'Löschen an der Zeile');
end;

procedure TAtlasNoteServiceTests.VanishedNoteStaysAway;
var
  mIds: TArray<string>;
begin
  mIds := StartWith([cOtherLine, cNoteLine]);
  DeleteWhileOpen(mIds[1]);
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neuer Text';
  TAtlasIdeNotes.EditNote(mIds[1]);
  Assert.AreEqual(1, Integer(Stored.Count));
  Assert.AreEqual(mIds[0], Stored.Notes[0].Id);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteServiceTests);

end.
