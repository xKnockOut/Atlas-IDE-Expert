/// <summary>IAtlasEditSurface über eine Editoransicht der IDE: Text, Cursor, Markierung, Ersetzungen und
/// Rückgängig.</summary>
/// <remarks>
/// IAtlasEditSurface über eine Ansicht der IDE (IOTAEditView und ihr
/// IOTAEditBuffer): Text, Cursor und Markierung lesen und setzen, Ersetzungen mit
/// einem Schreiber (ein Rückgängig-Schritt) schreiben, Rückgängig und
/// Wiederholen des Puffers. Zeichen werden mit der Tabulatorweite des Puffers
/// in Spalten der IDE umgerechnet. Erzeugt nur die Kompositionswurzel: Mehrfachcursor und
/// „Bezeichner mitziehen“ bekommen Wrap als TAtlasEditSurfaceFactory. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditSurface;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Editor.Contract;

type
  TAtlasIdeEditSurface = class(TInterfacedObject, IAtlasEditSurface)
  private
    FView: IOTAEditView;
    /// <summary>Cursor auf Zeile ALine, Zeichen ACharacter, ohne die Markierung anzufassen.</summary>
    procedure PlaceCursor(ALine, ACharacter: Integer);
  public
    /// <summary>AView hat einen Puffer (Wrap prüft das).</summary>
    constructor Create(const AView: IOTAEditView);
    /// <summary>Puffer der Ansicht AView; nil ohne Ansicht oder Puffer.</summary>
    class function Wrap(const AView: IOTAEditView): IAtlasEditSurface; static;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function IsReadOnly: Boolean;
    /// <inheritdoc/>
    function IsModified: Boolean;
    /// <inheritdoc/>
    function TabWidth: Integer;
    /// <inheritdoc/>
    function Text: string;
    /// <inheritdoc/>
    function LineText(ALine: Integer): string;
    /// <inheritdoc/>
    function HasSelection: Boolean;
    /// <inheritdoc/>
    procedure ReadCaret(out ALine, ACharacter: Integer);
    /// <inheritdoc/>
    procedure WriteCaret(ALine, ACharacter: Integer);
    /// <inheritdoc/>
    procedure ReadSelection(out AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
    /// <inheritdoc/>
    procedure WriteSelection(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
    /// <inheritdoc/>
    procedure Reveal(ALine: Integer);
    /// <inheritdoc/>
    procedure Paint;
    /// <inheritdoc/>
    procedure Write(const ABase: string; const AEdits: TAtlasTextEdits);
    /// <inheritdoc/>
    function Undo: Boolean;
    /// <inheritdoc/>
    function Redo: Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot;

{ TAtlasIdeEditSurface }

constructor TAtlasIdeEditSurface.Create(const AView: IOTAEditView);
begin
  inherited Create;
  FView := AView;
end;

class function TAtlasIdeEditSurface.Wrap(const AView: IOTAEditView): IAtlasEditSurface;
begin
  Result := nil;
  if (AView <> nil) and (AView.Buffer <> nil) then
  begin
    Result := TAtlasIdeEditSurface.Create(AView);
  end;
end;

function TAtlasIdeEditSurface.FileName: string;
begin
  Result := FView.Buffer.FileName;
end;

function TAtlasIdeEditSurface.IsReadOnly: Boolean;
begin
  Result := FView.Buffer.IsReadOnly;
end;

function TAtlasIdeEditSurface.IsModified: Boolean;
begin
  Result := FView.Buffer.IsModified;
end;

function TAtlasIdeEditSurface.TabWidth: Integer;
begin
  Result := TAtlasEditorBuffer.TabWidth(FView.Buffer);
end;

function TAtlasIdeEditSurface.Text: string;
begin
  Result := TAtlasEditorBuffer.Text(FView.Buffer);
end;

function TAtlasIdeEditSurface.LineText(ALine: Integer): string;
begin
  Result := TAtlasEditorBuffer.LineText(FView, ALine + 1);
end;

function TAtlasIdeEditSurface.HasSelection: Boolean;
var
  mBlock: IOTAEditBlock;
begin
  mBlock := FView.Block;
  Result := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0);
end;

procedure TAtlasIdeEditSurface.ReadCaret(out ALine, ACharacter: Integer);
var
  mCursor: TOTAEditPos;
  mLineText: string;
begin
  mCursor := FView.CursorPos;
  ALine := Max(0, mCursor.Line - 1);
  mLineText := LineText(ALine);
  ACharacter := Min(TLspSession.ColumnToIndex(mLineText, mCursor.Col, TabWidth), Length(mLineText));
end;

procedure TAtlasIdeEditSurface.PlaceCursor(ALine, ACharacter: Integer);
var
  mPosition: TOTAEditPos;
begin
  mPosition.Line := ALine + 1;
  mPosition.Col := TLspSession.IndexToColumn(LineText(ALine), ACharacter, TabWidth);
  FView.CursorPos := mPosition;
end;

procedure TAtlasIdeEditSurface.WriteCaret(ALine, ACharacter: Integer);
begin
  FView.Block.Reset;
  PlaceCursor(ALine, ACharacter);
  FView.MoveViewToCursor;
  FView.Paint;
end;

procedure TAtlasIdeEditSurface.ReadSelection(out AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
var
  mBlock: IOTAEditBlock;
  mStartLine, mStartCharacter, mEndLine, mEndCharacter: Integer;
begin
  ReadCaret(ALine, ACharacter);
  AAnchorLine := ALine;
  AAnchorCharacter := ACharacter;
  mBlock := FView.Block;
  if (mBlock = nil) or not mBlock.IsValid or (mBlock.Size = 0) then
  begin
    Exit;
  end;
  mStartLine := mBlock.StartingRow - 1;
  mStartCharacter := TLspSession.ColumnToIndex(LineText(mStartLine), mBlock.StartingColumn, TabWidth);
  mEndLine := mBlock.EndingRow - 1;
  mEndCharacter := TLspSession.ColumnToIndex(LineText(mEndLine), mBlock.EndingColumn, TabWidth);
  // Der Anker ist das Ende, an dem der Cursor nicht steht.
  if (ALine = mStartLine) and (ACharacter = mStartCharacter) then
  begin
    AAnchorLine := mEndLine;
    AAnchorCharacter := mEndCharacter;
  end
  else
  begin
    AAnchorLine := mStartLine;
    AAnchorCharacter := mStartCharacter;
  end;
end;

procedure TAtlasIdeEditSurface.WriteSelection(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
begin
  if (AAnchorLine <> ALine) or (AAnchorCharacter <> ACharacter) then
  begin
    FView.Block.Style := btNonInclusive;
    PlaceCursor(AAnchorLine, AAnchorCharacter);
    FView.Block.BeginBlock;
    PlaceCursor(ALine, ACharacter);
    FView.Block.EndBlock;
  end
  else
  begin
    FView.Block.Reset;
    PlaceCursor(ALine, ACharacter);
  end;
  FView.MoveViewToCursor;
end;

procedure TAtlasIdeEditSurface.Reveal(ALine: Integer);
var
  mRows: Integer;
begin
  mRows := Max(1, FView.ViewSize.cy);
  if (ALine + 1 >= FView.TopRow) and (ALine + 1 < FView.TopRow + mRows) then
  begin
    Exit;
  end;
  FView.SetTopLeft(Max(1, ALine + 1 - mRows div 2), FView.LeftColumn);
end;

procedure TAtlasIdeEditSurface.Paint;
begin
  FView.Paint;
end;

procedure TAtlasIdeEditSurface.Write(const ABase: string; const AEdits: TAtlasTextEdits);
begin
  TAtlasEditorSnapshots.WriteEdits(FView.Buffer, ABase, AEdits);
end;

function TAtlasIdeEditSurface.Undo: Boolean;
begin
  Result := FView.Buffer.Undo;
end;

function TAtlasIdeEditSurface.Redo: Boolean;
begin
  Result := FView.Buffer.Redo;
end;

end.
