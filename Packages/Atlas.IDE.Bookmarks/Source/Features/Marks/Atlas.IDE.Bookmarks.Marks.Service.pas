/// <summary>Benannte Lesezeichen, Ablauf ohne VCL und OTA: Listen je Projekt, Ablage neben der .dproj und die
/// Befehle.</summary>
/// <remarks>
/// Benannte Lesezeichen (#622), Ablauf ohne VCL und Open Tools API: hält je Projekt die Liste
/// (TAtlasBookmarkList) im Speicher, liest und schreibt sie neben der .dproj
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
/// Befehle der schnellen Lesezeichen stehen in Atlas.IDE.Bookmarks.Marks.QuickService;
/// sie nutzen die öffentlichen Bausteine dieses Dienstes (Liste, Commit, Status).
/// Dienste von Base (TAtlasMarksBase) und der IDE (IAtlasMarksIde) setzt Start,
/// Release nimmt sie zurück. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Service;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Store;

type
  TAtlasIdeBookmarks = class
  private type
    TState = record
      Lists: TDictionary<string, TAtlasBookmarkList>;
      /// <summary>Datei (klein) → Projekt; gefüllt von Track und den Befehlen.</summary>
      ProjectOf: TDictionary<string, string>;
      /// <summary>Dienste von Base: Meldungen, Statusfeld (#1104), Text, Rinne, Sprung.</summary>
      Base: TAtlasMarksBase;
      Ide: IAtlasMarksIde;
      StatusAt: UInt64;
      /// <summary>Dateien (klein), deren IDE-Lesezeichen in dieser Sitzung geprüft wurden.</summary>
      Imported: TDictionary<string, Boolean>;
      /// <summary>Ablage, aus der die Listen im Speicher stammen (bookmarks.shared).</summary>
      Shared: Boolean;
      /// <summary>Projekt, dessen Lesezeichen das Seitenfenster zeigt.</summary>
      WindowProject: string;
      /// <summary>Die Spalte der schnellen Lesezeichen hat die IDE wirklich gezeichnet (#1281); meldet
      /// TAtlasIdeQuickColumn.</summary>
      ColumnPainted: Boolean;
    end;
  private class var
    FState: TState;
  public
    /// <summary>ABase: Dienste von Base (Meldungen, Statusfeld …); AIde: Dialoge, Palette, Seitenfenster.</summary>
    class procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde); static;
    /// <summary>Gibt Seitenfenster, Hinweis im Statusfeld, Listen und Dienste frei.</summary>
    class procedure Release; static;
    /// <summary>Gestartet (Start ohne Release)?</summary>
    class function Running: Boolean; static;
    /// <summary>Einstellungen geändert: Ablage gewechselt (neu lesen), ausgeschaltet (Fenster schließen).</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Seitenfenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Oberer Editor zeigt AFileName mit AText: Projekt merken, dessen Lesezeichen der Datei
    /// wiederfinden (gespeichert, wenn sich etwas ändert). True, wenn sich Lesezeichen geändert haben.</summary>
    class function Track(const AFileName, AText: string): Boolean; static;
    /// <summary>Hat AFileName Lesezeichen (aus dem Speicher, ohne IDE-Aufrufe; erst nach Track bekannt)?</summary>
    class function HasBookmarks(const AFileName: string): Boolean; static;
    /// <summary>Gefundene Lesezeichen an ALine (0-basiert); ohne IDE-Aufrufe, zum Zeichnen.</summary>
    class function BookmarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>; static;
    /// <summary>Zeichnet die Rinne ein Lesezeichen an ALine? Nur, wenn die Zeile im Editor (ALineText, falls
    /// AHasText) noch zum Anker passt; nach dem Tippen folgt das Wiederfinden.</summary>
    class function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; static;
    /// <summary>„Lesezeichen setzen…“.</summary>
    class procedure AddBookmark; static;
    /// <summary>„Gehe zu Lesezeichen…“.</summary>
    class procedure GoToBookmark; static;
    /// <summary>Seitenfenster „Lesezeichen“ zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Zum Lesezeichen AId von AProject springen (nicht gefunden: letzte bekannte Stelle).</summary>
    class procedure OpenBookmark(const AProject, AId: string); static;
    /// <summary>Benennt das Lesezeichen AId in AProject in AName um, speichert und füllt das Fenster neu.</summary>
    class procedure RenameBookmark(const AProject, AId, AName: string); static;
    /// <summary>Löscht das Lesezeichen AId in AProject, speichert und füllt das Fenster neu.</summary>
    class procedure DeleteBookmark(const AProject, AId: string); static;
    /// <summary>Stellt das Lesezeichen AId vor ABeforeId ('' = ans Ende), speichert und füllt das Fenster
    /// neu.</summary>
    class procedure MoveBookmark(const AProject, AId, ABeforeId: string); static;
    /// <summary>Nummer aus dem Fenster (Strg+Umschalt+Zahl in der Liste).</summary>
    class procedure AssignNumber(const AProject, AId: string; ANumber: Integer); static;
    /// <summary>Projekt, dessen Lesezeichen das Seitenfenster zeigt.</summary>
    class function WindowProject: string; static;
    /// <summary>Hinweis im Statusfeld nach einigen Sekunden entfernen; vom Zeitgeber der Spalte.</summary>
    class procedure ExpireStatus; static;
    /// <summary>Spalte der schnellen Lesezeichen gezeichnet bzw. entfernt (#1281): Erst dann zeigt die Rinne
    /// nummerierte benannte Lesezeichen nicht mehr selbst, und erst dann übernimmt ImportIde.</summary>
    class procedure ColumnPainted(APainted: Boolean); static;
    // Bausteine für die schnellen Lesezeichen (Atlas.IDE.Bookmarks.Marks.QuickService).
    /// <summary>Dienste der IDE (nil ohne Start).</summary>
    class function Ide: IAtlasMarksIde; static;
    /// <summary>Datei der aktiven Editoransicht und Zeile der Schreibmarke (0-basiert); False ohne Datei.</summary>
    class function ActiveFile(out AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Zur Zeile ALine (0-basiert) von AFileName springen.</summary>
    class procedure OpenAt(const AFileName: string; ALine: Integer); static;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Hinweis im Statusfeld; ohne Statusfeld in die Meldungsansicht.</summary>
    class procedure Status(const AText: string); static;
    /// <summary>Schnelle Lesezeichen an (bookmarks.quick); AReport: sonst Meldung.</summary>
    class function QuickOn(AReport: Boolean): Boolean; static;
    /// <summary>Spalte der schnellen Lesezeichen sichtbar: eingeschaltet (bookmarks.quick und
    /// bookmarks.quick.gutter) und von der IDE gezeichnet (#1281).</summary>
    class function ColumnShown: Boolean; static;
    /// <summary>Projekt, Text und wiedergefundene Liste zu AFileName; False mit Meldung ohne Projekt.</summary>
    class function PrepareFile(const AFileName: string; out AProject, AText: string;
      out AList: TAtlasBookmarkList): Boolean; static;
    /// <summary>Geänderte Liste speichern, Rinne und Fenster nachziehen; sonst nur merken.</summary>
    class procedure Commit(const AList: TAtlasBookmarkList; AChanged: Boolean; const ASelectId: string); static;
    /// <summary>Liste von AProject aus dem Speicher, sonst von der Platte geladen und gemerkt.</summary>
    class function List(const AProject: string): TAtlasBookmarkList; static;
    /// <summary>Liste im Speicher ersetzen, ohne zu speichern.</summary>
    class procedure Put(const AList: TAtlasBookmarkList); static;
    /// <summary>Liste speichern; False mit Meldung.</summary>
    class function Store(const AList: TAtlasBookmarkList): Boolean; static;
    /// <summary>Lesezeichen einer Datei wiederfinden; True bei Änderung.</summary>
    class function RelocateFile(var AList: TAtlasBookmarkList; const AFileName: string): Boolean; static;
    /// <summary>Füllt das Seitenfenster mit den Lesezeichen des aktuellen Projekts; ASelectId wählt eins aus.</summary>
    class procedure RefreshWindow(const ASelectId: string); static;
    /// <summary>Rinne neu zeichnen.</summary>
    class procedure Invalidate; static;
    /// <summary>Projekt zur Datei AFileName (sonst das aktive Projekt) und merkt es sich für die Datei.</summary>
    class function ResolveProject(const AFileName: string): string; static;
    /// <summary>Projekt der Datei im oberen Editor, sonst das aktive Projekt.</summary>
    class function CurrentProject: string; static;
    /// <summary>Liste im Speicher zur Datei AFileName (ohne IDE-Aufrufe; erst nach Track bekannt).</summary>
    class function LoadedList(const AFileName: string; out AList: TAtlasBookmarkList): Boolean; static;
    /// <summary>IDE-Lesezeichen von AFileName in dieser Sitzung noch nicht übernommen: jetzt als übernommen
    /// merken und True.</summary>
    class function TakeImport(const AFileName: string): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Settings,
  Atlas.IDE.Bookmarks.Marks.Texts,
  System.Classes,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Anchors.Line,
  Atlas.IDE.Bookmarks.Marks.Quick,
  Atlas.IDE.Bookmarks.Marks.Groups,
  Atlas.IDE.Bookmarks.Marks.Paths,
  Atlas.IDE.Bookmarks.Marks.Plan,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>So lange steht ein Hinweis der schnellen Lesezeichen im Statusfeld.</summary>
  cStatusMs = 4000;

/// <summary>Text der Datei: offener Puffer, sonst Platte; '' ohne Datei.</summary>
function CurrentText(const AFileName: string): string;
begin
  Result := '';
  if Assigned(TAtlasIdeBookmarks.FState.Base.CurrentText) then
  begin
    Result := TAtlasIdeBookmarks.FState.Base.CurrentText(AFileName);
  end;
end;

function Key(const APath: string): string;
begin
  Result := TAtlasBookmarksPlan.Key(APath);
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function Enabled(AReport: Boolean): Boolean;
begin
  Result := (TAtlasIdeBookmarks.FState.Lists <> nil) and TAtlasSettings.Current.BookmarksNamed;
  if not Result and AReport and (TAtlasIdeBookmarks.FState.Lists <> nil) then
  begin
    TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled));
  end;
end;

function Available(AReport: Boolean): Boolean;
begin
  Result := (TAtlasIdeBookmarks.FState.Lists <> nil) and
    TAtlasBookmarksPlan.Available(TAtlasSettings.Current.BookmarksNamed, TAtlasSettings.Current.QuickBookmarks);
  if not Result and AReport and (TAtlasIdeBookmarks.FState.Lists <> nil) then
  begin
    TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled));
  end;
end;

procedure CheckStorage;
begin
  // Ablage umgeschaltet: Listen aus der jeweils gültigen Datei neu lesen.
  if (TAtlasIdeBookmarks.FState.Lists <> nil) and
    (TAtlasIdeBookmarks.FState.Shared <> TAtlasMarksSettings.Current.BookmarksShared) then
  begin
    TAtlasIdeBookmarks.FState.Lists.Clear;
    TAtlasIdeBookmarks.FState.Shared := TAtlasMarksSettings.Current.BookmarksShared;
  end;
end;

function RelocateAll(var AList: TAtlasBookmarkList): Boolean;
var
  mFileName: string;
begin
  Result := False;
  for mFileName in AList.Files do
  begin
    Result := TAtlasIdeBookmarks.RelocateFile(AList, mFileName) or Result;
  end;
end;

function Target(out AFileName: string; out ALine: Integer): Boolean;
var
  mCursor: Integer;
begin
  AFileName := '';
  ALine := -1;
  Result := False;
  if not Enabled(True) then
  begin
    Exit;
  end;
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if not TAtlasIdeBookmarks.ActiveFile(AFileName, mCursor) then
  begin
    TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoEditor));
    Exit;
  end;
  // Rechtsklick in die Rinne gilt vor dem Cursor, solange er frisch ist und zur Datei passt.
  if not Assigned(TAtlasIdeBookmarks.FState.Base.TakeLine) or
    not TAtlasIdeBookmarks.FState.Base.TakeLine(AFileName, ALine) then
  begin
    ALine := mCursor;
  end;
  Result := ALine >= 0;
end;

function PlaceText(const AProject: string): string;
var
  mCurrent: TAtlasBookmarkList;
begin
  if AProject = '' then
  begin
    Exit(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProjectList));
  end;
  // Fußzeile: „Lesezeichen in Projekt.dproj: 5, davon 1 nicht gefunden · Lokal in …“.
  mCurrent := TAtlasIdeBookmarks.List(AProject);
  Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksListTitle,
    [ExtractFileName(AProject), mCurrent.Count, mCurrent.LostCount]) + ' · ';
  if TAtlasIdeBookmarks.FState.Shared then
  begin
    Result := Result + TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredShared);
  end
  else
  begin
    Result := Result + TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredLocal);
  end;
end;

{ TAtlasIdeBookmarks }

class procedure TAtlasIdeBookmarks.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
begin
  // Mehrfach aufgerufen (nach jeder Einstellungsänderung): vorhandene Listen bleiben, ApplySettings wechselt
  // bei Bedarf die Ablage.
  FState.Base := ABase;
  FState.Ide := AIde;
  if FState.Imported = nil then
  begin
    FState.Imported := TDictionary<string, Boolean>.Create;
  end;
  if FState.Lists = nil then
  begin
    FState.Lists := TDictionary<string, TAtlasBookmarkList>.Create;
    FState.Shared := TAtlasMarksSettings.Current.BookmarksShared;
  end;
  if FState.ProjectOf = nil then
  begin
    FState.ProjectOf := TDictionary<string, string>.Create;
  end;
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879); ein neuer
  // Inhalt meldet sich über IAtlasMarksAccess.WindowReady und wird dann gefüllt.
  if FState.Ide <> nil then
  begin
    FState.Ide.PrepareWindow;
  end;
end;

class procedure TAtlasIdeBookmarks.Release;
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
  FreeAndNil(FState.Lists);
  FreeAndNil(FState.ProjectOf);
  FreeAndNil(FState.Imported);
  FState.WindowProject := '';
  FState.ColumnPainted := False;
end;

class function TAtlasIdeBookmarks.Running: Boolean;
begin
  Result := FState.Lists <> nil;
end;

class procedure TAtlasIdeBookmarks.ApplySettings;
begin
  if FState.Lists = nil then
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
  if FState.Shared <> TAtlasMarksSettings.Current.BookmarksShared then
  begin
    CheckStorage;
    FState.ProjectOf.Clear;
    Invalidate;
    RefreshWindow('');
  end;
end;

class procedure TAtlasIdeBookmarks.ThemeChanged;
begin
  if FState.Ide <> nil then
  begin
    FState.Ide.ThemeWindow;
  end;
end;

class function TAtlasIdeBookmarks.Track(const AFileName, AText: string): Boolean;
var
  mProject: string;
  mCurrent: TAtlasBookmarkList;
begin
  Result := False;
  if not Available(False) or (AFileName = '') then
  begin
    Exit;
  end;
  mProject := ResolveProject(AFileName);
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
  mCurrent := List(mProject);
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
  Store(mCurrent);
  RefreshWindow('');
end;

class function TAtlasIdeBookmarks.HasBookmarks(const AFileName: string): Boolean;
var
  mCurrent: TAtlasBookmarkList;
begin
  Result := LoadedList(AFileName, mCurrent) and (Length(mCurrent.ForFile(AFileName)) > 0);
end;

class function TAtlasIdeBookmarks.BookmarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
var
  mCurrent: TAtlasBookmarkList;
  mMark: TAtlasBookmark;
begin
  Result := nil;
  if not LoadedList(AFileName, mCurrent) then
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

class function TAtlasIdeBookmarks.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  mMarks := BookmarksAt(AFileName, ALine);
  Result := (Length(mMarks) > 0) and
    (not AHasText or (TAtlasLineAnchors.Normalize(ALineText) = mMarks[0].Preview));
end;

class procedure TAtlasIdeBookmarks.AddBookmark;
var
  mFileName, mProject, mText, mName, mId: string;
  mLine: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  if not Target(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := ResolveProject(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mText := CurrentText(mFileName);
  mCurrent := List(mProject);
  // Erst wiederfinden, damit die übrigen Lesezeichen der Datei zum Text passen.
  mCurrent.Relocate(mFileName, mText);
  mName := TAtlasBookmarks.SuggestName(mFileName, mText, mLine);
  if (FState.Ide = nil) or not FState.Ide.AskName(mFileName, mLine, mName) then
  begin
    // Abbrechen: nur das Wiederfinden behalten.
    Put(mCurrent);
    Exit;
  end;
  mId := mCurrent.Add(mFileName, mText, mLine, mName, NowUtc);
  Store(mCurrent);
  Invalidate;
  if (FState.Ide <> nil) and FState.Ide.WindowVisible then
  begin
    FState.WindowProject := mProject;
  end;
  RefreshWindow(mId);
end;

class procedure TAtlasIdeBookmarks.ShowWindow;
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
    mCurrent := List(FState.WindowProject);
    if RelocateAll(mCurrent) then
    begin
      Store(mCurrent);
    end
    else
    begin
      Put(mCurrent);
    end;
  end;
  if not FState.Ide.ShowWindow then
  begin
    Exit;
  end;
  RefreshWindow('');
  FState.Ide.FocusWindow;
end;

class procedure TAtlasIdeBookmarks.OpenBookmark(const AProject, AId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
  mMark: TAtlasBookmark;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := List(AProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Unmittelbar vor dem Sprung wiederfinden: Die Datei kann sich außerhalb geändert haben.
  if RelocateFile(mCurrent, mCurrent.Bookmarks[mIndex].FileName) then
  begin
    Store(mCurrent);
    RefreshWindow(AId);
  end
  else
  begin
    Put(mCurrent);
  end;
  mMark := mCurrent.Bookmarks[mIndex];
  if mMark.Lost then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksLostJump, [mMark.DisplayName]));
  end;
  OpenAt(mMark.FileName, mMark.Line);
  Invalidate;
end;

class procedure TAtlasIdeBookmarks.RenameBookmark(const AProject, AId, AName: string);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := List(AProject);
  if not mCurrent.Rename(AId, AName) then
  begin
    Exit;
  end;
  Store(mCurrent);
  RefreshWindow(AId);
end;

class procedure TAtlasIdeBookmarks.DeleteBookmark(const AProject, AId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := List(AProject);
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
  Store(mCurrent);
  Invalidate;
  RefreshWindow('');
end;

class procedure TAtlasIdeBookmarks.MoveBookmark(const AProject, AId, ABeforeId: string);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not Available(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := List(AProject);
  if not mCurrent.MoveBefore(AId, ABeforeId) then
  begin
    Exit;
  end;
  Store(mCurrent);
  RefreshWindow(AId);
end;

class procedure TAtlasIdeBookmarks.AssignNumber(const AProject, AId: string; ANumber: Integer);
var
  mCurrent: TAtlasBookmarkList;
begin
  if not QuickOn(True) or (AProject = '') then
  begin
    Exit;
  end;
  mCurrent := List(AProject);
  Commit(mCurrent, TAtlasQuickBookmarks.AssignNumber(mCurrent, AId, ANumber) <> TAtlasQuickChange.None, AId);
end;

class procedure TAtlasIdeBookmarks.ExpireStatus;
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

class procedure TAtlasIdeBookmarks.ColumnPainted(APainted: Boolean);
begin
  if FState.ColumnPainted = APainted then
  begin
    Exit;
  end;
  FState.ColumnPainted := APainted;
  // Die Schicht der benannten Lesezeichen zeigt nummerierte nun selbst bzw. überlässt sie der Spalte.
  Invalidate;
end;

class function TAtlasIdeBookmarks.WindowProject: string;
begin
  Result := FState.WindowProject;
end;

class function TAtlasIdeBookmarks.Ide: IAtlasMarksIde;
begin
  Result := FState.Ide;
end;

class function TAtlasIdeBookmarks.ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := '';
  ALine := -1;
  Result := (FState.Ide <> nil) and FState.Ide.ActiveFile(AFileName, ALine) and (AFileName <> '');
end;

class procedure TAtlasIdeBookmarks.OpenAt(const AFileName: string; ALine: Integer);
begin
  if Assigned(FState.Base.Open) then
  begin
    FState.Base.Open(AFileName, ALine);
  end;
end;

class procedure TAtlasIdeBookmarks.Say(const AText: string);
begin
  if Assigned(FState.Base.Message) then
  begin
    FState.Base.Message(AText);
  end;
end;

class procedure TAtlasIdeBookmarks.Status(const AText: string);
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

class function TAtlasIdeBookmarks.QuickOn(AReport: Boolean): Boolean;
begin
  Result := (FState.Lists <> nil) and TAtlasSettings.Current.QuickBookmarks;
  if not Result and AReport and (FState.Lists <> nil) then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkDisabled));
  end;
end;

class function TAtlasIdeBookmarks.ColumnShown: Boolean;
begin
  // Nicht allein die Einstellung: Fehlt die Spalte, blieben Marker sonst ganz unsichtbar (#1281).
  Result := TAtlasBookmarksPlan.ColumnShown(FState.ColumnPainted, TAtlasSettings.Current.QuickBookmarks,
    TAtlasSettings.Current.QuickBookmarksGutter);
end;

class function TAtlasIdeBookmarks.PrepareFile(const AFileName: string; out AProject, AText: string;
  out AList: TAtlasBookmarkList): Boolean;
begin
  AText := '';
  AList := TAtlasBookmarkList.Create('');
  AProject := ResolveProject(AFileName);
  if AProject = '' then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit(False);
  end;
  AText := CurrentText(AFileName);
  AList := List(AProject);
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

/// <summary>Palette über die Lesezeichen von AProject; Auswahl springt hin.</summary>
procedure ShowPalette(const AProject: string; const AList: TAtlasBookmarkList);
var
  mProject: string;
begin
  mProject := AProject;
  TAtlasIdeBookmarks.Ide.ShowPalette(BookmarkPicks(AList),
    procedure(AId: string)
    var
      mId: string;
    begin
      mId := AId;
      TAtlasGuard.Run(TAtlasFeature.Bookmarks,
        procedure
        begin
          TAtlasIdeBookmarks.OpenBookmark(mProject, mId);
        end);
    end);
end;

class procedure TAtlasIdeBookmarks.GoToBookmark;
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
  mCurrent := List(mProject);
  if RelocateAll(mCurrent) then
  begin
    Store(mCurrent);
  end
  else
  begin
    Put(mCurrent);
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

class procedure TAtlasIdeBookmarks.Commit(const AList: TAtlasBookmarkList; AChanged: Boolean;
  const ASelectId: string);
begin
  if not AChanged then
  begin
    Put(AList);
    Exit;
  end;
  Store(AList);
  Invalidate;
  RefreshWindow(ASelectId);
end;

class function TAtlasIdeBookmarks.List(const AProject: string): TAtlasBookmarkList;
begin
  CheckStorage;
  if (FState.Lists <> nil) and FState.Lists.TryGetValue(Key(AProject), Result) then
  begin
    Exit;
  end;
  // Ohne Datei oder bei ungültigem Inhalt: leere Liste zu diesem Projekt.
  TAtlasBookmarks.Load(AProject, FState.Shared, Result);
  if FState.Lists <> nil then
  begin
    FState.Lists.AddOrSetValue(Key(AProject), Result);
  end;
end;

class procedure TAtlasIdeBookmarks.Put(const AList: TAtlasBookmarkList);
begin
  if FState.Lists <> nil then
  begin
    FState.Lists.AddOrSetValue(Key(AList.Project), AList);
  end;
end;

class function TAtlasIdeBookmarks.Store(const AList: TAtlasBookmarkList): Boolean;
begin
  Put(AList);
  Result := TAtlasBookmarks.Save(AList, FState.Shared);
  if not Result then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksSaveFailed));
  end;
end;

class function TAtlasIdeBookmarks.RelocateFile(var AList: TAtlasBookmarkList; const AFileName: string): Boolean;
var
  mText: string;
begin
  mText := CurrentText(AFileName);
  // Leer heißt: Datei fehlt (oder ist leer); ihre Lesezeichen sind dann nicht zu finden.
  if mText = '' then
  begin
    Result := AList.LoseFile(AFileName);
  end
  else
  begin
    Result := AList.Relocate(AFileName, mText);
  end;
  if FState.ProjectOf <> nil then
  begin
    FState.ProjectOf.AddOrSetValue(Key(AFileName), AList.Project);
  end;
end;

class procedure TAtlasIdeBookmarks.RefreshWindow(const ASelectId: string);
var
  mCurrent: TAtlasBookmarkList;
  mFileName: string;
  mLine: Integer;
begin
  if (FState.Ide = nil) or not FState.Ide.WindowOpen or (FState.Lists = nil) then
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
    mCurrent := List(FState.WindowProject);
  end;
  FState.Ide.FillWindow(mFileName, mCurrent.Views, PlaceText(FState.WindowProject), ASelectId);
end;

class procedure TAtlasIdeBookmarks.Invalidate;
begin
  if Assigned(FState.Base.InvalidateGutter) then
  begin
    FState.Base.InvalidateGutter();
  end;
end;

class function TAtlasIdeBookmarks.ResolveProject(const AFileName: string): string;
begin
  Result := TAtlasIdeFiles.ProjectOfFile(AFileName);
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
  if (Result <> '') and (FState.ProjectOf <> nil) then
  begin
    FState.ProjectOf.AddOrSetValue(Key(AFileName), Result);
  end;
end;

class function TAtlasIdeBookmarks.CurrentProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := '';
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if ActiveFile(mFileName, mLine) then
  begin
    Result := ResolveProject(mFileName);
  end;
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
end;

class function TAtlasIdeBookmarks.LoadedList(const AFileName: string; out AList: TAtlasBookmarkList): Boolean;
var
  mProject: string;
begin
  Result := (FState.ProjectOf <> nil) and FState.ProjectOf.TryGetValue(Key(AFileName), mProject) and
    FState.Lists.TryGetValue(Key(mProject), AList);
end;

class function TAtlasIdeBookmarks.TakeImport(const AFileName: string): Boolean;
begin
  Result := (FState.Imported <> nil) and not FState.Imported.ContainsKey(Key(AFileName));
  if Result then
  begin
    FState.Imported.Add(Key(AFileName), True);
  end;
end;

end.
