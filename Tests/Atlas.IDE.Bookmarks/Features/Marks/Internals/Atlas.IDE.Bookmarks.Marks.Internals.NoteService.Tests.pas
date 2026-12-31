unit Atlas.IDE.Bookmarks.Marks.Internals.NoteService.Tests;

// Befehle an Notizen (TAtlasIdeNotes) mit Editor, Dialog und Notizordner als Ersatz: Speichern im Dialog bestätigt
// „Zeile geändert“ an der jetzigen Stelle (#3334), und was während eines offenen Dialogs am Notizbuch geschieht
// (Antwort des Trackers nach dem Weitergeben, #3336), bleibt erhalten. Dazu Rinne und Verankern (#545), Liste im
// Ergebnisfenster (#400) und Aktionen fälliger Erinnerungen (#2553).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  Atlas.Tests.MarksIde,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteActions,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteHandoff,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteService;

type
  /// <summary>Ergebnisfenster als Ersatz: merkt sich die gezeigte Liste und zählt das Auffrischen.</summary>
  TNoteResultsFake = class(TInterfacedObject, IAtlasResultsItems)
  public
    /// <summary>Zuletzt gezeigte bzw. aufgefrischte Liste.</summary>
    List: TAtlasResultsItemList;
    /// <summary>Wie oft die Liste aufgefrischt wurde.</summary>
    Refreshed: Integer;
    /// <summary>Besitzer der zuletzt vergessenen Liste.</summary>
    Released: string;
    /// <inheritdoc/>
    procedure ShowItems(const AList: TAtlasResultsItemList);
    /// <inheritdoc/>
    function RefreshItems(const AList: TAtlasResultsItemList): Boolean;
    /// <inheritdoc/>
    procedure ReleaseItems(const AOwner: string);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteServiceTests = class
  private
    /// <summary>Geprüfter Dienst.</summary>
    FNotes: TAtlasIdeNotes;
    /// <summary>Hält FNotes am Leben.</summary>
    FKeep: IInterface;
    FFolder: string;
    FSource: TAtlasSettingsSource;
    FTexts: TDictionary<string, string>;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
    /// <summary>Ergebnisfenster; nil ohne.</summary>
    FResults: IAtlasResultsItems;
    /// <summary>Projekt jeder Datei; '' = keins.</summary>
    FProject: string;
    /// <summary>In der Rinne gewählte Zeile (0-basiert); -1 ohne.</summary>
    FGutterLine: Integer;
    /// <summary>Meldungen und Sprünge, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Antwort der Versionsverwaltung, die noch aussteht.</summary>
    FBranchDone: TProc<TAtlasNoteCheckResult>;
    /// <summary>Dienste der Tests: Texte aus FTexts, alles gehört zu Demo.dproj.</summary>
    function Base: TAtlasMarksBase;
    /// <summary>Legt das Notizbuch mit je einer Notiz an den Zeilen ALines (0-basiert) von Kunde.pas ab, startet den
    /// Dienst und zeigt die Liste; liefert die Kennungen.</summary>
    function StartWith(const ALines: TArray<Integer>): TArray<string>;
    /// <summary>Wie StartWith mit einer Notiz an cNoteLine und ihrer Erinnerung AKind mit AValue.</summary>
    function StartWithRemind(AKind: TAtlasNoteRemindKind; const AValue: string): string;
    /// <summary>Notizen (notes) aus.</summary>
    procedure DisableNotes;
    /// <summary>Führt die Aktion AIndex der einzigen Meldung über fällige Notizen aus.</summary>
    procedure RunAction(AIndex: Integer);
    /// <summary>Genau die Meldung AId kam ACount-mal an, sonst nichts.</summary>
    procedure AssertSaid(AId: TAtlasMarksTextId; ACount: Integer);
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
    /// <summary>Mit abgeschalteten Notizen öffnet kein Befehl etwas; jeder sagt warum.</summary>
    [Test]
    procedure DisabledNotesAreReported;
    /// <summary>Ohne Datei im Editor gibt es keine Zeile für eine Notiz.</summary>
    [Test]
    procedure MissingEditorIsReported;
    /// <summary>Ohne Projekt gibt es kein Notizbuch.</summary>
    [Test]
    procedure MissingProjectIsReported;
    /// <summary>An einer Zeile ohne Notiz gibt es nichts zu löschen.</summary>
    [Test]
    procedure LineWithoutNoteIsReported;
    /// <summary>Lässt sich das Notizbuch nicht schreiben, sagt es eine Meldung.</summary>
    [Test]
    procedure FailedSaveIsReported;
    /// <summary>Eine Zeile aus der Rinne gilt vor der Schreibmarke.</summary>
    [Test]
    procedure GutterLineWinsOverCursor;
    /// <summary>Notizen folgen dem Text im Editor, und die Rinne zeichnet sie an der neuen Zeile.</summary>
    [Test]
    procedure TrackedNotesFollowTheText;
    /// <summary>Die Rinne zeichnet nur, solange der Zeilentext zum Anker passt.</summary>
    [Test]
    procedure MarkNeedsMatchingLine;
    /// <summary>Ohne Datei, ohne Projekt und vor dem Start hat keine Datei Notizen.</summary>
    [Test]
    procedure UnknownFilesHaveNoNotes;
    /// <summary>Abbrechen lässt die Notiz stehen, „Löschen“ im Dialog entfernt sie.</summary>
    [Test]
    procedure DialogChoiceDecides;
    /// <summary>Eine gültige Erinnerung wird gespeichert, eine ungültige gemeldet; der Text gilt trotzdem.</summary>
    [Test]
    procedure OnlyValidRemindersAreStored;
    /// <summary>Bearbeiten, Löschen und Abmelden über die Liste im Ergebnisfenster.</summary>
    [Test]
    procedure ListActionsReachTheNotes;
    /// <summary>„Zur Stelle“ einer fälligen Erinnerung springt zur Zeile der Notiz.</summary>
    [Test]
    procedure DueReminderOpensItsLine;
    /// <summary>„Morgen“ verschiebt eine fällige Erinnerung, „Erinnerung entfernen“ löscht sie.</summary>
    [Test]
    procedure DueReminderIsSnoozedAndCleared;
    /// <summary>Kommt die Antwort der Versionsverwaltung später, wird das Projekt neu geprüft und gespeichert.
    /// </summary>
    [Test]
    procedure LateBranchAnswerIsStored;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Text.Anchors.Line,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteList,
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

  /// <summary>Längst vergangener Tag einer Erinnerung.</summary>
  cPastDay = '2020-01-01';

{ TNoteResultsFake }

procedure TNoteResultsFake.ShowItems(const AList: TAtlasResultsItemList);
begin
  List := AList;
end;

function TNoteResultsFake.RefreshItems(const AList: TAtlasResultsItemList): Boolean;
begin
  List := AList;
  Inc(Refreshed);
  Result := True;
end;

procedure TNoteResultsFake.ReleaseItems(const AOwner: string);
begin
  Released := AOwner;
  List := Default(TAtlasResultsItemList);
end;

{ TAtlasNoteServiceTests }

procedure TAtlasNoteServiceTests.Setup;
begin
  FNotes := TAtlasIdeNotes.Create(TAtlasIdeNoteActions.Create as IAtlasNoteActionService,
    TAtlasIdeNoteHandoff.Create as IAtlasNoteHandoffService, TAtlasIdeNoteReminders.Create as IAtlasNoteReminders);
  FKeep := FNotes;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNoteService' + IntToStr(Random(1000000)));
  FSource := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FTexts := TDictionary<string, string>.Create;
  FTexts.Add(cFile, cCode);
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FFake.Active(cFile, cNoteLine);
  FProject := cProject;
  FGutterLine := -1;
  FLog := '';
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
end;

procedure TAtlasNoteServiceTests.TearDown;
begin
  if FNotes <> nil then
  begin
    FNotes.Release;
  end;
  FNotes := nil;
  FKeep := nil;
  TAtlasNotificationCenter.ReleaseDefault;
  FBranchDone := nil;
  FResults := nil;
  FProject := '';
  FLog := '';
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
      Result := FProject;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FLog := FLog + AText + ';';
    end;
  Result.Open :=
    procedure(const AFileName: string; ALine: Integer)
    begin
      FLog := FLog + AFileName + ':' + IntToStr(ALine) + ';';
    end;
  Result.TakeLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      ALine := FGutterLine;
      Result := FGutterLine >= 0;
    end;
  Result.BranchCheck :=
    function(const AProject, ABranch: string; const ADone: TProc<TAtlasNoteCheckResult>): Boolean
    begin
      FBranchDone := ADone;
      Result := True;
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
  FNotes.Shelf.Folder := FFolder;
  FNotes.Start(Base, FIde, FResults);
  FNotes.ShowList;
end;

function TAtlasNoteServiceTests.StartWithRemind(AKind: TAtlasNoteRemindKind; const AValue: string): string;
var
  mBook: TAtlasNoteBook;
  mRemind: TAtlasNoteRemind;
begin
  mRemind := Default(TAtlasNoteRemind);
  mRemind.Kind := AKind;
  mRemind.Value := AValue;
  mBook := TAtlasNoteBook.Create(cProject);
  Result := mBook.Add(cFile, TAtlasLineAnchors.Lines(cCode), cNoteLine, 'Notiz', Now);
  mBook.SetRemind(Result, mRemind);
  Assert.IsTrue(TAtlasNotes.Save(FFolder, mBook), 'Vorbedingung: Notizbuch geschrieben');
  FNotes.Shelf.Folder := FFolder;
  FNotes.Start(Base, FIde, FResults);
  FNotes.ShowList;
end;

procedure TAtlasNoteServiceTests.DisableNotes;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Notes := False;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasNoteServiceTests.RunAction(AIndex: Integer);
var
  mItems: TArray<IAtlasNotification>;
begin
  mItems := TAtlasNotificationCenter.Default.Items(TAtlasNotificationSources.cNotes);
  Assert.AreEqual(1, Integer(Length(mItems)), 'eine Meldung');
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, AIndex);
end;

procedure TAtlasNoteServiceTests.AssertSaid(AId: TAtlasMarksTextId; ACount: Integer);
var
  mExpected: string;
  mIndex: Integer;
begin
  mExpected := '';
  for mIndex := 1 to ACount do
  begin
    mExpected := mExpected + TAtlasMarksTexts.Text(AId) + ';';
  end;
  Assert.AreEqual(mExpected, FLog);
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
      FNotes.DeleteNote(mId);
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
  FNotes.EditNote(mIds[0]);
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
  FNotes.EditNote(mIds[0]);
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
  FNotes.EditNote(mIds[1]);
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
  FNotes.AddOrEdit;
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
  FNotes.AddOrEdit;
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
  FNotes.DeleteNote(mIds[3]);
  Assert.AreEqual(2, Integer(Stored.Count), 'Löschen in der Liste');
  DeleteWhileOpen(mIds[2]);
  FNotes.DeleteAtLine;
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
  FNotes.EditNote(mIds[1]);
  Assert.AreEqual(1, Integer(Stored.Count));
  Assert.AreEqual(mIds[0], Stored.Notes[0].Id);
end;

procedure TAtlasNoteServiceTests.DisabledNotesAreReported;
begin
  StartWith([cNoteLine]);
  DisableNotes;
  FFake.NoteChoice := TAtlasNoteChoice.Delete;
  FNotes.AddOrEdit;
  FNotes.DeleteAtLine;
  FNotes.ShowList;
  AssertSaid(TAtlasMarksTextId.NotesDisabled, 3);
  Assert.AreEqual(1, Integer(Stored.Count));
end;

procedure TAtlasNoteServiceTests.MissingEditorIsReported;
begin
  StartWith([cNoteLine]);
  FFake.Active('', 0);
  FNotes.AddOrEdit;
  FNotes.DeleteAtLine;
  AssertSaid(TAtlasMarksTextId.NotesNoEditor, 2);
end;

procedure TAtlasNoteServiceTests.MissingProjectIsReported;
begin
  StartWith([cNoteLine]);
  FProject := '';
  FNotes.AddOrEdit;
  FNotes.DeleteAtLine;
  FNotes.ShowList;
  AssertSaid(TAtlasMarksTextId.NotesNoProject, 3);
end;

procedure TAtlasNoteServiceTests.LineWithoutNoteIsReported;
begin
  StartWith([cOtherLine]);
  FNotes.DeleteAtLine;
  AssertSaid(TAtlasMarksTextId.NotesNone, 1);
  Assert.AreEqual(1, Integer(Stored.Count));
end;

procedure TAtlasNoteServiceTests.FailedSaveIsReported;
var
  mFile: string;
begin
  StartWith([]);
  ForceDirectories(FFolder);
  mFile := TPath.Combine(FFolder, 'keinOrdner');
  TFile.WriteAllText(mFile, 'x');
  FNotes.Shelf.Folder := mFile;
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'neue Notiz';
  FNotes.AddOrEdit;
  AssertSaid(TAtlasMarksTextId.NotesSaveFailed, 1);
end;

procedure TAtlasNoteServiceTests.GutterLineWinsOverCursor;
begin
  StartWith([]);
  FGutterLine := cOtherLine;
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'aus der Rinne';
  FNotes.AddOrEdit;
  Assert.AreEqual(1, Integer(Stored.Count));
  Assert.AreEqual(cOtherLine, Stored.Notes[0].Line);
end;

procedure TAtlasNoteServiceTests.TrackedNotesFollowTheText;
begin
  StartWith([cNoteLine]);
  Assert.IsFalse(FNotes.Track(cFile, cCode), 'nichts bewegt');
  Assert.IsTrue(FNotes.HasNotes(cFile));
  Assert.IsTrue(FNotes.Track(cFile, '// neu'#10 + cCode), 'eine Zeile tiefer');
  Assert.AreEqual(0, Integer(Length(FNotes.NotesAt(cFile, cNoteLine))));
  Assert.AreEqual(1, Integer(Length(FNotes.NotesAt(cFile, cNoteLine + 1))));
  Assert.AreEqual('Notiz 6', FNotes.NotesAt(cFile, cNoteLine + 1)[0].Text);
  Assert.AreEqual(cNoteLine + 1, Stored.Notes[0].Line, 'gespeichert');
end;

procedure TAtlasNoteServiceTests.MarkNeedsMatchingLine;
begin
  StartWith([cNoteLine]);
  Assert.IsTrue(FNotes.MarkAt(cFile, cNoteLine, '    Result := Round(X);', True), 'Einzug zählt nicht');
  Assert.IsFalse(FNotes.MarkAt(cFile, cNoteLine, '  Result := 0;', True), 'gerade getippt');
  Assert.IsTrue(FNotes.MarkAt(cFile, cNoteLine, '', False), 'ohne Text gilt die Zeile');
  Assert.IsFalse(FNotes.MarkAt(cFile, cOtherLine, '', False), 'keine Notiz');
end;

procedure TAtlasNoteServiceTests.UnknownFilesHaveNoNotes;
begin
  Assert.IsFalse(FNotes.Track(cFile, cCode), 'vor dem Start');
  Assert.IsFalse(FNotes.HasNotes(cFile), 'vor dem Start');
  StartWith([cNoteLine]);
  Assert.IsFalse(FNotes.HasNotes('C:\Projekte\Fremd.pas'));
  Assert.IsFalse(FNotes.Track('', cCode), 'ohne Datei');
  FProject := '';
  Assert.IsFalse(FNotes.Track('C:\Projekte\Fremd.pas', cCode), 'ohne Projekt');
  Assert.AreEqual(0, Integer(Length(FNotes.NotesAt('C:\Projekte\Fremd.pas', cNoteLine))));
end;

procedure TAtlasNoteServiceTests.DialogChoiceDecides;
begin
  StartWith([cNoteLine]);
  FFake.NoteText := 'verworfen';
  FFake.NoteChoice := TAtlasNoteChoice.Cancel;
  FNotes.AddOrEdit;
  Assert.AreEqual('Notiz 6', Stored.Notes[0].Text);
  FFake.NoteChoice := TAtlasNoteChoice.Delete;
  FNotes.AddOrEdit;
  Assert.AreEqual(0, Integer(Stored.Count));
end;

procedure TAtlasNoteServiceTests.OnlyValidRemindersAreStored;
begin
  StartWith([cNoteLine]);
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'mit Tag';
  FFake.NoteRemind.Kind := TAtlasNoteRemindKind.Date;
  FFake.NoteRemind.Value := '2999-12-24';
  FNotes.AddOrEdit;
  Assert.AreEqual('2999-12-24', Stored.Notes[0].Remind.Value);
  Assert.AreEqual('', FLog);
  FFake.NoteText := 'ohne Tag';
  FFake.NoteRemind.Value := 'bald';
  FNotes.AddOrEdit;
  AssertSaid(TAtlasMarksTextId.RemindInvalid, 1);
  Assert.AreEqual('ohne Tag', Stored.Notes[0].Text);
  Assert.AreEqual('2999-12-24', Stored.Notes[0].Remind.Value, 'die bisherige bleibt');
end;

procedure TAtlasNoteServiceTests.ListActionsReachTheNotes;
var
  mFake: TNoteResultsFake;
  mIds: TArray<string>;
begin
  mFake := TNoteResultsFake.Create;
  FResults := mFake;
  mIds := StartWith([cOtherLine, cNoteLine]);
  Assert.AreEqual(1, Integer(Length(mFake.List.Groups)), 'eine Datei');
  Assert.IsTrue(Length(mFake.List.Menu(mIds[0])) > 0, 'weitere Einträge');
  FFake.NoteChoice := TAtlasNoteChoice.Save;
  FFake.NoteText := 'aus der Liste';
  mFake.List.OnEdit(mIds[1]);
  Assert.AreEqual('aus der Liste', Stored.Notes[Stored.IndexOf(mIds[1])].Text);
  Assert.AreEqual(mIds[1], mFake.List.SelectId, 'die bearbeitete bleibt gewählt');
  mFake.List.OnDelete(mIds[0]);
  Assert.AreEqual(1, Integer(Stored.Count));
  Assert.IsTrue(mFake.Refreshed > 1);
  FNotes.Release;
  Assert.AreEqual(TAtlasNotesList.cOwner, mFake.Released);
end;

procedure TAtlasNoteServiceTests.DueReminderOpensItsLine;
begin
  StartWithRemind(TAtlasNoteRemindKind.Date, cPastDay);
  RunAction(0);
  Assert.AreEqual(cFile + ':' + IntToStr(cNoteLine) + ';', FLog);
end;

procedure TAtlasNoteServiceTests.DueReminderIsSnoozedAndCleared;
begin
  StartWithRemind(TAtlasNoteRemindKind.Date, cPastDay);
  Assert.IsTrue(Stored.Notes[0].Reminded > 0, 'Vorbedingung: gemeldet');
  RunAction(1);
  Assert.IsTrue(Stored.Notes[0].Remind.NotBefore > Now, 'erst morgen wieder');
  Assert.IsTrue(Stored.Notes[0].Reminded = 0, 'wird neu gemeldet');
  RunAction(3);
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.None), Ord(Stored.Notes[0].Remind.Kind));
end;

procedure TAtlasNoteServiceTests.LateBranchAnswerIsStored;
begin
  StartWithRemind(TAtlasNoteRemindKind.Merged, 'feature/x');
  Assert.IsTrue(Stored.Notes[0].Reminded = 0, 'Antwort steht aus');
  FBranchDone(TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''));
  Assert.IsTrue(Stored.Notes[0].Reminded > 0, 'gemeldet und gespeichert');
  RunAction(0);
  Assert.AreEqual(cFile + ':' + IntToStr(cNoteLine) + ';', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteServiceTests);

end.
