/// <summary>Lesezeichengruppen, Ablauf ohne VCL und OTA: anlegen, abhaken, nächstes offenes, aufräumen und
/// löschen.</summary>
/// <remarks>
/// Lesezeichengruppen (#2557), Ablauf ohne VCL und Open Tools API: Treffer einer Suche (über den Vertrag
/// IAtlasBookmarkGroups, den Atlas.IDE.Bookmarks.Marks.Adapters.BookmarkGroups erfüllt) als Gruppe im Projekt der
/// ersten Fundstelle anlegen, abhaken, „Nächstes offenes“ (Taste keys.bookmarks.nextOpen), abgehakte entfernen und die
/// Gruppe löschen. Nutzt die Bausteine von TAtlasIdeBookmarks (Liste, Speichern, Fenster, Sprung). Die Gruppe, mit der
/// „Nächstes offenes“ arbeitet, ist die zuletzt angelegte bzw. benutzte, sonst die erste mit offenen Stellen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.GroupService;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups;

type
  TAtlasIdeBookmarkGroups = class
  private class var
    /// <summary>Zuletzt benutzte Gruppe (Kennung); '' ohne.</summary>
    FActive: string;
  public
    /// <summary>Können Gruppen angelegt werden (Lesezeichen laufen, bookmarks.named an)?</summary>
    class function Available: Boolean; static;
    /// <summary>Gruppe aus APlaces anlegen (Name erfragt, Vorschlag AName); Zahl der Lesezeichen, 0 bei Abbruch.
    /// </summary>
    class function AddGroup(const AName, ASearch: string; const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
      static;
    /// <summary>Haken an AId im Projekt des Fensters setzen bzw. entfernen.</summary>
    class procedure MarkDone(const AId: string; ADone: Boolean); static;
    /// <summary>Zum nächsten offenen Lesezeichen der Gruppe AGroup im Projekt des Fensters.</summary>
    class procedure NextOpenIn(const AGroup: string); static;
    /// <summary>„Nächstes offenes Lesezeichen“ (Taste, Palette): aktive Gruppe des aktuellen Projekts.</summary>
    class procedure NextOpen; static;
    /// <summary>Entfernt die abgehakten Lesezeichen der Gruppe AGroup im Projekt des Seitenfensters.</summary>
    class procedure RemoveDone(const AGroup: string); static;
    /// <summary>Löscht die Gruppe AGroup samt Lesezeichen nach Rückfrage im Projekt des Seitenfensters.</summary>
    class procedure DeleteGroup(const AGroup: string); static;
    /// <summary>Abmelden: aktive Gruppe vergessen.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Store,
  Atlas.IDE.Bookmarks.Marks.Groups,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan,
  Atlas.IDE.Bookmarks.Marks.Texts,
  Atlas.IDE.Bookmarks.Marks.Service;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Aktueller Text von AFileName (Puffer, sonst Platte); '' ohne Projekt.</summary>
function TextOf(AFileName: string): string;
var
  mProject: string;
  mList: TAtlasBookmarkList;
begin
  TAtlasIdeBookmarks.PrepareFile(AFileName, mProject, Result, mList);
end;

/// <summary>Name erfragen, vorbelegt mit AName; False bei Abbruch.</summary>
function AskGroupName(const APlace: TAtlasBookmarkGroupPlace; var AName: string): Boolean;
begin
  Result := (TAtlasIdeBookmarks.Ide <> nil) and TAtlasIdeBookmarks.Ide.AskName(APlace.FileName, APlace.Line, AName);
end;

/// <summary>Bei sehr vielen Stellen nachfragen; True = anlegen.</summary>
function Confirmed(ACount: Integer): Boolean;
begin
  Result := not TAtlasBookmarkGroupPlan.AskFirst(ACount) or ((TAtlasIdeBookmarks.Ide <> nil) and
    TAtlasIdeBookmarks.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsAsk, [ACount])));
end;

/// <summary>Zum Lesezeichen Index AIndex der Liste springen und es im Fenster wählen.</summary>
procedure JumpTo(const AList: TAtlasBookmarkList; AIndex: Integer);
begin
  TAtlasIdeBookmarks.OpenBookmark(AList.Project, AList.Bookmarks[AIndex].Id);
  TAtlasIdeBookmarks.RefreshWindow(AList.Bookmarks[AIndex].Id);
end;

{ TAtlasIdeBookmarkGroups }

class function TAtlasIdeBookmarkGroups.Available: Boolean;
begin
  Result := TAtlasIdeBookmarks.Running and TAtlasSettings.Current.BookmarksNamed;
end;

class function TAtlasIdeBookmarkGroups.AddGroup(const AName, ASearch: string;
  const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
var
  mProject, mName, mGroup: string;
  mCurrent: TAtlasBookmarkList;
  mDone: Integer;
begin
  Result := 0;
  if not Available or (Length(APlaces) = 0) or not Confirmed(Length(APlaces)) then
  begin
    Exit;
  end;
  mProject := TAtlasIdeBookmarks.ResolveProject(APlaces[0].FileName);
  if mProject = '' then
  begin
    TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mName := AName;
  if not AskGroupName(APlaces[0], mName) then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeBookmarks.List(mProject);
  mGroup := TAtlasBookmarkGroups.Add(mCurrent, mName, ASearch, APlaces, TextOf, NowUtc);
  if mGroup = '' then
  begin
    Exit;
  end;
  FActive := mGroup;
  TAtlasIdeBookmarks.Store(mCurrent);
  TAtlasIdeBookmarks.Invalidate;
  Result := TAtlasBookmarkGroupPlan.Progress(mCurrent.Views, mGroup, mDone);
  TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsCreated,
    [mCurrent.GroupName(mGroup), Result]));
  // Fenster zeigt die neue Gruppe.
  TAtlasIdeBookmarks.ShowWindow;
end;

class procedure TAtlasIdeBookmarkGroups.MarkDone(const AId: string; ADone: Boolean);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  if not Available or (TAtlasIdeBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeBookmarks.List(TAtlasIdeBookmarks.WindowProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex >= 0 then
  begin
    FActive := mCurrent.Bookmarks[mIndex].Group;
  end;
  TAtlasIdeBookmarks.Commit(mCurrent, TAtlasBookmarkGroups.SetDone(mCurrent, AId, ADone), AId);
end;

/// <summary>Nächstes offenes Lesezeichen von AGroup in AProject nach dem gewählten AFromId; Meldung ohne.</summary>
procedure StepOpen(const AProject, AGroup, AFromId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  mCurrent := TAtlasIdeBookmarks.List(AProject);
  mIndex := TAtlasBookmarkGroupPlan.NextOpen(mCurrent.Views, AGroup, AFromId);
  if mIndex < 0 then
  begin
    TAtlasIdeBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsNoOpen,
      [mCurrent.GroupName(AGroup)]));
    Exit;
  end;
  JumpTo(mCurrent, mIndex);
end;

class procedure TAtlasIdeBookmarkGroups.NextOpenIn(const AGroup: string);
begin
  if not Available or (TAtlasIdeBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  FActive := AGroup;
  StepOpen(TAtlasIdeBookmarks.WindowProject, AGroup, '');
end;

/// <summary>Lesezeichen an der Cursorzeile in AGroup, damit „Nächstes offenes“ von dort weitergeht; '' ohne.
/// </summary>
function CurrentIdIn(const AList: TAtlasBookmarkList; const AGroup: string): string;
var
  mFileName: string;
  mLine: Integer;
  mMark: TAtlasBookmark;
begin
  Result := '';
  if not TAtlasIdeBookmarks.ActiveFile(mFileName, mLine) then
  begin
    Exit;
  end;
  for mMark in AList.AtLine(mFileName, mLine) do
  begin
    if SameText(mMark.Group, AGroup) then
    begin
      Exit(mMark.Id);
    end;
  end;
end;

class procedure TAtlasIdeBookmarkGroups.NextOpen;
var
  mProject, mGroup: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not Available then
  begin
    Exit;
  end;
  mProject := TAtlasIdeBookmarks.CurrentProject;
  if mProject = '' then
  begin
    TAtlasIdeBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mCurrent := TAtlasIdeBookmarks.List(mProject);
  mGroup := TAtlasBookmarkGroupPlan.ActiveGroup(mCurrent.Views, FActive);
  if mGroup = '' then
  begin
    TAtlasIdeBookmarks.Status(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarkGroupsNone));
    Exit;
  end;
  FActive := mGroup;
  StepOpen(mProject, mGroup, CurrentIdIn(mCurrent, mGroup));
end;

class procedure TAtlasIdeBookmarkGroups.RemoveDone(const AGroup: string);
var
  mCurrent: TAtlasBookmarkList;
  mCount: Integer;
begin
  if not Available or (TAtlasIdeBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeBookmarks.List(TAtlasIdeBookmarks.WindowProject);
  mCount := TAtlasBookmarkGroups.RemoveDone(mCurrent, AGroup);
  TAtlasIdeBookmarks.Commit(mCurrent, mCount > 0, '');
  if mCount > 0 then
  begin
    TAtlasIdeBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsRemoved, [mCount]));
  end;
end;

class procedure TAtlasIdeBookmarkGroups.DeleteGroup(const AGroup: string);
var
  mCurrent: TAtlasBookmarkList;
  mTotal, mDone: Integer;
begin
  if not Available or (TAtlasIdeBookmarks.WindowProject = '') or (TAtlasIdeBookmarks.Ide = nil) then
  begin
    Exit;
  end;
  mCurrent := TAtlasIdeBookmarks.List(TAtlasIdeBookmarks.WindowProject);
  mTotal := TAtlasBookmarkGroupPlan.Progress(mCurrent.Views, AGroup, mDone);
  if not TAtlasIdeBookmarks.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsDeleteConfirm,
    [mCurrent.GroupName(AGroup), mTotal])) then
  begin
    Exit;
  end;
  if SameText(FActive, AGroup) then
  begin
    FActive := '';
  end;
  TAtlasIdeBookmarks.Commit(mCurrent, TAtlasBookmarkGroups.DeleteGroup(mCurrent, AGroup), '');
end;

class procedure TAtlasIdeBookmarkGroups.Release;
begin
  FActive := '';
end;

end.
