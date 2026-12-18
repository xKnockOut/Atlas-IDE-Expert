/// <summary>Fenster „Ladezeit der Packages“: Zusammenfassung und je Package eine Zeile mit Zeit und Hinweis.</summary>
/// <remarks>
/// Fenster „Ladezeit der Packages“ (#516), reine VCL, im Code gebaut: oben die Zusammenfassung, darunter je Package
/// eine Zeile (Name, Zeit, Übliches der letzten Starts, Hinweis „geschätzt“ oder „langsamer als sonst“),
/// teuerste zuerst, und der Weg, ein Package abzuschalten (Atlas schaltet nichts ab). Die Werte liefert
/// TAtlasPackageLoads.Build; das Fenster ändert nichts.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PackageLoadsDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.Plugin.Diagnostics.PackageLoads,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasPackageLoadsDialog = class(TAtlasDialog)
  private
    FResult: TAtlasPackageLoadResult;
    FSummary: TAtlasNoteLabel;
    FList: TAtlasListView;
    /// <summary>Füllt Spalten und Zeilen der Liste aus dem Ergebnis.</summary>
    procedure FillRows;
    /// <summary>Knopf zum Kopieren: kopiert den Bericht in die Zwischenablage.</summary>
    procedure CopyClick(Sender: TObject);
  public
    /// <summary>AEnabled ist die Einstellung diagnostics.packageLoadTimes: aus, sagt das Fenster es statt „noch keine
    /// Werte“.</summary>
    constructor CreateDialog(AOwner: TComponent; const AResult: TAtlasPackageLoadResult; AEnabled: Boolean);
    /// <summary>Spalte „Hinweis“ einer Zeile: geschätzt, langsamer als sonst oder ''.</summary>
    class function NoteOf(const ARow: TAtlasPackageLoad): string; static;
    /// <summary>Zeit einer Spalte: Millisekunden, '' ohne Wert (AMs kleiner 0).</summary>
    class function MsText(AMs: Int64): string; static;
    /// <summary>Text für die Zwischenablage: Überschrift, Zusammenfassung und eine Zeile je Package.</summary>
    class function ReportText(const AResult: TAtlasPackageLoadResult): string; static;
    /// <summary>Öffnet das Fenster modal.</summary>
    class procedure Execute(const AResult: TAtlasPackageLoadResult; AEnabled: Boolean); static;
    /// <summary>Liste der Packages.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Zusammenfassung über der Liste.</summary>
    property Summary: TAtlasNoteLabel read FSummary;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Vcl.Clipbrd,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Diagnostics.Strings;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 760;
  cListHeight = 340;
  cNoteHeight = 20;
  cNoteTallHeight = 40;
  cNameColumnWidth = 320;
  cMsColumnWidth = 100;
  cTypicalColumnWidth = 110;
  cNoteColumnWidth = 190;

{ TAtlasPackageLoadsDialog }

constructor TAtlasPackageLoadsDialog.CreateDialog(AOwner: TComponent; const AResult: TAtlasPackageLoadResult;
  AEnabled: Boolean);
var
  mList: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FResult := AResult;
  inherited CreateDialog(AOwner, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsTitle),
    cDialogWidth);
  FSummary := AddNote(cNoteHeight);
  FSummary.ShowAccelChar := False;
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  AddNote(cNoteTallHeight).ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsMethod),
    TAtlasSignalKind.Info);
  AddNote(cNoteHeight).ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsHowTo),
    TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsCopy)).OnClick := CopyClick;
  mButtons.AddButton(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsClose),
    TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mList);
  FillRows;
  if FResult.Rows = nil then
  begin
    if AEnabled then
    begin
      FSummary.ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsNone),
        TAtlasSignalKind.Warn);
    end
    else
    begin
      FSummary.ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsOff),
        TAtlasSignalKind.Warn);
    end;
  end;
  ActiveControl := FList;
end;

class function TAtlasPackageLoadsDialog.NoteOf(const ARow: TAtlasPackageLoad): string;
begin
  Result := '';
  if ARow.Outlier then
  begin
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsOutlier);
  end
  else if ARow.Estimated then
  begin
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsEstimated);
  end;
end;

class function TAtlasPackageLoadsDialog.MsText(AMs: Int64): string;
begin
  Result := '';
  if AMs >= 0 then
  begin
    Result := IntToStr(AMs);
  end;
end;

class function TAtlasPackageLoadsDialog.ReportText(const AResult: TAtlasPackageLoadResult): string;
var
  mRow: TAtlasPackageLoad;
begin
  Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsReportHeading) + sLineBreak +
    TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.PackageLoadsSummary,
    [Length(AResult.Rows), AResult.TotalMs, AResult.Starts]) + sLineBreak;
  for mRow in AResult.Rows do
  begin
    Result := Result + mRow.Name + #9 + MsText(mRow.Ms) + #9 + MsText(mRow.Typical) + #9 + NoteOf(mRow) + sLineBreak;
  end;
end;

class procedure TAtlasPackageLoadsDialog.Execute(const AResult: TAtlasPackageLoadResult; AEnabled: Boolean);
var
  mDialog: TAtlasPackageLoadsDialog;
begin
  mDialog := TAtlasPackageLoadsDialog.CreateDialog(nil, AResult, AEnabled);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPackageLoadsDialog.FillRows;
var
  mRow: TAtlasPackageLoad;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsColumnPackage),
      cNameColumnWidth);
    FList.AddColumn(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsColumnMs), cMsColumnWidth);
    FList.AddColumn(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsColumnTypical),
      cTypicalColumnWidth);
    FList.AddColumn(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsColumnNote),
      cNoteColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  FSummary.ShowNote(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.PackageLoadsSummary,
    [Length(FResult.Rows), FResult.TotalMs, FResult.Starts]), TAtlasSignalKind.Info);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FResult.Rows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mRow.Name;
      mItem.SubItems.Add(MsText(mRow.Ms));
      mItem.SubItems.Add(MsText(mRow.Typical));
      mItem.SubItems.Add(NoteOf(mRow));
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
end;

procedure TAtlasPackageLoadsDialog.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := ReportText(FResult);
end;

end.
