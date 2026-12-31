/// <summary>Marken der Übersichtsleiste und der Minimap aus der IDE einsammeln: Befunde, Suchtreffer,
/// Änderungen.</summary>
/// <remarks>
/// Marken der Übersichtsleiste (#519) und der Minimap (#873) aus der IDE einsammeln: Befunde aus
/// IAtlasProblemStore (ohne inaktive Zweige und uses-Einträge), Treffer eines Suchtexts, Änderungen aus
/// IAtlasLineChangesLookup (#507), Haltepunkte des Debuggers, Lesezeichen eines Moduls (IAtlasOverviewBookmarks,
/// #1455, Quelle aus der Composition des Features) bzw. die Lesezeichen 0–9 der IDE und der Cursor. Eigene Unit,
/// damit Atlas.IDE.Editor.Overview.Hosting.Ruler nur Streifen, Takt und Vorschau verwaltet. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Marks;

interface

uses
  ToolsAPI,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Overview.Contract;

type
  TAtlasIdeOverviewMarks = class
  private class var
    FModuleBookmarks: TAtlasOverviewModuleBookmarks;
    FProblems: IAtlasProblemStore;
    FLineChanges: IAtlasLineChangesLookup;
  public
    /// <summary>Quelle der Lesezeichen eines Moduls (#1455), der Befunde (AProblems) und der Änderungen
    /// (ALineChanges) setzen; aus der Composition des Features.</summary>
    class procedure Install(const AModuleBookmarks: TAtlasOverviewModuleBookmarks; const AProblems: IAtlasProblemStore;
      const ALineChanges: IAtlasLineChangesLookup); static;
    /// <summary>Quellen der Marken vergessen.</summary>
    class procedure Uninstall; static;
    /// <summary>Marken der Arten AKinds für AView (ALineCount Zeilen): Befunde, Treffer von ASearchTerm in den
    /// Zeilen ASearchLines, Änderungen, Haltepunkte, Lesezeichen, Cursor.</summary>
    class function Collect(const AView: IOTAEditView; ALineCount: Integer; AKinds: TAtlasOverviewKinds;
      const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Overview.Hosting.Texts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Plugin.Editor.Contract;

const
  cBookmarkCount = 10;

/// <summary>Eigene Lesezeichen eines Moduls für AFileName (#1455), über die Quelle aus der Composition; False
/// ohne Quelle oder ohne Lesezeichen.</summary>
function ModuleBookmarks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
begin
  AMarks := nil;
  Result := Assigned(TAtlasIdeOverviewMarks.FModuleBookmarks) and
    TAtlasIdeOverviewMarks.FModuleBookmarks(AFileName, AMarks);
end;

/// <summary>Befunde der Datei ohne inaktive Zweige und uses-Einträge (die sind keine Befunde).</summary>
function DiagnosticMarks(const AFileName: string): TAtlasOverviewMarks;
begin
  Result := nil;
  if (TAtlasIdeOverviewMarks.FProblems <> nil) and TAtlasIdeOverviewMarks.FProblems.Available then
  begin
    Result := TAtlasOverview.ProblemMarks(TAtlasIdeOverviewMarks.FProblems.ForFile(AFileName));
  end;
end;

function SearchMarks(const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks;
var
  mLine: Integer;
begin
  Result := nil;
  for mLine in ASearchLines do
  begin
    Result := Result + [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Search, mLine, 1,
      TAtlasOverviewTexts.Fmt(TAtlasOverviewTextId.OverviewSearch, [ASearchTerm]))];
  end;
end;

/// <summary>Änderungen, wenn sie zum Stand mit ALineCount Zeilen gehören.</summary>
function ChangeMarks(const AFileName: string; ALineCount: Integer): TAtlasOverviewMarks;
var
  mLookup: IAtlasLineChanges;
  mChanges: TAtlasLineChangeList;
  mChange: TAtlasLineChange;
  mChangeLines: Integer;
begin
  Result := nil;
  mLookup := nil;
  if TAtlasIdeOverviewMarks.FLineChanges <> nil then
  begin
    mLookup := TAtlasIdeOverviewMarks.FLineChanges.Current;
  end;
  if (mLookup <> nil) and mLookup.Snapshot(AFileName, mChanges, mChangeLines) and (mChangeLines = ALineCount) then
  begin
    for mChange in mChanges do
    begin
      Result := Result + [TAtlasOverview.ChangeMark(mChange, ALineCount,
        TAtlasStrings.Text(TAtlasTextId.ChangeAddedTitle),
        TAtlasOverviewTexts.Text(TAtlasOverviewTextId.OverviewModified),
        TAtlasOverviewTexts.Text(TAtlasOverviewTextId.OverviewDeleted))];
    end;
  end;
end;

function BreakpointMarks(const AFileName: string): TAtlasOverviewMarks;
var
  mServices: IOTADebuggerServices;
  mBreakpoint: IOTASourceBreakpoint;
  mIndex: Integer;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and TPathKeys.Same(mBreakpoint.FileName, AFileName) and (mBreakpoint.LineNumber > 0) then
    begin
      Result := Result + [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Breakpoint, mBreakpoint.LineNumber - 1,
        1, TAtlasOverviewTexts.Text(TAtlasOverviewTextId.OverviewBreakpoint))];
    end;
  end;
end;

/// <summary>Lesezeichen eines Moduls (#1455), sonst die Lesezeichen 0–9 der IDE.</summary>
function BookmarkMarks(const AView: IOTAEditView; const AFileName: string): TAtlasOverviewMarks;
var
  mBookmark: TOTACharPos;
  mIndex: Integer;
begin
  if ModuleBookmarks(AFileName, Result) then
  begin
    Exit;
  end;
  Result := nil;
  for mIndex := 0 to cBookmarkCount - 1 do
  begin
    mBookmark := AView.BookmarkPos[mIndex];
    if mBookmark.Line > 0 then
    begin
      Result := Result + [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Bookmark, mBookmark.Line - 1, 1,
        TAtlasOverviewTexts.Fmt(TAtlasOverviewTextId.OverviewBookmark, [mIndex]))];
    end;
  end;
end;

{ TAtlasIdeOverviewMarks }

class procedure TAtlasIdeOverviewMarks.Install(const AModuleBookmarks: TAtlasOverviewModuleBookmarks;
  const AProblems: IAtlasProblemStore; const ALineChanges: IAtlasLineChangesLookup);
begin
  FModuleBookmarks := AModuleBookmarks;
  FProblems := AProblems;
  FLineChanges := ALineChanges;
end;

class procedure TAtlasIdeOverviewMarks.Uninstall;
begin
  FModuleBookmarks := nil;
  FProblems := nil;
  FLineChanges := nil;
end;

class function TAtlasIdeOverviewMarks.Collect(const AView: IOTAEditView; ALineCount: Integer;
  AKinds: TAtlasOverviewKinds; const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks;
var
  mFileName: string;
begin
  Result := nil;
  mFileName := AView.Buffer.FileName;
  if TAtlasOverviewKind.Diagnostics in AKinds then
  begin
    Result := Result + DiagnosticMarks(mFileName);
  end;
  if (TAtlasOverviewKind.Search in AKinds) and (ASearchTerm <> '') then
  begin
    Result := Result + SearchMarks(ASearchTerm, ASearchLines);
  end;
  if TAtlasOverviewKind.Changes in AKinds then
  begin
    Result := Result + ChangeMarks(mFileName, ALineCount);
  end;
  if TAtlasOverviewKind.Breakpoints in AKinds then
  begin
    Result := Result + BreakpointMarks(mFileName);
  end;
  if TAtlasOverviewKind.Bookmarks in AKinds then
  begin
    Result := Result + BookmarkMarks(AView, mFileName);
  end;
  if TAtlasOverviewKind.Cursor in AKinds then
  begin
    Result := Result + [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Cursor, AView.CursorPos.Line - 1, 1,
      TAtlasOverviewTexts.Text(TAtlasOverviewTextId.OverviewCursor))];
  end;
end;

end.
