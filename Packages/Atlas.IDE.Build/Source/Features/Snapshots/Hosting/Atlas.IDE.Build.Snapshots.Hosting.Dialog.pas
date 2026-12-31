/// <summary>Auswahl der Datei zum Vergleich mit dem Stand beim letzten erfolgreichen Build.</summary>
/// <remarks>
/// Auswahl der Datei zum Vergleich (#555): die seit dem letzten erfolgreichen Build geänderten Dateien mit Art der
/// Änderung, die mit Fehlern oben. Doppelklick und Enter vergleichen die gewählte Datei; Schließen wählt nichts.
/// </remarks>
unit Atlas.IDE.Build.Snapshots.Hosting.Dialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.Snapshots.Contract;

type
  /// <summary>Dialog mit der Liste der geänderten Dateien.</summary>
  TAtlasSnapshotsDialog = class(TAtlasDialog)
  private
    FChanges: TArray<TAtlasSnapshotChange>;
    FList: TAtlasListBox;
    FCompare: TButton;
    /// <summary>Klick in die Liste: Schaltfläche neu freischalten.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick vergleicht die gewählte Datei.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Schaltet „Vergleichen“ nach der Auswahl frei.</summary>
    procedure UpdateButtons;
  public
    /// <summary>Baut die Auswahl mit den geänderten Dateien AChanges.</summary>
    constructor CreateSelection(AOwner: TComponent; const AChanges: TArray<TAtlasSnapshotChange>;
      const ATime: string);
    /// <summary>Liste füllen (braucht ein Fenster); Choose ruft es vor dem Zeigen. Wählt die erste Datei vor.
    /// </summary>
    procedure Fill;
    /// <summary>Pfad der gewählten Datei; '' ohne Auswahl.</summary>
    function Chosen: string;
    /// <summary>Liste der geänderten Dateien.</summary>
    property List: TAtlasListBox read FList;
    /// <summary>Zeile der Liste zu einer Änderung: Name, Ordner, Art, bei Fehlern mit Marke.</summary>
    class function LineOf(const AChange: TAtlasSnapshotChange): string; static;
    /// <summary>Modal fragen; '' bei Schließen.</summary>
    class function Choose(const AChanges: TArray<TAtlasSnapshotChange>; const ATime: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Build.Snapshots.Hosting.Texts;

const
  cWidth = 520;
  cTextHeight = 36;
  cListHeight = 220;
  cListGap = 6;
  cPartSeparator = '  –  ';
  cKindTexts: array[TAtlasSnapshotKind] of TAtlasSnapshotTextId = (
    TAtlasSnapshotTextId.KindChanged, TAtlasSnapshotTextId.KindAdded, TAtlasSnapshotTextId.KindRemoved);

{ TAtlasSnapshotsDialog }

constructor TAtlasSnapshotsDialog.CreateSelection(AOwner: TComponent; const AChanges: TArray<TAtlasSnapshotChange>;
  const ATime: string);
var
  mRow: TPanel;
  mText: TAtlasWrapLabel;
  mButtons: TAtlasButtonRow;
  mClose: TButton;
begin
  inherited CreateDialog(AOwner, TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.DialogTitle), cWidth);
  FChanges := AChanges;
  mRow := AddRow(cTextHeight);
  mText := TAtlasWrapLabel.Create(Self);
  mText.Parent := mRow;
  mText.Align := alClient;
  mText.ShowAccelChar := False;
  mText.Caption := TAtlasSnapshotTexts.Fmt(TAtlasSnapshotTextId.DialogText, [ATime]);
  FList := AddList(cListHeight, cListGap);
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  mButtons := AddButtonRow;
  FCompare := mButtons.AddButton(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.DialogCompare),
    TAtlasButtonKind.Default);
  FCompare.ModalResult := mrOk;
  mClose := mButtons.AddButton(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.DialogClose), TAtlasButtonKind.Cancel);
  mClose.ModalResult := mrCancel;
  FitHeight;
end;

class function TAtlasSnapshotsDialog.LineOf(const AChange: TAtlasSnapshotChange): string;
var
  mFile: string;
begin
  mFile := StringReplace(AChange.FileName, '/', '\', [rfReplaceAll]);
  Result := ExtractFileName(mFile) + cPartSeparator + TAtlasSnapshotTexts.Text(cKindTexts[AChange.Kind]);
  if AChange.HasError then
  begin
    Result := Result + ', ' + TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.ErrorMark);
  end;
  Result := Result + cPartSeparator + ExtractFileDir(mFile);
end;

procedure TAtlasSnapshotsDialog.Fill;
var
  mChange: TAtlasSnapshotChange;
begin
  // Die Liste braucht ein Fenster, bevor sie Einträge annimmt.
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mChange in FChanges do
    begin
      FList.Items.Add(LineOf(mChange));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.ItemIndex := 0;
  end;
  UpdateButtons;
end;

procedure TAtlasSnapshotsDialog.UpdateButtons;
begin
  FCompare.Enabled := FList.ItemIndex >= 0;
end;

function TAtlasSnapshotsDialog.Chosen: string;
begin
  Result := '';
  if (FList.ItemIndex >= 0) and (FList.ItemIndex < Length(FChanges)) then
  begin
    Result := FChanges[FList.ItemIndex].FileName;
  end;
end;

procedure TAtlasSnapshotsDialog.ListClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TAtlasSnapshotsDialog.ListDblClick(Sender: TObject);
begin
  if Chosen <> '' then
  begin
    ModalResult := mrOk;
  end;
end;

class function TAtlasSnapshotsDialog.Choose(const AChanges: TArray<TAtlasSnapshotChange>;
  const ATime: string): string;
var
  mDialog: TAtlasSnapshotsDialog;
begin
  Result := '';
  mDialog := TAtlasSnapshotsDialog.CreateSelection(nil, AChanges, ATime);
  try
    mDialog.Fill;
    if mDialog.ShowModal = mrOk then
    begin
      Result := mDialog.Chosen;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
