/// <summary>Dialog „Problem melden“: Kurzbeschreibung, Teile des Pakets, Vorschau und ZIP-Datei; gesendet wird
/// nichts.</summary>
/// <remarks>
/// Dialog „Problem melden“ (#766), ohne Open Tools API:
///   Hinweis (nichts wird automatisch gesendet)
///   Kurzbeschreibung [Memo]
///   Ins Paket kommen: [x] Logs  [x] Versionen  [x] Einstellungen  [ ] Diagnosedaten
///   Vorschau: Datei | Größe       (Doppelklick oder „Ansehen“ zeigt den Inhalt)
///   3 Dateien, zusammen 41,2 KB                          [Auswerten …] [Ansehen]
///   Ordner: C:\Users\…\Desktop                                  [Ordner …]
///   Angelegt: Atlas-Diagnose-2026-10-15.zip
///   [ZIP anlegen] [Issue-Seite öffnen]                           [Schließen]
/// Die Vorschau zeigt genau die Dateien, die TAtlasDiagnosticPackage.Build für
/// die gewählten Teile liefert, und wird bei jedem Häkchen neu gebaut.
/// „ZIP anlegen“ schreibt Atlas-Diagnose-&lt;Datum&gt;.zip in den Ordner und zeigt
/// ihn im Explorer; „Issue-Seite öffnen“ legt die ausgefüllte Vorlage in die
/// Zwischenablage und öffnet die Zieladresse im Browser. Atlas selbst greift
/// nicht aufs Netz zu und sendet nichts. Explorer, Zwischenablage, Browser und
/// Ordnerwahl kommen über TAtlasReportActions aus der IDE-Schicht (Tests
/// setzen eigene).
/// „Auswerten …“ (#3636) wertet die Dateien der Vorschau im Hintergrund aus und
/// zeigt die Hänger nach Ursache mit Urteil (neu, bekannt, behoben); es sendet
/// nichts und nennt nur, was im Paket steht. Der Knopf fehlt mit der Einstellung
/// diagnostics.hangAnalysis aus (TAtlasReportActions.HangAnalysis.Enabled).</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.ReportDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Base.Platform.Diagnostics.HangEvaluation;

type
  TAtlasReportActions = record
    /// <summary>Datei im Explorer zeigen.</summary>
    ShowFile: TProc<string>;
    /// <summary>Text in die Zwischenablage legen.</summary>
    CopyText: TProc<string>;
    /// <summary>Webadresse im Browser öffnen.</summary>
    OpenUrl: TProc<string>;
    /// <summary>Ordner wählen, ausgehend vom übergebenen; '' = abgebrochen. nil = Auswahl der VCL.</summary>
    PickFolder: TFunc<string, string>;
    /// <summary>Inhalt einer Datei zeigen (Name, Text). nil = eingebautes Fenster.</summary>
    ShowText: TProc<string, string>;
    /// <summary>Knopf „Auswerten“ (#3636): Einstellung, known-hangs.json und wie das Ergebnis erscheint. Ohne
    /// OpenUrl nimmt der Dialog das OpenUrl dieser Aktionen. Enabled = False (Vorgabe im Record): kein Knopf.
    /// </summary>
    HangAnalysis: TAtlasHangSetup;
  end;

  TAtlasReportDialog = class(TAtlasDialog)
  public const
    cGap = 8;
  private type
    /// <summary>Steuerelemente des Dialogs.</summary>
    TParts = record
      Description: TMemo;
      Checks: array[TAtlasPackagePart] of TCheckBox;
      List: TAtlasListView;
      Summary: TLabel;
      FolderLabel: TLabel;
      Status: TLabel;
      ViewButton: TButton;
      Hang: TAtlasHangButton;
      FolderButton: TButton;
      ZipButton: TButton;
      IssueButton: TButton;
      CloseButton: TButton;
    end;
  private
    FInput: TAtlasPackageInput;
    FActions: TAtlasReportActions;
    FFolder: string;
    FReportUrl: string;
    FFiles: TAtlasPackageFiles;
    FZipFile: string;
    FLastDataAvailable: Boolean;
    FParts: TParts;
    /// <summary>Hinweis, Kurzbeschreibung und Überschrift der Teile (von oben gestapelt).</summary>
    procedure CreateHead;
    /// <summary>Ein Häkchen je Teil des Pakets.</summary>
    procedure CreateChecks;
    /// <summary>Fuß mit Summe, Ordner, Status und Knöpfen.</summary>
    procedure CreateFoot;
    /// <summary>Vorschau der Dateien.</summary>
    procedure CreateList;
    /// <summary>Teil an- oder abgehakt: baut die Vorschau neu.</summary>
    procedure PartClick(Sender: TObject);
    /// <summary>Ordnet Summe, Ordner, Status und Knöpfe im Fuß nach der Breite an.</summary>
    procedure FootResize(Sender: TObject);
    /// <summary>Auswahl in der Vorschau geändert: Ansehen geht nur mit gewählter Datei.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Knopf zum Ansehen: zeigt die gewählte Datei.</summary>
    procedure ViewClick(Sender: TObject);
    /// <summary>Knopf zur Wahl des Ordners für die ZIP-Datei.</summary>
    procedure FolderClick(Sender: TObject);
    /// <summary>Knopf zum Erstellen der ZIP-Datei: schreibt das Paket.</summary>
    procedure ZipClick(Sender: TObject);
    /// <summary>Knopf zum Melden: öffnet die Seite für ein neues Issue.</summary>
    procedure IssueClick(Sender: TObject);
    /// <summary>Zeigt den gewählten Ordner im Fuß.</summary>
    procedure ShowFolder;
  public
    /// <summary>AInput: alles außer den gewählten Teilen; AFolder: Ziel der ZIP; AReportUrl: Seite für neue
    /// Issues.</summary>
    constructor CreateDialog(AOwner: TComponent; const AInput: TAtlasPackageInput; const AFolder,
      AReportUrl: string; const AActions: TAtlasReportActions);
    /// <summary>Gewählte Teile.</summary>
    function Parts: TAtlasPackageParts;
    /// <summary>Vorschau neu bauen (nach einem Häkchen).</summary>
    procedure Reload;
    /// <summary>Inhalt der Datei AIndex zeigen; liefert ihn.</summary>
    function ViewFile(AIndex: Integer): string;
    /// <summary>„ZIP anlegen“: True, wenn die Datei geschrieben ist.</summary>
    function CreateZip: Boolean;
    /// <summary>„Issue-Seite öffnen“: Vorlage in die Zwischenablage, Zieladresse im Browser.</summary>
    procedure OpenIssue;
    /// <summary>Ausgefüllte Issue-Vorlage für die aktuelle Auswahl.</summary>
    function IssueText: string;
    /// <summary>„812 Bytes“, „4,2 KB“, „1,3 MB“.</summary>
    class function SizeText(ABytes: Int64): string; static;
    /// <summary>Zeigt den Dialog modal für die Eingabe AInput, den Ordner AFolder und die Seite AReportUrl.</summary>
    class procedure Execute(const AInput: TAtlasPackageInput; const AFolder, AReportUrl: string;
      const AActions: TAtlasReportActions); static;
    /// <summary>Haken für den Teil APart.</summary>
    function Check(APart: TAtlasPackagePart): TCheckBox;
    /// <summary>Dateien der Vorschau.</summary>
    property Files: TAtlasPackageFiles read FFiles;
    /// <summary>Geschriebene ZIP-Datei; leer vor dem Erstellen.</summary>
    property ZipFile: string read FZipFile;
    /// <summary>Kurzbeschreibung.</summary>
    property Description: TMemo read FParts.Description;
    /// <summary>Vorschau der Dateien.</summary>
    property List: TAtlasListView read FParts.List;
    /// <summary>Summe der Vorschau.</summary>
    property SummaryLabel: TLabel read FParts.Summary;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FParts.Status;
    /// <summary>Knopf zum Erstellen der ZIP-Datei.</summary>
    property ZipButton: TButton read FParts.ZipButton;
    /// <summary>Knopf zum Öffnen der Seite für ein neues Issue.</summary>
    property IssueButton: TButton read FParts.IssueButton;
    /// <summary>Knopf zum Ansehen der gewählten Datei.</summary>
    property ViewButton: TButton read FParts.ViewButton;
    /// <summary>„Auswerten“ (#3636): wertet die Dateien der Vorschau im Hintergrund aus und zeigt das Ergebnis; nil,
    /// wenn die Einstellung die Funktion ausschaltet.</summary>
    property Hang: TAtlasHangButton read FParts.Hang;
  end;

implementation

uses
  System.Math,
  Vcl.Dialogs,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  // Vorläufige Lage der Überschriften; die Ausrichtung ordnet sie danach in dieser Reihenfolge an.
  cPartsTop = 300;
  cPreviewTop = 500;
  // Breiten der Knöpfe in der Fußleiste.
  cViewButtonWidth = 110;
  cHangButtonWidth = 130;
  cFolderButtonWidth = 110;
  cZipButtonWidth = 130;
  cIssueButtonWidth = 160;
  cCloseButtonWidth = 100;
  cButtonHeight = 28;
  // Dialoggröße bei 96 dpi.
  cDialogWidth = 760;
  cDialogHeight = 660;
  // Vorläufige Lage von Beschreibung und Kästchen (wie cPartsTop).
  cDescriptionLabelTop = 100;
  cDescriptionTop = 200;
  cChecksTop = 400;
  cDescriptionHeight = 72;
  // Abstand der Beschriftungen und Kästchen zur Zeile darunter.
  cRowBottomGap = 2;
  // Fußleiste mit vier festen Zeilen; Lage von Knöpfen und Beschriftungen je Zeile.
  cFootHeight = 136;
  cFootLabelHeight = 17;
  cSummaryButtonTop = 4;
  cSummaryLabelTop = 10;
  cFolderButtonTop = 38;
  cFolderLabelTop = 44;
  cStatusTop = 74;
  cButtonRowTop = 98;
  // Spalten der Dateiliste.
  cFileColumnWidth = 480;
  cSizeColumnWidth = 120;
  // Eingebautes Fenster für den Inhalt einer Datei.
  cViewerWidth = 900;
  cViewerHeight = 600;
  cViewerBarHeight = 44;
  cViewerFontName = 'Consolas';
  cViewerFontSize = 9;
  cBytesPerKb = 1024;
  cBytesPerMb = cBytesPerKb * cBytesPerKb;

/// <summary>Eingebautes Fenster für den Inhalt einer Datei.</summary>
procedure ShowTextWindow(const AName, AText: string);
var
  mViewer: TAtlasDialog;
  mMemo: TMemo;
  mBottom: TPanel;
  mButton: TButton;
begin
  // TAtlasDialog: Dialogschrift und IDE-Thema; die Größe setzt der Dialog unten selbst.
  mViewer := TAtlasDialog.CreateDialog(nil, TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportViewerTitle,
    [AName]), 0);
  try
    mViewer.BorderStyle := bsSizeable;
    mViewer.Position := poMainFormCenter;
    mViewer.Width := mViewer.ScaleValue(cViewerWidth);
    mViewer.Height := mViewer.ScaleValue(cViewerHeight);
    mBottom := TPanel.Create(mViewer);
    mBottom.Parent := mViewer;
    mBottom.Align := alBottom;
    mBottom.Height := mBottom.ScaleValue(cViewerBarHeight);
    mBottom.BevelOuter := bvNone;
    mButton := TButton.Create(mViewer);
    mButton.Parent := mBottom;
    mButton.Width := mButton.ScaleValue(cCloseButtonWidth);
    mButton.Align := alRight;
    mButton.AlignWithMargins := True;
    TAtlasControlScaling.SetMarginsAll(mButton, TAtlasReportDialog.cGap);
    mButton.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportClose);
    mButton.Cancel := True;
    mButton.Default := True;
    mButton.ModalResult := mrOk;
    mMemo := TMemo.Create(mViewer);
    mMemo.Parent := mViewer;
    mMemo.Align := alClient;
    mMemo.AlignWithMargins := True;
    mMemo.ReadOnly := True;
    mMemo.ScrollBars := ssBoth;
    mMemo.WordWrap := False;
    mMemo.Font.Name := cViewerFontName;
    mMemo.Font.Size := cViewerFontSize;
    mMemo.Lines.Text := AText;
    mViewer.ShowModal;
  finally
    mViewer.Free;
  end;
end;

/// <summary>ALabel oben in AParent setzen.</summary>
function PlaceLabel(ALabel: TLabel; AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := ALabel;
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, TAtlasReportDialog.cGap, TAtlasReportDialog.cGap, TAtlasReportDialog.cGap,
    cRowBottomGap);
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
end;

function NewLabel(AOwner: TComponent; AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := PlaceLabel(TLabel.Create(AOwner), AParent, ACaption);
end;

/// <summary>Beschriftung im Fuß: ohne Ausrichtung und feste Größe, die Lage setzt FootResize.</summary>
function NewFootLabel(AOwner: TComponent; AParent: TWinControl): TLabel;
begin
  Result := NewLabel(AOwner, AParent, '');
  Result.Align := alNone;
  Result.AutoSize := False;
end;

function NewButton(AOwner: TComponent; AParent: TWinControl; const ACaption: string; AWidth: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  TAtlasControlScaling.Place(Result, 0, TAtlasReportDialog.cGap, AWidth, cButtonHeight);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
end;

/// <summary>Auswertung für den Knopf AButton (#3636); ohne eigenes OpenUrl nimmt sie das der Aktionen.</summary>
function NewHang(AOwner: TComponent; AButton: TButton; AStatus: TLabel; const AActions: TAtlasReportActions;
  const AFiles: TFunc<TAtlasPackageFiles>): TAtlasHangButton;
var
  mSetup: TAtlasHangSetup;
begin
  mSetup := AActions.HangAnalysis;
  if not Assigned(mSetup.OpenUrl) then
  begin
    mSetup.OpenUrl := AActions.OpenUrl;
  end;
  Result := TAtlasHangButton.CreateHang(AOwner, AButton, AStatus, mSetup, AFiles);
end;

{ TAtlasReportDialog }

constructor TAtlasReportDialog.CreateDialog(AOwner: TComponent; const AInput: TAtlasPackageInput; const AFolder,
  AReportUrl: string; const AActions: TAtlasReportActions);
begin
  inherited CreateDialog(AOwner, '', 0);
  FInput := AInput;
  FActions := AActions;
  FFolder := AFolder;
  FReportUrl := AReportUrl;
  FLastDataAvailable := (AInput.LastDataFile <> '') and FileExists(AInput.LastDataFile);
  Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportTitle);
  BorderStyle := bsSizeable;
  Width := ScaleValue(cDialogWidth);
  Height := ScaleValue(cDialogHeight);
  CreateHead;
  CreateChecks;
  NewLabel(Self, Self, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportPreview)).Top :=
    ScaleValue(cPreviewTop);
  CreateFoot;
  CreateList;
  ShowFolder;
  Reload;
end;

procedure TAtlasReportDialog.CreateHead;
var
  mHeading: TLabel;
begin
  // Von oben nach unten gestapelt: alTop ordnet nach Top, daher wachsende Werte.
  // Umbrechend: Ein TLabel behielte die Höhe, die es bei seiner Anfangsbreite hatte.
  mHeading := PlaceLabel(TAtlasWrapLabel.Create(Self), Self, TAtlasDiagnosticsStrings.Text(
    TAtlasDiagnosticsTextId.ReportHint));
  mHeading.Top := 0;
  NewLabel(Self, Self, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportDescription)).Top :=
    ScaleValue(cDescriptionLabelTop);
  FParts.Description := TMemo.Create(Self);
  FParts.Description.Parent := Self;
  FParts.Description.Align := alTop;
  FParts.Description.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Description, cGap, 0, cGap, cGap);
  FParts.Description.Height := FParts.Description.ScaleValue(cDescriptionHeight);
  FParts.Description.ScrollBars := ssVertical;
  FParts.Description.Top := FParts.Description.ScaleValue(cDescriptionTop);
  NewLabel(Self, Self, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportParts)).Top := ScaleValue(cPartsTop);
end;

procedure TAtlasReportDialog.CreateChecks;
var
  mPart: TAtlasPackagePart;
  mCheck: TCheckBox;
begin
  for mPart := Low(TAtlasPackagePart) to High(TAtlasPackagePart) do
  begin
    mCheck := TCheckBox.Create(Self);
    mCheck.Parent := Self;
    mCheck.Align := alTop;
    mCheck.AlignWithMargins := True;
    TAtlasControlScaling.SetMargins(mCheck, cGap * 2, 0, cGap, cRowBottomGap);
    mCheck.Top := mCheck.ScaleValue(cChecksTop) + Ord(mPart);
    // Vor OnClick setzen: Ein Wechsel von Checked löst OnClick aus, die Vorschau gibt es noch nicht.
    // Optional (#479): die letzten Diagnosedaten sind nicht vorausgewählt.
    mCheck.Checked := mPart <> TAtlasPackagePart.LastData;
    mCheck.OnClick := PartClick;
    FParts.Checks[mPart] := mCheck;
  end;
  FParts.Checks[TAtlasPackagePart.Logs].Caption := TAtlasDiagnosticsStrings.Text(
    TAtlasDiagnosticsTextId.ReportPartLogs);
  FParts.Checks[TAtlasPackagePart.Versions].Caption := TAtlasDiagnosticsStrings.Text(
    TAtlasDiagnosticsTextId.ReportPartVersions);
  FParts.Checks[TAtlasPackagePart.Settings].Caption := TAtlasDiagnosticsStrings.Text(
    TAtlasDiagnosticsTextId.ReportPartSettings);
  // Optional (#479): nur mit vorhandenen Daten.
  FParts.Checks[TAtlasPackagePart.LastData].Enabled := FLastDataAvailable;
  if FLastDataAvailable then
  begin
    FParts.Checks[TAtlasPackagePart.LastData].Caption := TAtlasDiagnosticsStrings.Text(
      TAtlasDiagnosticsTextId.ReportPartLastData);
  end
  else
  begin
    FParts.Checks[TAtlasPackagePart.LastData].Caption := TAtlasDiagnosticsStrings.Text(
      TAtlasDiagnosticsTextId.ReportPartLastDataMissing);
  end;
end;

procedure TAtlasReportDialog.CreateFoot;
var
  mFoot: TPanel;
  mHangButton: TButton;
begin
  mHangButton := nil;
  // Fuß mit festen Zeilen: Summe und „Ansehen“, Ordner, Status, Knöpfe.
  // Die Lage nach der Breite setzt FootResize (die Breite steht erst nach dem Ausrichten fest).
  mFoot := TPanel.Create(Self);
  mFoot.Parent := Self;
  mFoot.Align := alBottom;
  mFoot.Height := mFoot.ScaleValue(cFootHeight);
  mFoot.BevelOuter := bvNone;
  mFoot.ShowCaption := False;
  FParts.Summary := NewFootLabel(Self, mFoot);
  FParts.ViewButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportView),
    cViewButtonWidth,
    ViewClick);
  if FActions.HangAnalysis.Enabled then
  begin
    mHangButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalButton),
      cHangButtonWidth, nil);
  end;
  FParts.FolderLabel := NewFootLabel(Self, mFoot);
  FParts.FolderLabel.EllipsisPosition := epPathEllipsis;
  FParts.FolderButton := NewButton(Self, mFoot,
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportFolderChange), cFolderButtonWidth,
    FolderClick);
  FParts.Status := NewFootLabel(Self, mFoot);
  FParts.ZipButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportCreateZip),
    cZipButtonWidth, ZipClick);
  FParts.IssueButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportOpenIssue),
    cIssueButtonWidth, IssueClick);
  FParts.CloseButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportClose),
    cCloseButtonWidth, nil);
  FParts.CloseButton.Cancel := True;
  FParts.CloseButton.ModalResult := mrCancel;
  if mHangButton <> nil then
  begin
    FParts.Hang := NewHang(Self, mHangButton, FParts.Status, FActions,
      function: TAtlasPackageFiles
      begin
        Result := FFiles;
      end);
  end;
  mFoot.OnResize := FootResize;
  FootResize(mFoot);
end;

procedure TAtlasReportDialog.CreateList;
var
  mColumn: TListColumn;
  mList: TAtlasListView;
begin
  mList := TAtlasListView.Create(Self);
  mList.Sortable := True;
  mList.Parent := Self;
  mList.Align := alClient;
  mList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(mList, cGap, 0, cGap, 0);
  mList.ViewStyle := vsReport;
  mList.ReadOnly := True;
  mList.RowSelect := True;
  mList.HideSelection := False;
  mColumn := mList.Columns.Add;
  mColumn.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportColumnFile);
  mColumn.Width := mList.ScaleValue(cFileColumnWidth);
  mColumn := mList.Columns.Add;
  mColumn.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportColumnSize);
  mColumn.Width := mList.ScaleValue(cSizeColumnWidth);
  mColumn.Alignment := taRightJustify;
  // Doppelklick wie „Ansehen“.
  mList.OnDblClick := ViewClick;
  mList.OnSelectItem := ListSelectItem;
  FParts.List := mList;
end;

procedure TAtlasReportDialog.PartClick(Sender: TObject);
begin
  Reload;
end;

procedure TAtlasReportDialog.FootResize(Sender: TObject);
var
  mRight, mGap, mButtonHeight, mLabelHeight, mSummaryRight: Integer;
begin
  mGap := ScaleValue(cGap);
  mButtonHeight := ScaleValue(cButtonHeight);
  mLabelHeight := ScaleValue(cFootLabelHeight);
  mRight := (Sender as TPanel).ClientWidth - mGap;
  FParts.ViewButton.SetBounds(mRight - ScaleValue(cViewButtonWidth), ScaleValue(cSummaryButtonTop),
    ScaleValue(cViewButtonWidth), mButtonHeight);
  mSummaryRight := FParts.ViewButton.Left;
  if FParts.Hang <> nil then
  begin
    // „Auswerten“ steht links neben „Ansehen“.
    FParts.Hang.Button.SetBounds(FParts.ViewButton.Left - mGap - ScaleValue(cHangButtonWidth),
      ScaleValue(cSummaryButtonTop), ScaleValue(cHangButtonWidth), mButtonHeight);
    mSummaryRight := FParts.Hang.Button.Left;
  end;
  FParts.Summary.SetBounds(mGap, ScaleValue(cSummaryLabelTop), Max(0, mSummaryRight - 2 * mGap), mLabelHeight);
  FParts.FolderButton.SetBounds(mRight - ScaleValue(cFolderButtonWidth), ScaleValue(cFolderButtonTop),
    ScaleValue(cFolderButtonWidth), mButtonHeight);
  FParts.FolderLabel.SetBounds(mGap, ScaleValue(cFolderLabelTop), Max(0, FParts.FolderButton.Left - 2 * mGap),
    mLabelHeight);
  FParts.Status.SetBounds(mGap, ScaleValue(cStatusTop), Max(0, mRight - mGap), mLabelHeight);
  TAtlasControlScaling.Place(FParts.ZipButton, cGap, cButtonRowTop, cZipButtonWidth, cButtonHeight);
  TAtlasControlScaling.Place(FParts.IssueButton, 2 * cGap + cZipButtonWidth, cButtonRowTop, cIssueButtonWidth,
    cButtonHeight);
  FParts.CloseButton.SetBounds(mRight - ScaleValue(cCloseButtonWidth), ScaleValue(cButtonRowTop),
    ScaleValue(cCloseButtonWidth), mButtonHeight);
end;

procedure TAtlasReportDialog.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  FParts.ViewButton.Enabled := FParts.List.Selected <> nil;
end;

procedure TAtlasReportDialog.ViewClick(Sender: TObject);
begin
  if FParts.List.Selected <> nil then
  begin
    ViewFile(FParts.List.SelectedRow);
  end;
end;

procedure TAtlasReportDialog.FolderClick(Sender: TObject);
var
  mPicked: string;
  mDialog: TFileOpenDialog;
begin
  mPicked := '';
  if Assigned(FActions.PickFolder) then
  begin
    mPicked := FActions.PickFolder(FFolder);
  end
  else
  begin
    mDialog := TFileOpenDialog.Create(Self);
    try
      mDialog.Options := mDialog.Options + [fdoPickFolders, fdoPathMustExist];
      mDialog.DefaultFolder := FFolder;
      if mDialog.Execute then
      begin
        mPicked := mDialog.FileName;
      end;
    finally
      mDialog.Free;
    end;
  end;
  if mPicked = '' then
  begin
    Exit;
  end;
  FFolder := mPicked;
  ShowFolder;
end;

procedure TAtlasReportDialog.ZipClick(Sender: TObject);
begin
  CreateZip;
end;

procedure TAtlasReportDialog.IssueClick(Sender: TObject);
begin
  OpenIssue;
end;

procedure TAtlasReportDialog.ShowFolder;
begin
  FParts.FolderLabel.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportFolder, [FFolder]);
end;

function TAtlasReportDialog.Parts: TAtlasPackageParts;
var
  mPart: TAtlasPackagePart;
begin
  Result := [];
  for mPart := Low(TAtlasPackagePart) to High(TAtlasPackagePart) do
  begin
    if FParts.Checks[mPart].Checked and FParts.Checks[mPart].Enabled then
    begin
      Include(Result, mPart);
    end;
  end;
end;

procedure TAtlasReportDialog.Reload;
var
  mItem: TAtlasPackageFile;
  mRow: TListItem;
begin
  if FParts.List = nil then
  begin
    Exit;
  end;
  FFiles := TAtlasDiagnosticPackage.Build(FInput, Parts);
  // Eine vorher angelegte ZIP passt nicht mehr zur Auswahl.
  FZipFile := '';
  FParts.Status.Caption := '';
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    for mItem in FFiles do
    begin
      mRow := FParts.List.Items.Add;
      mRow.Caption := mItem.Name;
      mRow.SubItems.Add(SizeText(mItem.Size));
    end;
  finally
    FParts.List.Items.EndUpdate;
    FParts.List.Resort;
  end;
  if Length(FFiles) = 0 then
  begin
    FParts.Summary.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportEmpty);
  end
  else
  begin
    FParts.Summary.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportSummary, [Length(FFiles),
      SizeText(TAtlasDiagnosticPackage.TotalSize(FFiles))]);
  end;
  FParts.ZipButton.Enabled := Length(FFiles) > 0;
  FParts.ViewButton.Enabled := FParts.List.Selected <> nil;
  if FParts.Hang <> nil then
  begin
    FParts.Hang.Refresh;
  end;
end;

function TAtlasReportDialog.ViewFile(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex < 0) or (AIndex >= Length(FFiles)) then
  begin
    Exit;
  end;
  Result := FFiles[AIndex].Text;
  if Assigned(FActions.ShowText) then
  begin
    FActions.ShowText(FFiles[AIndex].Name, Result);
  end
  else
  begin
    ShowTextWindow(FFiles[AIndex].Name, Result);
  end;
end;

function TAtlasReportDialog.CreateZip: Boolean;
var
  mTarget: string;
begin
  Result := False;
  if Length(FFiles) = 0 then
  begin
    Exit;
  end;
  try
    ForceDirectories(FFolder);
    mTarget := TAtlasDiagnosticPackage.ZipTarget(FFolder, Now,
      function(AFileName: string): Boolean
      begin
        Result := FileExists(AFileName);
      end);
    TAtlasDiagnosticPackage.WriteZip(FFiles, mTarget);
  except
    on E: Exception do
    begin
      FParts.Status.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportZipFailed, [E.Message]);
      Exit;
    end;
  end;
  FZipFile := mTarget;
  FParts.Status.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportZipDone,
    [ExtractFileName(mTarget)]);
  if Assigned(FActions.ShowFile) then
  begin
    FActions.ShowFile(mTarget);
  end;
  Result := True;
end;

procedure TAtlasReportDialog.OpenIssue;
var
  mUrl: string;
begin
  mUrl := FReportUrl;
  // Nur Webadressen an den Browser; sonst die Issue-Seite des Atlas-Repositorys.
  if not TAtlasDiagnosticPackage.IsWebUrl(mUrl) then
  begin
    mUrl := TAtlasPluginSettings.cDefaultHelpReportUrl;
  end;
  if Assigned(FActions.CopyText) then
  begin
    FActions.CopyText(IssueText);
  end;
  if Assigned(FActions.OpenUrl) then
  begin
    FActions.OpenUrl(mUrl);
  end;
  FParts.Status.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportIssueDone);
end;

function TAtlasReportDialog.IssueText: string;
begin
  Result := TAtlasDiagnosticPackage.IssueTemplate(FParts.Description.Text, FInput, Parts, ExtractFileName(FZipFile),
    TAtlasStrings.Language = TAtlasLanguage.English);
end;

class function TAtlasReportDialog.SizeText(ABytes: Int64): string;
begin
  if ABytes < cBytesPerKb then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportSizeBytes, [ABytes]);
  end
  else if ABytes < cBytesPerMb then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportSizeKb, [FormatFloat('0.0', ABytes / cBytesPerKb,
      FormatSettings)]);
  end
  else
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ReportSizeMb, [FormatFloat('0.0',
      ABytes / cBytesPerMb, FormatSettings)]);
  end;
end;

class procedure TAtlasReportDialog.Execute(const AInput: TAtlasPackageInput; const AFolder, AReportUrl: string;
  const AActions: TAtlasReportActions);
var
  mDialog: TAtlasReportDialog;
begin
  mDialog := TAtlasReportDialog.CreateDialog(nil, AInput, AFolder, AReportUrl, AActions);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

function TAtlasReportDialog.Check(APart: TAtlasPackagePart): TCheckBox;
begin
  Result := FParts.Checks[APart];
end;

end.
