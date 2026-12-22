/// <summary>Gezeichnete Marken der Rinne je Editorzeile: Treffer eines Klicks und sichtbare Zeilen eines
/// Blocks.</summary>
/// <remarks>
/// Marken der Änderungen (#507) an ihrer Stelle im Editor: gemerkt beim Zeichnen, gefragt beim Klick und für die Lage des
/// Inline-Diffs (#898). Eine Marke gilt nur, solange die oberste Zeile dieselbe ist wie beim Zeichnen; nach dem Bildlauf
/// zeichnet die IDE jede sichtbare Zeile neu. Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows;

interface

uses
  System.Types,
  System.Generics.Collections;

type
  /// <summary>Gezeichnete Marke einer Rinnenzeile (Koordinaten des Editors).</summary>
  TAtlasMarkRow = record
    FileName: string;
    /// <summary>Zeile im Puffer, 0-basiert.</summary>
    Line: Integer;
    /// <summary>Änderung der Marke.</summary>
    Change: Integer;
    /// <summary>Fläche, die einen Klick annimmt; so hoch wie die Zeile.</summary>
    Rect: TRect;
    /// <summary>Oberste Zeile des Editors beim Zeichnen.</summary>
    TopRow: Integer;
    /// <summary>Codefläche der Zeile rechts neben der Rinne.</summary>
    Code: TRect;
    /// <summary>Linke Kante der ersten Spalte; nach waagrechtem Bildlauf links von Code.</summary>
    TextLeft: Integer;
    /// <summary>Fenster des Editors.</summary>
    Wnd: THandle;
  end;

  /// <summary>Sichtbare Zeilen eines Blocks im Editor.</summary>
  TAtlasMarkBlock = record
    /// <summary>Fenster des Editors.</summary>
    Wnd: THandle;
    /// <summary>Oberkante der ersten und Unterkante der letzten sichtbaren Zeile.</summary>
    Top, Bottom: Integer;
    /// <summary>Höhe einer Zeile.</summary>
    RowHeight: Integer;
    /// <summary>Codefläche rechts neben der Rinne.</summary>
    CodeLeft, CodeRight: Integer;
    /// <summary>Linke Kante der ersten Spalte.</summary>
    TextLeft: Integer;
    /// <summary>Steht der Block an derselben Stelle wie AOther?</summary>
    function SameAs(const AOther: TAtlasMarkBlock): Boolean;
  end;

  /// <summary>Marken je Editorzeile.</summary>
  TAtlasLineMarkRows = class
  private
    FItems: TDictionary<Integer, TAtlasMarkRow>;
  public
    /// <summary>Ohne Marken.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Merkt die Marke ARow der Editorzeile AEditorLine; ersetzt die vorige.</summary>
    procedure Put(AEditorLine: Integer; const ARow: TAtlasMarkRow);
    /// <summary>Die Editorzeile AEditorLine hat keine Marke mehr.</summary>
    procedure Remove(AEditorLine: Integer);
    /// <summary>Vergisst alle Marken.</summary>
    procedure Clear;
    /// <summary>Marke unter AX, AY; False ohne.</summary>
    function At(AX, AY: Integer; out ARow: TAtlasMarkRow): Boolean;
    /// <summary>Sichtbare Zeilen der Änderung AChange, solange ATopRow die oberste Zeile ist; False, wenn keine im Bild
    /// ist.</summary>
    function Block(AChange, ATopRow: Integer; out ABlock: TAtlasMarkBlock): Boolean;
  end;

implementation

uses
  System.Math;

{ TAtlasMarkBlock }

function TAtlasMarkBlock.SameAs(const AOther: TAtlasMarkBlock): Boolean;
begin
  Result := (Wnd = AOther.Wnd) and (Top = AOther.Top) and (Bottom = AOther.Bottom) and
    (RowHeight = AOther.RowHeight) and (CodeLeft = AOther.CodeLeft) and (CodeRight = AOther.CodeRight) and
    (TextLeft = AOther.TextLeft);
end;

{ TAtlasLineMarkRows }

constructor TAtlasLineMarkRows.Create;
begin
  inherited Create;
  FItems := TDictionary<Integer, TAtlasMarkRow>.Create;
end;

destructor TAtlasLineMarkRows.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TAtlasLineMarkRows.Put(AEditorLine: Integer; const ARow: TAtlasMarkRow);
begin
  FItems.AddOrSetValue(AEditorLine, ARow);
end;

procedure TAtlasLineMarkRows.Remove(AEditorLine: Integer);
begin
  FItems.Remove(AEditorLine);
end;

procedure TAtlasLineMarkRows.Clear;
begin
  FItems.Clear;
end;

function TAtlasLineMarkRows.At(AX, AY: Integer; out ARow: TAtlasMarkRow): Boolean;
var
  mRow: TAtlasMarkRow;
begin
  ARow := Default(TAtlasMarkRow);
  Result := False;
  for mRow in FItems.Values do
  begin
    if not Result and mRow.Rect.Contains(Point(AX, AY)) then
    begin
      ARow := mRow;
      Result := True;
    end;
  end;
end;

function TAtlasLineMarkRows.Block(AChange, ATopRow: Integer; out ABlock: TAtlasMarkBlock): Boolean;
var
  mRow: TAtlasMarkRow;
begin
  ABlock := Default(TAtlasMarkBlock);
  Result := False;
  for mRow in FItems.Values do
  begin
    if (mRow.Change = AChange) and (mRow.TopRow = ATopRow) then
    begin
      if not Result then
      begin
        ABlock.Wnd := mRow.Wnd;
        ABlock.Top := mRow.Rect.Top;
        ABlock.Bottom := mRow.Rect.Bottom;
        ABlock.RowHeight := mRow.Rect.Height;
        ABlock.CodeLeft := mRow.Code.Left;
        ABlock.CodeRight := mRow.Code.Right;
        ABlock.TextLeft := mRow.TextLeft;
      end;
      ABlock.Top := Min(ABlock.Top, mRow.Rect.Top);
      ABlock.Bottom := Max(ABlock.Bottom, mRow.Rect.Bottom);
      Result := True;
    end;
  end;
end;

end.
