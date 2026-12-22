/// <summary>Inhalt des Fensters „Atlas-Beiseitegelegt“: Liste der Blöcke, darunter der gewählte Block als
/// Zeilenvergleich.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Beiseitegelegt“ (#898), von oben nach unten: Überschrift mit der Projektgruppe, Befehle,
/// Suche, Liste (Methode, Stelle, Zeitpunkt, Name), Herkunft und Zeilen des gewählten Blocks, Statuszeile mit Anzahl
/// und letztem Hinweis, Tastenzeile. Enter und Doppelklick wenden den Block wieder an.
/// Aufbau, Suche, Auswahl und Tasten kommen von TAtlasListDetailsFrame, Texte der Zeilen aus
/// Atlas.IDE.VersionControl.Shelf.Hosting.View. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Frame;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.ListDetailsFrame,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Befehle des Fensters in der Reihenfolge der Knöpfe; bis Discard gelten sie dem gewählten Block.
  /// </summary>
  TAtlasShelfAction = (Apply, ShowPlace, Rename, Discard, Undo, Refresh);
{$SCOPEDENUMS OFF}

  /// <summary>Befehl AAction; AEntry ist der gewählte Block, leer bei Undo und Refresh ohne Auswahl.</summary>
  TAtlasShelfActionEvent = procedure(Sender: TObject; AAction: TAtlasShelfAction;
    const AEntry: TAtlasShelfEntry) of object;

  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasShelfContent = record
    /// <summary>Datei der Projektgruppe; '' ohne.</summary>
    Group: string;
    /// <summary>Alle Blöcke der Ablage.</summary>
    Entries: TAtlasShelfEntries;
    /// <summary>Gibt es einen entfernten Block zum Zurückholen?</summary>
    CanUndo: Boolean;
    /// <summary>Vergleichsbasis in Worten.</summary>
    BaseText: TFunc<string, string>;
  end;

  /// <summary>Inhalt des Fensters „Atlas-Beiseitegelegt“.</summary>
  TAtlasShelfFrame = class(TAtlasListDetailsFrame)
  private
    FButtons: array[TAtlasShelfAction] of TButton;
    FContent: TAtlasShelfContent;
    /// <summary>Gezeigte Zeilen nach der Suche.</summary>
    FShown: TAtlasShelfEntries;
    /// <summary>Hinweis hinter der Anzahl; '' ohne.</summary>
    FNotice: string;
    FOnAction: TAtlasShelfActionEvent;
    /// <summary>Knopf ASender gedrückt: meldet OnAction mit dem gewählten Block.</summary>
    procedure ButtonClick(ASender: TObject);
    /// <summary>Meldet OnAction mit dem gewählten Block.</summary>
    procedure Run(AAction: TAtlasShelfAction);
    /// <summary>Knopf zum Befehl AAction.</summary>
    function GetButton(AAction: TAtlasShelfAction): TButton;
  protected
    /// <inheritdoc/>
    procedure BuildHeader; override;
    /// <inheritdoc/>
    function Columns: TArray<TAtlasListDetailsColumn>; override;
    /// <inheritdoc/>
    function RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>; override;
    /// <inheritdoc/>
    function DetailsText(AIndex: Integer): string; override;
    /// <inheritdoc/>
    function EmptyText: string; override;
    /// <inheritdoc/>
    procedure RunRow(AIndex: Integer); override;
    /// <inheritdoc/>
    procedure UpdateDisplay; override;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt AContent; die Auswahl bleibt, der Hinweis fällt weg.</summary>
    procedure SetContent(const AContent: TAtlasShelfContent);
    /// <summary>Hinweis hinter der Anzahl bis zum nächsten SetContent.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Knopf zum Befehl AAction.</summary>
    property Buttons[AAction: TAtlasShelfAction]: TButton read GetButton;
    /// <summary>Führt einen Befehl aus.</summary>
    property OnAction: TAtlasShelfActionEvent read FOnAction write FOnAction;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Menus,
  Atlas.IDE.VersionControl.Shelf.Hosting.View,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cMethodWidth = 220;
  cPlaceWidth = 150;
  cTakenWidth = 120;
  cNameWidth = 140;
  cSeparator = ' · ';
  cCaptions: array[TAtlasShelfAction] of TAtlasShelfTextId = (TAtlasShelfTextId.ActionApply,
    TAtlasShelfTextId.ActionShowPlace, TAtlasShelfTextId.ActionRename, TAtlasShelfTextId.ActionDiscard,
    TAtlasShelfTextId.ActionUndo, TAtlasShelfTextId.ActionRefresh);

/// <summary>Taste zum Befehl AAction; 0 ohne (Enter führt die Zeile aus).</summary>
function KeyOf(AAction: TAtlasShelfAction): TShortCut;
begin
  Result := 0;
  case AAction of
    TAtlasShelfAction.Apply:
      Result := 0;
    TAtlasShelfAction.ShowPlace:
      Result := Vcl.Menus.ShortCut(Ord('O'), [ssCtrl]);
    TAtlasShelfAction.Rename:
      Result := Vcl.Menus.ShortCut(VK_F2, []);
    TAtlasShelfAction.Discard:
      Result := Vcl.Menus.ShortCut(VK_DELETE, []);
    TAtlasShelfAction.Undo:
      Result := Vcl.Menus.ShortCut(Ord('Z'), [ssCtrl]);
    TAtlasShelfAction.Refresh:
      Result := Vcl.Menus.ShortCut(VK_F5, []);
  end;
end;

{ TAtlasShelfFrame }

constructor TAtlasShelfFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Search.Edit.TextHint := TAtlasShelfTexts.Text(TAtlasShelfTextId.SearchHint);
  Keys.Caption := TAtlasShelfTexts.Text(TAtlasShelfTextId.Keys);
  // Quelltext: Festbreite.
  Details.Font.Name := 'Consolas';
  ShowRows;
end;

procedure TAtlasShelfFrame.BuildHeader;
var
  mAction: TAtlasShelfAction;
begin
  for mAction := Low(TAtlasShelfAction) to High(TAtlasShelfAction) do
  begin
    FButtons[mAction] := AddCommand(TAtlasShelfTexts.Text(cCaptions[mAction]), KeyOf(mAction), ButtonClick);
    FButtons[mAction].Tag := Ord(mAction);
  end;
end;

function TAtlasShelfFrame.GetButton(AAction: TAtlasShelfAction): TButton;
begin
  Result := FButtons[AAction];
end;

function TAtlasShelfFrame.Columns: TArray<TAtlasListDetailsColumn>;
begin
  Result := TArray<TAtlasListDetailsColumn>.Create(
    TAtlasListDetailsColumn.Make(TAtlasShelfTexts.Text(TAtlasShelfTextId.ColMethod), cMethodWidth),
    TAtlasListDetailsColumn.Make(TAtlasShelfTexts.Text(TAtlasShelfTextId.ColPlace), cPlaceWidth),
    TAtlasListDetailsColumn.Make(TAtlasShelfTexts.Text(TAtlasShelfTextId.ColTaken), cTakenWidth),
    TAtlasListDetailsColumn.Make(TAtlasShelfTexts.Text(TAtlasShelfTextId.ColName), cNameWidth));
end;

function TAtlasShelfFrame.RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>;
var
  mIndex: Integer;
begin
  FShown := TAtlasShelfView.Matching(FContent.Entries, ASearch);
  Result := nil;
  SetLength(Result, Length(FShown));
  for mIndex := 0 to High(FShown) do
  begin
    Result[mIndex] := TAtlasListDetailsRow.Make(FShown[mIndex].Id, TAtlasShelfView.Cells(FShown[mIndex]));
  end;
end;

function TAtlasShelfFrame.DetailsText(AIndex: Integer): string;
begin
  Result := TAtlasShelfView.Details(FShown[AIndex], FContent.BaseText(FShown[AIndex].Base));
end;

function TAtlasShelfFrame.EmptyText: string;
begin
  Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.NoMatch);
  if FContent.Entries = nil then
  begin
    Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.Empty);
  end;
end;

procedure TAtlasShelfFrame.RunRow(AIndex: Integer);
begin
  Run(TAtlasShelfAction.Apply);
end;

procedure TAtlasShelfFrame.UpdateDisplay;
var
  mAction: TAtlasShelfAction;
  mStatus: string;
begin
  inherited UpdateDisplay;
  for mAction := TAtlasShelfAction.Apply to TAtlasShelfAction.Discard do
  begin
    FButtons[mAction].Enabled := SelectedIndex >= 0;
  end;
  FButtons[TAtlasShelfAction.Undo].Enabled := FContent.CanUndo;
  mStatus := '';
  if FContent.Entries <> nil then
  begin
    mStatus := TAtlasShelfView.Summary(Length(FContent.Entries));
  end;
  Status.Caption := string.Join(cSeparator, [mStatus, FNotice]).Trim([' ', '·']);
end;

procedure TAtlasShelfFrame.SetContent(const AContent: TAtlasShelfContent);
begin
  FContent := AContent;
  FNotice := '';
  Heading.Caption := TAtlasShelfView.Heading(AContent.Group);
  ShowRows;
end;

procedure TAtlasShelfFrame.ShowNotice(const AText: string);
begin
  FNotice := AText;
  UpdateDisplay;
end;

procedure TAtlasShelfFrame.Run(AAction: TAtlasShelfAction);
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Default(TAtlasShelfEntry);
  if SelectedIndex >= 0 then
  begin
    mEntry := FShown[SelectedIndex];
  end;
  if Assigned(FOnAction) then
  begin
    FOnAction(Self, AAction, mEntry);
  end;
end;

procedure TAtlasShelfFrame.ButtonClick(ASender: TObject);
begin
  Run(TAtlasShelfAction((ASender as TButton).Tag));
end;

end.
