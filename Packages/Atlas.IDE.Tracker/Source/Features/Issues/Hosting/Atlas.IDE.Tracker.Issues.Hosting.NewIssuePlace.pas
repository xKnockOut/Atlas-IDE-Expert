/// <summary>Editorseite von „Issue anlegen …“: Datei, Zeile, Methode und Auswahl lesen und eine Zeile
/// ersetzen.</summary>
/// <remarks>
/// Editorseite von „Issue anlegen …“ (#1268, aus Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue
/// gelöst, #1455): liest Datei, Zeile, Methode und Auswahl der aktiven
/// Editoransicht und ersetzt nach dem Anlegen eine Zeile. Ob und was geschrieben
/// wird (TODO ergänzen bzw. nach Rückfrage Kommentar anhängen), entscheidet die
/// Steuerung (Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue) über IAtlasNewIssueEditor.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssuePlace;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>IAtlasNewIssueEditor über die aktive Editoransicht der IDE.</summary>
  TAtlasNewIssueEditor = class(TInterfacedObject, IAtlasNewIssueEditor)
  public
    /// <inheritdoc/>
    function Capture(out APlace: TAtlasNewIssuePlace; out AContext: TAtlasNewIssueContext): Boolean;
    /// <inheritdoc/>
    function LineAt(const APlace: TAtlasNewIssuePlace; out ALine: string): Boolean;
    /// <inheritdoc/>
    function WriteLine(const APlace: TAtlasNewIssuePlace; const ANew: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.Text.PathKeys,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot;

/// <summary>Aktive Ansicht, wenn dort noch die Datei von APlace offen ist; nil sonst.</summary>
function ViewOf(const APlace: TAtlasNewIssuePlace): IOTAEditView;
begin
  Result := nil;
  if APlace.Valid then
  begin
    Result := TAtlasEditorBuffer.ActiveView;
  end;
  if (Result <> nil) and not TPathKeys.Same(Result.Buffer.FileName, APlace.FileName) then
  begin
    Result := nil;
  end;
end;

{ TAtlasNewIssueEditor }

function TAtlasNewIssueEditor.Capture(out APlace: TAtlasNewIssuePlace; out AContext: TAtlasNewIssueContext): Boolean;
var
  mView: IOTAEditView;
  mText: string;
  mBlock: IOTAEditBlock;
begin
  APlace := TAtlasNewIssuePlace.None;
  AContext := TAtlasNewIssueContext.Empty;
  mView := TAtlasEditorBuffer.ActiveView;
  Result := mView <> nil;
  if not Result then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  AContext.FileName := mView.Buffer.FileName;
  AContext.Line := mView.CursorPos.Line;
  AContext.Lines := TTextLines.SplitLines(mText);
  AContext.Method := TAtlasMethodToggle.MethodNameAt(mText, AContext.Line);
  mBlock := mView.Block;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) then
  begin
    AContext.Selection := mBlock.Text;
    AContext.SelectionLine := mBlock.StartingRow;
  end;
  APlace.Valid := True;
  APlace.FileName := AContext.FileName;
  APlace.Line := AContext.Line;
  if (AContext.Line >= 1) and (AContext.Line <= Length(AContext.Lines)) then
  begin
    APlace.LineText := AContext.Lines[AContext.Line - 1];
  end;
end;

function TAtlasNewIssueEditor.LineAt(const APlace: TAtlasNewIssuePlace; out ALine: string): Boolean;
var
  mView: IOTAEditView;
begin
  ALine := '';
  mView := ViewOf(APlace);
  Result := mView <> nil;
  if Result then
  begin
    ALine := TAtlasEditorBuffer.LineText(mView, APlace.Line);
  end;
end;

function TAtlasNewIssueEditor.WriteLine(const APlace: TAtlasNewIssuePlace; const ANew: string): Boolean;
var
  mView: IOTAEditView;
  mText: string;
  mFrom, mTill: Integer;
begin
  Result := False;
  mView := ViewOf(APlace);
  if (mView = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mFrom := TAtlasEditorBuffer.CharOffset(mText, APlace.Line - 1, 0);
  mTill := TAtlasEditorBuffer.CharOffset(mText, APlace.Line - 1, MaxInt div 2);
  TAtlasEditorSnapshots.ReplaceText(mView.Buffer, mText, mFrom, Max(0, mTill - mFrom), ANew);
  mView.Paint;
  Result := True;
end;

end.
