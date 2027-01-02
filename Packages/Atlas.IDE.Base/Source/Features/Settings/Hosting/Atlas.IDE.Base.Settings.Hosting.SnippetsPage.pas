/// <summary>Seite „Snippets“ unter Tools › Optionen: Code-Vorlagen mit Herkunft; eigene anlegen, bearbeiten,
/// löschen.</summary>
/// <remarks>
/// Seite „Snippets“ unter Tools › Optionen › Drittanbieter › Atlas (#51, #227): alle Code-Vorlagen mit Herkunft
/// (eigene, IDE, mitgeliefert); eigene lassen sich anlegen, bearbeiten und löschen, mitgelieferte und IDE-Vorlagen als
/// eigene kopieren. Reine VCL, im Code aufgebaut wie Atlas.IDE.Base.Settings.Hosting.Page; das Datenmodell ist
/// TAtlasSnippetCatalog. Gespeichert wird beim Schließen des Dialogs mit OK (TAtlasSnippetOptions in
/// Atlas.IDE.Base.Settings.Hosting.SubPages).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.SnippetsPage;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.IDE.Base.Settings.Hosting.SnippetCatalog;

type
  TAtlasSnippetsPage = class(TFrame)
  private
    FCatalog: TAtlasSnippetCatalog;
    FList: TListView;
    FPrefix: TEdit;
    FName: TEdit;
    FDescription: TEdit;
    FBody: TMemo;
    FReadOnlyHint: TLabel;
    FNew: TButton;
    FCopy: TButton;
    FDelete: TButton;
    // Felder werden gerade aus dem Katalog gefüllt: Änderungen nicht zurückschreiben.
    FFilling: Boolean;
    /// <summary>Neues Eingabefeld ACaption auf AParent bei ATop.</summary>
    function AddField(AParent: TWinControl; const ACaption: string; ATop: Integer): TEdit;
    /// <summary>Leiste unten mit „Neu“, „Kopieren“ und „Löschen“.</summary>
    procedure CreateButtons;
    /// <summary>Liste der Vorlagen links.</summary>
    procedure CreateList;
    /// <summary>Felder der gewählten Vorlage rechts.</summary>
    procedure CreateEditor;
    /// <summary>Füllt die Liste und wählt ASelect.</summary>
    procedure FillList(ASelect: Integer);
    /// <summary>Zeigt den gewählten Eintrag in den Feldern; mitgelieferte nur lesbar.</summary>
    procedure ShowEntry;
    /// <summary>Index des gewählten Eintrags oder -1.</summary>
    function Selected: Integer;
    /// <summary>Zeile gewählt: Eintrag zeigen.</summary>
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Feld geändert: übernimmt den Wert in einen eigenen Eintrag.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Knopf: neuer eigener Eintrag.</summary>
    procedure NewClick(Sender: TObject);
    /// <summary>Knopf: gewählten Eintrag als eigenen kopieren.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Knopf: gewählten eigenen Eintrag löschen.</summary>
    procedure DeleteClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Übernimmt ACatalog (gibt ihn frei).</summary>
    procedure Load(ACatalog: TAtlasSnippetCatalog);
    /// <summary>'' ohne Fehler, sonst die Meldung zur ersten fehlerhaften Vorlage (die dann ausgewählt ist).</summary>
    function Validate: string;
    /// <summary>Katalog der Vorlagen.</summary>
    property Catalog: TAtlasSnippetCatalog read FCatalog;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  // Knöpfe Neu, Kopieren, Löschen (links, Breite) und Lage der Felder Präfix, Name, Beschreibung.
  cNewLeft = 4;
  cNarrowButtonWidth = 90;
  cCopyLeft = 100;
  cCopyWidth = 150;
  cDeleteLeft = 256;
  cPrefixTop = 4;
  cNameTop = 32;
  cDescriptionTop = 60;
  /// <summary>Anfangsgröße der Seite (logische Pixel); die IDE passt sie an ihren Bereich an.</summary>
  cPageWidth = 560;
  cPageHeight = 420;
  /// <summary>Leiste der Knöpfe unten: Höhe, Oberkante und Höhe der Knöpfe.</summary>
  cButtonBarHeight = 34;
  cButtonTop = 4;
  cButtonHeight = 25;
  /// <summary>Liste links: Breite und Breiten der Spalten Präfix und Name.</summary>
  cListWidth = 230;
  cPrefixColumnWidth = 90;
  cNameColumnWidth = 130;
  /// <summary>Rand der Felder im Bereich rechts.</summary>
  cEditorMargin = 4;
  /// <summary>Feldzeile: Beschriftung (Breite, Höhe, Versatz nach unten auf Höhe des Textes im Feld), linke Kante
  /// und Höhe des Feldes.</summary>
  cCaptionWidth = 90;
  cCaptionHeight = 15;
  cCaptionOffset = 4;
  cFieldLeft = 100;
  cFieldHeight = 23;
  /// <summary>Text der Vorlage: Oberkante und Breite der Beschriftung, Oberkante und Höhe des Feldes.</summary>
  cBodyCaptionTop = 92;
  cBodyCaptionWidth = 300;
  cBodyTop = 110;
  cBodyHeight = 200;

{$R *.dfm}

/// <summary>Knopf ACaption in der Leiste APanel an der Stelle ALeft mit der Breite AWidth (logische Pixel).
/// </summary>
function NewButton(APanel: TPanel; const ACaption: string; ALeft, AWidth: Integer; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(APanel.Owner);
  Result.Parent := APanel;
  TAtlasControlScaling.Place(Result, ALeft, cButtonTop, AWidth, cButtonHeight);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
end;

{ TAtlasSnippetsPage }

constructor TAtlasSnippetsPage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Name := 'AtlasSnippetsPage';
  Width := ScaleValue(cPageWidth);
  Height := ScaleValue(cPageHeight);
  CreateButtons;
  CreateList;
  CreateEditor;
  ShowEntry;
end;

destructor TAtlasSnippetsPage.Destroy;
begin
  FCatalog.Free;
  inherited Destroy;
end;

function TAtlasSnippetsPage.AddField(AParent: TWinControl; const ACaption: string; ATop: Integer): TEdit;
var
  mCaption: TLabel;
begin
  mCaption := TLabel.Create(Self);
  mCaption.Parent := AParent;
  TAtlasControlScaling.Place(mCaption, cEditorMargin, ATop + cCaptionOffset, cCaptionWidth, cCaptionHeight);
  mCaption.Caption := ACaption;
  Result := TEdit.Create(Self);
  Result.Parent := AParent;
  Result.SetBounds(Result.ScaleValue(cFieldLeft), Result.ScaleValue(ATop),
    AParent.Width - Result.ScaleValue(cFieldLeft + cEditorMargin),
    Result.ScaleValue(cFieldHeight));
  Result.Anchors := [akLeft, akTop, akRight];
  Result.OnChange := FieldChange;
end;

procedure TAtlasSnippetsPage.CreateButtons;
var
  mButtons: TPanel;
begin
  mButtons := TPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alBottom;
  mButtons.BevelOuter := bvNone;
  mButtons.Height := mButtons.ScaleValue(cButtonBarHeight);
  mButtons.ParentBackground := True;
  FNew := NewButton(mButtons, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsNew), cNewLeft,
    cNarrowButtonWidth, NewClick);
  FCopy := NewButton(mButtons, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsCopy), cCopyLeft, cCopyWidth,
    CopyClick);
  FDelete := NewButton(mButtons, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsDelete), cDeleteLeft,
    cNarrowButtonWidth, DeleteClick);
end;

procedure TAtlasSnippetsPage.CreateList;
var
  mColumn: TListColumn;
begin
  FList := TAtlasListView.Create(Self);
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(FList);
  FList.Parent := Self;
  FList.Align := alLeft;
  FList.AlignWithMargins := True;
  FList.Width := FList.ScaleValue(cListWidth);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  mColumn := FList.Columns.Add;
  mColumn.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsPrefix);
  mColumn.Width := FList.ScaleValue(cPrefixColumnWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsName);
  mColumn.Width := FList.ScaleValue(cNameColumnWidth);
  FList.OnSelectItem := ListSelect;
end;

procedure TAtlasSnippetsPage.CreateEditor;
var
  mEditor: TPanel;
  mCaption: TLabel;
begin
  mEditor := TPanel.Create(Self);
  mEditor.Parent := Self;
  mEditor.Align := alClient;
  mEditor.BevelOuter := bvNone;
  mEditor.ParentBackground := True;
  FPrefix := AddField(mEditor, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsPrefix), cPrefixTop);
  FName := AddField(mEditor, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsName), cNameTop);
  FDescription := AddField(mEditor, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsDescription),
    cDescriptionTop);
  mCaption := TLabel.Create(Self);
  mCaption.Parent := mEditor;
  TAtlasControlScaling.Place(mCaption, cEditorMargin, cBodyCaptionTop, cBodyCaptionWidth, cCaptionHeight);
  mCaption.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsBody);
  FBody := TMemo.Create(Self);
  FBody.Parent := mEditor;
  FBody.SetBounds(FBody.ScaleValue(cEditorMargin), FBody.ScaleValue(cBodyTop),
    mEditor.Width - FBody.ScaleValue(2 * cEditorMargin),
    FBody.ScaleValue(cBodyHeight));
  FBody.Anchors := [akLeft, akTop, akRight, akBottom];
  FBody.ScrollBars := ssBoth;
  FBody.WordWrap := False;
  FBody.WantTabs := False;
  FBody.Font.Name := 'Consolas';
  FBody.OnChange := FieldChange;
  FReadOnlyHint := TAtlasWrapLabel.Create(Self);
  FReadOnlyHint.Parent := mEditor;
  FReadOnlyHint.Align := alBottom;
  FReadOnlyHint.AlignWithMargins := True;
  TAtlasUiTheme.UseFontColor(FReadOnlyHint, clGrayText);
  FReadOnlyHint.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsReadOnly);
end;

procedure TAtlasSnippetsPage.ShowEntry;
var
  mIndex: Integer;
  mEntry: TAtlasSnippetEntry;
  mCanEdit: Boolean;
begin
  mIndex := Selected;
  FFilling := True;
  try
    if mIndex < 0 then
    begin
      FPrefix.Text := '';
      FName.Text := '';
      FDescription.Text := '';
      FBody.Text := '';
      mCanEdit := False;
    end
    else
    begin
      mEntry := FCatalog.Entry(mIndex);
      FPrefix.Text := mEntry.Snippet.Prefix;
      FName.Text := mEntry.Snippet.Name;
      FDescription.Text := mEntry.Snippet.Description;
      FBody.Text := StringReplace(mEntry.Snippet.Body, #10, #13#10, [rfReplaceAll]);
      mCanEdit := FCatalog.Editable(mIndex);
    end;
  finally
    FFilling := False;
  end;
  FPrefix.ReadOnly := not mCanEdit;
  FName.ReadOnly := not mCanEdit;
  FDescription.ReadOnly := not mCanEdit;
  FBody.ReadOnly := not mCanEdit;
  FReadOnlyHint.Visible := (mIndex >= 0) and not mCanEdit;
  FCopy.Enabled := mIndex >= 0;
  FDelete.Enabled := mCanEdit;
  FNew.Enabled := FCatalog <> nil;
end;

function OriginText(AOrigin: TAtlasSnippetOrigin): string;
begin
  case AOrigin of
    TAtlasSnippetOrigin.User:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsOriginUser);
    TAtlasSnippetOrigin.Ide:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsOriginIde);
  else
    Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsOriginBuiltIn);
  end;
end;

/// <summary>Spalte „Name“ der Vorlage AIndex in ACatalog: Name, Herkunft und, falls eine andere Vorlage mit demselben
/// Kürzel gilt, „ersetzt“.</summary>
function NameText(ACatalog: TAtlasSnippetCatalog; AIndex: Integer): string;
var
  mSnippet: TAtlasSnippet;
  mDetail: string;
begin
  mSnippet := ACatalog.Entry(AIndex).Snippet;
  mDetail := OriginText(mSnippet.Origin);
  if ACatalog.Replaced(AIndex) then
  begin
    mDetail := mDetail + ', ' + TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsReplaced);
  end;
  Result := mSnippet.Name + ' (' + mDetail + ')';
end;

procedure TAtlasSnippetsPage.FillList(ASelect: Integer);
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FFilling := True;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    if FCatalog <> nil then
    begin
      for mIndex := 0 to FCatalog.Count - 1 do
      begin
        mItem := FList.Items.Add;
        mItem.Caption := FCatalog.Entry(mIndex).Snippet.Prefix;
        mItem.SubItems.Add(NameText(FCatalog, mIndex));
      end;
    end;
  finally
    FList.Items.EndUpdate;
    TAtlasListView.ResortList(FList);
    FFilling := False;
  end;
  if (ASelect >= 0) and (ASelect < FList.Items.Count) then
  begin
    TAtlasListRows.SelectRowIn(FList, ASelect, False, True);
  end;
  ShowEntry;
end;

function TAtlasSnippetsPage.Selected: Integer;
begin
  if (FCatalog = nil) or (FList.Selected = nil) then
  begin
    Result := -1;
  end
  else
  begin
    Result := TAtlasListRows.RowIndexOf(FList.Selected);
  end;
end;

procedure TAtlasSnippetsPage.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not FFilling then
  begin
    ShowEntry;
  end;
end;

procedure TAtlasSnippetsPage.FieldChange(Sender: TObject);
var
  mIndex: Integer;
  mSnippet: TAtlasSnippet;
begin
  mIndex := Selected;
  if FFilling or (mIndex < 0) or not FCatalog.Editable(mIndex) then
  begin
    Exit;
  end;
  mSnippet := FCatalog.Entry(mIndex).Snippet;
  mSnippet.Prefix := Trim(FPrefix.Text);
  mSnippet.Name := Trim(FName.Text);
  mSnippet.Description := Trim(FDescription.Text);
  mSnippet.Body := StringReplace(StringReplace(FBody.Text, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
  FCatalog.Update(mIndex, mSnippet);
  // Nur die Zeile in der Liste anpassen; die Auswahl bleibt.
  TAtlasListRows.SetRowCell(FList, mIndex, 0, FCatalog.Entry(mIndex).Snippet.Prefix);
  TAtlasListRows.SetRowCell(FList, mIndex, 1, NameText(FCatalog, mIndex));
end;

procedure TAtlasSnippetsPage.NewClick(Sender: TObject);
begin
  if FCatalog = nil then
  begin
    Exit;
  end;
  FillList(FCatalog.AddNew);
  if FPrefix.CanFocus and FPrefix.Showing then
  begin
    FPrefix.SetFocus;
  end;
end;

procedure TAtlasSnippetsPage.CopyClick(Sender: TObject);
begin
  if Selected >= 0 then
  begin
    FillList(FCatalog.CopyAsOwn(Selected));
  end;
end;

procedure TAtlasSnippetsPage.DeleteClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := Selected;
  if (mIndex < 0) or not FCatalog.Editable(mIndex) then
  begin
    Exit;
  end;
  FCatalog.Delete(mIndex);
  if mIndex >= FCatalog.Count then
  begin
    mIndex := FCatalog.Count - 1;
  end;
  FillList(mIndex);
end;

procedure TAtlasSnippetsPage.Load(ACatalog: TAtlasSnippetCatalog);
begin
  FCatalog.Free;
  FCatalog := ACatalog;
  FillList(0);
end;

function TAtlasSnippetsPage.Validate: string;
var
  mProblems: TArray<TAtlasSnippetProblem>;
  mReason: string;
begin
  Result := '';
  if (FCatalog = nil) or FCatalog.Validate(mProblems) then
  begin
    Exit;
  end;
  case mProblems[0].Kind of
    TAtlasSnippetProblemKind.PrefixMissing:
      mReason := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsPrefixMissing);
    TAtlasSnippetProblemKind.PrefixInvalid:
      mReason := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsPrefixInvalid);
    TAtlasSnippetProblemKind.PrefixTwice:
      mReason := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsPrefixTwice);
  else
    mReason := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsBodyMissing);
  end;
  Result := Format(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SnippetsInvalid),
    [FCatalog.Entry(mProblems[0].Index).Snippet.Prefix, mReason]);
  FillList(mProblems[0].Index);
end;

end.
