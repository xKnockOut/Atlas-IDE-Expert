/// <summary>Benannte Lesezeichen, Ablauf ohne VCL und OTA: Listen je Projekt, Ablage neben der .dproj und die
/// Befehle.</summary>
/// <remarks>
/// Benannte Lesezeichen (#622), Ablauf ohne VCL und Open Tools API: hält je Projekt die Liste
/// (TAtlasIdeBookmarkLists) im Speicher, liest und schreibt sie neben der .dproj
/// (TAtlasBookmarks: lokal .atlas-bookmarks.json, mit bookmarks.shared
/// atlas-bookmarks.json für das Team) und führt die Befehle aus:
/// - „Lesezeichen setzen…“ (Strg+Alt+K, Menü Atlas, Kontextmenü, Palette):
///   kleiner Dialog mit Namensvorschlag (Methode und Zeilenbeginn) für die
///   Zeile, die zuletzt per Rechtsklick in der Rinne gewählt wurde
///   (TAtlasMarksBase.TakeLine), sonst für die Cursorzeile.
/// - „Gehe zu Lesezeichen…“: alle Lesezeichen des Projekts in einem Fenster
///   wie die Befehlspalette mit unscharfer Suche über Name sowie Datei und
///   Methode (IAtlasMarksIde.ShowPalette), in der Reihenfolge der Liste.
/// - „Lesezeichen-Fenster“: andockbares Seitenfenster (IAtlasMarksIde.ShowWindow)
///   mit Filter, Sprung, Umbenennen (F2), Löschen (Entf) und Umsortieren.
/// Vor dem Zeigen und vor jedem Sprung werden die Lesezeichen gegen den
/// aktuellen Text wiedergefunden (offener Puffer, sonst Platte; fehlende
/// Datei = „nicht gefunden“); Track tut das für die Datei im oberen Editor
/// nach jeder Tipp-Pause, damit die Lesezeichen Änderungen folgen. Das Projekt
/// einer Datei ist das Projekt der Projektgruppe, das sie enthält, sonst das
/// aktive Projekt. Mit bookmarks.named aus ruht alles; die nummerierten
/// Lesezeichen der IDE bleiben unberührt. Meldungen nur als Zeile in der
/// Meldungsansicht.
/// Schnelle Lesezeichen (#1104, bookmarks.quick) liegen in derselben Liste
/// (Art quick bzw. mit Nummer, TAtlasQuickBookmarks): Strg+Umschalt+K
/// (QuickToggle), Strg+Umschalt+1…9 (QuickSetNumber), Strg+1…9 (QuickJump,
/// projektweit oder nur in der Datei; Hinweise im Statusfeld), nächstes und
/// voriges Lesezeichen (Step), die Befehle der Spalte links der Zeilennummern
/// (Column…) und die Übernahme der IDE-Lesezeichen 1–9 beim ersten Öffnen
/// einer Datei (ImportIde). Die Schicht der benannten Lesezeichen in der Rinne
/// zeigt nur benannte ohne Nummer, solange die Spalte sichtbar ist (NamedAt).
/// Fenster und Wiederfinden laufen, solange eine der beiden Arten an ist. Die
/// Befehle der schnellen Lesezeichen stehen in Atlas.IDE.Bookmarks.Marks.Internals.QuickService;
/// sie nutzen die öffentlichen Bausteine dieses Dienstes (Liste, Commit, Status).
/// Dienste von Base (TAtlasMarksBase) und der IDE (IAtlasMarksIde) setzt Start,
/// Release nimmt sie zurück. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.Lists,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  /// <summary>Lesezeichen samt den Bausteinen für die schnellen Lesezeichen, die Gruppen und den Zugang der
  /// Oberfläche.</summary>
  IAtlasBookmarkService = interface(IAtlasBookmarks)
    ['{BBE34F00-D94E-48B7-9219-DD87FF291EF0}']
    /// <summary>Gestartet (Start ohne Release)?</summary>
    function Running: Boolean;
    /// <summary>Benennt das Lesezeichen AId in AProject in AName um, speichert und füllt das Fenster neu.</summary>
    procedure RenameBookmark(const AProject, AId, AName: string);
    /// <summary>Löscht das Lesezeichen AId in AProject, speichert und füllt das Fenster neu.</summary>
    procedure DeleteBookmark(const AProject, AId: string);
    /// <summary>Stellt das Lesezeichen AId vor ABeforeId ('' = ans Ende), speichert und füllt das Fenster
    /// neu.</summary>
    procedure MoveBookmark(const AProject, AId, ABeforeId: string);
    /// <summary>Nummer aus dem Fenster (Strg+Umschalt+Zahl in der Liste).</summary>
    procedure AssignNumber(const AProject, AId: string; ANumber: Integer);
    /// <summary>Projekt, dessen Lesezeichen das Seitenfenster zeigt.</summary>
    function WindowProject: string;
    /// <summary>Hinweis im Statusfeld nach einigen Sekunden entfernen; vom Zeitgeber der Spalte.</summary>
    procedure ExpireStatus;
    /// <summary>Spalte der schnellen Lesezeichen gezeichnet bzw. entfernt (#1281): Erst dann zeigt die Rinne
    /// nummerierte benannte Lesezeichen nicht mehr selbst, und erst dann übernimmt ImportIde.</summary>
    procedure ColumnPainted(APainted: Boolean);
    /// <summary>Listen je Projekt.</summary>
    function Lists: IAtlasBookmarkLists;
    /// <summary>Dienste der IDE (nil ohne Start).</summary>
    function Ide: IAtlasMarksIde;
    /// <summary>Datei der aktiven Editoransicht und Zeile der Schreibmarke (0-basiert); False ohne Datei.</summary>
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Zur Zeile ALine (0-basiert) von AFileName springen.</summary>
    procedure OpenAt(const AFileName: string; ALine: Integer);
    /// <summary>Zeile in der Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Hinweis im Statusfeld; ohne Statusfeld in die Meldungsansicht.</summary>
    procedure Status(const AText: string);
    /// <summary>Schnelle Lesezeichen an (bookmarks.quick); AReport: sonst Meldung.</summary>
    function QuickOn(AReport: Boolean): Boolean;
    /// <summary>Spalte der schnellen Lesezeichen sichtbar: eingeschaltet (bookmarks.quick und
    /// bookmarks.quick.gutter) und von der IDE gezeichnet (#1281).</summary>
    function ColumnShown: Boolean;
    /// <summary>Projekt, Text und wiedergefundene Liste zu AFileName; False mit Meldung ohne Projekt.</summary>
    function PrepareFile(const AFileName: string; out AProject, AText: string; out AList: TAtlasBookmarkList): Boolean;
    /// <summary>Geänderte Liste speichern, Rinne und Fenster nachziehen; sonst nur merken.</summary>
    procedure Commit(const AList: TAtlasBookmarkList; AChanged: Boolean; const ASelectId: string);
    /// <summary>Füllt das Seitenfenster mit den Lesezeichen des aktuellen Projekts; ASelectId wählt eins aus.</summary>
    procedure RefreshWindow(const ASelectId: string);
    /// <summary>Rinne neu zeichnen.</summary>
    procedure Invalidate;
    /// <summary>Projekt der Datei im oberen Editor, sonst das aktive Projekt.</summary>
    function CurrentProject: string;
  end;

  /// <summary>Benannte Lesezeichen (#622): Listen je Projekt, Wiederfinden, Befehle und Seitenfenster.</summary>
  TAtlasIdeBookmarks = class(TInterfacedObject, IAtlasBookmarks, IAtlasBookmarkService)
  private type
    TState = record
      /// <summary>Dienste von Base: Meldungen, Statusfeld (#1104), Text, Rinne, Sprung.</summary>
      Base: TAtlasMarksBase;
      Ide: IAtlasMarksIde;
      StatusAt: UInt64;
      /// <summary>Projekt, dessen Lesezeichen das Seitenfenster zeigt.</summary>
      WindowProject: string;
      /// <summary>Die Spalte der schnellen Lesezeichen hat die IDE wirklich gezeichnet (#1281); meldet
      /// TAtlasIdeQuickColumn.</summary>
      ColumnPainted: Boolean;
    end;
  private
    /// <summary>Dienste und Anzeige; leer ohne Start.</summary>
    FState: TState;
    /// <summary>Listen je Projekt, offen zwischen Start und Release.</summary>
    FLists: IAtlasBookmarkLists;
    /// <summary>Laufen benannte oder schnelle Lesezeichen? AReport: sonst Meldung.</summary>
    function Available(AReport: Boolean): Boolean;
    /// <summary>Datei und Zeile (0-basiert) für die Befehle; False mit Meldung.</summary>
    function Target(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Palette über die Lesezeichen von AProject; Auswahl springt hin.</summary>
    procedure ShowPalette(const AProject: string; const AList: TAtlasBookmarkList);
  public
    /// <summary>Legt die Listen an; sie sind erst nach Start offen.</summary>
    constructor Create;
    /// <summary>Gibt Listen und Dienste frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    function Track(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function HasBookmarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function BookmarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean): Boolean;
    /// <inheritdoc/>
    procedure AddBookmark;
    /// <inheritdoc/>
    procedure GoToBookmark;
    /// <inheritdoc/>
    procedure ShowWindow;
    /// <inheritdoc/>
    procedure OpenBookmark(const AProject, AId: string);
    /// <inheritdoc/>
    procedure RenameBookmark(const AProject, AId, AName: string);
    /// <inheritdoc/>
    procedure DeleteBookmark(const AProject, AId: string);
    /// <inheritdoc/>
    procedure MoveBookmark(const AProject, AId, ABeforeId: string);
    /// <inheritdoc/>
    procedure AssignNumber(const AProject, AId: string; ANumber: Integer);
    /// <inheritdoc/>
    function WindowProject: string;
    /// <inheritdoc/>
    procedure ExpireStatus;
    /// <inheritdoc/>
    procedure ColumnPainted(APainted: Boolean);
    /// <inheritdoc/>
    function Lists: IAtlasBookmarkLists;
    /// <inheritdoc/>
    function Ide: IAtlasMarksIde;
    /// <inheritdoc/>
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure OpenAt(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure Say(const AText: string);
    /// <inheritdoc/>
    procedure Status(const AText: string);
    /// <inheritdoc/>
    function QuickOn(AReport: Boolean): Boolean;
    /// <inheritdoc/>
    function ColumnShown: Boolean;
    /// <inheritdoc/>
    function PrepareFile(const AFileName: string; out AProject, AText: string; out AList: TAtlasBookmarkList): Boolean;
    /// <inheritdoc/>
    procedure Commit(const AList: TAtlasBookmarkList; AChanged: Boolean; const ASelectId: string);
    /// <inheritdoc/>
    procedure RefreshWindow(const ASelectId: string);
    /// <inheritdoc/>
    procedure Invalidate;
    /// <inheritdoc/>
    function CurrentProject: string;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  System.Classes,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Anchors.Line,
  Atlas.IDE.Bookmarks.Marks.Internals.Quick,
  Atlas.IDE.Bookmarks.Marks.Internals.Groups,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.IDE.Bookmarks.Marks.Internals.Plan,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Calls.Optional;

const
  /// <summary>So lange steht ein Hinweis der schnellen Lesezeichen im Statusfeld.</summary>
  cStatusMs = 4000;

{ TAtlasIdeBookmarks }

function Key(const APath: string): string;
begin
  Result := TAtlasBookmarksPlan.Key(APath);
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function TAtlasIdeBookmarks.Available(AReport: Boolean): Boolean;
begin
  Result := FLists.IsOpen and
    TAtlasBookmarksPlan.Available(TAtlasSettings.Current.BookmarksNamed, TAtlasSettings.Current.QuickBookmarks);
  if not Result and AReport and FLists.IsOpen then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled));
  end;
end;

function TAtlasIdeBookmarks.Target(out AFileName: string; out ALine: Integer): Boolean;
var
  mCursor: Integer;
begin
  AFileName := '';
  ALine := -1;
  Result := False;
  if not FLists.IsOpen then
  begin
    Exit;
  end;
  if not TAtlasSettings.Current.BookmarksNamed then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled));
    Exit;
  end;
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if not ActiveFile(AFileName, mCursor) then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoEditor));
    Exit;
  end;
  // Rechtsklick in die Rinne gilt vor dem Cursor, solange er frisch ist und zur Datei passt.
  if not Assigned(FState.Base.TakeLine) or
    not FState.Base.TakeLine(AFileName, ALine) then
  begin
    ALine := mCursor;
  end;
  Result := ALine >= 0;
end;

constructor TAtlasIdeBookmarks.Create;
begin
  inherited Create;
  FLists := TAtlasIdeBookmarkLists.Create;
end;

destructor TAtlasIdeBookmarks.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeBookmarks.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
begin
  // Mehrfach aufgerufen (nach jeder Einstellungsänderung): vorhandene Listen bleiben, ApplySettings wechselt
  // bei Bedarf die Ablage.
  FState.Base := ABase;
  FState.Ide := AIde;
  FLists.Open(ABase);
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879); ein neuer
  // Inhalt meldet sich über IAtlasMarksAccess.WindowReady und wird dann gefüllt.
  if FState.Ide <> nil then
  begin
    FState.Ide.PrepareWindow;
  end;
end;

procedure TAtlasIdeBookmarks.Release;
begin
  if FState.Ide <> nil then
  begin
    FState.Ide.ReleaseWindow;
  end;
  if Assigned(FState.Base.Status) and (FState.StatusAt <> 0) then
  begin
    FState.Base.Status('');
  end;
  // Danach erreicht nichts mehr Base oder die IDE (Regel 3).
  FState.Base := Default(TAtlasMarksBase);
  FState.Ide := nil;
  FState.StatusAt := 0;
  FLists.Close;
  FState.WindowProject := '';
  FState.ColumnPainted := False;
end;

function TAtlasIdeBookmarks.Running: Boolean;
begin
  Result := FLists.IsOpen;
end;

procedure TAtlasIdeBookmarks.ApplySettings;
begin
  if not FLists.IsOpen then
  begin
    Exit;
  end;
  if not Available(False) then
  begin
    // Beide Arten aus: Fenster zu, die Rinne zeichnet nichts mehr (Wanted der Schicht).
    if FState.Ide <> nil then
    begin
      FState.Ide.HideWindow;
    end;
    Invalidate;
    Exit;
  end;
  // Spalte ein- oder ausgeschaltet: Die Schicht der benannten Lesezeichen zeigt nummerierte wieder bzw. nicht.
  Invalidate;
  if not QuickOn(False) and (FState.StatusAt <> 0) then
  begin
    FState.StatusAt := 0;
    if Assigned(FState.Base.Status) then
    begin
      FState.Base.Status('');
    end;
  end;
  if FLists.SwitchStorage then
  begin
    Invalidate;
    RefreshWindow('');
  end;
end;

procedure TAtlasIdeBookmarks.ThemeChanged;
begin
  if FState.Ide <> nil then
  begin
    FState.Ide.ThemeWindow;
  end;
end;

function TAtlasIdeBookmarks.Track(const AFileName, AText: string): Boolean;
var
  mProject: string;
  mCurrent: TAtlasBookmarkList;
begin
  Result := False;
  if not Available(False) or (AFileName = '') then
  begin
    Exit;
  end;
  mProject := FLists.ResolveProject(AFileName);
  if mProject = '' then
  begin
    Exit;
  end;
  // Das Seitenfenster folgt dem Projekt der Datei vorn.
  if (FState.Ide <> nil) and FState.Ide.WindowVisible and (Key(mProject) <> Key(FState.WindowProject)) then
  begin
    FState.WindowProject := mProject;
    RefreshWindow('');
  end;
  mCurrent := FLists.List(mProject);
  if Length(mCurrent.ForFile(AFileName)) = 0 then
  begin
    Exit;
  end;
  Result := mCurrent.Relocate(AFileName, AText);
  // Gruppen (#2557): Stellen, an denen der Suchtext nicht mehr steht, abhaken (bookmarks.groups.autoDone).
  if TAtlasMarksSettings.Current.BookmarkGroupsAutoDone then
  begin
    Result := TAtlasBookmarkGroups.AutoDone(mCurrent, AFileName, AText) or Result;
  end;
  if not Result then
  begin
    Exit;
  end;
  FLists.Store(mCurrent);
  RefreshWindow('');
end;

function TAtlasIdeBookmarks.HasBookmarks(const AFileName: string): Boolean;
var
  mCurrent: TAtlasBookmarkList;
begin
  Result := FLists.LoadedList(AFileName, mCurrent) and (Length(mCurrent.ForFile(AFileName)) > 0);
end;

function TAtlasIdeBookmarks.BookmarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
var
  mCurrent: TAtlasBookmarkList;
  mMark: TAtlasBookmark;
begin
  Result := nil;
  if not FLists.LoadedList(AFileName, mCurrent) then
  begin
    Exit;
  end;
  // Schnelle Lesezeichen gehören in ihre Spalte, nummerierte benannte ebenfalls, solange sie sichtbar ist.
  for mMark in mCurrent.AtLine(AFileName, ALine) do
  begin
    // Abgehakte Stellen einer Gruppe (#2557) füllen die Rinne nicht mehr.
    if mMark.Done then
    begin
      Continue;
    end;
    if TAtlasBookmarksPlan.InNamedGutter(mMark.Kind = TAtlasBookmarkKind.Named, mMark.Number, ColumnShown) then
    begin
      Result := Result + [mMark.View];
    end;
  end;
end;

function TAtlasIdeBookmarks.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  mMarks := BookmarksAt(AFileName, ALine);
  Result := (Length(mMarks) > 0) and
    (not AHasText or (TAtlasLineAnchors.Normalize(ALineText) = mMarks[0].Preview));
end;

procedure TAtlasIdeBookmarks.AddBookmark;
var
  mFileName, mProject, mText, mName, mId: string;
  mLine: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  if not Target(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := FLists.ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mText := FLists.TextOf(mFileName);
  mCurrent := FLists.List(mProject);
  // Erst wiederfinden, damit die übrigen Lesezeichen der Datei zum Text passen.
  mCurrent.Relocate(mFileName, mText);
  mName := TAtlasBookmarks.SuggestName(mFileName, mText, mLine);
  if (FState.Ide = nil) or not FState.Ide.AskName(mFileName, mLine, mName) then
  begin
    // Abbrechen: nur das Wiederfinden behalten.
    FLists.Put(mCurrent);
    Exit;
  end;
  mId := mCurrent.Add(mFileName, mText, mLine, mName, NowUtc);
  FLists.Store(mCurrent);
  Invalidate;
  if (FState.Ide <> nil) and FState.Ide.WindowVisible then
  begin
    FState.WindowProject := mProject;
  end;
  RefreshWindow(mId);
end;

procedure TAtlasIdeBookmarks.ShowWindow;
var
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) or (FState.Ide = nil) then
  begin
    Exit;
  end;
  FState.WindowProject := CurrentProject;
  if FState.WindowProject <> '' then
  begin
    mCurrent := FLists.List(FState.WindowProject);
    if FLists.RelocateAll(mCurrent) then
    begin
      FLists.Store(mCurrent);
    end
    else
    begin
      FLists.Put(mCurrent);
    end;
  end;
  if not FState.Ide.ShowWindow then
  begin
    Exit;
  end;
  RefreshWindow('');
  FState.Ide.FocusWindow;
end;

procedure TAtlasIdeBookmarks.OpenBookmark(const AProject, AId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
  mMark: TAtlasBookmark;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FLists.List(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Unmittelbar vor dem Sprung wiederfinden: Die Datei kann sich außerhalb geändert haben.
  if FLists.RelocateFile(mCurrent, mCurrent.Bookmarks[mIndex].FileName) then
  begin
    FLists.Store(mCurrent);
    RefreshWindow(AId);
  end
  else
  begin
    FLists.Put(mCurrent);
  end;
  mMark := mCurrent.Bookmarks[mIndex];
  if mMark.Lost then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksLostJump, [mMark.DisplayName]));
  end;
  OpenAt(mMark.FileName, mMark.Line);
  Invalidate;
end;

procedure TAtlasIdeBookmarks.RenameBookmark(const AProject, AId, AName: string);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FLists.List(AProject);
  if not mCurrent.Rename(AId, AName) then
  begin
    Exit;
  end;
  FLists.Store(mCurrent);
  RefreshWindow(AId);
end;

procedure TAtlasIdeBookmarks.DeleteBookmark(const AProject, AId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FLists.List(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  if (FState.Ide = nil) or not FState.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksDeleteConfirm,
    [mCurrent.Bookmarks[mIndex].DisplayName])) then
  begin
    Exit;
  end;
  mCurrent.Remove(AId);
  // Letzte Stelle einer Gruppe (#2557) gelöscht: Gruppe mit.
  TAtlasBookmarkGroups.Prune(mCurrent);
  FLists.Store(mCurrent);
  Invalidate;
  RefreshWindow('');
end;

procedure TAtlasIdeBookmarks.MoveBookmark(const AProject, AId, ABeforeId: string);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FLists.List(AProject);
  if not mCurrent.MoveBefore(AId, ABeforeId) then
  begin
    Exit;
  end;
  FLists.Store(mCurrent);
  RefreshWindow(AId);
end;

procedure TAtlasIdeBookmarks.AssignNumber(const AProject, AId: string; ANumber: Integer);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not QuickOn(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := FLists.List(AProject);
  Commit(mCurrent, TAtlasQuickBookmarks.AssignNumber(mCurrent, AId, ANumber) <> TAtlasQuickChange.None, AId);
end;

procedure TAtlasIdeBookmarks.ExpireStatus;
begin
  if not TAtlasBookmarksPlan.StatusExpired(FState.StatusAt, TThread.GetTickCount64, cStatusMs) then
  begin
    Exit;
  end;
  FState.StatusAt := 0;
  if Assigned(FState.Base.Status) then
  begin
    FState.Base.Status('');
  end;
end;

procedure TAtlasIdeBookmarks.ColumnPainted(APainted: Boolean);
begin
  if FState.ColumnPainted = APainted then
  begin
    Exit;
  end;
  FState.ColumnPainted := APainted;
  // Die Schicht der benannten Lesezeichen zeigt nummerierte nun selbst bzw. überlässt sie der Spalte.
  Invalidate;
end;

function TAtlasIdeBookmarks.WindowProject: string;
begin
  Result := FState.WindowProject;
end;

function TAtlasIdeBookmarks.Lists: IAtlasBookmarkLists;
begin
  Result := FLists;
end;

function TAtlasIdeBookmarks.Ide: IAtlasMarksIde;
begin
  Result := FState.Ide;
end;

function TAtlasIdeBookmarks.ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := '';
  ALine := -1;
  Result := (FState.Ide <> nil) and FState.Ide.ActiveFile(AFileName, ALine) and (AFileName <> '');
end;

procedure TAtlasIdeBookmarks.OpenAt(const AFileName: string; ALine: Integer);
begin
  if Assigned(FState.Base.Open) then
  begin
    FState.Base.Open(AFileName, ALine);
  end;
end;

procedure TAtlasIdeBookmarks.Say(const AText: string);
begin
  TAtlasCalls.Send(FState.Base.Message, AText);
end;

procedure TAtlasIdeBookmarks.Status(const AText: string);
begin
  // Ohne Statusfeld (Statusleiste aus) in die Meldungsansicht.
  if not Assigned(FState.Base.Status) then
  begin
    Say(AText);
    Exit;
  end;
  FState.Base.Status(AText);
  FState.StatusAt := TThread.GetTickCount64;
end;

function TAtlasIdeBookmarks.QuickOn(AReport: Boolean): Boolean;
begin
  Result := FLists.IsOpen and TAtlasSettings.Current.QuickBookmarks;
  if not Result and AReport and FLists.IsOpen then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkDisabled));
  end;
end;

function TAtlasIdeBookmarks.ColumnShown: Boolean;
begin
  // Nicht allein die Einstellung: Fehlt die Spalte, blieben Marker sonst ganz unsichtbar (#1281).
  Result := TAtlasBookmarksPlan.ColumnShown(FState.ColumnPainted, TAtlasSettings.Current.QuickBookmarks,
    TAtlasSettings.Current.QuickBookmarksGutter);
end;

function TAtlasIdeBookmarks.PrepareFile(const AFileName: string; out AProject, AText: string;
  out AList: TAtlasBookmarkList): Boolean;
begin
  AText := '';
  AList := TAtlasBookmarkList.Create('');
  AProject := FLists.ResolveProject(AFileName);
  if AProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit(False);
  end;
  AText := FLists.TextOf(AFileName);
  AList := FLists.List(AProject);
  // Erst wiederfinden, damit die Marker der Datei zum Text passen.
  AList.Relocate(AFileName, AText);
  Result := True;
end;

/// <summary>Je Lesezeichen ein Eintrag der Palette: Name als Beschriftung, Ort (Datei, Zeile, Methode) als Pfad;
/// die Suche findet beides.</summary>
function BookmarkPicks(const AList: TAtlasBookmarkList): TArray<TAtlasBookmarkPick>;
var
  mPick: TAtlasBookmarkPick;
  mMark: TAtlasBookmark;
begin
  Result := nil;
  for mMark in AList.Bookmarks do
  begin
    mPick := Default(TAtlasBookmarkPick);
    mPick.Id := mMark.Id;
    mPick.Caption := TAtlasBookmarksPlan.PaletteCaption(mMark.Number, mMark.DisplayName);
    mPick.Path := TAtlasBookmarks.Location(mMark);
    mPick.Lost := mMark.Lost;
    mPick.Description := mMark.Preview;
    if mMark.Lost and (TAtlasMarkPaths.LostReason(mMark.FileName) <> '') then
    begin
      // Unbekannte Variable im Pfad (#3337): der Grund sagt mehr als die Zeile.
      mPick.Description := TAtlasMarkPaths.LostReason(mMark.FileName);
    end;
    Result := Result + [mPick];
  end;
end;

procedure TAtlasIdeBookmarks.ShowPalette(const AProject: string; const AList: TAtlasBookmarkList);
var
  mProject: string;
begin
  mProject := AProject;
  Ide.ShowPalette(BookmarkPicks(AList),
    procedure(AId: string)
    var
      mId: string;
    begin
      mId := AId;
      TAtlasGuard.Run(TAtlasFeature.Bookmarks,
        procedure
        begin
          OpenBookmark(mProject, mId);
        end);
    end);
end;

procedure TAtlasIdeBookmarks.GoToBookmark;
var
  mProject: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) then
  begin
    Exit;
  end;
  mProject := CurrentProject;
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mCurrent := FLists.List(mProject);
  if FLists.RelocateAll(mCurrent) then
  begin
    FLists.Store(mCurrent);
  end
  else
  begin
    FLists.Put(mCurrent);
  end;
  if mCurrent.Count = 0 then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNone));
    Exit;
  end;
  if FState.Ide <> nil then
  begin
    ShowPalette(mProject, mCurrent);
  end;
end;

procedure TAtlasIdeBookmarks.Commit(const AList: TAtlasBookmarkList; AChanged: Boolean;
  const ASelectId: string);
begin
  if not AChanged then
  begin
    FLists.Put(AList);
    Exit;
  end;
  FLists.Store(AList);
  Invalidate;
  RefreshWindow(ASelectId);
end;

/// <summary>Fußzeile des Seitenfensters zu AProject: Zahl der Lesezeichen und Ablage.</summary>
function PlaceText(const AProject: string; const ALists: IAtlasBookmarkLists): string;
var
  mCurrent: TAtlasBookmarkList;
begin
  if AProject = '' then
  begin
    Exit(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProjectList));
  end;
  // Fußzeile: „Lesezeichen in Projekt.dproj: 5, davon 1 nicht gefunden · Lokal in …“.
  mCurrent := ALists.List(AProject);
  Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksListTitle,
    [ExtractFileName(AProject), mCurrent.Count, mCurrent.LostCount]) + ' · ';
  if ALists.Shared then
  begin
    Result := Result + TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredShared);
  end
  else
  begin
    Result := Result + TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredLocal);
  end;
end;

procedure TAtlasIdeBookmarks.RefreshWindow(const ASelectId: string);
var
  mCurrent: TAtlasBookmarkList;
  mFileName: string;
  mLine: Integer;
begin
  if (FState.Ide = nil) or not FState.Ide.WindowOpen or not FLists.IsOpen then
  begin
    Exit;
  end;
  // „nur diese Datei“ bezieht sich auf die Datei im oberen Editor.
  ActiveFile(mFileName, mLine);
  if FState.WindowProject = '' then
  begin
    mCurrent := TAtlasBookmarkList.Create('');
  end
  else
  begin
    mCurrent := FLists.List(FState.WindowProject);
  end;
  FState.Ide.FillWindow(mFileName, mCurrent.Views, PlaceText(FState.WindowProject, FLists), ASelectId);
end;

procedure TAtlasIdeBookmarks.Invalidate;
begin
  if Assigned(FState.Base.InvalidateGutter) then
  begin
    FState.Base.InvalidateGutter();
  end;
end;

function TAtlasIdeBookmarks.CurrentProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := '';
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if ActiveFile(mFileName, mLine) then
  begin
    Result := FLists.ResolveProject(mFileName);
  end;
  if (Result = '') and Assigned(FState.Base.ProjectOf) then
  begin
    Result := FState.Base.ProjectOf('');
  end;
end;

end.
