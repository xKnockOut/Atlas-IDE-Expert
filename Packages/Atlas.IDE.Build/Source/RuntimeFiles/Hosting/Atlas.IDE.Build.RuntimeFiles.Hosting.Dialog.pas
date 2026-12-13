unit Atlas.IDE.Build.RuntimeFiles.Hosting.Dialog;

// Modaler Dialog „Laufzeitdateien“ (#573), reine VCL, im Code gebaut: oben die Zusammenfassung, darunter je Datei
// eine Zeile (Datei, wo sie liegt, wozu), unten „Liste kopieren“ (Zwischenablage), „Neben die exe kopieren“ (über
// OnCopyNextToExe, mit Rückfrage des Aufrufers) und „Schließen“. Die Zeilen holt der Server; der Dialog ändert
// nichts selbst.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.RuntimeFiles.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Kopiert neben die exe (mit Rückfrage); liefert die Meldung für den Dialog, '' = abgebrochen.</summary>
  TAtlasRuntimeFilesCopyRequest = reference to function: string;

  TAtlasRuntimeFilesDialog = class(TAtlasDialog)
  private
    FReport: TAtlasRuntimeReport;
    FListText: string;
    FOnCopyNextToExe: TAtlasRuntimeFilesCopyRequest;
    FNote: TAtlasNoteLabel;
    FList: TAtlasListView;
    procedure FillRows;
    procedure CopyListClick(Sender: TObject);
    procedure CopyNextClick(Sender: TObject);
  public
    constructor CreateDialog(AOwner: TComponent; const AReport: TAtlasRuntimeReport; const AListText: string);
    /// <summary>Wo die Datei liegt, als Text der Spalte.</summary>
    class function LocationText(ALocation: TAtlasRuntimeLocation): string; static;
    property OnCopyNextToExe: TAtlasRuntimeFilesCopyRequest read FOnCopyNextToExe write FOnCopyNextToExe;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Vcl.Clipbrd,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 900;
  cListHeight = 340;
  cNoteHeight = 20;
  cFileColumnWidth = 220;
  cWhereColumnWidth = 170;
  cReasonColumnWidth = 480;

{ TAtlasRuntimeFilesDialog }

constructor TAtlasRuntimeFilesDialog.CreateDialog(AOwner: TComponent; const AReport: TAtlasRuntimeReport;
  const AListText: string);
var
  mList: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FReport := AReport;
  FListText := AListText;
  inherited CreateDialog(AOwner, TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.Title,
    [ExtractFileName(AReport.Project)]), cDialogWidth);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FNote.ShowNote(TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.Summary,
    [Length(AReport.Files), ExtractFileName(AReport.Project), AReport.Config, AReport.Platform]),
    TAtlasSignalKind.Info);
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  AddNote(cNoteHeight).ShowNote(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.Hint),
    TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.CopyList)).OnClick := CopyListClick;
  mButtons.AddButton(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.CopyNextToExe)).OnClick :=
    CopyNextClick;
  mButtons.AddButton(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mList);
  FillRows;
  ActiveControl := FList;
end;

class function TAtlasRuntimeFilesDialog.LocationText(ALocation: TAtlasRuntimeLocation): string;
begin
  case ALocation of
    TAtlasRuntimeLocation.ProgramFolder:
      Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.ProgramFolder);
    TAtlasRuntimeLocation.SystemFolder:
      Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.SystemFolder);
    TAtlasRuntimeLocation.SearchPath:
      Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.SearchPath);
    TAtlasRuntimeLocation.Installation:
      Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.Installation);
  else
    Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NotFound);
  end;
end;

procedure TAtlasRuntimeFilesDialog.FillRows;
var
  mFile: TAtlasRuntimeFile;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.ColumnFile), cFileColumnWidth);
    FList.AddColumn(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.ColumnWhere), cWhereColumnWidth);
    FList.AddColumn(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.ColumnReason), cReasonColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mFile in FReport.Files do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mFile.Name;
      mItem.SubItems.Add(LocationText(mFile.Location));
      mItem.SubItems.Add(mFile.Reason);
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  if FReport.TableError <> '' then
  begin
    FNote.ShowNote(TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.TableError, [FReport.TableError]),
      TAtlasSignalKind.Warn);
  end;
end;

procedure TAtlasRuntimeFilesDialog.CopyListClick(Sender: TObject);
begin
  Clipboard.AsText := FListText;
end;

procedure TAtlasRuntimeFilesDialog.CopyNextClick(Sender: TObject);
var
  mText: string;
begin
  if not Assigned(FOnCopyNextToExe) then
  begin
    Exit;
  end;
  mText := FOnCopyNextToExe();
  if mText <> '' then
  begin
    FNote.ShowNote(mText, TAtlasSignalKind.Ok);
  end;
end;

end.
