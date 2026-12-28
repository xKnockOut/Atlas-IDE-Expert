/// <summary>Persönliche Notizen an Codezeilen, Ablauf ohne VCL und OTA: Notizbücher je Projekt und die Befehle
/// dazu.</summary>
/// <remarks>
/// Persönliche Notizen an Codezeilen (#545), Ablauf ohne VCL und Open Tools API: hält je Projekt ein
/// Notizbuch (TAtlasNoteBook) im Speicher, liest und schreibt es unter
/// %LOCALAPPDATA%\Atlas\Notes\&lt;Schlüssel&gt;.json (TAtlasNotes, nie im Projekt-
/// oder Repository-Ordner) und führt die Befehle aus:
/// - „Notiz an dieser Zeile…“: Dialog für die Zeile, die zuletzt per Rechtsklick
///   in der Rinne gewählt wurde (TAtlasMarksBase.TakeLine: höchstens eine
///   Minute alt, gleiche Datei), sonst für die Cursorzeile. Gibt es dort schon eine Notiz, wird sie
///   bearbeitet.
/// - „Notiz an dieser Zeile löschen“ mit Rückfrage.
/// - „Notizen des Projekts“: verankert alle Notizen gegen den aktuellen Text
///   (offener Puffer, sonst Platte; fehlende Datei = verwaist), speichert und
///   zeigt die Liste im Ergebnisfenster (#400, IAtlasResultsItems von Base).
///   Bearbeiten und Löschen dort gehen an EditNote und DeleteNote.
/// - Erinnerungen (#2553): im Notizdialog einstellbar; geprüft beim ersten Track eines Projekts, danach höchstens
///   stündlich, beim Öffnen der Liste und nach dem Speichern (TAtlasIdeNoteReminders); fällige Notizen stehen
///   vorn in der Liste, die Aktionen der Meldung gehen an GoToNote, Snooze und ClearRemind unten.
/// - Zeile bestätigen, verwaiste Notizen neu anheften und umziehen (#3334): TAtlasIdeNoteActions; die Liste zeigt die
///   Einträge im Kontextmenü, beim Öffnen beginnt die Suche nach umgezogenen Methoden. Speichern im Notizdialog
///   bestätigt eine geänderte Zeile ebenfalls.
/// Das Projekt einer Datei ist das Projekt der Projektgruppe, das sie enthält,
/// sonst das aktive Projekt. Meldungen nur als Zeile in der Meldungsansicht.
/// Dienste von Base und der IDE setzt Start, Release nimmt sie zurück. Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.NoteService;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.NoteStore;

type
  TAtlasIdeNotes = class
  private class var
    FBooks: TDictionary<string, TAtlasNoteBook>;
    /// <summary>Datei (klein) → Projekt; gefüllt von Track und den Befehlen.</summary>
    FProjectOf: TDictionary<string, string>;
    FFolder: string;
    FBase: TAtlasMarksBase;
    FIde: IAtlasMarksIde;
    FResults: IAtlasResultsItems;
    /// <summary>Projekt der zuletzt gezeigten Liste.</summary>
    FListProject: string;
  private
    /// <summary>Schlüssel eines Pfads: getrimmt, klein geschrieben, mit „\“ als Trenner.</summary>
    class function Key(const APath: string): string; static;
    /// <summary>Zeigt AText über den Dienst Message von Base.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Jetzt in UTC.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>Projekt zur Datei AFileName (sonst oder ohne Datei das aktive Projekt) und merkt es sich für die
    /// Datei.</summary>
    class function ResolveProject(const AFileName: string): string; static;
    /// <summary>Notizbuch von AProject aus dem Speicher, sonst von der Platte geladen und gemerkt.</summary>
    class function Book(const AProject: string): TAtlasNoteBook; static;
    /// <summary>Legt das Notizbuch ABook in den Speicher.</summary>
    class procedure Put(const ABook: TAtlasNoteBook); static;
    /// <summary>Speichert ABook im Speicher und auf der Platte; meldet einen Fehler beim Schreiben, dann
    /// False.</summary>
    class function Store(const ABook: TAtlasNoteBook): Boolean; static;
    /// <summary>Datei und Zeile (0-basiert) für die Befehle; False mit Meldung.</summary>
    class function Target(out AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Zeilen des aktuellen Texts von AFileName; nil ohne Dienst.</summary>
    class function CurrentLines(const AFileName: string): TArray<string>; static;
    /// <summary>Fragt, ob die Notiz ANote gelöscht werden soll; False ohne IDE oder bei Nein.</summary>
    class function Confirm(const ANote: TAtlasNote): Boolean; static;
    /// <summary>Notizdialog für ANote bzw. eine neue Notiz an ALine (0-basiert) von AFileName.</summary>
    class function Ask(const AFileName: string; ALine: Integer; var AText: string; var ARemind: TAtlasNoteRemind;
      const AState: string; AExisting: Boolean): TAtlasNoteChoice; static;
    /// <summary>Liste des Notizbuchs ABook für das Ergebnisfenster mit Auswahl ASelectId und Aktionen je
    /// Eintrag.</summary>
    class function ListOf(const ABook: TAtlasNoteBook; const ASelectId: string): TAtlasResultsItemList; static;
    /// <summary>Füllt die Liste im Ergebnisfenster neu, sofern sie ein Projekt zeigt.</summary>
    class procedure RefreshList(const ASelectId: string); static;
    /// <summary>Zeichnet den Editor neu (Rinne der Notizen).</summary>
    class procedure Invalidate; static;
  public
    /// <summary>ABase: Dienste von Base (Meldungen, Text, Rinne); AIde: Dialoge; AResults: Ergebnisfenster.</summary>
    class procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
      const AResults: IAtlasResultsItems); static;
    /// <summary>Gibt Liste, Erinnerungen, Dienste und Speicher frei.</summary>
    class procedure Release; static;
    /// <summary>Ordner der Notizbücher; Vorgabe TAtlasNotes.DefaultFolder.</summary>
    class property Folder: string read FFolder write FFolder;
    /// <summary>Oberer Editor zeigt AFileName mit AText: Projekt merken und dessen Notizen der Datei neu
    /// verankern (gespeichert, wenn sich etwas ändert). True, wenn sich Notizen bewegt haben.</summary>
    class function Track(const AFileName, AText: string): Boolean; static;
    /// <summary>Hat AFileName Notizen (aus dem Speicher, ohne IDE-Aufrufe; erst nach Track bekannt)?</summary>
    class function HasNotes(const AFileName: string): Boolean; static;
    /// <summary>Nicht verwaiste Notizen an ALine (0-basiert); ohne IDE-Aufrufe, zum Zeichnen.</summary>
    class function NotesAt(const AFileName: string; ALine: Integer): TArray<TAtlasNoteView>; static;
    /// <summary>Zeichnet die Rinne eine Notiz an ALine? Nur, wenn die Zeile im Editor (ALineText, falls
    /// AHasText) noch zum Anker passt; nach dem Tippen folgt die Verankerung. „Zeile geändert“ (#3334) steht immer an
    /// ihrer Zeile.</summary>
    class function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; static;
    /// <summary>Notiz an der Zeile anlegen oder bearbeiten (Dialog).</summary>
    class procedure AddOrEdit; static;
    /// <summary>Notiz an der Zeile löschen (mit Rückfrage).</summary>
    class procedure DeleteAtLine; static;
    /// <summary>Liste aller Notizen des Projekts im Ergebnisfenster.</summary>
    class procedure ShowList; static;
    /// <summary>Notiz der Liste bearbeiten bzw. löschen.</summary>
    class procedure EditNote(const AId: string); static;
    /// <summary>Löscht die Notiz AId des gezeigten Notizbuchs nach Rückfrage.</summary>
    class procedure DeleteNote(const AId: string); static;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Settings,
  Atlas.IDE.Bookmarks.Marks.Texts,
  System.DateUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.NoteActions,
  Atlas.IDE.Bookmarks.Marks.NoteHandoff,
  Atlas.IDE.Bookmarks.Marks.NoteList,
  Atlas.IDE.Bookmarks.Marks.NoteRemind,
  Atlas.IDE.Bookmarks.Marks.NoteReminderService,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Calls.Optional;

{ TAtlasIdeNotes }

class function TAtlasIdeNotes.Key(const APath: string): string;
begin
  Result := TPathKeys.KeyOf(APath);
end;

class procedure TAtlasIdeNotes.Say(const AText: string);
begin
  TAtlasCalls.Send(FBase.Message, AText);
end;

class function TAtlasIdeNotes.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasIdeNotes.ResolveProject(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FBase.ProjectOf) then
  begin
    Result := FBase.ProjectOf(AFileName);
  end;
  if (Result <> '') and (AFileName <> '') and (FProjectOf <> nil) then
  begin
    FProjectOf.AddOrSetValue(Key(AFileName), Result);
  end;
end;

class function TAtlasIdeNotes.Book(const AProject: string): TAtlasNoteBook;
begin
  if (FBooks <> nil) and FBooks.TryGetValue(Key(AProject), Result) then
  begin
    Exit;
  end;
  // Ohne Datei oder bei ungültigem Inhalt: leeres Buch zu diesem Projekt.
  TAtlasNotes.Load(FFolder, AProject, Result);
  if FBooks <> nil then
  begin
    FBooks.AddOrSetValue(Key(AProject), Result);
  end;
end;

class procedure TAtlasIdeNotes.Put(const ABook: TAtlasNoteBook);
begin
  if FBooks <> nil then
  begin
    FBooks.AddOrSetValue(Key(ABook.Project), ABook);
  end;
end;

class function TAtlasIdeNotes.Store(const ABook: TAtlasNoteBook): Boolean;
begin
  Put(ABook);
  Result := (FFolder <> '') and TAtlasNotes.Save(FFolder, ABook);
  if not Result then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesSaveFailed));
  end;
end;

class function TAtlasIdeNotes.Target(out AFileName: string; out ALine: Integer): Boolean;
var
  mCursor: Integer;
begin
  AFileName := '';
  ALine := -1;
  Result := False;
  if FBooks = nil then
  begin
    Exit;
  end;
  if not TAtlasSettings.Current.Notes then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesDisabled));
    Exit;
  end;
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if (FIde = nil) or not FIde.ActiveFile(AFileName, mCursor) or (AFileName = '') then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoEditor));
    Exit;
  end;
  // Rechtsklick in die Rinne (#545) gilt vor dem Cursor, solange er frisch ist und zur Datei passt.
  if not Assigned(FBase.TakeLine) or not FBase.TakeLine(AFileName, ALine) then
  begin
    ALine := mCursor;
  end;
  Result := ALine >= 0;
end;

class function TAtlasIdeNotes.CurrentLines(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FBase.CurrentText) then
  begin
    Result := TAtlasLineAnchors.Lines(FBase.CurrentText(AFileName));
  end;
end;

class function TAtlasIdeNotes.Confirm(const ANote: TAtlasNote): Boolean;
begin
  Result := (FIde <> nil) and FIde.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.NotesDeleteConfirm, [ANote.Title]));
end;

class function TAtlasIdeNotes.Ask(const AFileName: string; ALine: Integer; var AText: string;
  var ARemind: TAtlasNoteRemind; const AState: string; AExisting: Boolean): TAtlasNoteChoice;
var
  mAsk: TAtlasNoteAsk;
begin
  Result := TAtlasNoteChoice.Cancel;
  if FIde = nil then
  begin
    Exit;
  end;
  mAsk := Default(TAtlasNoteAsk);
  mAsk.Text := AText;
  mAsk.Remind := ARemind;
  mAsk.WithRemind := TAtlasMarksSettings.Current.NoteReminders;
  mAsk.State := AState;
  mAsk.Existing := AExisting;
  Result := FIde.AskNote(AFileName, ALine, mAsk);
  AText := mAsk.Text;
  ARemind := mAsk.Remind;
end;

// Notiz AId in AProject über AChange ändern, speichern und neu zeichnen; nichts ohne diese Notiz (Aktionen einer
// Meldung, deren Notiz inzwischen gelöscht ist).
procedure ChangeNote(const AProject, AId: string; const AChange: TFunc<TAtlasNote, TAtlasNoteRemind>);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
begin
  if TAtlasIdeNotes.FBooks = nil then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeNotes.Book(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Direkt setzen: SetRemind behandelt gleiche Bedingung als „nichts geändert“ und ließe NotBefore stehen.
  mCurrent.Notes[mIndex].Remind := AChange(mCurrent.Notes[mIndex]);
  mCurrent.Notes[mIndex].Reminded := 0;
  mCurrent.Notes[mIndex].Due := False;
  TAtlasIdeNotes.Store(mCurrent);
  TAtlasIdeNotes.Invalidate;
  TAtlasIdeNotes.RefreshList('');
end;

// Erinnerungen von AProject sofort prüfen (nach dem Speichern, Antwort der Versionsverwaltung).
procedure RecheckProject(const AProject: string);
var
  mCurrent: TAtlasNoteBook;
begin
  if (TAtlasIdeNotes.FBooks = nil) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeNotes.Book(AProject);
  if TAtlasIdeNoteReminders.Check(mCurrent, True, TAtlasIdeNotes.NowUtc) then
  begin
    TAtlasIdeNotes.Store(mCurrent);
  end
  else
  begin
    TAtlasIdeNotes.Put(mCurrent);
  end;
  TAtlasIdeNotes.Invalidate;
  TAtlasIdeNotes.RefreshList('');
end;

procedure GoToNote(const AProject, AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
begin
  if TAtlasIdeNotes.FBooks = nil then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeNotes.Book(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if (mIndex >= 0) and Assigned(TAtlasIdeNotes.FBase.Open) then
  begin
    TAtlasIdeNotes.FBase.Open(mCurrent.Notes[mIndex].FileName, mCurrent.Notes[mIndex].Line);
  end;
end;

function SnoozeChange(ADays: Integer): TFunc<TAtlasNote, TAtlasNoteRemind>;
begin
  Result :=
    function(ANote: TAtlasNote): TAtlasNoteRemind
    begin
      Result := TAtlasNoteReminds.Snooze(ANote.Remind, ADays, TAtlasIdeNotes.NowUtc);
    end;
end;

function ClearChange: TFunc<TAtlasNote, TAtlasNoteRemind>;
begin
  Result :=
    function(ANote: TAtlasNote): TAtlasNoteRemind
    begin
      Result := Default(TAtlasNoteRemind);
    end;
end;

function ReminderHooks: TAtlasNoteReminderHooks;
begin
  Result := Default(TAtlasNoteReminderHooks);
  Result.GoToNote :=
    procedure(AProject, AId: string)
    begin
      GoToNote(AProject, AId);
    end;
  Result.Snooze :=
    procedure(AProject, AId: string; ADays: Integer)
    begin
      ChangeNote(AProject, AId, SnoozeChange(ADays));
    end;
  Result.Clear :=
    procedure(AProject, AId: string)
    begin
      ChangeNote(AProject, AId, ClearChange());
    end;
  Result.Changed :=
    procedure(AProject: string)
    begin
      RecheckProject(AProject);
    end;
end;

// Eingegebene Erinnerung übernehmen; eine ungültige meldet und lässt die bisherige stehen.
procedure ApplyRemind(var ABook: TAtlasNoteBook; const AId: string; const ARemind: TAtlasNoteRemind);
begin
  if not TAtlasMarksSettings.Current.NoteReminders then
  begin
    Exit;
  end;
  if not TAtlasNoteReminds.IsValid(ARemind) then
  begin
    TAtlasIdeNotes.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindInvalid));
    Exit;
  end;
  ABook.SetRemind(AId, ARemind);
end;

// „Zeile geändert“ (#3334) nach dem Speichern im Dialog bestätigen: Die Notiz gehört zur Zeile, an der sie jetzt steht;
// die Datei kann sich seit dem letzten Verankern geändert haben.
procedure ConfirmEdited(var ABook: TAtlasNoteBook; const AId: string);
var
  mIndex: Integer;
  mConfirm: TAtlasNoteBookChange;
begin
  mIndex := ABook.IndexOf(AId);
  if (mIndex >= 0) and ABook.Notes[mIndex].LineChanged and not ABook.Notes[mIndex].Orphaned then
  begin
    mConfirm := TAtlasIdeNoteActions.ConfirmLine(AId);
    mConfirm(ABook);
  end;
end;

/// <summary>Führt die Wahl im Notizdialog für die Notiz AId von AProject aus. Das Notizbuch holt sie erst jetzt:
/// Während der Dialog offen war, kann eine Antwort des Trackers eine weitergegebene Notiz entfernt haben (#3336).
/// False, wenn abgebrochen oder die Notiz selbst inzwischen weg ist.</summary>
function TakeChoice(const AProject, AId: string; AChoice: TAtlasNoteChoice; const AText: string;
  const ARemind: TAtlasNoteRemind): Boolean;
var
  mCurrent: TAtlasNoteBook;
begin
  mCurrent := TAtlasIdeNotes.Book(AProject);
  Result := (AChoice <> TAtlasNoteChoice.Cancel) and (mCurrent.IndexOf(AId) >= 0);
  if not Result then
  begin
    Exit;
  end;
  if AChoice = TAtlasNoteChoice.Delete then
  begin
    mCurrent.Remove(AId);
  end
  else
  begin
    mCurrent.SetText(AId, AText, TAtlasIdeNotes.NowUtc);
    ApplyRemind(mCurrent, AId, ARemind);
    ConfirmEdited(mCurrent, AId);
  end;
  TAtlasIdeNotes.Store(mCurrent);
  RecheckProject(AProject);
end;

// Änderung aus TAtlasIdeNoteActions: sofort speichern und neu zeichnen; False, wenn sich nichts geändert hat.
function ChangeBook(const AProject: string; const AChange: TAtlasNoteBookChange; const ASelectId: string): Boolean;
var
  mCurrent: TAtlasNoteBook;
begin
  Result := False;
  if (TAtlasIdeNotes.FBooks = nil) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeNotes.Book(AProject);
  Result := AChange(mCurrent);
  if Result then
  begin
    TAtlasIdeNotes.Store(mCurrent);
    TAtlasIdeNotes.Invalidate;
    TAtlasIdeNotes.RefreshList(ASelectId);
  end;
end;

/// <summary>Löscht die Notiz AId nach der Rückfrage, aus dem jetzigen Notizbuch wie TakeChoice.</summary>
procedure RemoveNote(const AProject, AId: string);
begin
  ChangeBook(AProject,
    function(var ABook: TAtlasNoteBook): Boolean
    begin
      Result := ABook.Remove(AId);
    end, '');
end;

// Weitere Einträge der Liste zur Notiz AId: neu anheften (#3334) und weitergeben (#3336).
function ListMenu(const AId: string): TArray<TAtlasResultsItemCommand>;
begin
  Result := TAtlasIdeNoteActions.Menu(AId) + TAtlasIdeNoteHandoff.Menu(AId);
end;

/// <summary>Notizbücher, Liste und Stelle für die Befehle in NoteActions und NoteHandoff.</summary>
function ActionHooks: TAtlasNoteActionHooks;
begin
  Result := Default(TAtlasNoteActionHooks);
  Result.Book :=
    function(AProject: string): TAtlasNoteBook
    begin
      Result := TAtlasIdeNotes.Book(AProject);
    end;
  Result.Change := ChangeBook;
  Result.ListProject :=
    function: string
    begin
      Result := TAtlasIdeNotes.FListProject;
    end;
  Result.Target :=
    function(out AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasIdeNotes.Target(AFileName, ALine);
    end;
end;

class function TAtlasIdeNotes.ListOf(const ABook: TAtlasNoteBook; const ASelectId: string): TAtlasResultsItemList;
begin
  Result := TAtlasNotesList.Build(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.NotesListTitle,
    [ExtractFileName(ABook.Project), ABook.Count, ABook.OrphanCount]), ABook.Groups, ASelectId,
    procedure(const ANoteId: string)
    begin
      TAtlasIdeNotes.EditNote(ANoteId);
    end,
    procedure(const ANoteId: string)
    begin
      TAtlasIdeNotes.DeleteNote(ANoteId);
    end);
  Result.Menu := ListMenu;
end;

class procedure TAtlasIdeNotes.RefreshList(const ASelectId: string);
begin
  // Nur, wenn das Fenster gerade die Notizen zeigt; sonst bleibt seine Liste.
  if (FResults = nil) or (FListProject = '') then
  begin
    Exit;
  end;
  FResults.RefreshItems(ListOf(Book(FListProject), ASelectId));
end;

class procedure TAtlasIdeNotes.Invalidate;
begin
  TAtlasCalls.Call(FBase.InvalidateGutter);
end;

class procedure TAtlasIdeNotes.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AResults: IAtlasResultsItems);
begin
  FBase := ABase;
  FIde := AIde;
  FResults := AResults;
  if FFolder = '' then
  begin
    FFolder := TAtlasNotes.DefaultFolder;
  end;
  if FBooks = nil then
  begin
    FBooks := TDictionary<string, TAtlasNoteBook>.Create;
  end;
  if FProjectOf = nil then
  begin
    FProjectOf := TDictionary<string, string>.Create;
  end;
  TAtlasIdeNoteReminders.Start(ABase, ReminderHooks);
  TAtlasIdeNoteActions.Start(ABase, AIde, ActionHooks);
  TAtlasIdeNoteHandoff.Start(ABase, AIde, ActionHooks);
end;

class procedure TAtlasIdeNotes.Release;
begin
  // Die Liste im Ergebnisfenster darf das Modul danach nicht mehr erreichen (Regel 3).
  if FResults <> nil then
  begin
    FResults.ReleaseItems(TAtlasNotesList.cOwner);
  end;
  TAtlasIdeNoteReminders.Release;
  TAtlasIdeNoteActions.Release;
  TAtlasIdeNoteHandoff.Release;
  FBase := Default(TAtlasMarksBase);
  FIde := nil;
  FResults := nil;
  FreeAndNil(FBooks);
  FreeAndNil(FProjectOf);
  FListProject := '';
end;

class function TAtlasIdeNotes.Track(const AFileName, AText: string): Boolean;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
  mReminded: Boolean;
begin
  Result := False;
  if (FBooks = nil) or (AFileName = '') then
  begin
    Exit;
  end;
  mProject := ResolveProject(AFileName);
  if mProject = '' then
  begin
    Exit;
  end;
  mCurrent := Book(mProject);
  // Erinnerungen beim ersten Öffnen einer Datei des Projekts, danach höchstens stündlich (#2553).
  mReminded := TAtlasIdeNoteReminders.Check(mCurrent, False, NowUtc);
  if Length(mCurrent.ForFile(AFileName)) > 0 then
  begin
    Result := mCurrent.Relocate(AFileName, TAtlasLineAnchors.Lines(AText));
  end;
  if Result or mReminded then
  begin
    Store(mCurrent);
  end
  else
  begin
    Put(mCurrent);
  end;
end;

class function TAtlasIdeNotes.HasNotes(const AFileName: string): Boolean;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
begin
  Result := (FProjectOf <> nil) and FProjectOf.TryGetValue(Key(AFileName), mProject) and
    FBooks.TryGetValue(Key(mProject), mCurrent) and (Length(mCurrent.ForFile(AFileName)) > 0);
end;

class function TAtlasIdeNotes.NotesAt(const AFileName: string; ALine: Integer): TArray<TAtlasNoteView>;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
  mNote: TAtlasNote;
begin
  Result := nil;
  if (FProjectOf <> nil) and FProjectOf.TryGetValue(Key(AFileName), mProject) and
    FBooks.TryGetValue(Key(mProject), mCurrent) then
  begin
    for mNote in mCurrent.AtLine(AFileName, ALine) do
    begin
      Result := Result + [mNote.View];
    end;
  end;
end;

class function TAtlasIdeNotes.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mNotes: TArray<TAtlasNoteView>;
begin
  mNotes := NotesAt(AFileName, ALine);
  // „Zeile geändert“ behält den Text der alten Zeile; er passt nie zur jetzigen.
  Result := (Length(mNotes) > 0) and (not AHasText or mNotes[0].LineChanged or
    (TAtlasLineAnchors.Normalize(ALineText) = mNotes[0].AnchorText));
end;

class procedure TAtlasIdeNotes.AddOrEdit;
var
  mFileName, mProject, mText, mState: string;
  mLine, mIndex: Integer;
  mLines: TArray<string>;
  mCurrent: TAtlasNoteBook;
  mNote: TAtlasNote;
  mChoice: TAtlasNoteChoice;
  mRemind: TAtlasNoteRemind;
begin
  if not Target(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoProject));
    Exit;
  end;
  mLines := CurrentLines(mFileName);
  mCurrent := Book(mProject);
  // Erst neu verankern, damit die Notiz an dieser Zeile gefunden wird.
  mCurrent.Relocate(mFileName, mLines);
  Put(mCurrent);
  mIndex := mCurrent.IndexAt(mFileName, mLine);
  mNote := Default(TAtlasNote);
  mState := '';
  if mIndex >= 0 then
  begin
    mNote := mCurrent.Notes[mIndex];
    mState := TAtlasIdeNoteReminders.StateText(mProject, mNote, NowUtc);
  end;
  mText := mNote.Text;
  mRemind := mNote.Remind;
  mChoice := Ask(mFileName, mLine, mText, mRemind, mState, mIndex >= 0);
  if mIndex >= 0 then
  begin
    TakeChoice(mProject, mNote.Id, mChoice, mText, mRemind);
  end
  else if mChoice = TAtlasNoteChoice.Save then
  begin
    // Wie bei TakeChoice an das jetzige Notizbuch.
    mCurrent := Book(mProject);
    ApplyRemind(mCurrent, mCurrent.Add(mFileName, mLines, mLine, mText, NowUtc), mRemind);
    Store(mCurrent);
    RecheckProject(mProject);
  end;
end;

// Projekt der Liste: das der Datei im Editor, sonst das aktive. Auch aus Palette und Menü, wenn der Fokus nicht
// im Editor liegt.
function ListProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  mFileName := '';
  if TAtlasIdeNotes.FIde <> nil then
  begin
    TAtlasIdeNotes.FIde.ActiveFile(mFileName, mLine);
  end;
  // Ohne Datei im Editor das aktive Projekt.
  Result := TAtlasIdeNotes.ResolveProject(mFileName);
end;

// Notizen aller Dateien des Notizbuchs an den aktuellen Text anpassen; True, wenn sich etwas geändert hat.
function RelocateBook(var ABook: TAtlasNoteBook; const AProject: string): Boolean;
var
  mFileName, mText: string;
begin
  Result := False;
  for mFileName in ABook.Files do
  begin
    mText := '';
    if Assigned(TAtlasIdeNotes.FBase.CurrentText) then
    begin
      mText := TAtlasIdeNotes.FBase.CurrentText(mFileName);
    end;
    // Leer heißt: Datei fehlt (oder ist leer); ihre Notizen sind dann nicht zuordenbar.
    if mText = '' then
    begin
      Result := ABook.OrphanFile(mFileName) or Result;
    end
    else
    begin
      Result := ABook.Relocate(mFileName, TAtlasLineAnchors.Lines(mText)) or Result;
    end;
    if TAtlasIdeNotes.FProjectOf <> nil then
    begin
      TAtlasIdeNotes.FProjectOf.AddOrSetValue(TAtlasIdeNotes.Key(mFileName), AProject);
    end;
  end;
end;

class procedure TAtlasIdeNotes.DeleteAtLine;
var
  mFileName, mProject: string;
  mLine, mIndex: Integer;
  mCurrent: TAtlasNoteBook;
  mNote: TAtlasNote;
begin
  if not Target(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoProject));
    Exit;
  end;
  mCurrent := Book(mProject);
  mCurrent.Relocate(mFileName, CurrentLines(mFileName));
  Put(mCurrent);
  mIndex := mCurrent.IndexAt(mFileName, mLine);
  if mIndex < 0 then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNone));
    Exit;
  end;
  mNote := mCurrent.Notes[mIndex];
  if Confirm(mNote) then
  begin
    RemoveNote(mProject, mNote.Id);
  end;
end;

class procedure TAtlasIdeNotes.ShowList;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
  mChanged: Boolean;
begin
  if FBooks = nil then
  begin
    Exit;
  end;
  if not TAtlasSettings.Current.Notes then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesDisabled));
    Exit;
  end;
  mProject := ListProject;
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoProject));
    Exit;
  end;
  mCurrent := Book(mProject);
  // Beides ausführen: verankern und (sofort) die Erinnerungen prüfen.
  mChanged := RelocateBook(mCurrent, mProject);
  mChanged := TAtlasIdeNoteReminders.Check(mCurrent, True, NowUtc) or mChanged;
  if mChanged then
  begin
    Store(mCurrent);
  end
  else
  begin
    Put(mCurrent);
  end;
  FListProject := mProject;
  if FResults <> nil then
  begin
    FResults.ShowItems(ListOf(mCurrent, ''));
  end;
  // Das Kontextmenü fragt die Ziele beim Öffnen ab; die Liste muss danach nicht neu gefüllt werden.
  TAtlasIdeNoteActions.FindMoves(mProject, nil);
end;

class procedure TAtlasIdeNotes.EditNote(const AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
  mProject, mText, mState: string;
  mNote: TAtlasNote;
  mChoice: TAtlasNoteChoice;
  mRemind: TAtlasNoteRemind;
begin
  if (FBooks = nil) or (FListProject = '') then
  begin
    Exit;
  end;
  mProject := FListProject;
  mCurrent := Book(mProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mNote := mCurrent.Notes[mIndex];
  mText := mNote.Text;
  mRemind := mNote.Remind;
  mState := TAtlasIdeNoteReminders.StateText(mProject, mNote, NowUtc);
  mChoice := Ask(mNote.FileName, mNote.Line, mText, mRemind, mState, True);
  if TakeChoice(mProject, mNote.Id, mChoice, mText, mRemind) then
  begin
    RefreshList(mNote.Id);
  end;
end;

class procedure TAtlasIdeNotes.DeleteNote(const AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
  mProject: string;
  mNote: TAtlasNote;
begin
  if (FBooks = nil) or (FListProject = '') then
  begin
    Exit;
  end;
  mProject := FListProject;
  mCurrent := Book(mProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mNote := mCurrent.Notes[mIndex];
  if Confirm(mNote) then
  begin
    RemoveNote(mProject, mNote.Id);
  end;
end;

end.
