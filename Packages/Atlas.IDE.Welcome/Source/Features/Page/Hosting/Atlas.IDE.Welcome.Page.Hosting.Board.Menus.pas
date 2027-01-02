/// <summary>Menüs der Tafel: Rechtsklick auf einen Bereich sowie „Layout“ und „Bereich hinzufügen“ der
/// Leiste.</summary>
/// <remarks>
/// Menüs der Tafel (#767, #3096): Rechtsklick auf einen Bereich
/// („Ausblenden“ wie #628, „Einstellungen dazu …“, „Seite anpassen“) und die
/// Menüs „Layout“ und „Bereich hinzufügen“ der Leiste. Eigene Kacheln (#3807)
/// haben dazu „Bearbeiten …“ und „Aktualisieren“, wenn die Quelle der Tafel sie
/// nennt (IAtlasOwnTileMenu).</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Board.Menus;

interface

uses
  System.Classes,
  Vcl.Menus,
  Atlas.Text.TestSeam,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Board.Shared;

type
  /// <summary>Kontextmenü eines Bereichs („Ausblenden“, „Einstellungen dazu …“, „Seite anpassen“) und die Menüs
  /// „Layout“ und „Bereich hinzufügen“ der Leiste.</summary>
  TAtlasWelcomeBoardMenus = class(TComponent)
  private
    FBoard: TAtlasWelcomeBoardBase;
    FSectionMenu: TPopupMenu;
    FMenuId: string;
    FBarMenu: TPopupMenu;
    FOnAskName: TAtlasWelcomeAskName;
    FOnConfirm: TAtlasWelcomeConfirm;
    /// <summary>Fügt dem Menü eines Bereichs einen Eintrag hinzu.</summary>
    procedure AddSectionItem(const ACaption: string; ATag: Integer; const AOnClick: TNotifyEvent);
    /// <summary>Fügt dem Menü der Leiste einen Eintrag mit Text und Klick hinzu.</summary>
    function AddBarItem(const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
    /// <summary>Menü eines Bereichs geht auf: Einträge für den Bereich unter dem Klick vorbereiten.</summary>
    procedure SectionMenuPopup(Sender: TObject);
    /// <summary>„Ausblenden“: Bereich ausblenden, mit „Rückgängig“ an der Stelle des Klicks.</summary>
    procedure SectionMenuHide(Sender: TObject);
    /// <summary>„Einstellungen dazu …“: Optionsseite mit der Einstellung des Bereichs.</summary>
    procedure SectionMenuSettings(Sender: TObject);
    /// <summary>Befehle der eigenen Kachel AId (#3807); leer für andere Bereiche.</summary>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <summary>„Bearbeiten …“: Dialog der eigenen Kachel.</summary>
    procedure SectionMenuEdit(Sender: TObject);
    /// <summary>„Aktualisieren“: eigene Kachel jetzt laden bzw. zählen.</summary>
    procedure SectionMenuRefresh(Sender: TObject);
    /// <summary>„Seite anpassen“: Bearbeitungsmodus umschalten.</summary>
    procedure SectionMenuCustomize(Sender: TObject);
    /// <summary>Wechselt zum gewählten Layout, wenn es nicht schon aktiv ist.</summary>
    procedure LayoutMenuSwitch(Sender: TObject);
    /// <summary>„Neues Layout“: Namen erfragen und eine Kopie des aktiven Layouts anlegen.</summary>
    procedure LayoutMenuNew(Sender: TObject);
    /// <summary>„Umbenennen“: neuen Namen erfragen und das aktive Layout umbenennen.</summary>
    procedure LayoutMenuRename(Sender: TObject);
    /// <summary>„Löschen“: nach Rückfrage das aktive Layout löschen, nicht das letzte.</summary>
    procedure LayoutMenuDelete(Sender: TObject);
    /// <summary>Gewählten ausgeblendeten Bereich an der Einfügelinie zeigen.</summary>
    procedure AddMenuClick(Sender: TObject);
    /// <summary>Fragt einen Namen ab; OnAskName ersetzt den Dialog.</summary>
    function AskName(const APrompt: string; var AName: string): Boolean;
    /// <summary>Zeigt AText als Frage (AQuestion) oder Hinweis; OnConfirm ersetzt den Dialog.</summary>
    function Confirm(const AText: string; AQuestion: Boolean): Boolean;
    /// <summary>Gibt es schon ein Layout mit dem Namen AName (getrimmt, Groß/klein egal)?</summary>
    function NameTaken(const AName: string): Boolean;
  public
    /// <summary>Legt die Menüs für die Tafel ABoard an.</summary>
    constructor Create(ABoard: TAtlasWelcomeBoardBase); reintroduce;
    /// <summary>Menü „Layout“ bzw. „Bereich hinzufügen“ füllen, ohne es zu zeigen (auch für Tests).</summary>
    procedure BuildLayoutMenu;
    /// <summary>Füllt das Menü „Bereich hinzufügen“ mit allen Atlas-Bereichen; sichtbare sind abgehakt.</summary>
    procedure BuildAddMenu;
    /// <summary>Kontextmenü für den Bereich AId vorbereiten (auch für Tests).</summary>
    procedure PrepareSectionMenu(const AId: string);
    /// <summary>Rechtsklick „Ausblenden“ (#628-Weg) an Titel und Fläche von AFrame; AOn = False nimmt es ab.
    /// </summary>
    procedure AttachTo(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean);
    /// <summary>Menü bei Rechtsklick auf einen Bereich.</summary>
    property SectionMenu: TPopupMenu read FSectionMenu;
    /// <summary>Menü der Leiste (Layout bzw. Bereich hinzufügen).</summary>
    property BarMenu: TPopupMenu read FBarMenu;
    /// <summary>Fragt einen Namen ab (für Tests ohne Dialog).</summary>
    [TestSeam]
    property OnAskName: TAtlasWelcomeAskName read FOnAskName write FOnAskName;
    /// <summary>Fragt nach oder zeigt einen Hinweis (für Tests ohne Dialog).</summary>
    [TestSeam]
    property OnConfirm: TAtlasWelcomeConfirm read FOnConfirm write FOnConfirm;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Page.Contract.Sources;

const
  // Tag der Einträge im Kontextmenü eines Bereichs.
  cTagHide = 1;
  cTagSettings = 2;
  cTagCustomize = 3;
  cTagLine = 4;
  cTagEdit = 5;
  cTagRefresh = 6;

/// <summary>Bereich, in dem AComponent liegt; '' ohne.</summary>
function SectionIdOf(AComponent: TComponent): string;
var
  mControl: TControl;
begin
  Result := '';
  if not (AComponent is TControl) then
  begin
    Exit;
  end;
  mControl := TControl(AComponent);
  while (mControl <> nil) and not (mControl is TAtlasWelcomeSectionFrame) do
  begin
    mControl := mControl.Parent;
  end;
  if mControl <> nil then
  begin
    Result := TAtlasWelcomeSectionFrame(mControl).SectionId;
  end;
end;

/// <summary>AText als Teil einer Menübeschriftung: Ein "&amp;" erscheint, statt ein Tastenkürzel zu setzen.</summary>
function EscapedForMenu(const AText: string): string;
begin
  Result := StringReplace(AText, '&', '&&', [rfReplaceAll]);
end;

/// <summary>AText als ganze Menübeschriftung: wie EscapedForMenu, und "-" bleibt ein Eintrag statt einer Trennlinie.
/// </summary>
function MenuCaption(const AText: string): string;
begin
  Result := EscapedForMenu(AText);
  if Result = cLineCaption then
  begin
    Result := '&' + Result;
  end;
end;

{ TAtlasWelcomeBoardMenus }

constructor TAtlasWelcomeBoardMenus.Create(ABoard: TAtlasWelcomeBoardBase);
begin
  inherited Create(ABoard);
  FBoard := ABoard;
  FSectionMenu := TPopupMenu.Create(Self);
  FSectionMenu.OnPopup := SectionMenuPopup;
  AddSectionItem(TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.Edit), cTagEdit, SectionMenuEdit);
  AddSectionItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeHide), cTagHide, SectionMenuHide);
  AddSectionItem(TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.Refresh), cTagRefresh, SectionMenuRefresh);
  AddSectionItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeSettings), cTagSettings,
    SectionMenuSettings);
  AddSectionItem('-', cTagLine, nil);
  AddSectionItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeCustomize), cTagCustomize,
    SectionMenuCustomize);
  FBarMenu := TPopupMenu.Create(Self);
end;

procedure TAtlasWelcomeBoardMenus.AddSectionItem(const ACaption: string; ATag: Integer;
  const AOnClick: TNotifyEvent);
var
  mItem: TMenuItem;
begin
  mItem := TMenuItem.Create(FSectionMenu);
  mItem.Caption := ACaption;
  mItem.Tag := ATag;
  mItem.OnClick := AOnClick;
  FSectionMenu.Items.Add(mItem);
end;

function TAtlasWelcomeBoardMenus.AddBarItem(const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FBarMenu);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  FBarMenu.Items.Add(Result);
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuPopup(Sender: TObject);
begin
  PrepareSectionMenu(SectionIdOf(FSectionMenu.PopupComponent));
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuHide(Sender: TObject);
var
  mId: string;
  mWhere: TPoint;
begin
  mId := FMenuId;
  if mId = '' then
  begin
    Exit;
  end;
  mWhere := FSectionMenu.PopupPoint;
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.HideSectionAt(mId, mWhere);
    end);
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuSettings(Sender: TObject);
var
  mId: string;
begin
  mId := FMenuId;
  if mId = '' then
  begin
    Exit;
  end;
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.ShowSectionSettings(mId);
    end);
end;

function TAtlasWelcomeBoardMenus.ActionsOf(const AId: string): TAtlasOwnTileActions;
var
  mMenu: IAtlasOwnTileMenu;
begin
  Result := [];
  if (AId <> '') and Supports(FBoard.Source, IAtlasOwnTileMenu, mMenu) then
  begin
    Result := mMenu.ActionsOf(AId);
  end;
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuEdit(Sender: TObject);
var
  mId: string;
begin
  mId := FMenuId;
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    var
      mMenu: IAtlasOwnTileMenu;
    begin
      if Supports(ASource, IAtlasOwnTileMenu, mMenu) then
      begin
        mMenu.EditTile(mId);
      end;
    end);
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuRefresh(Sender: TObject);
var
  mId: string;
begin
  mId := FMenuId;
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    var
      mMenu: IAtlasOwnTileMenu;
    begin
      if Supports(ASource, IAtlasOwnTileMenu, mMenu) then
      begin
        mMenu.RefreshTile(mId);
      end;
    end);
end;

procedure TAtlasWelcomeBoardMenus.SectionMenuCustomize(Sender: TObject);
begin
  FBoard.SetEditingLater(not FBoard.State.Editing);
end;

procedure TAtlasWelcomeBoardMenus.LayoutMenuSwitch(Sender: TObject);
var
  mIndex: Integer;
  mName: string;
begin
  mIndex := (Sender as TMenuItem).Tag;
  if (mIndex < 0) or (mIndex > High(FBoard.State.LayoutNames)) or
    SameText(FBoard.State.LayoutNames[mIndex], FBoard.State.ActiveLayout) then
  begin
    Exit;
  end;
  mName := FBoard.State.LayoutNames[mIndex];
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.SwitchLayout(mName);
    end);
end;

procedure TAtlasWelcomeBoardMenus.LayoutMenuNew(Sender: TObject);
var
  mName: string;
begin
  mName := '';
  if not AskName(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeLayoutName), mName) or
    (Trim(mName) = '') then
  begin
    Exit;
  end;
  if NameTaken(mName) then
  begin
    Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeLayoutTaken, [Trim(mName)]), False);
    Exit;
  end;
  mName := Trim(mName);
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.AddLayout(mName);
    end);
end;

procedure TAtlasWelcomeBoardMenus.LayoutMenuRename(Sender: TObject);
var
  mName: string;
begin
  mName := FBoard.State.ActiveLayout;
  if not AskName(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeLayoutName), mName) or
    (Trim(mName) = '') or SameText(Trim(mName), FBoard.State.ActiveLayout) then
  begin
    Exit;
  end;
  if NameTaken(mName) then
  begin
    Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeLayoutTaken, [Trim(mName)]), False);
    Exit;
  end;
  mName := Trim(mName);
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.RenameLayout(mName);
    end);
end;

procedure TAtlasWelcomeBoardMenus.LayoutMenuDelete(Sender: TObject);
begin
  if (Length(FBoard.State.LayoutNames) < 2) or
    not Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeDeleteConfirm,
    [FBoard.State.ActiveLayout]), True) then
  begin
    Exit;
  end;
  FBoard.Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.DeleteLayout;
    end);
end;

procedure TAtlasWelcomeBoardMenus.AddMenuClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  if (mIndex >= 0) and (mIndex <= High(FBoard.State.Catalog)) and not FBoard.State.Catalog[mIndex].Shown then
  begin
    FBoard.ShowAtTarget(FBoard.State.Catalog[mIndex].Id);
  end;
end;

function TAtlasWelcomeBoardMenus.AskName(const APrompt: string; var AName: string): Boolean;
begin
  if Assigned(FOnAskName) then
  begin
    Exit(FOnAskName(APrompt, AName));
  end;
  Result := InputQuery(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeCustomize), APrompt, AName);
end;

function TAtlasWelcomeBoardMenus.Confirm(const AText: string; AQuestion: Boolean): Boolean;
begin
  if Assigned(FOnConfirm) then
  begin
    Exit(FOnConfirm(AText, AQuestion));
  end;
  if AQuestion then
  begin
    Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
  end
  else
  begin
    MessageDlg(AText, mtInformation, [mbOK], 0);
    Result := True;
  end;
end;

function TAtlasWelcomeBoardMenus.NameTaken(const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in FBoard.State.LayoutNames do
  begin
    Result := Result or SameText(mName, Trim(AName));
  end;
end;

procedure TAtlasWelcomeBoardMenus.BuildLayoutMenu;
var
  mItem: TMenuItem;
  mName: string;
  mIndex: Integer;
begin
  FBarMenu.Items.Clear;
  for mIndex := 0 to High(FBoard.State.LayoutNames) do
  begin
    mName := FBoard.State.LayoutNames[mIndex];
    mItem := AddBarItem(MenuCaption(mName), LayoutMenuSwitch);
    mItem.RadioItem := True;
    mItem.Checked := SameText(mName, FBoard.State.ActiveLayout);
    mItem.Tag := mIndex;
  end;
  AddBarItem('-', nil);
  AddBarItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeNewLayout), LayoutMenuNew);
  AddBarItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeRenameLayout), LayoutMenuRename);
  mItem := AddBarItem(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeDeleteLayout,
    [EscapedForMenu(FBoard.State.ActiveLayout)]), LayoutMenuDelete);
  mItem.Enabled := Length(FBoard.State.LayoutNames) > 1;
end;

procedure TAtlasWelcomeBoardMenus.BuildAddMenu;
var
  mItem: TMenuItem;
  mIndex: Integer;
  mEntry: TAtlasWelcomeCatalogEntry;
begin
  FBarMenu.Items.Clear;
  // Alle Atlas-Bereiche mit kurzer Beschreibung; sichtbare sind abgehakt und lassen sich nicht wählen.
  for mIndex := 0 to High(FBoard.State.Catalog) do
  begin
    mEntry := FBoard.State.Catalog[mIndex];
    mItem := AddBarItem(MenuCaption(mEntry.Title + ' – ' + mEntry.Description), AddMenuClick);
    mItem.Checked := mEntry.Shown;
    mItem.Enabled := not mEntry.Shown;
    mItem.Tag := mIndex;
  end;
end;

procedure TAtlasWelcomeBoardMenus.PrepareSectionMenu(const AId: string);
var
  mItem: TMenuItem;
  mIndex: Integer;
  mActions: TAtlasOwnTileActions;
begin
  FMenuId := AId;
  mActions := ActionsOf(AId);
  for mIndex := 0 to FSectionMenu.Items.Count - 1 do
  begin
    mItem := FSectionMenu.Items[mIndex];
    case mItem.Tag of
      cTagHide, cTagSettings:
        mItem.Enabled := (FBoard.Source <> nil) and (FBoard.CatalogIndex(AId) >= 0);
      cTagCustomize:
        begin
          mItem.Visible := FBoard.State.CanCustomize;
          mItem.Checked := FBoard.State.Editing;
        end;
      // Trennstrich nur mit „Seite anpassen“ dahinter.
      cTagLine:
        mItem.Visible := FBoard.State.CanCustomize;
      cTagEdit:
        mItem.Visible := TAtlasOwnTileAction.Edit in mActions;
      cTagRefresh:
        mItem.Visible := TAtlasOwnTileAction.Refresh in mActions;
    end;
  end;
end;

procedure TAtlasWelcomeBoardMenus.AttachTo(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean);
begin
  if AOn then
  begin
    AFrame.TitleBar.PopupMenu := FSectionMenu;
    if AFrame.PopupMenu = nil then
    begin
      AFrame.PopupMenu := FSectionMenu;
    end;
    Exit;
  end;
  if AFrame.TitleBar.PopupMenu = FSectionMenu then
  begin
    AFrame.TitleBar.PopupMenu := nil;
  end;
  if AFrame.PopupMenu = FSectionMenu then
  begin
    AFrame.PopupMenu := nil;
  end;
end;

end.
