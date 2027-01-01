/// <summary>Knöpfe einer Links-Kachel im Dialog „Kachel bearbeiten“ (VCL): Liste, Aufnahme, Änderung.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807).
///   Beschriftung | Ziel
///   [Weblink …] [Befehl ▾] [Entfernen]
///   Hinweis: nur http(s) und Atlas-Befehle
/// Doppelklick und F2 ändern den gewählten Eintrag, Entf entfernt ihn. Befehle wählt eine Suchliste
/// (TAtlasChoiceDialog), weil die Befehlspalette zu viele für ein Menü hat. Stand und Prüfung liegen in
/// IAtlasOwnTileLinkList.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileLinksPage;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTilePages,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Knopf ändern (ACommand: Beschriftung seines Befehls, '' bei einer Webadresse); False bei Abbruch.
  /// </summary>
  TAtlasOwnTileLinkEdit = reference to function(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean;
  /// <summary>Befehl aus ACaptions wählen; False bei Abbruch.</summary>
  TAtlasOwnTileCommandPick = reference to function(const ACaptions: TArray<string>; var AIndex: Integer): Boolean;

  /// <summary>Links: Liste der Knöpfe mit Beschriftung und Ziel.</summary>
  TAtlasOwnTileLinksPage = class(TAtlasOwnTilePage)
  private
    FLinks: IAtlasOwnTileLinkList;
    FCommands: TArray<TAtlasOwnTileCommand>;
    FList: TAtlasListView;
    FAddUrl: TButton;
    FAddCommand: TButton;
    FRemove: TButton;
    FReadOnly: Boolean;
    /// <summary>Beim Füllen meldet die Liste ihre Auswahl nicht.</summary>
    FFilling: Boolean;
    /// <summary>Ist in der Liste eine Zeile gewählt? Ein Klick ins Leere hebt die Auswahl auf.</summary>
    FPicked: Boolean;
    FOnEditLink: TAtlasOwnTileLinkEdit;
    FOnPickCommand: TAtlasOwnTileCommandPick;
    /// <summary>Knöpfe unter der Liste.</summary>
    procedure BuildButtons;
    /// <summary>Liste mit den Spalten Beschriftung und Ziel.</summary>
    procedure BuildList;
    /// <summary>Zeilen aus FLinks zeigen, Auswahl und Knöpfe nachziehen.</summary>
    procedure ShowLinks;
    /// <summary>„Weblink …“: Adresse und Beschriftung erfragen und aufnehmen.</summary>
    procedure AddUrlClick(Sender: TObject);
    /// <summary>„Befehl ▾“: Befehl aus der Suchliste aufnehmen.</summary>
    procedure AddCommandClick(Sender: TObject);
    /// <summary>„Entfernen“ und Entf.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Doppelklick und F2: gewählten Eintrag ändern.</summary>
    procedure ChangeClick(Sender: TObject);
    /// <summary>Entf und F2 in der Liste.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Andere Zeile gewählt.</summary>
    procedure ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
  public
    /// <summary>Liste mit den Knöpfen von ATile; Befehle zur Auswahl aus AChoices, Liste nach ARules.</summary>
    constructor CreateLinks(ADialog: TAtlasDialog; AHost: TWinControl; const ATile: TAtlasOwnTile;
      const AChoices: IAtlasOwnTileChoices; const ARules: IAtlasOwnTileInputRules);
    procedure Activate; override;
    procedure Lock; override;
    function Grows: Boolean; override;
    procedure ApplyTo(var ATile: TAtlasOwnTile); override;
    /// <summary>Liste der Knöpfe.</summary>
    property List: TAtlasListView read FList;
    /// <summary>„Weblink …“.</summary>
    property AddUrlButton: TButton read FAddUrl;
    /// <summary>„Befehl ▾“.</summary>
    property AddCommandButton: TButton read FAddCommand;
    /// <summary>„Entfernen“.</summary>
    property RemoveButton: TButton read FRemove;
    /// <summary>Statt TAtlasOwnTileLinkDialog (Tests).</summary>
    [TestSeam]
    property OnEditLink: TAtlasOwnTileLinkEdit read FOnEditLink write FOnEditLink;
    /// <summary>Statt der Suchliste der Befehle (Tests).</summary>
    [TestSeam]
    property OnPickCommand: TAtlasOwnTileCommandPick read FOnPickCommand write FOnPickCommand;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileLinkDialog,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Vcl.Forms.Choice;

const
  cPageHeight = 210;
  cGap = TAtlasDialog.cRowGap;
  cButtonPadding = 32;
  cCaptionColumn = 150;
  cTargetColumn = 200;
  /// <summary>Spalte „Ziel“ füllt den Rest.</summary>
  cFillColumn = 1;

{ TAtlasOwnTileLinksPage }

constructor TAtlasOwnTileLinksPage.CreateLinks(ADialog: TAtlasDialog; AHost: TWinControl;
  const ATile: TAtlasOwnTile; const AChoices: IAtlasOwnTileChoices; const ARules: IAtlasOwnTileInputRules);
begin
  inherited CreatePage(ADialog, AHost);
  PageHeight := cPageHeight;
  FCommands := AChoices.Commands;
  FLinks := ARules.NewLinkList(ATile.Links, FCommands);
  FOnEditLink :=
    function(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean
    begin
      Result := TAtlasOwnTileLinkDialog.Execute(ALink, ACommand);
    end;
  FOnPickCommand :=
    function(const ACaptions: TArray<string>; var AIndex: Integer): Boolean
    begin
      Result := TAtlasChoiceDialog.Execute(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LinkCommandTitle),
        TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.CommandPrompt), ACaptions, AIndex);
    end;
  // Von unten nach oben: Hinweis, Knöpfe, die Liste nimmt den Rest.
  AddFooter(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LinksHint) + ' ' +
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LinksKeys));
  BuildButtons;
  BuildList;
end;

procedure TAtlasOwnTileLinksPage.BuildButtons;
var
  mRow: TFlowPanel;
begin
  mRow := TFlowPanel.Create(Dialog);
  mRow.AutoSize := True;
  mRow.BevelOuter := bvNone;
  mRow.AlignWithMargins := True;
  mRow.Margins.SetBounds(0, Dialog.ScaleValue(cGap), 0, 0);
  mRow.Align := alBottom;
  mRow.Parent := Self;
  FAddUrl := Dialog.NewTextButton(mRow, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ButtonAddUrl),
    cButtonPadding, cGap);
  FAddUrl.OnClick := AddUrlClick;
  FAddCommand := Dialog.NewTextButton(mRow, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ButtonAddCommand),
    cButtonPadding, cGap);
  FAddCommand.OnClick := AddCommandClick;
  FRemove := Dialog.NewTextButton(mRow, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ButtonRemove),
    cButtonPadding, cGap);
  FRemove.OnClick := RemoveClick;
  FRemove.Enabled := False;
end;

procedure TAtlasOwnTileLinksPage.BuildList;
begin
  FList := TAtlasListView.Create(Self);
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(0, Dialog.ScaleValue(cGap div 2), 0, 0);
  FList.Align := alClient;
  FList.Parent := Self;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnCaption), cCaptionColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnTarget), cTargetColumn);
  FList.FillColumn(cFillColumn, cTargetColumn);
  FList.OnSelectItem := ListSelect;
  FList.OnDblClick := ChangeClick;
  FList.OnKeyDown := ListKeyDown;
end;

procedure TAtlasOwnTileLinksPage.ShowLinks;
var
  mIndex: Integer;
  mItem: TListItem;
  mLink: TAtlasOwnTileLink;
begin
  // Ohne Fenster nimmt die Liste keine Zeilen an.
  FList.HandleNeeded;
  FFilling := True;
  try
    FList.Items.BeginUpdate;
    try
      FList.Items.Clear;
      for mIndex := 0 to High(FLinks.Links) do
      begin
        mItem := FList.Items.Add;
        mItem.Caption := FLinks.Caption(mIndex);
        mLink := FLinks.Links[mIndex];
        mItem.SubItems.Add(TAtlasOwnTileEditTexts.LinkTarget(mLink, FLinks.CommandCaption(mLink.Target)));
      end;
    finally
      FList.Items.EndUpdate;
    end;
    FList.SelectDataRow(FLinks.Selected);
  finally
    FFilling := False;
  end;
  FPicked := FLinks.Selected >= 0;
  FRemove.Enabled := FPicked;
  FieldChange(Self);
end;

procedure TAtlasOwnTileLinksPage.AddUrlClick(Sender: TObject);
var
  mLink: TAtlasOwnTileLink;
begin
  mLink := TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, '', '');
  if FOnEditLink(mLink, '') and FLinks.AddUrl(mLink.Caption, mLink.Target) then
  begin
    ShowLinks;
  end;
end;

procedure TAtlasOwnTileLinksPage.AddCommandClick(Sender: TObject);
var
  mCaptions: TArray<string>;
  mIndex: Integer;
begin
  mCaptions := nil;
  SetLength(mCaptions, Length(FCommands));
  for mIndex := 0 to High(FCommands) do
  begin
    mCaptions[mIndex] := FCommands[mIndex].Caption;
  end;
  mIndex := -1;
  if FOnPickCommand(mCaptions, mIndex) then
  begin
    FLinks.AddCommand(mIndex);
    ShowLinks;
  end;
end;

procedure TAtlasOwnTileLinksPage.RemoveClick(Sender: TObject);
begin
  FLinks.Remove;
  ShowLinks;
end;

procedure TAtlasOwnTileLinksPage.ChangeClick(Sender: TObject);
var
  mLink: TAtlasOwnTileLink;
  mCommand: string;
begin
  if FReadOnly or (not FPicked) then
  begin
    Exit;
  end;
  mLink := FLinks.Links[FLinks.Selected];
  mCommand := '';
  if mLink.Kind = TAtlasOwnTileLinkKind.Command then
  begin
    mCommand := FLinks.CommandCaption(mLink.Target);
  end;
  if FOnEditLink(mLink, mCommand) and FLinks.Change(mLink.Caption, mLink.Target) then
  begin
    ShowLinks;
  end;
end;

procedure TAtlasOwnTileLinksPage.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Shift = []) and (Key = VK_F2) then
  begin
    Key := 0;
    ChangeClick(Sender);
  end
  else if (Shift = []) and (Key = VK_DELETE) and FPicked and (not FReadOnly) then
  begin
    Key := 0;
    RemoveClick(Sender);
  end;
end;

procedure TAtlasOwnTileLinksPage.ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if FFilling then
  begin
    Exit;
  end;
  FPicked := ASelected;
  FRemove.Enabled := FPicked;
  if ASelected then
  begin
    FLinks.Selected := AItem.Index;
  end;
end;

procedure TAtlasOwnTileLinksPage.Activate;
begin
  ShowLinks;
end;

procedure TAtlasOwnTileLinksPage.Lock;
begin
  FReadOnly := True;
  FAddUrl.Visible := False;
  FAddCommand.Visible := False;
  FRemove.Visible := False;
end;

function TAtlasOwnTileLinksPage.Grows: Boolean;
begin
  Result := True;
end;

procedure TAtlasOwnTileLinksPage.ApplyTo(var ATile: TAtlasOwnTile);
begin
  ATile.Links := Copy(FLinks.Links);
end;

end.
