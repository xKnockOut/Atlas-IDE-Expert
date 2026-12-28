/// <summary>Dialog „An Issue anhängen“, reine VCL ohne Open Tools API.</summary>
/// <remarks>
/// Dialog „An Issue anhängen“ (#1276), reine VCL ohne Open Tools API:
///   Issue: [ATL-123 Titel            ▼]
///   (Hinweis: hochladen bzw. GitHub-Rückfall über Zwischenablage und Kommentar)
///   Was anhängen?   (TAtlasAttachSources: Bildschirmfoto, Formular, Logdatei, Notizen)
///   [ ] Kommentar mit Verweis auf die Anhänge:
///       [                                                       ]
///   Wird erst mit „Senden“ übertragen:  Name | Größe
///                                                  [Senden] [Abbrechen]
/// - Die Liste zeigt genau die Dateien, die gesendet werden; sie liegen
///   zugleich im Ordner des Laufs (IAtlasAttachTemp), Doppelklick öffnet eine
///   zur Kontrolle. Gesendet wird nichts im Dialog: Die IDE-Schicht liest nach
///   „Senden“ Key, Files, Comment und WithComment.
/// - Text im Kommentar setzt den Haken davor.
/// - Rechte (#2437, LocksOf): Fehlt das Recht für Dateien bzw. den Kommentar am
///   gewählten Issue, ist dieser Teil gesperrt (Schloss, Tooltip), geht nicht
///   mit hinaus, und der Hinweis nennt den Grund. Gefragt wird beim Öffnen, nach
///   einem Wechsel des Issues und nach jedem Lesen der Rechte (Watch); Auswahl
///   und Text bleiben.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.AttachDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tracker.Issues.Hosting.AttachSources,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker,
  Atlas.IDE.Tracker.Issues.Contract.Attach;

type
  /// <summary>Was der Dialog anbieten kann; die IDE-Schicht füllt es.</summary>
  TAtlasAttachDialogInput = record
    /// <summary>Anzeigename des Trackers („YouTrack“, „GitHub“).</summary>
    Tracker: string;
    /// <summary>Nimmt der Tracker Dateien an (sonst Rückfall über Zwischenablage und Kommentar)?</summary>
    CanUpload: Boolean;
    /// <summary>Vorschläge „KEY Titel“ (etwa aus „Meine Issues“).</summary>
    Issues: TArray<string>;
    /// <summary>Vorgewähltes Issue (das aktuelle bzw. das der Vorschau); '' = keins.</summary>
    Key: string;
    /// <summary>Kennung aus der Eingabe; '' = ungültig.</summary>
    KeyOf: TFunc<string, string>;
    /// <summary>Was die Gruppe „Was anhängen?“ anbietet.</summary>
    Sources: TAtlasAttachSourcesInput;
    /// <summary>Datei mit dem zugeordneten Programm öffnen; nil = nichts.</summary>
    OpenFile: TProc<string>;
    /// <summary>Auswahl, wer den Kommentar am Issue mit dieser Kennung sieht (#2436); nil = keine Auswahl.</summary>
    AudienceOf: TFunc<string, IAtlasAudienceChoice>;
    /// <summary>Was am Issue mit dieser Kennung gesperrt ist (#2437); nil = nie etwas.</summary>
    LocksOf: TFunc<string, TAtlasAttachLocks>;
    /// <summary>Nimmt entgegen, was nach jedem Lesen der Rechte laufen soll (#2437); mit nil endet das. nil = die
    /// Rechte ändern sich nicht, solange der Dialog offen ist.</summary>
    Watch: TProc<TProc>;
    /// <summary>Leere Eingabe mit leeren Quellen.</summary>
    class function Empty: TAtlasAttachDialogInput; static;
  end;

  /// <summary>Steuerelemente des Dialogs außerhalb der Quellen; sie gehören dem Dialog.</summary>
  TAtlasAttachDialogParts = record
    Issue: TComboBox;
    Hint: TLabel;
    Comment: TCheckBox;
    /// <summary>Wer den Kommentar sieht (#2436); ausgeblendet ohne Auswahl.</summary>
    Audience: TAtlasAudiencePicker;
    CommentMemo: TMemo;
    List: TListView;
    Send: TButton;
  end;

  TAtlasAttachDialog = class(TAtlasDialog)
  public const
    cGap = 8;
    cDialogWidth = 680;
  private
    FInput: TAtlasAttachDialogInput;
    FTemp: IAtlasAttachTemp;
    FSources: TAtlasAttachSources;
    FFiles: TAtlasAttachFiles;
    FPaths: TArray<string>;
    FParts: TAtlasAttachDialogParts;
    FFilled: Boolean;
    /// <summary>BuildControls ist durch; vorher kann CreateWnd schon laufen (ClientWidth im Konstruktor).</summary>
    FBuilt: Boolean;
    /// <summary>Sperrt den Kommentar mit Schloss und Tooltip (#2437).</summary>
    FLocks: TAtlasControlLocks;
    /// <summary>Was am zuletzt gültigen Issue gesperrt ist.</summary>
    FLocked: TAtlasAttachLocks;
    /// <summary>Steuerelemente des Dialogs anlegen.</summary>
    procedure BuildControls;
    /// <summary>Eingabe des Issues und Hinweis zum Hochladen.</summary>
    procedure AddIssueRows(var ATop: Integer);
    /// <summary>Kommentar mit Verweis auf die Anhänge.</summary>
    procedure AddCommentRows(var ATop: Integer);
    /// <summary>Liste der Dateien, die gesendet werden.</summary>
    procedure AddFileList(var ATop: Integer);
    /// <summary>„Senden“ und „Abbrechen“ unten rechts.</summary>
    procedure AddButtons(ATop: Integer);
    /// <summary>Einträge der Auswahllisten (brauchen das Fenster); einmal, sobald Fenster und Steuerelemente da sind.
    /// </summary>
    procedure FillLists;
    /// <summary>Quellen oder Kommentar-Haken geändert: Liste neu.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Issue geändert: Sperren und Senden neu bewerten.</summary>
    procedure TextChanged(Sender: TObject);
    /// <summary>Kommentar geändert: mit Text den Haken „Kommentar“ setzen.</summary>
    procedure CommentChanged(Sender: TObject);
    /// <summary>Doppelklick in der Liste: gewählte Datei zur Kontrolle öffnen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Liste der Anhänge aus den Quellen neu aufbauen.</summary>
    procedure Rebuild;
    /// <summary>Schalter „Senden“ freigeben, wenn gesendet werden kann.</summary>
    procedure UpdateSend;
    /// <summary>Fragt, was am gewählten Issue gesperrt ist (#2437). True, wenn sich das geändert hat; eine unfertige
    /// Kennung ändert nichts.</summary>
    function AskLocks: Boolean;
    /// <summary>Auswahl, wer den Kommentar sieht, zum gewählten Issue zeigen; eine unfertige Kennung ändert nichts.
    /// </summary>
    procedure ShowAudience;
    /// <summary>Hinweis unter dem Issue nach Sperren und Auswahl.</summary>
    procedure ShowNote(Sender: TObject);
    /// <summary>Kommentar und Hinweis nach den Sperren; die Quellen folgen mit Rebuild.</summary>
    procedure ShowLocks;
    /// <summary>Sperren neu bewerten und den Dialog nachziehen, wenn sie sich geändert haben.</summary>
    procedure FollowRights;
  protected
    procedure CreateWnd; override;
    procedure DoClose(var Action: TCloseAction); override;
  public
    /// <summary>ATemp: Ordner dieses Laufs (bleibt beim Aufrufer, der ihn nach Senden oder Abbrechen leert).
    /// </summary>
    constructor CreateFor(AOwner: TComponent; const AInput: TAtlasAttachDialogInput; const ATemp: IAtlasAttachTemp);
    destructor Destroy; override;
    /// <summary>Gewählte Kennung; '' = ungültig.</summary>
    function Key: string;
    /// <summary>Dateien, die gesendet werden (Namen eindeutig).</summary>
    function Files: TAtlasAttachFiles;
    /// <summary>Text des Kommentars; '' ohne Haken oder ohne Recht.</summary>
    function CommentText: string;
    /// <summary>Kommentar mitsenden?</summary>
    function WithComment: Boolean;
    /// <summary>Kann gesendet werden (gültige Kennung und etwas zu senden)?</summary>
    function CanSend: Boolean;
    /// <summary>„1,5 KB“ wie in der Issue-Vorschau.</summary>
    class function SizeText(ABytes: Int64): string; static;
    /// <summary>Steuerelemente (für Tests).</summary>
    [TestSeam]
    property Parts: TAtlasAttachDialogParts read FParts;
    /// <summary>Gruppe „Was anhängen?“ (für Tests).</summary>
    [TestSeam]
    property Sources: TAtlasAttachSources read FSources;
  end;

  /// <summary>Bild des Formulars bzw. Frames im Designer mit seinem Namen; nil ohne. Der Aufrufer gibt es frei.
  /// </summary>
  TAtlasDesignerImageFunc = reference to function(out AName: string): TBitmap;

  /// <summary>„An Issue anhängen“ als Fenster (IAtlasAttachDialogs); die Quellen der IDE sammelt es selbst.
  /// </summary>
  TAtlasAttachDialogs = class(TInterfacedObject, IAtlasAttachDialogs)
  private
    FReport: TFunc<IAtlasDebugReportSource>;
    FDesignerImage: TAtlasDesignerImageFunc;
    /// <summary>Bericht des Debuggers; nil ohne.</summary>
    function DebugReport: IAtlasDebugReportSource;
  public
    /// <summary>AReport liefert den Bericht des Debuggers (#1455) oder nil, solange kein Modul eine Debug-Sitzung
    /// kennt; ADesignerImage das Bild des Formulars im Designer (nil = keins).</summary>
    constructor Create(const AReport: TFunc<IAtlasDebugReportSource>; const ADesignerImage: TAtlasDesignerImageFunc);
    /// <inheritdoc/>
    function LaunchProject: string;
    /// <inheritdoc/>
    function Ask(const AAsk: TAtlasAttachAsk; out AAnswer: TAtlasAttachAnswer): Boolean;
    /// <inheritdoc/>
    function CopyImages(const AImages: TAtlasAttachFiles; AGap: Integer): Integer;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Hosting.Capture,
  Atlas.IDE.Tracker.Issues.Hosting.Attach.Sources;

const
  // Maße bei 96 dpi.
  cLabelTop = 4;
  cLabelHeight = 15;
  cEditHeight = 23;
  cCheckHeight = 21;
  /// <summary>Linke Kante des Felds „Issue“ hinter seiner Beschriftung.</summary>
  cIssueLeft = 70;
  cIssueLabelWidth = 60;
  cIssueRow = 30;
  /// <summary>Hinweis unter dem Issue: zwei Zeilen.</summary>
  cHintHeight = 32;
  cHintRow = 38;
  cCheckRow = 24;
  cMemoHeight = 60;
  cListLabelRow = 20;
  cListHeight = 110;
  cNameColumnWidth = 480;
  cSizeColumnWidth = 120;
  cBottomHeight = 44;
  cButtonWidth = 110;
  cButtonHeight = 28;
  cBytesPerKilobyte = 1024;

{ TAtlasAttachDialogInput }

class function TAtlasAttachDialogInput.Empty: TAtlasAttachDialogInput;
begin
  Result := Default(TAtlasAttachDialogInput);
  Result.Sources := TAtlasAttachSourcesInput.Empty;
end;

/// <summary>Hinweis unter dem Issue: was gesperrt ist (#2437), sonst wie die Dateien zum Tracker kommen.</summary>
function HintText(const AInput: TAtlasAttachDialogInput; const ALocks: TAtlasAttachLocks): string;
begin
  Result := ALocks.Files;
  if Result = '' then
  begin
    Result := ALocks.Comment;
  end
  else if (ALocks.Comment <> '') and (ALocks.Comment <> ALocks.Files) then
  begin
    Result := ALocks.Files + #13#10 + ALocks.Comment;
  end;
  if (Result = '') and AInput.CanUpload then
  begin
    Result := TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachUploadHint, [AInput.Tracker]);
  end
  else if Result = '' then
  begin
    Result := TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachFallbackHint, [AInput.Tracker]);
  end;
end;

{ TAtlasAttachDialog }

constructor TAtlasAttachDialog.CreateFor(AOwner: TComponent; const AInput: TAtlasAttachDialogInput;
  const ATemp: IAtlasAttachTemp);
begin
  inherited CreateDialog(AOwner, '', 0);
  FInput := AInput;
  // Nicht festhalten: Die Quellen kopieren das Bild, der Aufrufer gibt es frei.
  FInput.Sources.FormImage := nil;
  FTemp := ATemp;
  FSources := TAtlasAttachSources.Create(Self, AInput.Sources);
  FSources.OnChanged := Changed;
  FLocks := TAtlasControlLocks.Create(Self);
  Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCaption);
  BorderStyle := bsDialog;
  Position := poMainFormCenter;
  ClientWidth := ScaleValue(cDialogWidth);
  BuildControls;
  if Assigned(FInput.Watch) then
  begin
    FInput.Watch(FollowRights);
  end;
end;

destructor TAtlasAttachDialog.Destroy;
begin
  if Assigned(FInput.Watch) then
  begin
    FInput.Watch(nil);
  end;
  FreeAndNil(FSources);
  FFiles := nil;
  FPaths := nil;
  inherited;
end;

procedure TAtlasAttachDialog.CreateWnd;
begin
  inherited;
  FillLists;
end;

procedure TAtlasAttachDialog.DoClose(var Action: TCloseAction);
begin
  FSources.Cancel;
  inherited;
end;

procedure TAtlasAttachDialog.AddIssueRows(var ATop: Integer);
var
  mLabel: TLabel;
begin
  mLabel := TLabel.Create(Self);
  mLabel.Parent := Self;
  TAtlasControlScaling.Place(mLabel, cGap, ATop + cLabelTop, cIssueLabelWidth, cLabelHeight);
  mLabel.Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachIssue);
  FParts.Issue := TComboBox.Create(Self);
  FParts.Issue.Parent := Self;
  TAtlasControlScaling.Place(FParts.Issue, cGap + cIssueLeft, ATop, cDialogWidth - 2 * cGap - cIssueLeft, cEditHeight);
  FParts.Issue.Anchors := [akLeft, akTop, akRight];
  FParts.Issue.Style := csDropDown;
  FParts.Issue.OnChange := TextChanged;
  FParts.Issue.Text := FInput.Key;
  Inc(ATop, cIssueRow);
  FParts.Hint := TAtlasWrapLabel.Create(Self);
  FParts.Hint.Parent := Self;
  FParts.Hint.AutoSize := False;
  TAtlasControlScaling.Place(FParts.Hint, cGap, ATop, cDialogWidth - 2 * cGap, cHintHeight);
  FParts.Hint.Anchors := [akLeft, akTop, akRight];
  FParts.Hint.Caption := HintText(FInput, FLocked);
  Inc(ATop, cHintRow);
end;

procedure TAtlasAttachDialog.AddCommentRows(var ATop: Integer);
begin
  FParts.Comment := TCheckBox.Create(Self);
  FParts.Comment.Parent := Self;
  TAtlasControlScaling.Place(FParts.Comment, cGap, ATop, cDialogWidth - 2 * cGap - (cGap + TAtlasAudiencePicker.cWidth),
    cCheckHeight);
  FParts.Comment.Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachComment);
  FParts.Comment.OnClick := Changed;
  FParts.Audience := TAtlasAudiencePicker.CreateIn(Self, Self);
  TAtlasControlScaling.Place(FParts.Audience, cDialogWidth - cGap - TAtlasAudiencePicker.cWidth, ATop,
    TAtlasAudiencePicker.cWidth, cEditHeight);
  FParts.Audience.Anchors := [akTop, akRight];
  FParts.Audience.OnPicked := ShowNote;
  Inc(ATop, cCheckRow);
  FParts.CommentMemo := TMemo.Create(Self);
  FParts.CommentMemo.Parent := Self;
  TAtlasControlScaling.Place(FParts.CommentMemo, cGap, ATop, cDialogWidth - 2 * cGap, cMemoHeight);
  FParts.CommentMemo.Anchors := [akLeft, akTop, akRight];
  FParts.CommentMemo.ScrollBars := ssVertical;
  // Tippen schreibt keine Dateien neu, nur „Senden“ wird geprüft.
  FParts.CommentMemo.OnChange := CommentChanged;
  Inc(ATop, cMemoHeight + cGap);
end;

procedure TAtlasAttachDialog.AddFileList(var ATop: Integer);
var
  mLabel: TLabel;
  mColumn: TListColumn;
begin
  mLabel := TLabel.Create(Self);
  mLabel.Parent := Self;
  TAtlasControlScaling.Place(mLabel, cGap, ATop, cDialogWidth - 2 * cGap, cLabelHeight);
  mLabel.Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachFiles);
  Inc(ATop, cListLabelRow);
  FParts.List := TAtlasListView.Create(Self);
  FParts.List.Parent := Self;
  TAtlasControlScaling.Place(FParts.List, cGap, ATop, cDialogWidth - 2 * cGap, cListHeight);
  FParts.List.Anchors := [akLeft, akTop, akRight];
  FParts.List.ViewStyle := vsReport;
  FParts.List.ReadOnly := True;
  FParts.List.RowSelect := True;
  FParts.List.ShowColumnHeaders := True;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung zu FPaths über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(FParts.List);
  mColumn := FParts.List.Columns.Add;
  mColumn.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnName);
  mColumn.Width := FParts.List.ScaleValue(cNameColumnWidth);
  mColumn := FParts.List.Columns.Add;
  mColumn.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnSize);
  mColumn.Width := FParts.List.ScaleValue(cSizeColumnWidth);
  mColumn.Alignment := taRightJustify;
  FParts.List.OnDblClick := ListDblClick;
  Inc(ATop, cListHeight + cGap);
end;

procedure TAtlasAttachDialog.AddButtons(ATop: Integer);
var
  mBottom: TPanel;
  mButton: TButton;
begin
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.BevelOuter := bvNone;
  TAtlasControlScaling.Place(mBottom, 0, ATop, cDialogWidth, cBottomHeight);
  mBottom.Anchors := [akLeft, akTop, akRight];
  FParts.Send := TButton.Create(Self);
  FParts.Send.Parent := mBottom;
  TAtlasControlScaling.Place(FParts.Send, cDialogWidth - 2 * (cButtonWidth + cGap), cGap, cButtonWidth, cButtonHeight);
  FParts.Send.Anchors := [akTop, akRight];
  FParts.Send.Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachSend);
  FParts.Send.Default := True;
  FParts.Send.ModalResult := mrOk;
  mButton := TButton.Create(Self);
  mButton.Parent := mBottom;
  TAtlasControlScaling.Place(mButton, cDialogWidth - (cButtonWidth + cGap), cGap, cButtonWidth, cButtonHeight);
  mButton.Anchors := [akTop, akRight];
  mButton.Caption := TAtlasStrings.Text(TAtlasTextId.ProjectSettingsCancel);
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
end;

procedure TAtlasAttachDialog.BuildControls;
var
  mTop: Integer;
begin
  mTop := cGap;
  AddIssueRows(mTop);
  FSources.Build(mTop);
  AddCommentRows(mTop);
  AddFileList(mTop);
  AddButtons(mTop);
  ClientHeight := ScaleValue(mTop + cBottomHeight);
  // Größer ziehen: Felder werden breiter, die Dateiliste nimmt die Höhe auf.
  AllowResize(FParts.List);
  FBuilt := True;
  // ClientWidth im Konstruktor legt das Fenster schon vor BuildControls an: dann hier füllen.
  if HandleAllocated then
  begin
    FillLists;
  end;
end;

procedure TAtlasAttachDialog.FillLists;
var
  mText: string;
begin
  if FFilled or not FBuilt then
  begin
    Exit;
  end;
  FFilled := True;
  // Einträge von Auswahllisten brauchen das Fenster: nicht im Konstruktor.
  FParts.Issue.Items.BeginUpdate;
  try
    for mText in FInput.Issues do
    begin
      FParts.Issue.Items.Add(mText);
    end;
  finally
    FParts.Issue.Items.EndUpdate;
  end;
  ShowAudience;
  if AskLocks then
  begin
    ShowLocks;
  end;
  // Mit dem Hauptfenster des Programms meldet sich die Gruppe schon selbst.
  if not FSources.FillLists then
  begin
    Rebuild;
  end;
end;

procedure TAtlasAttachDialog.Changed(Sender: TObject);
begin
  Rebuild;
end;

procedure TAtlasAttachDialog.TextChanged(Sender: TObject);
begin
  if FFilled then
  begin
    ShowAudience;
  end;
  FollowRights;
  UpdateSend;
end;

procedure TAtlasAttachDialog.ShowAudience;
var
  mKey: string;
  mChoice: IAtlasAudienceChoice;
begin
  mKey := Key;
  if (mKey = '') or not Assigned(FInput.AudienceOf) then
  begin
    Exit;
  end;
  mChoice := FInput.AudienceOf(mKey);
  if mChoice <> FParts.Audience.Source then
  begin
    FParts.Audience.Bind(mChoice);
    ShowNote(Self);
  end;
end;

procedure TAtlasAttachDialog.ShowNote(Sender: TObject);
begin
  FParts.Hint.Caption := HintText(FInput, FLocked);
  // Der Tracker beschränkt nur den Kommentar; ein Bildschirmfoto dazu sehen weiter alle.
  if FInput.CanUpload and FParts.Audience.Audience.Limited and (FLocked.Files = '') and (FLocked.Comment = '') then
  begin
    FParts.Hint.Caption := FParts.Hint.Caption + #13#10 +
      TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCommentLimited);
  end;
end;

function TAtlasAttachDialog.AskLocks: Boolean;
var
  mKey: string;
  mLocks: TAtlasAttachLocks;
begin
  Result := False;
  mKey := Key;
  if (mKey = '') or not Assigned(FInput.LocksOf) then
  begin
    Exit;
  end;
  mLocks := FInput.LocksOf(mKey);
  Result := (mLocks.Files <> FLocked.Files) or (mLocks.Comment <> FLocked.Comment);
  FLocked := mLocks;
end;

procedure TAtlasAttachDialog.ShowLocks;
begin
  FSources.Lock := FLocked.Files;
  FLocks.Apply(FParts.Comment, True, FLocked.Comment);
  FLocks.Apply(FParts.CommentMemo, True, FLocked.Comment);
  FParts.Audience.Enabled := FLocked.Comment = '';
  ShowNote(Self);
end;

procedure TAtlasAttachDialog.FollowRights;
begin
  // Vorher sind die Steuerelemente noch nicht alle da (OnChange beim Aufbau); FillLists fragt dann selbst.
  if FFilled and AskLocks then
  begin
    ShowLocks;
    Rebuild;
  end;
end;

procedure TAtlasAttachDialog.CommentChanged(Sender: TObject);
begin
  // Wer Text einträgt, will ihn senden: Haken setzen (OnClick baut die Liste neu).
  if Trim(FParts.CommentMemo.Lines.Text) <> '' then
  begin
    FParts.Comment.Checked := True;
  end;
  UpdateSend;
end;

procedure TAtlasAttachDialog.ListDblClick(Sender: TObject);
var
  mIndex: Integer;
begin
  // Kontrolle vor dem Senden: nur Bilder und Texte, die Atlas selbst geschrieben hat.
  if FParts.List.Selected = nil then
  begin
    Exit;
  end;
  mIndex := TAtlasListRows.RowIndexOf(FParts.List.Selected);
  if (mIndex >= 0) and (mIndex < Length(FPaths)) and (FPaths[mIndex] <> '') and Assigned(FInput.OpenFile) then
  begin
    FInput.OpenFile(FPaths[mIndex]);
  end;
end;

procedure TAtlasAttachDialog.UpdateSend;
begin
  if FParts.Send <> nil then
  begin
    FParts.Send.Enabled := CanSend;
  end;
end;

/// <summary>Der Ordner des Laufs enthält genau die Dateien von AFiles; Ergebnis: ihre Pfade.</summary>
function WriteTemp(const ATemp: IAtlasAttachTemp; const AFiles: TAtlasAttachFiles): TArray<string>;
var
  mFile: TAtlasAttachFile;
begin
  Result := nil;
  if ATemp = nil then
  begin
    Exit;
  end;
  ATemp.Cleanup;
  for mFile in AFiles do
  begin
    Result := Result + [ATemp.Write(mFile)];
  end;
end;

/// <summary>Liste der Dateien; ohne Dateien, aber mit Kommentar: „nur Kommentar“.</summary>
procedure FillFileList(AList: TListView; const AFiles: TAtlasAttachFiles; AWithComment: Boolean);
var
  mFile: TAtlasAttachFile;
  mItem: TListItem;
begin
  AList.Items.BeginUpdate;
  try
    AList.Items.Clear;
    for mFile in AFiles do
    begin
      mItem := AList.Items.Add;
      mItem.Caption := mFile.DisplayName;
      mItem.SubItems.Add(TAtlasAttachDialog.SizeText(mFile.Size));
    end;
    if (Length(AFiles) = 0) and AWithComment then
    begin
      AList.Items.Add.Caption := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCommentOnly);
    end;
  finally
    AList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(AList);
end;

procedure TAtlasAttachDialog.Rebuild;
var
  mFiles: TAtlasAttachFiles;
begin
  if not FFilled then
  begin
    Exit;
  end;
  mFiles := nil;
  FSources.UpdateState;
  FSources.Collect(mFiles);
  FFiles := TAtlasAttachFile.UniqueNames(mFiles);
  FPaths := WriteTemp(FTemp, FFiles);
  FillFileList(FParts.List, FFiles, WithComment);
  UpdateSend;
end;

function TAtlasAttachDialog.Key: string;
var
  mText: string;
  mSpace: Integer;
begin
  mText := Trim(FParts.Issue.Text);
  // „ATL-123 Titel“ aus den Vorschlägen: nur die Kennung.
  mSpace := Pos(' ', mText);
  if mSpace > 0 then
  begin
    mText := Copy(mText, 1, mSpace - 1);
  end;
  if Assigned(FInput.KeyOf) then
  begin
    Result := FInput.KeyOf(mText);
  end
  else
  begin
    Result := mText;
  end;
end;

function TAtlasAttachDialog.Files: TAtlasAttachFiles;
begin
  Result := FFiles;
end;

function TAtlasAttachDialog.CommentText: string;
begin
  Result := '';
  if WithComment then
  begin
    Result := Trim(FParts.CommentMemo.Lines.Text);
  end;
end;

function TAtlasAttachDialog.WithComment: Boolean;
begin
  Result := FParts.Comment.Checked and (FLocked.Comment = '');
end;

function TAtlasAttachDialog.CanSend: Boolean;
begin
  Result := (Key <> '') and ((Length(FFiles) > 0) or (CommentText <> ''));
end;

class function TAtlasAttachDialog.SizeText(ABytes: Int64): string;
begin
  Result := FormatFloat('#,##0.0', ABytes / cBytesPerKilobyte, FormatSettings) + ' KB';
end;

{ TAtlasAttachDialogs }

constructor TAtlasAttachDialogs.Create(const AReport: TFunc<IAtlasDebugReportSource>;
  const ADesignerImage: TAtlasDesignerImageFunc);
begin
  inherited Create;
  FReport := AReport;
  FDesignerImage := ADesignerImage;
end;

function TAtlasAttachDialogs.DebugReport: IAtlasDebugReportSource;
begin
  Result := nil;
  if Assigned(FReport) then
  begin
    Result := FReport();
  end;
end;

function TAtlasAttachDialogs.LaunchProject: string;
begin
  Result := TAtlasIdeAttachSources.LaunchProject(DebugReport);
end;

/// <summary>Eingaben des Dialogs aus AAsk und den Quellen der IDE: Prozess, Debug-Notiz, Exceptions und Bild des
/// Formulars (ohne es weiter; der Rest des Dialogs bleibt nutzbar).</summary>
function DialogInput(const AAsk: TAtlasAttachAsk; const AReport: IAtlasDebugReportSource;
  const ADesignerImage: TAtlasDesignerImageFunc): TAtlasAttachDialogInput;
begin
  Result := TAtlasAttachDialogInput.Empty;
  Result.Tracker := AAsk.Tracker;
  Result.CanUpload := AAsk.CanUpload;
  Result.Issues := AAsk.Issues;
  Result.Key := AAsk.Key;
  Result.KeyOf := AAsk.KeyOf;
  Result.OpenFile := AAsk.OpenFile;
  Result.LocksOf := AAsk.LocksOf;
  Result.AudienceOf := AAsk.AudienceOf;
  Result.Watch := AAsk.Watch;
  Result.Sources.LogFiles := AAsk.LogFiles;
  Result.Sources.LogLines := AAsk.LogLines;
  Result.Sources.ReadLog := AAsk.ReadLog;
  Result.Sources.MaxImageWidth := AAsk.MaxImageWidth;
  Result.Sources.RaiseProgram := AAsk.RaiseProgram;
  Result.Sources.Extra := AAsk.Extra;
  Result.Sources.ProcessId := TAtlasIdeAttachSources.ProcessId(AReport);
  TAtlasIdeAttachSources.DebugNote(AReport, Result.Sources.DebugNote, Result.Sources.DebugNoteName);
  Result.Sources.ExceptionsText := TAtlasIdeAttachSources.ExceptionsText(AReport, Result.Sources.ExceptionCount);
  if not Assigned(ADesignerImage) then
  begin
    Exit;
  end;
  try
    Result.Sources.FormImage := ADesignerImage(Result.Sources.FormName);
  except
    on E: Exception do
    begin
      Result.Sources.FormImage := nil;
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
end;

function TAtlasAttachDialogs.Ask(const AAsk: TAtlasAttachAsk; out AAnswer: TAtlasAttachAnswer): Boolean;
var
  mInput: TAtlasAttachDialogInput;
  mDialog: TAtlasAttachDialog;
begin
  AAnswer := Default(TAtlasAttachAnswer);
  mInput := DialogInput(AAsk, DebugReport, FDesignerImage);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, AAsk.Temp);
  finally
    // Der Dialog hat eine Kopie des Formularbilds.
    mInput.Sources.FormImage.Free;
    mInput.Sources.FormImage := nil;
  end;
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AAnswer.Key := mDialog.Key;
      AAnswer.Files := mDialog.Files;
      AAnswer.Comment := mDialog.CommentText;
      AAnswer.Audience := mDialog.Parts.Audience.Audience;
      AAnswer.WithComment := mDialog.WithComment;
    end;
  finally
    mDialog.Free;
  end;
end;

function TAtlasAttachDialogs.CopyImages(const AImages: TAtlasAttachFiles; AGap: Integer): Integer;
var
  mBitmaps: TArray<TBitmap>;
  mBitmap, mStacked: TBitmap;
  mImage: TAtlasAttachFile;
begin
  mBitmaps := nil;
  try
    for mImage in AImages do
    begin
      mBitmap := TAtlasAttachImages.FromPng(mImage.Data);
      if mBitmap <> nil then
      begin
        mBitmaps := mBitmaps + [mBitmap];
      end;
    end;
    mStacked := TAtlasAttachImages.Stacked(mBitmaps, AGap);
    try
      if mStacked <> nil then
      begin
        Clipboard.Assign(mStacked);
      end;
    finally
      mStacked.Free;
    end;
    Result := Length(mBitmaps);
  finally
    for mBitmap in mBitmaps do
    begin
      mBitmap.Free;
    end;
  end;
end;

end.
