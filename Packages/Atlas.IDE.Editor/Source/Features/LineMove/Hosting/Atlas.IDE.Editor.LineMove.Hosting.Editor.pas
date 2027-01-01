/// <summary>Zeilen und Blöcke im Editor verschieben und duplizieren.</summary>
/// <remarks>
/// Zeilen und Blöcke verschieben und duplizieren (#634) im Editor: Alt+↑/↓
/// verschiebt die Cursorzeile bzw. alle von der Markierung berührten Zeilen,
/// Umschalt+Alt+↑/↓ dupliziert sie darüber bzw. darunter. Auf einem
/// Methodenkopf ohne Markierung wandert die ganze Methode. Was sich ändert,
/// berechnet Atlas.Plugin.Editor.LineMove; hier bleiben Puffer, Cursor und
/// Markierung.
/// - Eine Änderung ist ein Schreiber der IDE (CreateUndoableWriter), also ein
///   Rückgängig-Schritt. Folgt ein Tastendruck direkt auf den vorigen (dieselbe
///   Datei, seither nichts geändert, Cursor noch dort, wo Atlas ihn hingesetzt
///   hat), nimmt Atlas den vorigen Schritt zurück und schreibt die ganze Folge
///   neu: Strg+Z nimmt sie auf einmal zurück. Stimmt der Text nach dem
///   Zurücknehmen nicht, stellt Atlas ihn wieder her und schreibt einen eigenen
///   Schritt.
/// - Cursor und Markierung wandern mit dem Block, um den geänderten Einzug
///   verschoben; Einrückungsweite ist der Blockeinzug der IDE.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.LineMove.Hosting.Editor;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineMove;

type
  /// <summary>Verschieben und Duplizieren im oberen Editor; kennt die laufende Folge von Tastendrücken.</summary>
  TAtlasIdeLineMove = class
  private type
    /// <summary>Laufende Folge: Datei, Text vor dem ersten und nach dem letzten Schritt, Cursor danach.</summary>
    TSeries = record
      FileName: string;
      Before: string;
      After: string;
      CursorLine: Integer;
      CursorColumn: Integer;
    end;
  private
    FMessage: TProc<string>;
    FSeries: TSeries;
  public
    /// <summary>AMessage zeigt eine Zeile in der Meldungsansicht.</summary>
    constructor Create(const AMessage: TProc<string>);
    /// <summary>keys.moveLines an (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Verschiebt bzw. dupliziert im oberen Editor.</summary>
    procedure Run(AKind: TAtlasLineMoveKind);
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.LineMove.Hosting.Texts,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Navigation;

function PositionOf(const ALines: TArray<string>; ARow, AColumn, ATabWidth: Integer): TLspTextPosition;
var
  mLineText: string;
begin
  mLineText := '';
  if (ARow >= 1) and (ARow <= Length(ALines)) then
  begin
    mLineText := ALines[ARow - 1];
  end;
  Result.Line := ARow - 1;
  Result.Character := TLspSession.ColumnToIndex(mLineText, AColumn, ATabWidth);
end;

/// <summary>Neue Stelle einer Markierungsgrenze: im Block mit ihm, das Ende am Zeilenanfang dahinter hinter den
/// neuen Block.</summary>
function Mapped(const AMove: TAtlasLineMove; const APosition: TLspTextPosition; ALast: Integer): TLspTextPosition;
begin
  Result := APosition;
  if APosition.Line > ALast then
  begin
    Result.Line := AMove.LastLine + 1;
    Exit;
  end;
  TAtlasLineMover.MapPosition(AMove, Result.Line, Result.Character);
end;

type
  /// <summary>Stand im Editor beim Tastendruck: Text, Cursor, Markierung und die berührten Zeilen.</summary>
  TMoveState = record
    Text: string;
    LineBreak: string;
    Lines: TArray<string>;
    TabWidth: Integer;
    Cursor: TOTAEditPos;
    CursorAt: TLspTextPosition;
    SelectionStart: TLspTextPosition;
    SelectionEnd: TLspTextPosition;
    HasSelection: Boolean;
    First: Integer;
    Last: Integer;
    /// <summary>Zeile der Methode, die ohne Markierung ganz wandert; -1 mit Markierung.</summary>
    MethodLine: Integer;
  end;

function ReadState(const AView: IOTAEditView): TMoveState;
var
  mBlock: IOTAEditBlock;
begin
  Result.Text := TAtlasEditorBuffer.Text(AView.Buffer);
  Result.LineBreak := #10;
  if Pos(#13#10, Result.Text) > 0 then
  begin
    Result.LineBreak := #13#10;
  end;
  Result.Lines := Result.Text.Split([#13#10, #10]);
  Result.TabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  Result.Cursor := AView.CursorPos;
  Result.CursorAt := PositionOf(Result.Lines, Result.Cursor.Line, Result.Cursor.Col, Result.TabWidth);
  mBlock := AView.Block;
  Result.HasSelection := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0);
  Result.SelectionStart := Result.CursorAt;
  Result.SelectionEnd := Result.CursorAt;
  Result.MethodLine := Result.CursorAt.Line;
  if Result.HasSelection then
  begin
    Result.SelectionStart := PositionOf(Result.Lines, mBlock.StartingRow, mBlock.StartingColumn, Result.TabWidth);
    Result.SelectionEnd := PositionOf(Result.Lines, mBlock.EndingRow, mBlock.EndingColumn, Result.TabWidth);
    Result.MethodLine := -1;
  end;
  Result.First := Result.SelectionStart.Line;
  Result.Last := Result.SelectionEnd.Line;
  // Eine Markierung, die am Anfang einer Zeile endet, berührt diese Zeile nicht.
  if Result.HasSelection and (Result.Last > Result.First) and (Result.SelectionEnd.Character = 0) then
  begin
    Dec(Result.Last);
  end;
end;

/// <summary>Text, auf den der Schritt geschrieben wird. Direkt auf den vorigen Schritt ASeries: diesen zurücknehmen,
/// damit die ganze Folge ein Schritt wird. False, wenn sich der Stand danach nicht wiederherstellen lässt.</summary>
function Rewind(const ABuffer: IOTAEditBuffer; const ASeries: TAtlasIdeLineMove.TSeries; const AState: TMoveState;
  out ABefore: string): Boolean;
begin
  ABefore := AState.Text;
  Result := True;
  if not TPathKeys.Same(ASeries.FileName, ABuffer.FileName) or (AState.Text <> ASeries.After) or
    (AState.Cursor.Line <> ASeries.CursorLine) or (AState.Cursor.Col <> ASeries.CursorColumn) then
  begin
    Exit;
  end;
  if ABuffer.Undo and (TAtlasEditorBuffer.Text(ABuffer) = ASeries.Before) then
  begin
    ABefore := ASeries.Before;
    Exit;
  end;
  if TAtlasEditorBuffer.Text(ABuffer) <> AState.Text then
  begin
    ABuffer.Redo;
  end;
  // Lässt sich der Stand nicht wiederherstellen, lieber nichts ändern.
  Result := TAtlasEditorBuffer.Text(ABuffer) = AState.Text;
end;

/// <summary>Cursor und Markierung wandern mit dem Block.</summary>
procedure PlaceCursor(const AView: IOTAEditView; const AMove: TAtlasLineMove; const ANewLines: TArray<string>;
  const AState: TMoveState);
begin
  if not AState.HasSelection then
  begin
    AView.CursorPos := TAtlasIdeNavigation.EditPosOf(ANewLines, Mapped(AMove, AState.CursorAt, AState.Last),
      AState.TabWidth);
    Exit;
  end;
  AView.Block.Style := btNonInclusive;
  AView.CursorPos := TAtlasIdeNavigation.EditPosOf(ANewLines, Mapped(AMove, AState.SelectionStart, AState.Last),
    AState.TabWidth);
  AView.Block.BeginBlock;
  AView.CursorPos := TAtlasIdeNavigation.EditPosOf(ANewLines, Mapped(AMove, AState.SelectionEnd, AState.Last),
    AState.TabWidth);
  AView.Block.EndBlock;
end;

{ TAtlasIdeLineMove }

constructor TAtlasIdeLineMove.Create(const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := AMessage;
end;

class function TAtlasIdeLineMove.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.MoveLines;
end;

procedure TAtlasIdeLineMove.Run(AKind: TAtlasLineMoveKind);
var
  mView: IOTAEditView;
  mState: TMoveState;
  mBefore: string;
  mNewLines: TArray<string>;
  mMove: TAtlasLineMove;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not Enabled or (mView = nil) or (mView.Buffer = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mState := ReadState(mView);
  if not TAtlasLineMover.Compute(mState.Text, TAtlasLineSelection.Create(mState.First, mState.Last,
    mState.MethodLine), AKind, TAtlasEditorBuffer.BlockIndent(mView.Buffer), mMove) then
  begin
    if mMove.Method and Assigned(FMessage) then
    begin
      FMessage(TAtlasLineMoveTexts.Text(TAtlasLineMoveTextId.NoNeighbour));
    end;
    Exit;
  end;
  mNewLines := TAtlasLineMover.Apply(mState.Lines, mMove);
  if not Rewind(mView.Buffer, FSeries, mState, mBefore) then
  begin
    FSeries.FileName := '';
    Exit;
  end;
  TAtlasEditorSnapshots.WriteDifference(mView.Buffer, mBefore, string.Join(mState.LineBreak, mNewLines));
  PlaceCursor(mView, mMove, mNewLines, mState);
  mView.MoveViewToCursor;
  mView.Paint;
  FSeries.FileName := mView.Buffer.FileName;
  FSeries.Before := mBefore;
  FSeries.After := TAtlasEditorBuffer.Text(mView.Buffer);
  FSeries.CursorLine := mView.CursorPos.Line;
  FSeries.CursorColumn := mView.CursorPos.Col;
end;

end.
