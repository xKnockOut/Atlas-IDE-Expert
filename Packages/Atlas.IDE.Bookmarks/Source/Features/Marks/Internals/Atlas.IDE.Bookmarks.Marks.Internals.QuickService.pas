/// <summary>Schnelle Lesezeichen, Ablauf ohne VCL und OTA: Tasten, Sprünge, Spalte und Übernahme der
/// IDE-Lesezeichen.</summary>
/// <remarks>
/// Schnelle Lesezeichen (#1104), Ablauf ohne VCL und Open Tools API: die Befehle Strg+Umschalt+K
/// (QuickToggle), Strg+Umschalt+1…9 (QuickSetNumber), Strg+1…9 (QuickJump,
/// projektweit oder nur in der Datei; Hinweise im Statusfeld), nächstes und
/// voriges Lesezeichen, die Befehle der Spalte links der Zeilennummern
/// (Column…) und die Übernahme der IDE-Lesezeichen 1–9 beim ersten Öffnen
/// einer Datei (ImportIde). Aus Atlas.IDE.Bookmarks.Marks.Internals.Service gelöst; Listen,
/// Ablage, Seitenfenster, Meldungen und die Dienste von Base und IDE bleiben dort
/// (TAtlasIdeBookmarks).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.QuickService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  /// <summary>Schnelle Lesezeichen samt dem, was ihre Spalte braucht.</summary>
  IAtlasQuickBookmarkService = interface(IAtlasQuickBookmarks)
    ['{6EDD0C6D-902D-4220-8440-80756795F528}']
    /// <summary>Marker der Spalte an ALine (0-basiert), gefunden; ohne IDE-Aufrufe, zum Zeichnen.</summary>
    function ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <summary>Datei hat Marker für die Spalte (aus dem Speicher; erst nach Track bekannt).</summary>
    function HasColumnMarks(const AFileName: string): Boolean;
    /// <summary>Nummer, die ein Klick in die Spalte jetzt vergäbe (1–9, 0 = alle belegt).</summary>
    function NextNumber(const AFileName: string): Integer;
    /// <summary>Für „Nummer vergeben ›“: Index 1–9 der Ort der Nummer („Datei.pas:12 Name“), '' = frei.
    /// </summary>
    function NumberTargets(const AFileName: string): TArray<string>;
    /// <summary>Linksklick in die Spalte an ALine (0-basiert).</summary>
    procedure ColumnClick(const AFileName: string; ALine: Integer);
    /// <summary>„Nummer vergeben › N“: am ersten Marker der Zeile bzw. neu an der Zeile.</summary>
    procedure ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
    /// <summary>„Namen geben …“: macht den ersten Marker der Zeile zu einem benannten Lesezeichen (#622).</summary>
    procedure ColumnName(const AFileName: string; ALine: Integer);
    /// <summary>Entfernt die Marker an ALine (schnelle ganz, benannte verlieren ihre Nummer) und speichert.</summary>
    procedure ColumnRemove(const AFileName: string; ALine: Integer);
    /// <summary>Entfernt alle Marker der Datei (benannte Lesezeichen bleiben) und speichert.</summary>
    procedure ColumnRemoveFile(const AFileName: string);
    /// <summary>IDE-Lesezeichen 1–9 von AFileName einmal je Sitzung übernehmen und dort entfernen
    /// (bookmarks.quick.importIde); AFileName muss die Datei im oberen Editor sein.</summary>
    procedure ImportIde(const AFileName: string);
  end;

  /// <summary>Schnelle Lesezeichen (#1104): Tasten, Spalte und Übernahme der IDE-Lesezeichen.</summary>
  TAtlasIdeQuickBookmarks = class(TInterfacedObject, IAtlasQuickBookmarks, IAtlasQuickBookmarkService)
  private
    /// <summary>Listen, Fenster und Meldungen der Lesezeichen.</summary>
    FBookmarks: IAtlasBookmarkService;
    /// <summary>Datei und Zeile (0-basiert) der Schreibmarke für die schnellen Lesezeichen samt Liste.</summary>
    function QuickTarget(out AFileName, AText: string; out ALine: Integer; out AList: TAtlasBookmarkList): Boolean;
    /// <summary>Zum Lesezeichen AId springen; ANumber > 0: Hinweis „Lesezeichen N nicht gefunden“.</summary>
    procedure JumpTo(var AList: TAtlasBookmarkList; const AId: string; ANumber: Integer);
    /// <summary>Springt zum nächsten (AForward) bzw. vorigen Lesezeichen der Datei, reihum; ohne eins ein
    /// Hinweis.</summary>
    procedure Step(AForward: Boolean);
  public
    /// <summary>ABookmarks: Dienst der Lesezeichen, auf dessen Listen gearbeitet wird.</summary>
    constructor Create(const ABookmarks: IAtlasBookmarkService);
    /// <inheritdoc/>
    function ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <inheritdoc/>
    function HasColumnMarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function NextNumber(const AFileName: string): Integer;
    /// <inheritdoc/>
    function OverviewMarks(const AFileName: string; out AMarks: TArray<TAtlasBookmarkView>): Boolean;
    /// <inheritdoc/>
    function NumberTargets(const AFileName: string): TArray<string>;
    /// <inheritdoc/>
    procedure QuickToggle;
    /// <inheritdoc/>
    procedure QuickSetNumber(ANumber: Integer);
    /// <inheritdoc/>
    procedure QuickJump(ANumber: Integer);
    /// <inheritdoc/>
    procedure NextBookmark;
    /// <inheritdoc/>
    procedure PreviousBookmark;
    /// <inheritdoc/>
    procedure ColumnClick(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
    /// <inheritdoc/>
    procedure ColumnName(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnRemove(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnRemoveFile(const AFileName: string);
    /// <inheritdoc/>
    procedure ImportIde(const AFileName: string);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  System.DateUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.Quick,
  Atlas.Plugin.Settings.Access;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

{ TAtlasIdeQuickBookmarks }

constructor TAtlasIdeQuickBookmarks.Create(const ABookmarks: IAtlasBookmarkService);
begin
  inherited Create;
  FBookmarks := ABookmarks;
end;

function TAtlasIdeQuickBookmarks.QuickTarget(out AFileName, AText: string; out ALine: Integer;
  out AList: TAtlasBookmarkList): Boolean;
var
  mProject: string;
begin
  AFileName := '';
  AText := '';
  ALine := -1;
  AList := TAtlasBookmarkList.Create('');
  Result := False;
  if not FBookmarks.QuickOn(True) then
  begin
    Exit;
  end;
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  if not FBookmarks.ActiveFile(AFileName, ALine) then
  begin
    FBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoEditor));
    Exit;
  end;
  Result := (ALine >= 0) and FBookmarks.PrepareFile(AFileName, mProject, AText, AList);
end;

procedure TAtlasIdeQuickBookmarks.JumpTo(var AList: TAtlasBookmarkList; const AId: string; ANumber: Integer);
var
  mIndex: Integer;
  mMark: TAtlasBookmark;
begin
  mIndex := AList.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  // Unmittelbar vor dem Sprung wiederfinden: Die Datei kann sich außerhalb geändert haben.
  if FBookmarks.Lists.RelocateFile(AList, AList.Bookmarks[mIndex].FileName) then
  begin
    FBookmarks.Lists.Store(AList);
    FBookmarks.RefreshWindow(AId);
  end
  else
  begin
    FBookmarks.Lists.Put(AList);
  end;
  mMark := AList.Bookmarks[mIndex];
  if mMark.Lost and (ANumber > 0) then
  begin
    FBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkNotFound, [ANumber]));
  end;
  // Der Navigationsverlauf (#504) nimmt den Sprung wie jeden anderen auf (andere Datei oder weiter als einige
  // Zeilen).
  FBookmarks.OpenAt(mMark.FileName, mMark.Line);
  FBookmarks.Invalidate;
end;

procedure TAtlasIdeQuickBookmarks.Step(AForward: Boolean);
var
  mFileName, mText: string;
  mLine, mTarget: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  if not QuickTarget(mFileName, mText, mLine, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Lists.Put(mCurrent);
  if not TAtlasQuickBookmarks.Step(mCurrent, mFileName, mLine, AForward, mTarget) then
  begin
    FBookmarks.Status(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkNoneInFile));
    Exit;
  end;
  FBookmarks.OpenAt(mFileName, mTarget);
end;

function TAtlasIdeQuickBookmarks.ColumnMarksAt(const AFileName: string;
  ALine: Integer): TArray<TAtlasBookmarkView>;
var
  mCurrent: TAtlasBookmarkList;
  mMark: TAtlasBookmark;
begin
  Result := nil;
  if FBookmarks.Lists.LoadedList(AFileName, mCurrent) then
  begin
    for mMark in TAtlasQuickBookmarks.ColumnMarks(mCurrent, AFileName, ALine) do
    begin
      Result := Result + [mMark.View];
    end;
  end;
end;

function TAtlasIdeQuickBookmarks.HasColumnMarks(const AFileName: string): Boolean;
var
  mCurrent: TAtlasBookmarkList;
begin
  Result := FBookmarks.Lists.LoadedList(AFileName, mCurrent) and
    TAtlasQuickBookmarks.HasColumnMarks(mCurrent, AFileName);
end;

function TAtlasIdeQuickBookmarks.NextNumber(const AFileName: string): Integer;
var
  mCurrent: TAtlasBookmarkList;
begin
  Result := 1;
  if FBookmarks.Lists.LoadedList(AFileName, mCurrent) then
  begin
    Result := TAtlasQuickBookmarks.FreeNumber(mCurrent);
  end;
end;

function TAtlasIdeQuickBookmarks.OverviewMarks(const AFileName: string;
  out AMarks: TArray<TAtlasBookmarkView>): Boolean;
var
  mCurrent: TAtlasBookmarkList;
  mMark: TAtlasBookmark;
begin
  AMarks := nil;
  Result := FBookmarks.QuickOn(False);
  if not Result then
  begin
    Exit;
  end;
  if FBookmarks.Lists.LoadedList(AFileName, mCurrent) then
  begin
    for mMark in mCurrent.ForFile(AFileName) do
    begin
      if not mMark.Lost then
      begin
        AMarks := AMarks + [mMark.View];
      end;
    end;
  end;
end;

function TAtlasIdeQuickBookmarks.NumberTargets(const AFileName: string): TArray<string>;
var
  mProject: string;
  mCurrent: TAtlasBookmarkList;
  mNumber, mIndex: Integer;
  mMark: TAtlasBookmark;
begin
  Result := nil;
  SetLength(Result, TAtlasQuickBookmarks.cMaxNumber + 1);
  if not FBookmarks.Running then
  begin
    Exit;
  end;
  mProject := FBookmarks.Lists.ResolveProject(AFileName);
  if mProject = '' then
  begin
    Exit;
  end;
  mCurrent := FBookmarks.Lists.List(mProject);
  for mNumber := 1 to TAtlasQuickBookmarks.cMaxNumber do
  begin
    mIndex := mCurrent.IndexOfNumber(mNumber);
    if mIndex < 0 then
    begin
      Continue;
    end;
    mMark := mCurrent.Bookmarks[mIndex];
    Result[mNumber] := ExtractFileName(mMark.FileName) + ':' + IntToStr(mMark.Line + 1) + ' ' + mMark.DisplayName;
  end;
end;

procedure TAtlasIdeQuickBookmarks.QuickToggle;
var
  mFileName, mText: string;
  mLine: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  if not QuickTarget(mFileName, mText, mLine, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Commit(mCurrent, TAtlasQuickBookmarks.Toggle(mCurrent, mFileName, mText, mLine, NowUtc) <>
    TAtlasQuickChange.None, '');
end;

procedure TAtlasIdeQuickBookmarks.QuickSetNumber(ANumber: Integer);
var
  mFileName, mText: string;
  mLine: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  if not QuickTarget(mFileName, mText, mLine, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Commit(mCurrent,
    TAtlasQuickBookmarks.SetNumber(mCurrent, mFileName, mText, mLine, ANumber, NowUtc) <> TAtlasQuickChange.None, '');
end;

procedure TAtlasIdeQuickBookmarks.QuickJump(ANumber: Integer);
var
  mProject, mFileName: string;
  mCurrent: TAtlasBookmarkList;
  mScope: TAtlasQuickScope;
  mIndex, mLine: Integer;
begin
  if not FBookmarks.QuickOn(True) then
  begin
    Exit;
  end;
  mProject := FBookmarks.CurrentProject;
  if mProject = '' then
  begin
    FBookmarks.Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject));
    Exit;
  end;
  FBookmarks.ActiveFile(mFileName, mLine);
  mScope := TAtlasQuickScope.Project;
  if SameText(TAtlasMarksSettings.Current.QuickBookmarksScope, 'file') then
  begin
    mScope := TAtlasQuickScope.CurrentFile;
  end;
  mCurrent := FBookmarks.Lists.List(mProject);
  case TAtlasQuickBookmarks.Jump(mCurrent, ANumber, mFileName, mScope, mIndex) of
    TAtlasQuickJump.NotAssigned:
      FBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkNotAssigned,
        [ANumber]));
    TAtlasQuickJump.OtherFile:
      FBookmarks.Status(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkOtherFile, [ANumber]));
  else
    JumpTo(mCurrent, mCurrent.Bookmarks[mIndex].Id, ANumber);
  end;
end;

procedure TAtlasIdeQuickBookmarks.NextBookmark;
begin
  Step(True);
end;

procedure TAtlasIdeQuickBookmarks.PreviousBookmark;
begin
  Step(False);
end;

procedure TAtlasIdeQuickBookmarks.ColumnClick(const AFileName: string; ALine: Integer);
var
  mProject, mText: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not FBookmarks.QuickOn(True) or not TAtlasSettings.Current.QuickBookmarksGutterClick or
    not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Commit(mCurrent, TAtlasQuickBookmarks.Click(mCurrent, AFileName, mText, ALine, NowUtc) <>
    TAtlasQuickChange.None, '');
end;

procedure TAtlasIdeQuickBookmarks.ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
var
  mProject, mText: string;
  mCurrent: TAtlasBookmarkList;
  mMarks: TArray<TAtlasBookmark>;
  mChange: TAtlasQuickChange;
begin
  if not FBookmarks.QuickOn(True) or
    not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  mMarks := TAtlasQuickBookmarks.ColumnMarks(mCurrent, AFileName, ALine);
  if Length(mMarks) > 0 then
  begin
    mChange := TAtlasQuickBookmarks.AssignNumber(mCurrent, mMarks[0].Id, ANumber);
  end
  else
  begin
    mChange := TAtlasQuickBookmarks.SetNumber(mCurrent, AFileName, mText, ALine, ANumber, NowUtc);
  end;
  FBookmarks.Commit(mCurrent, mChange <> TAtlasQuickChange.None, '');
end;

procedure TAtlasIdeQuickBookmarks.ColumnName(const AFileName: string; ALine: Integer);
var
  mProject, mText, mName, mId: string;
  mCurrent: TAtlasBookmarkList;
  mMarks: TArray<TAtlasBookmark>;
begin
  if not FBookmarks.QuickOn(True) or
    not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  mMarks := TAtlasQuickBookmarks.ColumnMarks(mCurrent, AFileName, ALine);
  if Length(mMarks) > 0 then
  begin
    mName := mMarks[0].DisplayName;
  end
  else
  begin
    mName := TAtlasBookmarks.SuggestName(AFileName, mText, ALine);
  end;
  if (FBookmarks.Ide = nil) or not FBookmarks.Ide.AskName(AFileName, ALine, mName) then
  begin
    FBookmarks.Lists.Put(mCurrent);
    Exit;
  end;
  // Umbenennen macht aus dem schnellen ein benanntes Lesezeichen; die Nummer bleibt.
  if Length(mMarks) > 0 then
  begin
    mId := mMarks[0].Id;
    mCurrent.Rename(mId, mName);
  end
  else
  begin
    mId := mCurrent.Add(AFileName, mText, ALine, mName, NowUtc);
  end;
  FBookmarks.Commit(mCurrent, True, mId);
end;

procedure TAtlasIdeQuickBookmarks.ColumnRemove(const AFileName: string; ALine: Integer);
var
  mProject, mText: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not FBookmarks.QuickOn(True) or
    not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Commit(mCurrent, TAtlasQuickBookmarks.RemoveAt(mCurrent, AFileName, ALine) > 0, '');
end;

procedure TAtlasIdeQuickBookmarks.ColumnRemoveFile(const AFileName: string);
var
  mProject, mText: string;
  mCurrent: TAtlasBookmarkList;
begin
  if not FBookmarks.QuickOn(True) or
    not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  FBookmarks.Commit(mCurrent, TAtlasQuickBookmarks.RemoveFile(mCurrent, AFileName) > 0, '');
end;

procedure TAtlasIdeQuickBookmarks.ImportIde(const AFileName: string);
var
  mMarks: TArray<TAtlasIdeBookmarkPos>;
  mTaken: TArray<Integer>;
  mProject, mText, mActive: string;
  mLine: Integer;
  mCurrent: TAtlasBookmarkList;
begin
  // Nur, wenn die Spalte wirklich zeichnet: Die IDE-Lesezeichen werden dort entfernt, ohne Spalte wären die
  // übernommenen nirgends mehr zu sehen (#1281).
  if not FBookmarks.QuickOn(False) or not TAtlasMarksSettings.Current.QuickBookmarksImportIde or
    not FBookmarks.ColumnShown or (AFileName = '') then
  begin
    Exit;
  end;
  // Einmal je Datei und Sitzung: Später gesetzte IDE-Lesezeichen (etwa mit Strg+Umschalt+0) bleiben bei der IDE.
  if not FBookmarks.ActiveFile(mActive, mLine) or not TPathKeys.Same(mActive, AFileName) or
    not FBookmarks.Lists.TakeImport(AFileName) then
  begin
    Exit;
  end;
  mMarks := FBookmarks.Ide.IdeMarks;
  if (Length(mMarks) = 0) or not FBookmarks.PrepareFile(AFileName, mProject, mText, mCurrent) then
  begin
    Exit;
  end;
  mTaken := TAtlasQuickBookmarks.Import(mCurrent, AFileName, mText, mMarks, NowUtc);
  if Length(mTaken) = 0 then
  begin
    FBookmarks.Lists.Put(mCurrent);
  end
  else if FBookmarks.Lists.Store(mCurrent) then
  begin
    FBookmarks.Ide.RemoveIdeMarks(mTaken);
    FBookmarks.Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkImported,
      [Length(mTaken), ExtractFileName(AFileName)]));
    FBookmarks.Invalidate;
    FBookmarks.RefreshWindow('');
  end;
end;

end.
