/// <summary>Gezeichnete Marken der Rinne je Editorzeile: Treffer eines Klicks und sichtbare Zeilen eines
/// Blocks.</summary>
/// <remarks>
/// Marken der Änderungen (#507) an ihrer Stelle im Editor: gemerkt beim Zeichnen, gefragt beim Klick und für die Lage
/// des Inline-Diffs (#898). Eine Marke gilt nur, solange die oberste Zeile dieselbe ist wie beim Zeichnen. Der Editor
/// verschiebt beim Bildlauf die gemalten Zeilen und zeichnet nur die neuen; wer die Marken zeichnet, lässt ihn danach
/// ganz neu zeichnen. Zeilen, die es nicht mehr gibt, zeichnet niemand: Vor einem vollen Neuzeichnen vergisst
/// ClearEditor die alten Marken. Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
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
    /// <summary>Für die Datei ausgeblendet: nur für die Lage des Blocks, ohne Klick.</summary>
    Hidden: Boolean;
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

  /// <summary>Marken je Editor und Editorzeile; dieselbe Datei kann in mehreren Editoren stehen.</summary>
  TAtlasLineMarkRows = class
  private
    /// <summary>Schlüssel aus KeyOf.</summary>
    FItems: TDictionary<Int64, TAtlasMarkRow>;
    /// <summary>Zeilenhöhe der gemerkten Marken je Fenster.</summary>
    FHeights: TDictionary<THandle, Integer>;
    /// <summary>Schlüssel der Editorzeile AEditorLine im Fenster AWnd.</summary>
    class function KeyOf(AWnd: THandle; AEditorLine: Integer): Int64; static;
    /// <summary>Editor, dessen Marken für die Änderung AChange zählen: AWnd, sonst der mit dem kleinsten Handle; 0
    /// ohne.</summary>
    function EditorWith(AWnd: THandle; AChange, ATopRow: Integer): THandle;
  public
    /// <summary>Ohne Marken.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Merkt die Marke ARow der Editorzeile AEditorLine von ARow.Wnd; ersetzt die vorige. Hat sich die
    /// Zeilenhöhe geändert (Schriftgröße), gelten die anderen Marken des Fensters nicht mehr.</summary>
    procedure Put(AEditorLine: Integer; const ARow: TAtlasMarkRow);
    /// <summary>Die Editorzeile AEditorLine von AWnd hat keine Marke mehr.</summary>
    procedure Remove(AWnd: THandle; AEditorLine: Integer);
    /// <summary>Vergisst alle Marken.</summary>
    procedure Clear;
    /// <summary>Vergisst die Marken des Fensters AWnd: Der Editor zeichnet sich ganz neu.</summary>
    procedure ClearEditor(AWnd: THandle);
    /// <summary>Sind Marken im Fenster AWnd gemerkt, seit es sich zuletzt ganz neu gezeichnet hat?</summary>
    function Holds(AWnd: THandle): Boolean;
    /// <summary>Marke unter AX, AY im Fenster AWnd, solange ATopRow seine oberste Zeile ist; False ohne.</summary>
    function At(AWnd: THandle; AX, AY, ATopRow: Integer; out ARow: TAtlasMarkRow): Boolean;
    /// <summary>Sichtbare Zeilen der Änderung AChange im Editor AWnd, solange ATopRow seine oberste Zeile ist; ohne
    /// Marken in AWnd die eines anderen Editors. False, wenn keine im Bild ist.</summary>
    function Block(AWnd: THandle; AChange, ATopRow: Integer; out ABlock: TAtlasMarkBlock): Boolean;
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
  FItems := TDictionary<Int64, TAtlasMarkRow>.Create;
  FHeights := TDictionary<THandle, Integer>.Create;
end;

destructor TAtlasLineMarkRows.Destroy;
begin
  FHeights.Free;
  FItems.Free;
  inherited Destroy;
end;

class function TAtlasLineMarkRows.KeyOf(AWnd: THandle; AEditorLine: Integer): Int64;
const
  cLineBits = 32;
begin
  // Fensterhandles haben auch unter Win64 nur 32 gültige Bit.
  Result := (Int64(AWnd and High(Cardinal)) shl cLineBits) or Cardinal(AEditorLine);
end;

procedure TAtlasLineMarkRows.Put(AEditorLine: Integer; const ARow: TAtlasMarkRow);
var
  mHeight: Integer;
begin
  if FHeights.TryGetValue(ARow.Wnd, mHeight) and (mHeight <> ARow.Rect.Height) then
  begin
    ClearEditor(ARow.Wnd);
  end;
  FHeights.AddOrSetValue(ARow.Wnd, ARow.Rect.Height);
  FItems.AddOrSetValue(KeyOf(ARow.Wnd, AEditorLine), ARow);
end;

procedure TAtlasLineMarkRows.Remove(AWnd: THandle; AEditorLine: Integer);
begin
  FItems.Remove(KeyOf(AWnd, AEditorLine));
end;

procedure TAtlasLineMarkRows.Clear;
begin
  FItems.Clear;
  FHeights.Clear;
end;

procedure TAtlasLineMarkRows.ClearEditor(AWnd: THandle);
var
  mKey: Int64;
begin
  for mKey in FItems.Keys.ToArray do
  begin
    if FItems[mKey].Wnd = AWnd then
    begin
      FItems.Remove(mKey);
    end;
  end;
  FHeights.Remove(AWnd);
end;

function TAtlasLineMarkRows.Holds(AWnd: THandle): Boolean;
begin
  Result := FHeights.ContainsKey(AWnd);
end;

function TAtlasLineMarkRows.At(AWnd: THandle; AX, AY, ATopRow: Integer; out ARow: TAtlasMarkRow): Boolean;
var
  mRow: TAtlasMarkRow;
begin
  ARow := Default(TAtlasMarkRow);
  Result := False;
  for mRow in FItems.Values do
  begin
    if not Result and (mRow.Wnd = AWnd) and (mRow.TopRow = ATopRow) and not mRow.Hidden and
      mRow.Rect.Contains(Point(AX, AY)) then
    begin
      ARow := mRow;
      Result := True;
    end;
  end;
end;

function TAtlasLineMarkRows.EditorWith(AWnd: THandle; AChange, ATopRow: Integer): THandle;
var
  mRow: TAtlasMarkRow;
begin
  Result := 0;
  for mRow in FItems.Values do
  begin
    if (mRow.Change <> AChange) or (mRow.TopRow <> ATopRow) then
    begin
      Continue;
    end;
    if mRow.Wnd = AWnd then
    begin
      Exit(AWnd);
    end;
    if (Result = 0) or (mRow.Wnd < Result) then
    begin
      Result := mRow.Wnd;
    end;
  end;
end;

function TAtlasLineMarkRows.Block(AWnd: THandle; AChange, ATopRow: Integer; out ABlock: TAtlasMarkBlock): Boolean;
var
  mRow: TAtlasMarkRow;
  mWnd: THandle;
begin
  mWnd := EditorWith(AWnd, AChange, ATopRow);
  ABlock := Default(TAtlasMarkBlock);
  Result := False;
  for mRow in FItems.Values do
  begin
    if (mRow.Change = AChange) and (mRow.TopRow = ATopRow) and (mRow.Wnd = mWnd) then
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
