/// <summary>Persönliche Notizen an Codezeilen, Ablauf ohne VCL und OTA: Notizbücher je Projekt und die Befehle
/// dazu.</summary>
/// <remarks>
/// Persönliche Notizen an Codezeilen (#545), Ablauf ohne VCL und Open Tools API: hält je Projekt ein
/// Notizbuch (TAtlasNoteShelf) im Speicher, liest und schreibt es unter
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
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteActions,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteHandoff,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteShelf,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

type
  /// <summary>Persönliche Notizen (#545): Notizbücher, Verankerung, Dialog und Liste.</summary>
  TAtlasIdeNotes = class(TInterfacedObject, IAtlasNotes)
  private
    /// <summary>Befehle zum Bestätigen, Anheften und Umziehen.</summary>
    FActions: IAtlasNoteActionService;
    /// <summary>Befehle zum Weitergeben.</summary>
    FHandoff: IAtlasNoteHandoffService;
    /// <summary>Erinnerungen.</summary>
    FReminders: IAtlasNoteReminders;
    /// <summary>Notizbücher je Projekt.</summary>
    FShelf: TAtlasNoteShelf;
    FBase: TAtlasMarksBase;
    FIde: IAtlasMarksIde;
    FResults: IAtlasResultsItems;
    /// <summary>Projekt der zuletzt gezeigten Liste.</summary>
    FListProject: string;
    /// <summary>Zeigt AText über den Dienst Message von Base.</summary>
    procedure Say(const AText: string);
    /// <summary>Datei und Zeile (0-basiert) für die Befehle; False mit Meldung.</summary>
    function Target(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Fragt, ob die Notiz ANote gelöscht werden soll; False ohne IDE oder bei Nein.</summary>
    function Confirm(const ANote: TAtlasNote): Boolean;
    /// <summary>Notizdialog für ANote bzw. eine neue Notiz an ALine (0-basiert) von AFileName.</summary>
    function Ask(const AFileName: string; ALine: Integer; var AText: string; var ARemind: TAtlasNoteRemind;
      const AState: string; AExisting: Boolean): TAtlasNoteChoice;
    /// <summary>Liste des Notizbuchs ABook für das Ergebnisfenster mit Auswahl ASelectId und Aktionen je
    /// Eintrag.</summary>
    function ListOf(const ABook: TAtlasNoteBook; const ASelectId: string): TAtlasResultsItemList;
    /// <summary>Füllt die Liste im Ergebnisfenster neu, sofern sie ein Projekt zeigt.</summary>
    procedure RefreshList(const ASelectId: string);
    /// <summary>Zeichnet den Editor neu (Rinne der Notizen).</summary>
    procedure Invalidate;
    /// <summary>Notiz AId in AProject über AChange ändern, speichern und neu zeichnen; nichts ohne diese Notiz
    /// (Aktionen einer Meldung, deren Notiz inzwischen gelöscht ist).</summary>
    procedure ChangeNote(const AProject, AId: string; const AChange: TFunc<TAtlasNote, TAtlasNoteRemind>);
    /// <summary>Erinnerungen von AProject sofort prüfen (nach dem Speichern, Antwort der Versionsverwaltung).</summary>
    procedure RecheckProject(const AProject: string);
    /// <summary>Eingegebene Erinnerung übernehmen; eine ungültige meldet und lässt die bisherige stehen.</summary>
    procedure ApplyRemind(var ABook: TAtlasNoteBook; const AId: string; const ARemind: TAtlasNoteRemind);
    /// <summary>„Zeile geändert“ (#3334) nach dem Speichern im Dialog bestätigen: Die Notiz gehört zur Zeile, an der
    /// sie jetzt steht; die Datei kann sich seit dem letzten Verankern geändert haben.</summary>
    procedure ConfirmEdited(var ABook: TAtlasNoteBook; const AId: string);
    /// <summary>Führt die Wahl im Notizdialog für die Notiz AId von AProject aus. Das Notizbuch holt sie erst jetzt:
    /// Während der Dialog offen war, kann eine Antwort des Trackers eine weitergegebene Notiz entfernt haben (#3336).
    /// False, wenn abgebrochen oder die Notiz selbst inzwischen weg ist.</summary>
    function TakeChoice(const AProject, AId: string; AChoice: TAtlasNoteChoice; const AText: string;
      const ARemind: TAtlasNoteRemind): Boolean;
    /// <summary>Änderung aus TAtlasIdeNoteActions: sofort speichern und neu zeichnen; False, wenn sich nichts geändert
    /// hat.</summary>
    function ChangeBook(const AProject: string; const AChange: TAtlasNoteBookChange; const ASelectId: string): Boolean;
    /// <summary>Löscht die Notiz AId nach der Rückfrage, aus dem jetzigen Notizbuch wie TakeChoice.</summary>
    procedure RemoveNote(const AProject, AId: string);
    /// <summary>Weitere Einträge der Liste zur Notiz AId: neu anheften (#3334) und weitergeben (#3336).</summary>
    function ListMenu(const AId: string): TArray<TAtlasResultsItemCommand>;
    /// <summary>Notizbücher, Liste und Stelle für die Befehle in NoteActions und NoteHandoff.</summary>
    function ActionHooks: TAtlasNoteActionHooks;
    /// <summary>Projekt der Liste: das der Datei im Editor, sonst das aktive. Auch aus Palette und Menü, wenn der Fokus
    /// nicht im Editor liegt.</summary>
    function ListProject: string;
    /// <summary>Was die Meldungen der Erinnerungen bei den Notizen auslösen.</summary>
    function ReminderHooks: TAtlasNoteReminderHooks;
  public
    /// <summary>AActions, AHandoff und AReminders laufen zwischen Start und Release mit.</summary>
    constructor Create(const AActions: IAtlasNoteActionService; const AHandoff: IAtlasNoteHandoffService;
      const AReminders: IAtlasNoteReminders);
    /// <summary>Gibt Notizbücher und Dienste frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AResults: IAtlasResultsItems);
    /// <inheritdoc/>
    procedure Release;
    /// <summary>Notizbücher je Projekt.</summary>
    property Shelf: TAtlasNoteShelf read FShelf;
    /// <inheritdoc/>
    function Track(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function HasNotes(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function NotesAt(const AFileName: string; ALine: Integer): TArray<TAtlasNoteView>;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean): Boolean;
    /// <inheritdoc/>
    procedure AddOrEdit;
    /// <inheritdoc/>
    procedure DeleteAtLine;
    /// <inheritdoc/>
    procedure ShowList;
    /// <summary>Notiz der Liste bearbeiten bzw. löschen.</summary>
    procedure EditNote(const AId: string);
    /// <summary>Löscht die Notiz AId des gezeigten Notizbuchs nach Rückfrage.</summary>
    procedure DeleteNote(const AId: string);
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  System.DateUtils,
  Atlas.Text.Anchors.Line,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteList,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Calls.Optional;

/// <summary>Jetzt in UTC.</summary>
function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

{ TAtlasIdeNotes }

constructor TAtlasIdeNotes.Create(const AActions: IAtlasNoteActionService; const AHandoff: IAtlasNoteHandoffService;
  const AReminders: IAtlasNoteReminders);
begin
  inherited Create;
  FActions := AActions;
  FHandoff := AHandoff;
  FReminders := AReminders;
  FShelf := TAtlasNoteShelf.Create;
end;

destructor TAtlasIdeNotes.Destroy;
begin
  Release;
  FShelf.Free;
  inherited Destroy;
end;

procedure TAtlasIdeNotes.Say(const AText: string);
begin
  TAtlasCalls.Send(FBase.Message, AText);
end;

function TAtlasIdeNotes.Target(out AFileName: string; out ALine: Integer): Boolean;
var
  mCursor: Integer;
begin
  AFileName := '';
  ALine := -1;
  Result := False;
  if not FShelf.IsOpen then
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

function TAtlasIdeNotes.Confirm(const ANote: TAtlasNote): Boolean;
begin
  Result := (FIde <> nil) and FIde.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.NotesDeleteConfirm, [ANote.Title]));
end;

function TAtlasIdeNotes.Ask(const AFileName: string; ALine: Integer; var AText: string;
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

procedure TAtlasIdeNotes.ChangeNote(const AProject, AId: string; const AChange: TFunc<TAtlasNote, TAtlasNoteRemind>);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
begin
  if not FShelf.IsOpen then
  begin
    Exit;
  end;
  mCurrent := FShelf.Book(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Direkt setzen: SetRemind behandelt gleiche Bedingung als „nichts geändert“ und ließe NotBefore stehen.
  mCurrent.Notes[mIndex].Remind := AChange(mCurrent.Notes[mIndex]);
  mCurrent.Notes[mIndex].Reminded := 0;
  mCurrent.Notes[mIndex].Due := False;
  FShelf.Store(mCurrent);
  Invalidate;
  RefreshList('');
end;

procedure TAtlasIdeNotes.RecheckProject(const AProject: string);
var
  mCurrent: TAtlasNoteBook;
begin
  if not FShelf.IsOpen or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FShelf.Book(AProject);
  if FReminders.Check(mCurrent, True, NowUtc) then
  begin
    FShelf.Store(mCurrent);
  end
  else
  begin
    FShelf.Put(mCurrent);
  end;
  Invalidate;
  RefreshList('');
end;

/// <summary>Änderung „Später erinnern“ um ADays Tage.</summary>
function SnoozeChange(ADays: Integer): TFunc<TAtlasNote, TAtlasNoteRemind>;
begin
  Result :=
    function(ANote: TAtlasNote): TAtlasNoteRemind
    begin
      Result := TAtlasNoteReminds.Snooze(ANote.Remind, ADays, NowUtc);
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

function TAtlasIdeNotes.ReminderHooks: TAtlasNoteReminderHooks;
begin
  Result := Default(TAtlasNoteReminderHooks);
  Result.GoToNote :=
    procedure(AProject, AId: string)
    begin
      FShelf.GoToNote(AProject, AId);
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

procedure TAtlasIdeNotes.ApplyRemind(var ABook: TAtlasNoteBook; const AId: string; const ARemind: TAtlasNoteRemind);
begin
  if not TAtlasMarksSettings.Current.NoteReminders then
  begin
    Exit;
  end;
  if not TAtlasNoteReminds.IsValid(ARemind) then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindInvalid));
    Exit;
  end;
  ABook.SetRemind(AId, ARemind);
end;

procedure TAtlasIdeNotes.ConfirmEdited(var ABook: TAtlasNoteBook; const AId: string);
var
  mIndex: Integer;
  mConfirm: TAtlasNoteBookChange;
begin
  mIndex := ABook.IndexOf(AId);
  if (mIndex >= 0) and ABook.Notes[mIndex].LineChanged and not ABook.Notes[mIndex].Orphaned then
  begin
    mConfirm := FActions.ConfirmLine(AId);
    mConfirm(ABook);
  end;
end;

function TAtlasIdeNotes.TakeChoice(const AProject, AId: string; AChoice: TAtlasNoteChoice; const AText: string;
  const ARemind: TAtlasNoteRemind): Boolean;
var
  mCurrent: TAtlasNoteBook;
begin
  mCurrent := FShelf.Book(AProject);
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
    mCurrent.SetText(AId, AText, NowUtc);
    ApplyRemind(mCurrent, AId, ARemind);
    ConfirmEdited(mCurrent, AId);
  end;
  FShelf.Store(mCurrent);
  RecheckProject(AProject);
end;

function TAtlasIdeNotes.ChangeBook(const AProject: string; const AChange: TAtlasNoteBookChange;
  const ASelectId: string): Boolean;
var
  mCurrent: TAtlasNoteBook;
begin
  Result := False;
  if not FShelf.IsOpen or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FShelf.Book(AProject);
  Result := AChange(mCurrent);
  if Result then
  begin
    FShelf.Store(mCurrent);
    Invalidate;
    RefreshList(ASelectId);
  end;
end;

procedure TAtlasIdeNotes.RemoveNote(const AProject, AId: string);
begin
  ChangeBook(AProject,
    function(var ABook: TAtlasNoteBook): Boolean
    begin
      Result := ABook.Remove(AId);
    end, '');
end;

function TAtlasIdeNotes.ListMenu(const AId: string): TArray<TAtlasResultsItemCommand>;
begin
  Result := FActions.Menu(AId) + FHandoff.Menu(AId);
end;

function TAtlasIdeNotes.ActionHooks: TAtlasNoteActionHooks;
begin
  Result := Default(TAtlasNoteActionHooks);
  Result.Book :=
    function(AProject: string): TAtlasNoteBook
    begin
      Result := FShelf.Book(AProject);
    end;
  Result.Change := ChangeBook;
  Result.ListProject :=
    function: string
    begin
      Result := FListProject;
    end;
  Result.Target :=
    function(out AFileName: string; out ALine: Integer): Boolean
    begin
      Result := Target(AFileName, ALine);
    end;
end;

function TAtlasIdeNotes.ListOf(const ABook: TAtlasNoteBook; const ASelectId: string): TAtlasResultsItemList;
begin
  Result := TAtlasNotesList.Build(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.NotesListTitle,
    [ExtractFileName(ABook.Project), ABook.Count, ABook.OrphanCount]), ABook.Groups, ASelectId,
    procedure(const ANoteId: string)
    begin
      EditNote(ANoteId);
    end,
    procedure(const ANoteId: string)
    begin
      DeleteNote(ANoteId);
    end);
  Result.Menu := ListMenu;
end;

procedure TAtlasIdeNotes.RefreshList(const ASelectId: string);
begin
  // Nur, wenn das Fenster gerade die Notizen zeigt; sonst bleibt seine Liste.
  if (FResults = nil) or (FListProject = '') then
  begin
    Exit;
  end;
  FResults.RefreshItems(ListOf(FShelf.Book(FListProject), ASelectId));
end;

procedure TAtlasIdeNotes.Invalidate;
begin
  TAtlasCalls.Call(FBase.InvalidateGutter);
end;

procedure TAtlasIdeNotes.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AResults: IAtlasResultsItems);
begin
  FBase := ABase;
  FIde := AIde;
  FResults := AResults;
  FShelf.Open(ABase);
  FReminders.Start(ABase, ReminderHooks);
  FActions.Start(ABase, AIde, ActionHooks);
  FHandoff.Start(ABase, AIde, ActionHooks);
end;

procedure TAtlasIdeNotes.Release;
begin
  // Die Liste im Ergebnisfenster darf das Modul danach nicht mehr erreichen (Regel 3).
  if FResults <> nil then
  begin
    FResults.ReleaseItems(TAtlasNotesList.cOwner);
  end;
  FReminders.Release;
  FActions.Release;
  FHandoff.Release;
  FBase := Default(TAtlasMarksBase);
  FIde := nil;
  FResults := nil;
  FShelf.Close;
  FListProject := '';
end;

function TAtlasIdeNotes.Track(const AFileName, AText: string): Boolean;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
  mReminded: Boolean;
begin
  Result := False;
  if not FShelf.IsOpen or (AFileName = '') then
  begin
    Exit;
  end;
  mProject := FShelf.ResolveProject(AFileName);
  if mProject = '' then
  begin
    Exit;
  end;
  mCurrent := FShelf.Book(mProject);
  // Erinnerungen beim ersten Öffnen einer Datei des Projekts, danach höchstens stündlich (#2553).
  mReminded := FReminders.Check(mCurrent, False, NowUtc);
  if Length(mCurrent.ForFile(AFileName)) > 0 then
  begin
    Result := mCurrent.Relocate(AFileName, TAtlasLineAnchors.Lines(AText));
  end;
  if Result or mReminded then
  begin
    FShelf.Store(mCurrent);
  end
  else
  begin
    FShelf.Put(mCurrent);
  end;
end;

function TAtlasIdeNotes.HasNotes(const AFileName: string): Boolean;
var
  mCurrent: TAtlasNoteBook;
begin
  Result := FShelf.LoadedBook(AFileName, mCurrent) and (Length(mCurrent.ForFile(AFileName)) > 0);
end;

function TAtlasIdeNotes.NotesAt(const AFileName: string; ALine: Integer): TArray<TAtlasNoteView>;
var
  mCurrent: TAtlasNoteBook;
  mNote: TAtlasNote;
begin
  Result := nil;
  if FShelf.LoadedBook(AFileName, mCurrent) then
  begin
    for mNote in mCurrent.AtLine(AFileName, ALine) do
    begin
      Result := Result + [mNote.View];
    end;
  end;
end;

function TAtlasIdeNotes.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mNotes: TArray<TAtlasNoteView>;
begin
  mNotes := NotesAt(AFileName, ALine);
  // „Zeile geändert“ behält den Text der alten Zeile; er passt nie zur jetzigen.
  Result := (Length(mNotes) > 0) and (not AHasText or mNotes[0].LineChanged or
    (TAtlasLineAnchors.Normalize(ALineText) = mNotes[0].AnchorText));
end;

procedure TAtlasIdeNotes.AddOrEdit;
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
  mProject := FShelf.ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoProject));
    Exit;
  end;
  mLines := FShelf.CurrentLines(mFileName);
  mCurrent := FShelf.Book(mProject);
  // Erst neu verankern, damit die Notiz an dieser Zeile gefunden wird.
  mCurrent.Relocate(mFileName, mLines);
  FShelf.Put(mCurrent);
  mIndex := mCurrent.IndexAt(mFileName, mLine);
  mNote := Default(TAtlasNote);
  mState := '';
  if mIndex >= 0 then
  begin
    mNote := mCurrent.Notes[mIndex];
    mState := FReminders.StateText(mProject, mNote, NowUtc);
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
    mCurrent := FShelf.Book(mProject);
    ApplyRemind(mCurrent, mCurrent.Add(mFileName, mLines, mLine, mText, NowUtc), mRemind);
    FShelf.Store(mCurrent);
    RecheckProject(mProject);
  end;
end;

function TAtlasIdeNotes.ListProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  mFileName := '';
  if FIde <> nil then
  begin
    FIde.ActiveFile(mFileName, mLine);
  end;
  // Ohne Datei im Editor das aktive Projekt.
  Result := FShelf.ResolveProject(mFileName);
end;

procedure TAtlasIdeNotes.DeleteAtLine;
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
  mProject := FShelf.ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesNoProject));
    Exit;
  end;
  mCurrent := FShelf.Book(mProject);
  mCurrent.Relocate(mFileName, FShelf.CurrentLines(mFileName));
  FShelf.Put(mCurrent);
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

procedure TAtlasIdeNotes.ShowList;
var
  mProject: string;
  mCurrent: TAtlasNoteBook;
  mChanged: Boolean;
begin
  if not FShelf.IsOpen then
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
  mCurrent := FShelf.Book(mProject);
  // Beides ausführen: verankern und (sofort) die Erinnerungen prüfen.
  mChanged := FShelf.Relocate(mCurrent, mProject);
  mChanged := FReminders.Check(mCurrent, True, NowUtc) or mChanged;
  if mChanged then
  begin
    FShelf.Store(mCurrent);
  end
  else
  begin
    FShelf.Put(mCurrent);
  end;
  FListProject := mProject;
  if FResults <> nil then
  begin
    FResults.ShowItems(ListOf(mCurrent, ''));
  end;
  // Das Kontextmenü fragt die Ziele beim Öffnen ab; die Liste muss danach nicht neu gefüllt werden.
  FActions.FindMoves(mProject, nil);
end;

procedure TAtlasIdeNotes.EditNote(const AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
  mProject, mText, mState: string;
  mNote: TAtlasNote;
  mChoice: TAtlasNoteChoice;
  mRemind: TAtlasNoteRemind;
begin
  if not FShelf.IsOpen or (FListProject = '') then
  begin
    Exit;
  end;
  mProject := FListProject;
  mCurrent := FShelf.Book(mProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mNote := mCurrent.Notes[mIndex];
  mText := mNote.Text;
  mRemind := mNote.Remind;
  mState := FReminders.StateText(mProject, mNote, NowUtc);
  mChoice := Ask(mNote.FileName, mNote.Line, mText, mRemind, mState, True);
  if TakeChoice(mProject, mNote.Id, mChoice, mText, mRemind) then
  begin
    RefreshList(mNote.Id);
  end;
end;

procedure TAtlasIdeNotes.DeleteNote(const AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
  mProject: string;
  mNote: TAtlasNote;
begin
  if not FShelf.IsOpen or (FListProject = '') then
  begin
    Exit;
  end;
  mProject := FListProject;
  mCurrent := FShelf.Book(mProject);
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
