/// <summary>Weitergeben von Notizen: Einfügen in den Code und der Tracker aus einem anderen Modul.</summary>
/// <remarks>
/// Dienste für das Weitergeben einer Notiz (#3336), die die Shell über TAtlasMarksBase an die Notizen reicht:
/// - Zeilen einfügen über TAtlasIdeWorkspaceEdit: eine nicht geöffnete Datei wird im Editor geöffnet, die Einfügung ist
///   ein Schritt zum Rückgängigmachen und steht im Änderungsprotokoll;
/// - Tracker (IAtlasIssueHandoff) und aktives Issue (IAtlasIssueWorkSource) über die Verträge von Base (Modulregeln 6
///   und 9), bei jedem Aufruf neu gesucht: Das Modul kann jederzeit kommen und gehen.</remarks>
unit Atlas.IDE.Bookmarks.Shell.NoteHandoffs;

interface

uses
  Atlas.IDE.Base.Foundation.IssueHandoff;

/// <summary>Fügt ALines als ganze Zeilen vor Zeile ALine (0-basiert) von AFileName ein; '' bei Erfolg, sonst der
/// Grund.</summary>
function InsertNoteLines(const AFileName: string; ALine: Integer; const ALines: TArray<string>): string;
/// <summary>Tracker, der Notizen annimmt; nil ohne Tracker-Modul.</summary>
function NoteTracker: IAtlasIssueHandoff;
/// <summary>Kennung des aktiven Issues von AProject; '' ohne.</summary>
function NoteActiveIssue(AProject: string): string;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.IDE.Bookmarks.Marks.Texts;

function InsertNoteLines(const AFileName: string; ALine: Integer; const ALines: TArray<string>): string;
var
  mEdit: TLspTextEdit;
  mFile: TLspFileEdits;
  mWorkspace: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspTextEdit);
  mEdit.StartPos := TLspTextPosition.Create(ALine, 0);
  mEdit.EndPos := mEdit.StartPos;
  mEdit.NewText := string.Join(sLineBreak, ALines) + sLineBreak;
  mFile := Default(TLspFileEdits);
  mFile.FileName := AFileName;
  mFile.Edits := [mEdit];
  mWorkspace := Default(TLspWorkspaceEdit);
  mWorkspace.Files := [mFile];
  Result := TAtlasIdeWorkspaceEdit.Apply(mWorkspace, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesTodo)).Error;
end;

function NoteTracker: IAtlasIssueHandoff;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueHandoff, Result) then
  begin
    Result := nil;
  end;
end;

function NoteActiveIssue(AProject: string): string;
var
  mSource: IAtlasIssueWorkSource;
  mIssue: TAtlasIssueWorkIssue;
begin
  Result := '';
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueWorkSource, mSource) and
    mSource.ActiveIssue(AProject, mIssue) then
  begin
    Result := mIssue.Key;
  end;
end;

end.
