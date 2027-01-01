/// <summary>Dialog „Kachel bearbeiten“ (VCL): Titel, Art und die Felder der Art einer eigenen Kachel.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), aus den Optionen und aus dem Kontextmenü einer Kachel.
///   Titel       [                    ]
///   Art         [Abfrage v]
///   Felder der Art (TAtlasOwnTilePage)
///   Hinweis, was für „OK“ noch fehlt                                 [OK] [Abbrechen]
/// - Ein Wechsel der Art tauscht nur die Seite; Eingaben der anderen Arten bleiben bis zum Schließen stehen,
///   gespeichert werden die der gewählten. Die Höhe folgt der Seite, Notiz und Links lassen sich höher ziehen.
/// - Kacheln der .atlas sind nur lesbar, mit „Schließen“ statt „OK“.
/// - Rückrufe des Trackers verwirft die Seite der Abfrage beim Freigeben.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTilePages,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Options.ChoiceBox;

type
  /// <summary>Bearbeitet eine eigene Kachel.</summary>
  TAtlasOwnTileDialog = class(TAtlasDialog)
  private
    FRules: IAtlasOwnTileInputRules;
    FTile: TAtlasOwnTile;
    FReadOnly: Boolean;
    FShown: Boolean;
    FTitle: TEdit;
    FKindBox: TAtlasChoiceBox;
    FHost: TPanel;
    FPages: array[TAtlasOwnTileKind] of TAtlasOwnTilePage;
    FNote: TAtlasNoteLabel;
    FOk: TButton;
    /// <summary>Zeilen „Titel“ und „Art“.</summary>
    procedure BuildHead;
    /// <summary>Eine Seite je Art, alle unsichtbar.</summary>
    procedure BuildPages(const AChoices: IAtlasOwnTileChoices);
    /// <summary>„OK“ und „Abbrechen“ rechts, bei einer Kachel der .atlas nur „Schließen“.</summary>
    procedure BuildButtons;
    /// <summary>Seite der gewählten Art zeigen und die Höhe des Dialogs danach richten.</summary>
    procedure ShowPage;
    /// <summary>Angaben der Felder, ungeprüft.</summary>
    function Entered: TAtlasOwnTile;
    /// <summary>Hinweis und „OK“ nach dem Stand der Felder.</summary>
    procedure UpdateState;
    /// <summary>Andere Art gewählt; ein vorgegebener Titel folgt ihr.</summary>
    procedure KindChange(Sender: TObject);
    /// <summary>Titel oder ein Feld der Seite hat sich geändert.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Wie „OK“, wenn es frei ist (Strg+Enter in der Notiz).</summary>
    procedure Accept;
    /// <summary>Lesezugriff von OwnTile: Angaben der Felder, für die Ablage aufbereitet.</summary>
    function GetOwnTile: TAtlasOwnTile;
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog mit den Angaben von ATile; AChoices liefert Abfragen, Vorschau und Befehle, ARules prüft
    /// die Eingaben.</summary>
    constructor CreateFor(const ATile: TAtlasOwnTile; const AChoices: IAtlasOwnTileChoices;
      const ARules: IAtlasOwnTileInputRules);
    /// <summary>Modal zeigen; True mit den neuen Angaben in ATile nach „OK“. Eine Kachel der .atlas bleibt immer,
    /// wie sie ist.</summary>
    class function Execute(var ATile: TAtlasOwnTile; const AChoices: IAtlasOwnTileChoices;
      const ARules: IAtlasOwnTileInputRules): Boolean; static;
    /// <summary>Felder der Art AKind.</summary>
    function Page(AKind: TAtlasOwnTileKind): TAtlasOwnTilePage;
    /// <summary>Angaben der Felder für die Ablage.</summary>
    property OwnTile: TAtlasOwnTile read GetOwnTile;
    /// <summary>Feld „Titel“.</summary>
    property TitleEdit: TEdit read FTitle;
    /// <summary>Auswahlliste „Art“.</summary>
    property KindBox: TAtlasChoiceBox read FKindBox;
    /// <summary>Hinweis, was noch fehlt.</summary>
    property NoteLabel: TAtlasNoteLabel read FNote;
    /// <summary>Knopf „OK“; nil bei einer Kachel der .atlas.</summary>
    property OkButton: TButton read FOk;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileLinksPage,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Forms.Strings;

const
  cWidth = 560;
  /// <summary>Vorläufige Höhe der Seiten; die richtige setzt ShowPage.</summary>
  cHostHeight = 200;
  /// <summary>Hinweis mit bis zu zwei Zeilen.</summary>
  cNoteHeight = 32;

{ TAtlasOwnTileDialog }

constructor TAtlasOwnTileDialog.CreateFor(const ATile: TAtlasOwnTile; const AChoices: IAtlasOwnTileChoices;
  const ARules: IAtlasOwnTileInputRules);
begin
  inherited CreateDialog(nil, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.DialogTitle), cWidth);
  FRules := ARules;
  FTile := FRules.ForDialog(ATile);
  FReadOnly := ATile.Source = TAtlasOwnTileSource.Team;
  BuildHead;
  BuildPages(AChoices);
  FNote := AddNote(cNoteHeight);
  BuildButtons;
  FitHeight;
  AllowResize(FHost);
  ShowPage;
  ActiveControl := FTitle;
end;

class function TAtlasOwnTileDialog.Execute(var ATile: TAtlasOwnTile; const AChoices: IAtlasOwnTileChoices;
  const ARules: IAtlasOwnTileInputRules): Boolean;
var
  mDialog: TAtlasOwnTileDialog;
begin
  mDialog := TAtlasOwnTileDialog.CreateFor(ATile, AChoices, ARules);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      ATile := mDialog.OwnTile;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOwnTileDialog.BuildHead;
var
  mKind: TAtlasOwnTileKind;
  mKinds: TArray<string>;
begin
  FTitle := TAtlasOwnTileFields.Edit(Self, AddRow(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelTitle), TAtlasOwnTileFields.cWideField);
  FTitle.Text := FTile.Title;
  FTitle.ReadOnly := FReadOnly;
  FTitle.OnChange := FieldChange;
  mKinds := nil;
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    mKinds := mKinds + [TAtlasOwnTileEditTexts.Kind(mKind)];
  end;
  FKindBox := TAtlasOwnTileFields.Choice(Self, AddRow(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelType), TAtlasOwnTileFields.cField, mKinds);
  FKindBox.Choice := Ord(FTile.Kind);
  FKindBox.Enabled := not FReadOnly;
  FKindBox.OnChange := KindChange;
end;

procedure TAtlasOwnTileDialog.BuildPages(const AChoices: IAtlasOwnTileChoices);
var
  mPage: TAtlasOwnTilePage;
begin
  FHost := AddRow(cHostHeight);
  // Der Abstand steht über jeder Zeile der Seite.
  FHost.Margins.Top := 0;
  FPages[TAtlasOwnTileKind.Query] := TAtlasOwnTileQueryPage.CreateQuery(Self, FHost, FTile, AChoices, FRules);
  FPages[TAtlasOwnTileKind.Note] := TAtlasOwnTileNotePage.CreateNote(Self, FHost, FTile,
    procedure
    begin
      Accept;
    end);
  FPages[TAtlasOwnTileKind.Links] := TAtlasOwnTileLinksPage.CreateLinks(Self, FHost, FTile, AChoices, FRules);
  FPages[TAtlasOwnTileKind.Numbers] := TAtlasOwnTileNumbersPage.CreateNumbers(Self, FHost);
  for mPage in FPages do
  begin
    mPage.OnEdited := FieldChange;
    if FReadOnly then
    begin
      mPage.Lock;
    end;
  end;
end;

procedure TAtlasOwnTileDialog.BuildButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  mButtons.FlowStyle := fsRightLeftTopBottom;
  if FReadOnly then
  begin
    mButtons.AddButton(TAtlasFormsStrings.Text(TAtlasFormsTextId.Close), TAtlasButtonKind.Cancel);
  end
  else
  begin
    mButtons.AddButton(TAtlasFormsStrings.Text(TAtlasFormsTextId.Cancel), TAtlasButtonKind.Cancel);
    FOk := mButtons.AddButton(TAtlasFormsStrings.Text(TAtlasFormsTextId.Ok), TAtlasButtonKind.Default);
    FOk.ModalResult := mrOk;
    // Von rechts nach links angelegt, mit Tab von links nach rechts.
    FOk.TabOrder := 0;
  end;
end;

function TAtlasOwnTileDialog.Page(AKind: TAtlasOwnTileKind): TAtlasOwnTilePage;
begin
  Result := FPages[AKind];
end;

procedure TAtlasOwnTileDialog.ShowPage;
var
  mPage: TAtlasOwnTilePage;
  mRest: Integer;
begin
  for mPage in FPages do
  begin
    mPage.Visible := mPage = FPages[FTile.Kind];
  end;
  mPage := FPages[FTile.Kind];
  // Alles außer der Seite behält seine Höhe, auch in einem höher gezogenen Dialog.
  mRest := ClientHeight - FHost.Height;
  Constraints.MinHeight := 0;
  Constraints.MaxHeight := 0;
  ClientHeight := mRest + ScaleValue(mPage.PageHeight);
  Constraints.MinHeight := Height;
  if not mPage.Grows then
  begin
    Constraints.MaxHeight := Height;
  end;
  if FShown then
  begin
    mPage.Activate;
  end;
  UpdateState;
end;

procedure TAtlasOwnTileDialog.DoShow;
begin
  inherited DoShow;
  FShown := True;
  FPages[FTile.Kind].Activate;
end;

function TAtlasOwnTileDialog.Entered: TAtlasOwnTile;
begin
  Result := FTile;
  Result.Title := FTitle.Text;
  FPages[FTile.Kind].ApplyTo(Result);
end;

function TAtlasOwnTileDialog.GetOwnTile: TAtlasOwnTile;
begin
  Result := FRules.Clean(Entered);
end;

procedure TAtlasOwnTileDialog.UpdateState;
var
  mTile: TAtlasOwnTile;
  mMissing: TAtlasOwnTileMissing;
begin
  // Eingaben kommen auch schon beim Aufbau an.
  if FNote = nil then
  begin
    Exit;
  end;
  if FOk = nil then
  begin
    FNote.ShowNote(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ReadOnly), TAtlasSignalKind.Info);
    Exit;
  end;
  mTile := Entered;
  mMissing := FRules.Missing(mTile);
  FOk.Enabled := mMissing = TAtlasOwnTileMissing.None;
  FNote.ShowNote(TAtlasOwnTileEditTexts.Missing(mMissing), TAtlasSignalKind.Info);
  FTitle.TextHint := '';
  if mTile.Kind = TAtlasOwnTileKind.Query then
  begin
    FTitle.TextHint := mTile.Query;
  end;
end;

procedure TAtlasOwnTileDialog.KindChange(Sender: TObject);
var
  mDefault: Boolean;
begin
  if FKindBox.Choice < 0 then
  begin
    Exit;
  end;
  mDefault := Trim(FTitle.Text) = TAtlasOwnTileEditTexts.NewTitle(FTile.Kind);
  FTile.Kind := TAtlasOwnTileKind(FKindBox.Choice);
  if mDefault then
  begin
    FTitle.Text := TAtlasOwnTileEditTexts.NewTitle(FTile.Kind);
  end;
  ShowPage;
end;

procedure TAtlasOwnTileDialog.FieldChange(Sender: TObject);
begin
  UpdateState;
end;

procedure TAtlasOwnTileDialog.Accept;
begin
  if (FOk <> nil) and FOk.Enabled then
  begin
    ModalResult := mrOk;
  end;
end;

end.
