/// <summary>Lesezeichengruppen, Ablauf ohne VCL und OTA: anlegen, abhaken, nächstes offenes, aufräumen und
/// löschen.</summary>
/// <remarks>
/// Lesezeichengruppen (#2557), Ablauf ohne VCL und Open Tools API: Treffer einer Suche (über den Vertrag
/// IAtlasBookmarkGroups, den Atlas.IDE.Bookmarks.Marks.Adapters.BookmarkGroups erfüllt) als Gruppe im Projekt der
/// ersten Fundstelle anlegen, abhaken, „Nächstes offenes“ (Taste keys.bookmarks.nextOpen), abgehakte entfernen und die
/// Gruppe löschen. Nutzt die Bausteine von TAtlasIdeBookmarks (Liste, Speichern, Fenster, Sprung). Die Gruppe, mit der
/// „Nächstes offenes“ arbeitet, ist die zuletzt angelegte bzw. benutzte, sonst die erste mit offenen Stellen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.GroupService;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  /// <summary>Gruppen samt den Befehlen des Seitenfensters.</summary>
  IAtlasMarkGroupService = interface(IAtlasMarkGroups)
    ['{6D1687D7-6D24-40AB-A3F1-3FECBE687B17}']
    /// <summary>Haken an AId im Projekt des Fensters setzen bzw. entfernen.</summary>
    procedure MarkDone(const AId: string; ADone: Boolean);
    /// <summary>Zum nächsten offenen Lesezeichen der Gruppe AGroup im Projekt des Fensters.</summary>
    procedure NextOpenIn(const AGroup: string);
    /// <summary>Entfernt die abgehakten Lesezeichen der Gruppe AGroup im Projekt des Seitenfensters.</summary>
    procedure RemoveDone(const AGroup: string);
    /// <summary>Löscht die Gruppe AGroup samt Lesezeichen nach Rückfrage im Projekt des Seitenfensters.</summary>
    procedure DeleteGroup(const AGroup: string);
  end;

  /// <summary>Lesezeichengruppen aus Suchtreffern (#2557): anlegen, abhaken, durchgehen und löschen.</summary>
  TAtlasIdeBookmarkGroups = class(TInterfacedObject, IAtlasMarkGroups, IAtlasMarkGroupService)
  private
    /// <summary>Listen, Fenster und Meldungen der Lesezeichen.</summary>
    FBookmarks: IAtlasBookmarkService;
    /// <summary>Zuletzt benutzte Gruppe (Kennung); '' ohne.</summary>
    FActive: string;
    /// <summary>Aktueller Text von AFileName (Puffer, sonst Platte); '' ohne Projekt.</summary>
    function TextOf(AFileName: string): string;
    /// <summary>Name erfragen, vorbelegt mit AName; False bei Abbruch.</summary>
    function AskGroupName(const APlace: TAtlasBookmarkGroupPlace; var AName: string): Boolean;
    /// <summary>Bei sehr vielen Stellen nachfragen; True = anlegen.</summary>
    function Confirmed(ACount: Integer): Boolean;
    /// <summary>Zum Lesezeichen Index AIndex der Liste springen und es im Fenster wählen.</summary>
    procedure JumpTo(const AList: TAtlasBookmarkList; AIndex: Integer);
    /// <summary>Nächstes offenes Lesezeichen von AGroup in AProject nach dem gewählten AFromId; Meldung ohne.</summary>
    procedure StepOpen(const AProject, AGroup, AFromId: string);
    /// <summary>Lesezeichen an der Cursorzeile in AGroup, damit „Nächstes offenes“ von dort weitergeht; '' ohne.
    /// </summary>
    function CurrentIdIn(const AList: TAtlasBookmarkList; const AGroup: string): string;
  public
    /// <summary>ABookmarks: Dienst der Lesezeichen, auf dessen Listen gearbeitet wird.</summary>
    constructor Create(const ABookmarks: IAtlasBookmarkService);
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function AddGroup(const AName, ASearch: string; const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
    /// <inheritdoc/>
    procedure MarkDone(const AId: string; ADone: Boolean);
    /// <inheritdoc/>
    procedure NextOpenIn(const AGroup: string);
    /// <inheritdoc/>
    procedure NextOpen;
    /// <inheritdoc/>
    procedure RemoveDone(const AGroup: string);
    /// <inheritdoc/>
    procedure DeleteGroup(const AGroup: string);
    /// <inheritdoc/>
    procedure Release;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Internals.Groups,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

{ TAtlasIdeBookmarkGroups }

function TAtlasIdeBookmarkGroups.TextOf(AFileName: string): string;
var
  mProject: string;
  mList: TAtlasBookmarkList;
begin
  FBookmarks.PrepareFile(AFileName, mProject, Result, mList);
end;

function TAtlasIdeBookmarkGroups.AskGroupName(const APlace: TAtlasBookmarkGroupPlace; var AName: string): Boolean;
begin
  Result := (FBookmarks.Ide <> nil) and FBookmarks.Ide.AskName(APlace.FileName, APlace.Line, AName);
end;

function TAtlasIdeBookmarkGroups.Confirmed(ACount: Integer): Boolean;
begin
  Result := not TAtlasBookmarkGroupPlan.AskFirst(ACount) or ((FBookmarks.Ide <> nil) and
    FBookmarks.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsAsk, [ACount])));
end;

procedure TAtlasIdeBookmarkGroups.JumpTo(const AList: TAtlasBookmarkList; AIndex: Integer);
begin
  FBookmarks.OpenBookmark(AList.Project, AList.Bookmarks[AIndex].Id);
  FBookmarks.RefreshWindow(AList.Bookmarks[AIndex].Id);
end;

constructor TAtlasIdeBookmarkGroups.Create(const ABookmarks: IAtlasBookmarkService);
begin
  inherited Create;
  FBookmarks := ABookmarks;
end;

function TAtlasIdeBookmarkGroups.Available: Boolean;
begin
  Result := FBookmarks.Running and TAtlasSettings.Current.BookmarksNamed;
end;

function TAtlasIdeBookmarkGroups.AddGroup(const AName, ASearch: string;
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
  mProject := FBookmarks.Lists.ResolveProject(APlaces[0].FileName);
  if mProject = '' then
  begin
    FBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mName := AName;
  if not AskGroupName(APlaces[0], mName) then
  begin
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(mProject);
  mGroup := TAtlasBookmarkGroups.Add(mCurrent, mName, ASearch, APlaces, TextOf, NowUtc);
  if mGroup = '' then
  begin
    Exit;
  end;
  FActive := mGroup;
  FBookmarks.Lists.Store(mCurrent);
  FBookmarks.Invalidate;
  Result := TAtlasBookmarkGroupPlan.Progress(mCurrent.Views, mGroup, mDone);
  FBookmarks.Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsCreated,
    [mCurrent.GroupName(mGroup), Result]));
  // Fenster zeigt die neue Gruppe.
  FBookmarks.ShowWindow;
end;

procedure TAtlasIdeBookmarkGroups.MarkDone(const AId: string; ADone: Boolean);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  if not Available or (FBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(FBookmarks.WindowProject);
  mIndex := mCurrent.IndexOf(AId);
  if mIndex >= 0 then
  begin
    FActive := mCurrent.Bookmarks[mIndex].Group;
  end;
  FBookmarks.Commit(mCurrent, TAtlasBookmarkGroups.SetDone(mCurrent, AId, ADone), AId);
end;

procedure TAtlasIdeBookmarkGroups.StepOpen(const AProject, AGroup, AFromId: string);
var
  mCurrent: TAtlasBookmarkList;
  mIndex: Integer;
begin
  mCurrent := FBookmarks.Lists.List(AProject);
  mIndex := TAtlasBookmarkGroupPlan.NextOpen(mCurrent.Views, AGroup, AFromId);
  if mIndex < 0 then
  begin
    FBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsNoOpen,
      [mCurrent.GroupName(AGroup)]));
    Exit;
  end;
  JumpTo(mCurrent, mIndex);
end;

procedure TAtlasIdeBookmarkGroups.NextOpenIn(const AGroup: string);
begin
  if not Available or (FBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  FActive := AGroup;
  StepOpen(FBookmarks.WindowProject, AGroup, '');
end;

function TAtlasIdeBookmarkGroups.CurrentIdIn(const AList: TAtlasBookmarkList; const AGroup: string): string;
var
  mFileName: string;
  mLine: Integer;
  mMark: TAtlasBookmark;
begin
  Result := '';
  if not FBookmarks.ActiveFile(mFileName, mLine) then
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

procedure TAtlasIdeBookmarkGroups.NextOpen;
var
  mProject, mGroup: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not Available then
  begin
    Exit;
  end;
  mProject := FBookmarks.CurrentProject;
  if mProject = '' then
  begin
    FBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(mProject);
  mGroup := TAtlasBookmarkGroupPlan.ActiveGroup(mCurrent.Views, FActive);
  if mGroup = '' then
  begin
    FBookmarks.Status(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarkGroupsNone));
    Exit;
  end;
  FActive := mGroup;
  StepOpen(mProject, mGroup, CurrentIdIn(mCurrent, mGroup));
end;

procedure TAtlasIdeBookmarkGroups.RemoveDone(const AGroup: string);
var
  mCurrent: TAtlasBookmarkList;
  mCount: Integer;
begin
  if not Available or (FBookmarks.WindowProject = '') then
  begin
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(FBookmarks.WindowProject);
  mCount := TAtlasBookmarkGroups.RemoveDone(mCurrent, AGroup);
  FBookmarks.Commit(mCurrent, mCount > 0, '');
  if mCount > 0 then
  begin
    FBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsRemoved, [mCount]));
  end;
end;

procedure TAtlasIdeBookmarkGroups.DeleteGroup(const AGroup: string);
var
  mCurrent: TAtlasBookmarkList;
  mTotal, mDone: Integer;
begin
  if not Available or (FBookmarks.WindowProject = '') or (FBookmarks.Ide = nil) then
  begin
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(FBookmarks.WindowProject);
  mTotal := TAtlasBookmarkGroupPlan.Progress(mCurrent.Views, AGroup, mDone);
  if not FBookmarks.Ide.Confirm(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsDeleteConfirm,
    [mCurrent.GroupName(AGroup), mTotal])) then
  begin
    Exit;
  end;
  if SameText(FActive, AGroup) then
  begin
    FActive := '';
  end;
  FBookmarks.Commit(mCurrent, TAtlasBookmarkGroups.DeleteGroup(mCurrent, AGroup), '');
end;

procedure TAtlasIdeBookmarkGroups.Release;
begin
  FActive := '';
end;

end.
