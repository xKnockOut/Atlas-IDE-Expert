/// <summary>Dienste von Base für die Notizen und Lesezeichen, zusammengestellt als TAtlasMarksBase.</summary>
/// <remarks>
/// Dienste von Base für die Notizen und Lesezeichen (#545, #622, #1104):
/// Meldungsansicht, Statusfeld der schnellen Lesezeichen, aktueller Text einer
/// Datei, angeklickte Zeile der Rinne, Neuzeichnen der Rinne, Sprung mit
/// Navigationsverlauf, Popup-Bereich, ausgeblendete Elemente der Spalte und das
/// Projekt einer Datei (Code-Rundgänge, #2551), für die Notizen auch die
/// Symbolsuche des Servers (#3334), dazu die Wurzeln der IDE für $(Name) in
/// gespeicherten Pfaden (#3337). Die
/// Shell holt sie hier aus Base und reicht sie als TAtlasMarksBase an die
/// Features; die Liste im Ergebnisfenster kommt als IAtlasResultsItems aus der
/// Registry.</remarks>
unit Atlas.IDE.Bookmarks.Shell.BaseServices;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract;

/// <summary>Dienste von Base für die Lesezeichen und Notizen.</summary>
function BookmarksBaseServices: TAtlasMarksBase;
/// <summary>Wie BookmarksBaseServices, dazu die Suche nach umgezogenen Methoden (#3334), deren Antwort nur kommt,
/// solange AScope offen ist, und das Weitergeben von Notizen (#3336).</summary>
function NotesBaseServices(const AScope: IAtlasModuleScope): TAtlasMarksBase;
/// <summary>Gibt den Notizen und Lesezeichen die Wurzeln der laufenden IDE und ihres Bibliothekspfads (#3337); vor dem
/// ersten Lesen aufrufen.</summary>
procedure UseIdePathRoots;
/// <summary>Liste im Ergebnisfenster von Base; nil, solange keiner sie anbietet.</summary>
function BaseResultsItems: IAtlasResultsItems;
/// <summary>Hinweis der schnellen Lesezeichen im Statusfeld entfernen.</summary>
procedure ClearQuickStatus;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.Elements,
  Atlas.IDE.Base.Platform.GutterMarks,
  Atlas.IDE.Base.Platform.Projects.Roots,
  Atlas.IDE.Base.Platform.WorkspaceEdit,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Bookmarks.Marks.Paths,
  Atlas.IDE.Bookmarks.Shell.NoteChecks,
  Atlas.IDE.Bookmarks.Shell.NoteHandoffs,
  Atlas.IDE.Bookmarks.Shell.NoteMoves;

const
  /// <summary>Feld der schnellen Lesezeichen im Atlas-Statusfeld (#1104).</summary>
  cQuickBookmarksExtra = 'quickBookmarks';

procedure QuickStatus(AText: string);
begin
  TAtlasIdeHost.SetStatusExtra(cQuickBookmarksExtra, AText);
end;

function CurrentText(AFileName: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
end;

function TakeLine(const AFileName: string; out ALine: Integer): Boolean;
begin
  Result := TAtlasIdeGutterMarks.TakeLine(AFileName, ALine);
end;

procedure InvalidateGutter;
begin
  TAtlasIdeGutterMarks.Invalidate;
end;

procedure OpenAt(const AFileName: string; ALine: Integer);
begin
  TAtlasIdeResults.Open(AFileName, ALine, 0);
end;

procedure OpenAtColumn(const AFileName: string; ALine, AColumn: Integer);
begin
  TAtlasIdeResults.Open(AFileName, ALine, AColumn);
end;

procedure StatusItem(AExtra: TAtlasStatusExtra);
begin
  TAtlasIdeHost.SetStatusItem(AExtra);
end;

function PopupArea: TRect;
begin
  Result := TAtlasIdeHost.PopupArea;
end;

function QuickHidden(const AFileName, ALineText: string): Boolean;
begin
  Result := TAtlasIdeElements.Hidden(TAtlasDrawnElement.QuickBookmarks, AFileName, ALineText);
end;

procedure QuickPainted(const AFileName: string; ALine: Integer; const ALineText: string; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  TAtlasIdeElements.Painted(TAtlasIdeElements.Target(TAtlasDrawnElement.QuickBookmarks, AFileName, ALine,
    ALineText), ARect, ATopRow, ALineHeight);
end;

/// <summary>Projekt der Datei, sonst das aktive Projekt.</summary>
function ProjectOf(const AFileName: string): string;
begin
  Result := '';
  if AFileName <> '' then
  begin
    Result := TAtlasIdeFiles.ProjectOfFile(AFileName);
  end;
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
end;

function BookmarksBaseServices: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.Message := TAtlasIdeHost.Messages();
  // Hinweise der schnellen Lesezeichen (#1104) im Statusfeld.
  Result.Status := QuickStatus;
  Result.CurrentText := CurrentText;
  Result.TakeLine := TakeLine;
  Result.InvalidateGutter := InvalidateGutter;
  Result.Open := OpenAt;
  Result.PopupArea := PopupArea;
  Result.ElementHidden := QuickHidden;
  Result.ElementPainted := QuickPainted;
  // Ortsstapel (#2563): Sprung mit Spalte und eigenes Feld im Statusfeld.
  Result.OpenAt := OpenAtColumn;
  Result.StatusItem := StatusItem;
  // Erinnerungen an Notizen (#2553): Tracker und Versionsverwaltung über die Verträge von Base.
  Result.IssueCheck := NoteIssueCheck;
  Result.BranchCheck := NoteBranchCheck;
  // Code-Rundgänge (#2551): Ablage neben der Projektdatei.
  Result.ProjectOf := ProjectOf;
end;

function NotesBaseServices(const AScope: IAtlasModuleScope): TAtlasMarksBase;
begin
  Result := BookmarksBaseServices;
  Result.FindMethod :=
    function(const AMethod: string; const ADone: TProc<TArray<string>>): Boolean
    begin
      Result := FindMovedMethod(AScope, AMethod, ADone);
    end;
  Result.InsertLines := InsertNoteLines;
  Result.Handoff := NoteTracker;
  Result.ActiveIssue := NoteActiveIssue;
end;

procedure UseIdePathRoots;
begin
  TAtlasMarkPaths.Use(TAtlasIdePathRoots.Read);
end;

function BaseResultsItems: IAtlasResultsItems;
var
  mFound: IInterface;
begin
  Result := nil;
  for mFound in AtlasModuleRegistry.FindAll(IAtlasResultsItems) do
  begin
    if Supports(mFound, IAtlasResultsItems, Result) then
    begin
      Exit;
    end;
  end;
end;

procedure ClearQuickStatus;
begin
  QuickStatus('');
end;

end.
