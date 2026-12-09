unit Atlas.IDE.Build.ExeSize.Hosting.Dialog;

// Modaler Dialog „Größe der exe“ (#559), reine VCL, im Code gebaut: oben die Zusammenfassung und die Summen je
// Herkunft, darunter je Unit eine Zeile (Name, Größe, Herkunft, Hinweis, Änderung gegenüber dem letzten Build),
// unten „Liste kopieren“ und „Schließen“. Fehlt die Map-Datei oder ist sie nicht detailliert, steht an der Stelle der
// Liste der Hinweis mit dem Weg zur Einstellung. Die Zeilen holt der Server; der Dialog ändert nichts.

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
    procedure FillRows;
    procedure CopyListClick(Sender: TObject);
    function ChangeOf(const AName: string): string;
    function GroupsText: string;
    function StateText: string;
  public
    constructor CreateDialog(AOwner: TComponent; const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>; const ALogic: TAtlasExeSizeLogic; const AListText: string);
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
  mItem: TListItem;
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
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mUnit in FReport.Units do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mUnit.Name;
      mItem.SubItems.Add(FLogic.SizeText(mUnit.Total));
      mItem.SubItems.Add(TAtlasExeSizeStrings.Origin(mUnit.Origin));
      mItem.SubItems.Add(MarkText(mUnit));
      mItem.SubItems.Add(ChangeOf(mUnit.Name));
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TAtlasExeSizeDialog.CopyListClick(Sender: TObject);
begin
  Clipboard.AsText := FListText;
end;

end.
