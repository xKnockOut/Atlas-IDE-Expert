/// <summary>Listen mit Kennungen im Ergebnisfenster, etwa persönliche Notizen, mit Bearbeiten und Löschen.</summary>
/// <remarks>
/// Listen mit Kennungen im Ergebnisfenster (#1455), zuerst die persönlichen Notizen (#545): je Gruppe (etwa Datei)
/// „Zeile: Titel“, verwaiste Notizen in einer Gruppe am Ende; Doppelklick oder Enter springt, das Kontextmenü
/// bearbeitet oder löscht den Eintrag (Entf löscht ebenfalls). Mit OnOpen führt Doppelklick bzw. Enter eine eigene
/// Aktion aus, etwa die Komponente im Designer wählen (#524). Weitere Einträge des Kontextmenüs liefert die Liste bei
/// jedem Öffnen selbst (Menu, #3334); sie stehen zwischen Bearbeiten und Löschen, mit Trennlinie davor und danach.
/// </remarks>
unit Atlas.IDE.Base.Platform.Results.Items;

interface

uses
  Vcl.Menus,
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Base.Platform.Results.View;

type
  /// <summary>Typen der Liste mit Kennungen (Atlas.Plugin.Results.Contract, #3093).</summary>
  TAtlasResultsItemAction = Atlas.Plugin.Results.Contract.TAtlasResultsItemAction;
  TAtlasResultsItemCommand = Atlas.Plugin.Results.Contract.TAtlasResultsItemCommand;
  TAtlasResultsItem = Atlas.Plugin.Results.Contract.TAtlasResultsItem;
  TAtlasResultsItemGroup = Atlas.Plugin.Results.Contract.TAtlasResultsItemGroup;
  TAtlasResultsItemList = Atlas.Plugin.Results.Contract.TAtlasResultsItemList;

  TAtlasResultsItemsPart = class(TAtlasResultsPart)
  private
    /// <summary>Gezeigte Liste mit Kennungen; Owner '' = keine.</summary>
    FList: TAtlasResultsItemList;
    FEditItem: TMenuItem;
    FDeleteItem: TMenuItem;
    /// <summary>Weitere Einträge des Moduls (FList.Menu) samt Trennlinien und ihre Aktionen; Tag des Eintrags ist der
    /// Index der Aktion.</summary>
    FExtraItems: TArray<TMenuItem>;
    /// <summary>Weitere Einträge des Kontextmenüs zum gewählten Eintrag.</summary>
    FExtraCommands: TArray<TAtlasResultsItemCommand>;
    /// <summary>Fügt einen Eintrag mit ACaption vor „Löschen“ ein.</summary>
    procedure InsertExtra(const ACaption: string; ATag: Integer);
    /// <summary>Weitere Einträge für die Auswahl neu anlegen.</summary>
    procedure FillExtra;
    /// <summary>Weitere Einträge entfernen.</summary>
    procedure ClearExtra;
    /// <summary>Menüeintrag des Moduls: führt seine Aktion für den gewählten Eintrag aus.</summary>
    procedure ExtraClick(Sender: TObject);
    /// <summary>Menüeintrag: bearbeitet den gewählten Eintrag.</summary>
    procedure EditClick(Sender: TObject);
    /// <summary>Menüeintrag: löscht den gewählten Eintrag.</summary>
    procedure DeleteClick(Sender: TObject);
  protected
    procedure Reset; override;
    procedure Popup; override;
    function KeyDown(AKey: Word): Boolean; override;
    function Open(const AData: TAtlasResultsNode): Boolean; override;
  public
    /// <summary>Teil der Ansicht AView mit den Einträgen des Kontextmenüs.</summary>
    constructor Create(AView: TAtlasResultsView);
    /// <summary>Liste mit Kennungen eines Moduls: je Gruppe ein Knoten, alles aufgeklappt.</summary>
    procedure Show(const AList: TAtlasResultsItemList);
    /// <summary>Zeigt gerade die Liste mit Kennungen von AOwner?</summary>
    function ShowsItemsOf(const AOwner: string): Boolean;
    /// <summary>Aktionen der Liste von AOwner vergessen (Modul stoppt, Regel 3); die Liste bleibt sichtbar, ohne
    /// Bearbeiten und Löschen.</summary>
    procedure Release(const AOwner: string);
    /// <summary>Kennung des gewählten Eintrags; '' ohne.</summary>
    function SelectedId: string;
    /// <summary>Bearbeitet den gewählten Eintrag über OnEdit der Liste.</summary>
    procedure EditSelected;
    /// <summary>Löscht den gewählten Eintrag über OnDelete der Liste.</summary>
    procedure DeleteSelected;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.ComCtrls;

{ TAtlasResultsItemsPart }

constructor TAtlasResultsItemsPart.Create(AView: TAtlasResultsView);
begin
  inherited Create(AView);
  // Der Text kommt mit der Liste.
  FEditItem := TAtlasResultsControls.MenuItem(AView.Menu, '', EditClick);
  FDeleteItem := TAtlasResultsControls.MenuItem(AView.Menu, '', DeleteClick);
end;

procedure TAtlasResultsItemsPart.Reset;
begin
  FList := Default(TAtlasResultsItemList);
  // Sie halten Aktionen des Moduls, auch wenn danach die Liste eines anderen steht.
  FExtraCommands := nil;
end;

procedure TAtlasResultsItemsPart.ClearExtra;
var
  mItem: TMenuItem;
begin
  for mItem in FExtraItems do
  begin
    mItem.Free;
  end;
  FExtraItems := nil;
  FExtraCommands := nil;
end;

procedure TAtlasResultsItemsPart.InsertExtra(const ACaption: string; ATag: Integer);
var
  mItem: TMenuItem;
begin
  mItem := TMenuItem.Create(View.Menu);
  mItem.Caption := ACaption;
  mItem.Tag := ATag;
  mItem.OnClick := ExtraClick;
  View.Menu.Items.Insert(View.Menu.Items.IndexOf(FDeleteItem), mItem);
  FExtraItems := FExtraItems + [mItem];
end;

procedure TAtlasResultsItemsPart.FillExtra;
var
  mId: string;
  mIndex: Integer;
begin
  ClearExtra;
  mId := SelectedId;
  if (mId = '') or not Assigned(FList.Menu) then
  begin
    Exit;
  end;
  FExtraCommands := FList.Menu(mId);
  if Length(FExtraCommands) = 0 then
  begin
    Exit;
  end;
  InsertExtra('-', -1);
  for mIndex := 0 to High(FExtraCommands) do
  begin
    InsertExtra(FExtraCommands[mIndex].Caption, mIndex);
  end;
  InsertExtra('-', -1);
end;

procedure TAtlasResultsItemsPart.ExtraClick(Sender: TObject);
var
  mId: string;
  mIndex: Integer;
  mRun: TAtlasResultsItemAction;
begin
  mId := SelectedId;
  mIndex := (Sender as TMenuItem).Tag;
  if (mId = '') or (mIndex < 0) or (mIndex > High(FExtraCommands)) then
  begin
    Exit;
  end;
  // Eigene Variable: Die Aktion darf die Liste neu füllen und damit FExtraCommands ersetzen.
  mRun := FExtraCommands[mIndex].Run;
  if Assigned(mRun) then
  begin
    mRun(mId);
  end;
end;

procedure TAtlasResultsItemsPart.Popup;
begin
  FillExtra;
  FEditItem.Caption := FList.EditCaption;
  FDeleteItem.Caption := FList.DeleteCaption;
  FEditItem.Visible := (FList.Owner <> '') and (FList.EditCaption <> '') and Assigned(FList.OnEdit);
  FDeleteItem.Visible := (FList.Owner <> '') and (FList.DeleteCaption <> '') and Assigned(FList.OnDelete);
  FEditItem.Enabled := SelectedId <> '';
  FDeleteItem.Enabled := SelectedId <> '';
end;

function TAtlasResultsItemsPart.KeyDown(AKey: Word): Boolean;
begin
  Result := (AKey = VK_DELETE) and (FList.Owner <> '') and Assigned(FList.OnDelete);
  if Result then
  begin
    DeleteSelected;
  end;
end;

function TAtlasResultsItemsPart.Open(const AData: TAtlasResultsNode): Boolean;
begin
  // TAtlasResultsNode ist ein Record (kein nil-Vergleich, E2015).
  Result := (AData.Kind = TAtlasResultsNodeKind.Item) and (AData.ItemId <> '') and
    Assigned(FList.OnOpen);
  if Result then
  begin
    FList.OnOpen(AData.ItemId);
  end;
end;

procedure TAtlasResultsItemsPart.EditClick(Sender: TObject);
begin
  EditSelected;
end;

procedure TAtlasResultsItemsPart.DeleteClick(Sender: TObject);
begin
  DeleteSelected;
end;

procedure TAtlasResultsItemsPart.Show(const AList: TAtlasResultsItemList);
var
  mGroup: TAtlasResultsItemGroup;
  mItem: TAtlasResultsItem;
  mData: TAtlasResultsNode;
  mGroupNode, mNode, mSelected: TTreeNode;
begin
  View.Clear(AList.Title);
  FList := AList;
  mSelected := nil;
  View.Tree.Items.BeginUpdate;
  try
    for mGroup in AList.Groups do
    begin
      mData := TAtlasResultsNode.Create(TAtlasResultsNodeKind.Group);
      mData.FileName := mGroup.FileName;
      mGroupNode := View.AddNode(nil, mGroup.Caption, mData);
      for mItem in mGroup.Items do
      begin
        mData := TAtlasResultsNode.Place(TAtlasResultsNodeKind.Item, mItem.FileName, mItem.Line, 0);
        mData.ItemId := mItem.Id;
        mNode := View.AddNode(mGroupNode, mItem.Caption, mData);
        if (AList.SelectId <> '') and (mItem.Id = AList.SelectId) then
        begin
          mSelected := mNode;
        end;
      end;
      mGroupNode.Expand(False);
    end;
  finally
    View.Tree.Items.EndUpdate;
  end;
  View.Select(mSelected);
end;

function TAtlasResultsItemsPart.ShowsItemsOf(const AOwner: string): Boolean;
begin
  Result := (AOwner <> '') and SameText(FList.Owner, AOwner);
end;

procedure TAtlasResultsItemsPart.Release(const AOwner: string);
begin
  // Auch angelegte Einträge halten Aktionen eines Moduls; das nächste Öffnen des Menüs legt sie neu an.
  FExtraCommands := nil;
  if not ShowsItemsOf(AOwner) then
  begin
    Exit;
  end;
  FList.OnEdit := nil;
  FList.OnDelete := nil;
  FList.OnOpen := nil;
  FList.Menu := nil;
end;

function TAtlasResultsItemsPart.SelectedId: string;
begin
  Result := View.DataOf(View.Tree.Selected).ItemId;
end;

procedure TAtlasResultsItemsPart.EditSelected;
var
  mId: string;
begin
  mId := SelectedId;
  if (mId <> '') and Assigned(FList.OnEdit) then
  begin
    FList.OnEdit(mId);
  end;
end;

procedure TAtlasResultsItemsPart.DeleteSelected;
var
  mId: string;
begin
  mId := SelectedId;
  if (mId <> '') and Assigned(FList.OnDelete) then
  begin
    FList.OnDelete(mId);
  end;
end;

end.
