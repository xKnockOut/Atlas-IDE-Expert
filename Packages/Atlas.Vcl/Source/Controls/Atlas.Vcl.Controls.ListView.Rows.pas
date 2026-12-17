/// <summary>Ordnet Zeilen einer TAtlasListView über ihre Position beim Anfügen den Daten zu, auch nachdem per
/// Spaltenkopf sortiert wurde (#3878).</summary>
/// <remarks>
/// Zuordnung der Zeilen einer Liste zu ihren Daten über die Position beim
/// Anfügen (#3878), aus TAtlasListView gelöst: Nach dem Sortieren per
/// Spaltenkopf stimmt Item.Index nicht mehr mit der Position in den Daten
/// überein. Jede TAtlasListItem merkt sich beim Anfügen (Items.Add) ihre
/// Position; TAtlasListRows sucht, wählt und ändert Zeilen über diese Position,
/// für jede TListView (Felder vom Typ TListView, auch aus DFM-Frames: dort gilt
/// Index).</remarks>
unit Atlas.Vcl.Controls.ListView.Rows;

interface

uses
  System.Classes,
  Vcl.ComCtrls;

type
  /// <summary>Zeile, die ihre Position beim Anfügen behält (Zuordnung zu den Daten nach dem Sortieren).</summary>
  TAtlasListItem = class(TListItem)
  private
    FRow: Integer;
  public
    /// <summary>Zeile in AOwner, angefügt an Position ARow.</summary>
    constructor CreateAt(AOwner: TListItems; ARow: Integer);
    /// <summary>Position der Zeile beim Anfügen (Index in den Daten des Aufrufers); bleibt beim Sortieren gleich,
    /// anders als Index.</summary>
    property Row: Integer read FRow;
  end;

  /// <summary>Zeilen einer TListView über ihre Position beim Anfügen finden, wählen und ändern.</summary>
  TAtlasListRows = class
  public
    /// <summary>Position, an der AItem angefügt wurde (TAtlasListItem); sonst Index; nil: -1.</summary>
    class function RowIndexOf(AItem: TListItem): Integer; static;
    /// <summary>Zeile, die an Position ARow angefügt wurde; nil, wenn es sie nicht gibt.</summary>
    class function FindRow(AList: TListView; ARow: Integer): TListItem; static;
    /// <summary>Zeile ARow der Daten wählen; ohne Zeile nichts.</summary>
    class procedure SelectRowIn(AList: TListView; ARow: Integer); overload; static;
    /// <summary>Zeile ARow der Daten wählen und mit AFocus fokussieren; ohne Zeile nichts.</summary>
    class procedure SelectRowIn(AList: TListView; ARow: Integer; AFocus: Boolean); overload; static;
    /// <summary>Zeile ARow der Daten wählen (mit AFocus fokussieren, mit AVisible in Sicht holen); ohne Zeile
    /// nichts.</summary>
    class procedure SelectRowIn(AList: TListView; ARow: Integer; AFocus, AVisible: Boolean); overload; static;
    /// <summary>Zelle AColumn (0: Caption) der Zeile ARow der Daten setzen; ohne Zeile bzw. Spalte nichts.</summary>
    class procedure SetRowCell(AList: TListView; ARow, AColumn: Integer; const AText: string); static;
    /// <summary>Nur die Anzeigezeile AIndex von AList neu zeichnen, ohne zu löschen (alte und neue Auswahl einer
    /// Zelle); ohne Fenster oder außerhalb der Zeilen nichts.</summary>
    class procedure InvalidateRowIn(AList: TListView; AIndex: Integer); static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.CommCtrl,
  System.Types;

{ TAtlasListItem }

constructor TAtlasListItem.CreateAt(AOwner: TListItems; ARow: Integer);
begin
  inherited Create(AOwner);
  FRow := ARow;
end;

{ TAtlasListRows }

class function TAtlasListRows.RowIndexOf(AItem: TListItem): Integer;
begin
  Result := -1;
  if AItem is TAtlasListItem then
  begin
    Result := TAtlasListItem(AItem).Row;
  end
  else if AItem <> nil then
  begin
    Result := AItem.Index;
  end;
end;

class function TAtlasListRows.FindRow(AList: TListView; ARow: Integer): TListItem;
var
  mIndex: Integer;
begin
  Result := nil;
  if (AList = nil) or (ARow < 0) then
  begin
    Exit;
  end;
  // Unsortiert steht die Zeile meist an ihrer Position.
  if (ARow < AList.Items.Count) and (RowIndexOf(AList.Items[ARow]) = ARow) then
  begin
    Exit(AList.Items[ARow]);
  end;
  for mIndex := 0 to AList.Items.Count - 1 do
  begin
    if RowIndexOf(AList.Items[mIndex]) = ARow then
    begin
      Exit(AList.Items[mIndex]);
    end;
  end;
end;

class procedure TAtlasListRows.SelectRowIn(AList: TListView; ARow: Integer);
begin
  SelectRowIn(AList, ARow, False, False);
end;

class procedure TAtlasListRows.SelectRowIn(AList: TListView; ARow: Integer; AFocus: Boolean);
begin
  SelectRowIn(AList, ARow, AFocus, False);
end;

class procedure TAtlasListRows.SelectRowIn(AList: TListView; ARow: Integer; AFocus, AVisible: Boolean);
var
  mItem: TListItem;
begin
  mItem := FindRow(AList, ARow);
  if mItem = nil then
  begin
    Exit;
  end;
  mItem.Selected := True;
  if AFocus then
  begin
    mItem.Focused := True;
  end;
  if AVisible then
  begin
    mItem.MakeVisible(False);
  end;
end;

class procedure TAtlasListRows.SetRowCell(AList: TListView; ARow, AColumn: Integer; const AText: string);
var
  mItem: TListItem;
begin
  mItem := FindRow(AList, ARow);
  if (mItem = nil) or (AColumn < 0) then
  begin
    Exit;
  end;
  if AColumn = 0 then
  begin
    mItem.Caption := AText;
  end
  else if AColumn - 1 < mItem.SubItems.Count then
  begin
    mItem.SubItems[AColumn - 1] := AText;
  end;
end;

class procedure TAtlasListRows.InvalidateRowIn(AList: TListView; AIndex: Integer);
var
  mRect: TRect;
begin
  if (AList = nil) or not AList.HandleAllocated or (AIndex < 0) or (AIndex >= AList.Items.Count) then
  begin
    Exit;
  end;
  mRect := Default(TRect);
  if ListView_GetItemRect(AList.Handle, AIndex, mRect, LVIR_BOUNDS) then
  begin
    InvalidateRect(AList.Handle, @mRect, False);
  end;
end;

end.
