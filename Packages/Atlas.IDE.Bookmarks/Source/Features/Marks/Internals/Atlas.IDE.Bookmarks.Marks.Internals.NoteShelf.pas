/// <summary>Notizbücher der Notizen (#545): je Projekt eines im Speicher und auf der Platte.</summary>
/// <remarks>
/// Hält je Projekt ein TAtlasNoteBook, liest und schreibt es über TAtlasNotes und merkt sich zu jeder Datei ihr
/// Projekt. Die Befehle und die Liste stehen in Atlas.IDE.Bookmarks.Marks.Internals.NoteService. Zwischen Close und
/// dem nächsten Open bleibt der Speicher leer: Book liest dann von der Platte, Store schreibt nur dorthin (Dialog noch
/// offen, während sich das Modul abmeldet). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteShelf;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

type
  /// <summary>Notizbücher je Projekt.</summary>
  TAtlasNoteShelf = class
  private
    /// <summary>Notizbücher nach Projekt; nil, solange die Notizen nicht laufen.</summary>
    FBooks: TDictionary<string, TAtlasNoteBook>;
    /// <summary>Datei (klein) → Projekt; gefüllt von Track und den Befehlen.</summary>
    FProjectOf: TDictionary<string, string>;
    /// <summary>Ordner der Notizbücher.</summary>
    FFolder: string;
    /// <summary>Dienste von Base: Projekt und Text einer Datei, Meldungen, Sprung.</summary>
    FBase: TAtlasMarksBase;
  public
    /// <summary>Gibt den Speicher frei.</summary>
    destructor Destroy; override;
    /// <summary>Beginnt mit den Diensten ABase; vorhandene Notizbücher bleiben.</summary>
    procedure Open(const ABase: TAtlasMarksBase);
    /// <summary>Leert den Speicher und lässt die Dienste los.</summary>
    procedure Close;
    /// <summary>Zwischen Open und Close?</summary>
    function IsOpen: Boolean;
    /// <summary>Projekt zur Datei AFileName (sonst oder ohne Datei das aktive Projekt) und merkt es sich für die
    /// Datei.</summary>
    function ResolveProject(const AFileName: string): string;
    /// <summary>Notizbuch von AProject aus dem Speicher, sonst von der Platte geladen und gemerkt.</summary>
    function Book(const AProject: string): TAtlasNoteBook;
    /// <summary>Notizbuch im Speicher zur Datei AFileName (ohne IDE-Aufrufe; erst nach Track bekannt).</summary>
    function LoadedBook(const AFileName: string; out ABook: TAtlasNoteBook): Boolean;
    /// <summary>Legt das Notizbuch ABook in den Speicher.</summary>
    procedure Put(const ABook: TAtlasNoteBook);
    /// <summary>Speichert ABook im Speicher und auf der Platte; meldet einen Fehler beim Schreiben, dann
    /// False.</summary>
    function Store(const ABook: TAtlasNoteBook): Boolean;
    /// <summary>Zeilen des aktuellen Texts von AFileName; nil ohne Dienst.</summary>
    function CurrentLines(const AFileName: string): TArray<string>;
    /// <summary>Notizen aller Dateien des Notizbuchs an den aktuellen Text anpassen; True, wenn sich etwas geändert
    /// hat.</summary>
    function Relocate(var ABook: TAtlasNoteBook; const AProject: string): Boolean;
    /// <summary>Springt zur Notiz AId in AProject.</summary>
    procedure GoToNote(const AProject, AId: string);
    /// <summary>Ordner der Notizbücher; Vorgabe TAtlasNotes.DefaultFolder.</summary>
    property Folder: string read FFolder write FFolder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  Atlas.Plugin.Calls.Optional;

{ TAtlasNoteShelf }

destructor TAtlasNoteShelf.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAtlasNoteShelf.Open(const ABase: TAtlasMarksBase);
begin
  FBase := ABase;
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
end;

procedure TAtlasNoteShelf.Close;
begin
  FBase := Default(TAtlasMarksBase);
  FreeAndNil(FBooks);
  FreeAndNil(FProjectOf);
end;

function TAtlasNoteShelf.IsOpen: Boolean;
begin
  Result := FBooks <> nil;
end;

function TAtlasNoteShelf.LoadedBook(const AFileName: string; out ABook: TAtlasNoteBook): Boolean;
var
  mProject: string;
begin
  Result := IsOpen and FProjectOf.TryGetValue(TPathKeys.KeyOf(AFileName), mProject) and
    FBooks.TryGetValue(TPathKeys.KeyOf(mProject), ABook);
end;

function TAtlasNoteShelf.ResolveProject(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FBase.ProjectOf) then
  begin
    Result := FBase.ProjectOf(AFileName);
  end;
  if (Result <> '') and (AFileName <> '') and (FProjectOf <> nil) then
  begin
    FProjectOf.AddOrSetValue(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

function TAtlasNoteShelf.Book(const AProject: string): TAtlasNoteBook;
begin
  if (FBooks <> nil) and FBooks.TryGetValue(TPathKeys.KeyOf(AProject), Result) then
  begin
    Exit;
  end;
  // Ohne Datei oder bei ungültigem Inhalt: leeres Buch zu diesem Projekt.
  TAtlasNotes.Load(FFolder, AProject, Result);
  if FBooks <> nil then
  begin
    FBooks.AddOrSetValue(TPathKeys.KeyOf(AProject), Result);
  end;
end;

procedure TAtlasNoteShelf.Put(const ABook: TAtlasNoteBook);
begin
  if FBooks <> nil then
  begin
    FBooks.AddOrSetValue(TPathKeys.KeyOf(ABook.Project), ABook);
  end;
end;

function TAtlasNoteShelf.Store(const ABook: TAtlasNoteBook): Boolean;
begin
  Put(ABook);
  Result := (FFolder <> '') and TAtlasNotes.Save(FFolder, ABook);
  if not Result then
  begin
    TAtlasCalls.Send(FBase.Message, TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesSaveFailed));
  end;
end;

function TAtlasNoteShelf.CurrentLines(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FBase.CurrentText) then
  begin
    Result := TAtlasLineAnchors.Lines(FBase.CurrentText(AFileName));
  end;
end;

function TAtlasNoteShelf.Relocate(var ABook: TAtlasNoteBook; const AProject: string): Boolean;
var
  mFileName, mText: string;
begin
  Result := False;
  for mFileName in ABook.Files do
  begin
    mText := '';
    if Assigned(FBase.CurrentText) then
    begin
      mText := FBase.CurrentText(mFileName);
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
    if FProjectOf <> nil then
    begin
      FProjectOf.AddOrSetValue(TPathKeys.KeyOf(mFileName), AProject);
    end;
  end;
end;

procedure TAtlasNoteShelf.GoToNote(const AProject, AId: string);
var
  mCurrent: TAtlasNoteBook;
  mIndex: Integer;
begin
  if FBooks = nil then
  begin
    Exit;
  end;
  mCurrent := Book(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if (mIndex >= 0) and Assigned(FBase.Open) then
  begin
    FBase.Open(mCurrent.Notes[mIndex].FileName, mCurrent.Notes[mIndex].Line);
  end;
end;

end.
