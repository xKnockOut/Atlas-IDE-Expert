/// <summary>Marken der Übersichtsleiste und der Minimap aus der IDE einsammeln: Befunde, Suchtreffer,
/// Änderungen.</summary>
/// <remarks>
/// Gemeinsam für Übersichtsleiste (#519) und Minimap (#873): Befunde aus IAtlasProblemStore (ohne inaktive Zweige
/// und uses-Einträge), Treffer eines Suchtexts, Änderungen aus IAtlasLineChangesLookup (#507), Haltepunkte des
/// Debuggers, Lesezeichen eines Moduls (#1455) bzw. die Lesezeichen 0–9 der IDE und der Cursor. Das Objekt gehört der
/// Composition des Features; sie gibt ihm die Quellen und reicht es Leiste und Minimap. Nur im Hauptthread.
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
  /// <summary>Sammelt die Marken einer Ansicht aus ihren Quellen ein.</summary>
  TAtlasIdeOverviewMarks = class
  private
    FModuleBookmarks: TAtlasOverviewModuleBookmarks;
    FProblems: IAtlasProblemStore;
    FLineChanges: IAtlasLineChangesLookup;
    /// <summary>Eigene Lesezeichen eines Moduls für AFileName (#1455); False ohne Quelle oder ohne Lesezeichen.
    /// </summary>
    function ModuleBookmarks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
    /// <summary>Befunde der Datei ohne inaktive Zweige und uses-Einträge (die sind keine Befunde).</summary>
    function DiagnosticMarks(const AFileName: string): TAtlasOverviewMarks;
    /// <summary>Änderungen, wenn sie zum Stand mit ALineCount Zeilen gehören.</summary>
    function ChangeMarks(const AFileName: string; ALineCount: Integer): TAtlasOverviewMarks;
    /// <summary>Lesezeichen eines Moduls (#1455), sonst die Lesezeichen 0–9 der IDE.</summary>
    function BookmarkMarks(const AView: IOTAEditView; const AFileName: string): TAtlasOverviewMarks;
  public
    /// <summary>Quelle der Lesezeichen eines Moduls (#1455), der Befunde (AProblems) und der Änderungen
    /// (ALineChanges); jede darf nil sein, dann fehlen ihre Marken.</summary>
    constructor Create(const AModuleBookmarks: TAtlasOverviewModuleBookmarks; const AProblems: IAtlasProblemStore;
      const ALineChanges: IAtlasLineChangesLookup);
    /// <summary>Marken der Arten AKinds für AView (ALineCount Zeilen): Befunde, Treffer von ASearchTerm in den
    /// Zeilen ASearchLines, Änderungen, Haltepunkte, Lesezeichen, Cursor.</summary>
    function Collect(const AView: IOTAEditView; ALineCount: Integer; AKinds: TAtlasOverviewKinds;
      const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks;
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

/// <summary>Zeilen ASearchLines als Treffer von ASearchTerm.</summary>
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

/// <summary>Haltepunkte des Debuggers in AFileName.</summary>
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

{ TAtlasIdeOverviewMarks }

constructor TAtlasIdeOverviewMarks.Create(const AModuleBookmarks: TAtlasOverviewModuleBookmarks;
  const AProblems: IAtlasProblemStore; const ALineChanges: IAtlasLineChangesLookup);
begin
  inherited Create;
  FModuleBookmarks := AModuleBookmarks;
  FProblems := AProblems;
  FLineChanges := ALineChanges;
end;

function TAtlasIdeOverviewMarks.ModuleBookmarks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
begin
  AMarks := nil;
  Result := Assigned(FModuleBookmarks) and FModuleBookmarks(AFileName, AMarks);
end;

function TAtlasIdeOverviewMarks.DiagnosticMarks(const AFileName: string): TAtlasOverviewMarks;
begin
  Result := nil;
  if (FProblems <> nil) and FProblems.Available then
  begin
    Result := TAtlasOverview.ProblemMarks(FProblems.ForFile(AFileName));
  end;
end;

function TAtlasIdeOverviewMarks.ChangeMarks(const AFileName: string; ALineCount: Integer): TAtlasOverviewMarks;
var
  mLookup: IAtlasLineChanges;
  mChanges: TAtlasLineChangeList;
  mChange: TAtlasLineChange;
  mChangeLines: Integer;
begin
  Result := nil;
  mLookup := nil;
  if FLineChanges <> nil then
  begin
    mLookup := FLineChanges.Current;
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

function TAtlasIdeOverviewMarks.BookmarkMarks(const AView: IOTAEditView; const AFileName: string): TAtlasOverviewMarks;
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

function TAtlasIdeOverviewMarks.Collect(const AView: IOTAEditView; ALineCount: Integer;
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
