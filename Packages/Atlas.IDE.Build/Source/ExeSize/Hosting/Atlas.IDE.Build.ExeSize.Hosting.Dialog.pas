/// <summary>Modaler Dialog „Größe der exe“ (VCL, im Code gebaut): Zusammenfassung, Summen je Herkunft und eine
/// sortierbare Zeile je Unit.</summary>
/// <remarks>
/// Modaler Dialog „Größe der exe“ (#559), reine VCL, im Code gebaut: oben die Zusammenfassung und die Summen je
/// Herkunft, darunter je Unit eine Zeile (Name, Größe, Herkunft, Hinweis, Änderung gegenüber dem letzten Build),
/// unten „Liste kopieren“ und „Schließen“. Klick auf einen Spaltenkopf sortiert (erneut: umgekehrt), beim Öffnen nach
/// Unit aufsteigend; die Größe zählt nach Bytes. „Liste kopieren“ nimmt die angezeigte Reihenfolge.
/// Fehlt die Map-Datei oder ist sie nicht detailliert, steht an der Stelle der Liste der Hinweis mit dem Weg zur
/// Einstellung. Die Zeilen holt der Server; der Dialog ändert nichts.</remarks>
unit Atlas.IDE.Build.ExeSize.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ExeSize.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasExeSizeDialog = class(TAtlasDialog)
  private
    FReport: TAtlasExeSizeReport;
    FChanges: TArray<TAtlasExeSizeChange>;
    FLogic: TAtlasExeSizeLogic;
    FListText: string;
    FNote: TAtlasNoteLabel;
    FGroups: TAtlasNoteLabel;
    FList: TAtlasListView;
    FRows: TArray<TAtlasExeSizeRow>;
    FSortColumn: Integer;
    FSortDescending: Boolean;
    /// <summary>Legt die Spalten an und zeigt die Zeilen.</summary>
    procedure FillRows;
    /// <summary>Sortiert die Zeilen nach der gewählten Spalte und füllt die Liste.</summary>
    procedure ShowRows;
    /// <summary>Kopiert die Liste in die Zwischenablage.</summary>
    procedure CopyListClick(Sender: TObject);
    /// <summary>Sortiert nach der angeklickten Spalte; erneuter Klick kehrt die Reihenfolge um.</summary>
    procedure ListColumnClick(Sender: TObject; Column: TListColumn);
    /// <summary>Änderung der Unit AName gegenüber dem letzten Build als Text; '' ohne Änderung.</summary>
    function ChangeOf(const AName: string): string;
    /// <summary>Summen je Herkunft als eine Zeile.</summary>
    function GroupsText: string;
    function StateText: string;
  public
    /// <summary>Baut den Dialog mit dem Bericht AReport und den Änderungen AChanges.</summary>
    constructor CreateDialog(AOwner: TComponent; const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>; const ALogic: TAtlasExeSizeLogic; const AListText: string);
    /// <summary>Nach Spalte AColumn sortieren (wie ein Klick auf den Spaltenkopf, ohne Umkehren).</summary>
    procedure SortBy(AColumn: Integer; ADescending: Boolean);
    /// <summary>Text für die Zwischenablage in der angezeigten Reihenfolge.</summary>
    function CopyText: string;
    /// <summary>Liste der Units.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Hinweis der Zeile einer Unit: klein, klein und initialization, sonst ''.</summary>
    class function MarkText(const AUnit: TAtlasExeSizeUnit): string; static;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Vcl.Clipbrd,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.ExeSize.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 900;
  cListHeight = 340;
  cNoteHeight = 20;
  cUnitColumnWidth = 330;
  cSizeColumnWidth = 90;
  cOriginColumnWidth = 110;
  cMarkColumnWidth = 240;
  cChangeColumnWidth = 100;

{ TAtlasExeSizeDialog }

constructor TAtlasExeSizeDialog.CreateDialog(AOwner: TComponent; const AReport: TAtlasExeSizeReport;
  const AChanges: TArray<TAtlasExeSizeChange>; const ALogic: TAtlasExeSizeLogic; const AListText: string);
var
  mList: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FReport := AReport;
  FChanges := AChanges;
  FLogic := ALogic;
  FListText := AListText;
  FSortColumn := 0;
  FSortDescending := False;
  inherited CreateDialog(AOwner, TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.Title,
    [ExtractFileName(AReport.Project)]), cDialogWidth);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FGroups := AddNote(cNoteHeight);
  FGroups.ShowAccelChar := False;
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnColumnClick := ListColumnClick;
  AddNote(cNoteHeight).ShowNote(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.Hint), TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.CopyList)).OnClick := CopyListClick;
  mButtons.AddButton(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mList);
  FillRows;
  ActiveControl := FList;
end;

class function TAtlasExeSizeDialog.MarkText(const AUnit: TAtlasExeSizeUnit): string;
begin
  Result := '';
  if AUnit.InitOnly then
  begin
    Result := TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.MarkInitOnly);
  end
  else if AUnit.Small then
  begin
    Result := TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.MarkSmall);
  end;
end;

function TAtlasExeSizeDialog.ChangeOf(const AName: string): string;
var
  mChange: TAtlasExeSizeChange;
begin
  Result := '';
  for mChange in FChanges do
  begin
    if SameText(mChange.Name, AName) then
    begin
      Result := FLogic.DeltaText(mChange.Now - mChange.Before);
    end;
  end;
end;

function TAtlasExeSizeDialog.GroupsText: string;
var
  mGroup: TAtlasExeSizeGroup;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mGroup in FReport.Groups do
  begin
    mParts := mParts + [TAtlasExeSizeStrings.Origin(mGroup.Origin) + ' ' + FLogic.SizeText(mGroup.Total)];
  end;
  Result := TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.Groups, [string.Join(' · ', mParts)]);
end;

/// <summary>Hinweis zur Map-Datei, wenn keine Größen da sind; '' bei Zustand ok.</summary>
function TAtlasExeSizeDialog.StateText: string;
begin
  Result := '';
  if FReport.State = 'noMap' then
  begin
    Result := TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NoMap);
  end
  else if FReport.State = 'notDetailed' then
  begin
    Result := TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.NotDetailed);
  end
  else if FReport.State = 'unreadable' then
  begin
    Result := TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.Unreadable, [FReport.MapFile]);
  end;
end;

procedure TAtlasExeSizeDialog.FillRows;
var
  mUnit: TAtlasExeSizeUnit;
  mIndex: Integer;
  mState: string;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.ColumnUnit), cUnitColumnWidth);
    FList.AddColumn(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.ColumnSize), cSizeColumnWidth);
    FList.AddColumn(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.ColumnOrigin), cOriginColumnWidth);
    FList.AddColumn(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.ColumnMark), cMarkColumnWidth);
    FList.AddColumn(TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.ColumnChange), cChangeColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  mState := StateText;
  if mState <> '' then
  begin
    FNote.ShowNote(mState, TAtlasSignalKind.Warn);
    FGroups.ShowNote('', TAtlasSignalKind.Info);
    Exit;
  end;
  FNote.ShowNote(TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.Summary,
    [FLogic.SizeText(FReport.Total), Length(FReport.Units), ExtractFileName(FReport.Project),
    FReport.Config, FReport.Platform]), TAtlasSignalKind.Info);
  FGroups.ShowNote(GroupsText, TAtlasSignalKind.Info);
  if FReport.Stale then
  begin
    FGroups.ShowNote(GroupsText + '  ' + TAtlasExeSizeStrings.Text(TAtlasExeSizeTextId.Stale), TAtlasSignalKind.Warn);
  end;
  FRows := nil;
  SetLength(FRows, Length(FReport.Units));
  for mIndex := 0 to High(FReport.Units) do
  begin
    mUnit := FReport.Units[mIndex];
    FRows[mIndex] := Default(TAtlasExeSizeRow);
    FRows[mIndex].Index := mIndex;
    FRows[mIndex].Name := mUnit.Name;
    FRows[mIndex].Size := mUnit.Total;
    FRows[mIndex].Origin := TAtlasExeSizeStrings.Origin(mUnit.Origin);
    FRows[mIndex].Note := MarkText(mUnit);
    FRows[mIndex].Change := ChangeOf(mUnit.Name);
  end;
  ShowRows;
end;

procedure TAtlasExeSizeDialog.ShowRows;
var
  mRow: TAtlasExeSizeRow;
  mItem: TListItem;
begin
  if Assigned(FLogic.SortRows) then
  begin
    FRows := FLogic.SortRows(FRows, FSortColumn, FSortDescending);
  end;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FRows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mRow.Name;
      mItem.SubItems.Add(FLogic.SizeText(mRow.Size));
      mItem.SubItems.Add(mRow.Origin);
      mItem.SubItems.Add(mRow.Note);
      mItem.SubItems.Add(mRow.Change);
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FList.MarkSorted(FSortColumn, FSortDescending);
end;

procedure TAtlasExeSizeDialog.SortBy(AColumn: Integer; ADescending: Boolean);
begin
  FSortColumn := AColumn;
  FSortDescending := ADescending;
  ShowRows;
end;

procedure TAtlasExeSizeDialog.ListColumnClick(Sender: TObject; Column: TListColumn);
begin
  SortBy(Column.Index, (Column.Index = FSortColumn) and not FSortDescending);
end;

function TAtlasExeSizeDialog.CopyText: string;
var
  mReport: TAtlasExeSizeReport;
  mIndex: Integer;
begin
  Result := FListText;
  if not Assigned(FLogic.ListText) or (Length(FRows) <> Length(FReport.Units)) then
  begin
    Exit;
  end;
  mReport := FReport;
  mReport.Units := nil;
  SetLength(mReport.Units, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mReport.Units[mIndex] := FReport.Units[FRows[mIndex].Index];
  end;
  Result := FLogic.ListText(mReport, FChanges);
end;

procedure TAtlasExeSizeDialog.CopyListClick(Sender: TObject);
begin
  Clipboard.AsText := CopyText;
end;

end.
