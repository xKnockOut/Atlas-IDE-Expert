unit Atlas.IDE.Welcome.Page.Hosting.Board.Menus;

// Menüs der Tafel (#767, #3096 aus Board gelöst): Rechtsklick auf einen Bereich
// („Ausblenden“ wie #628, „Einstellungen dazu …“, „Seite anpassen“) und die
// Menüs „Layout“ und „Bereich hinzufügen“ der Leiste.

interface

uses
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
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
    procedure AddSectionItem(AId: TAtlasWelcomeTextId; ATag: Integer; const AOnClick: TNotifyEvent);
    function AddBarItem(const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
    procedure SectionMenuPopup(Sender: TObject);
    procedure SectionMenuHide(Sender: TObject);
    procedure SectionMenuSettings(Sender: TObject);
    procedure SectionMenuCustomize(Sender: TObject);
    procedure LayoutMenuSwitch(Sender: TObject);
    procedure LayoutMenuNew(Sender: TObject);
    procedure LayoutMenuRename(Sender: TObject);
    procedure LayoutMenuDelete(Sender: TObject);
    procedure AddMenuClick(Sender: TObject);
    function AskName(const APrompt: string; var AName: string): Boolean;
    function Confirm(const AText: string; AQuestion: Boolean): Boolean;
    function NameTaken(const AName: string): Boolean;
  public
    constructor Create(ABoard: TAtlasWelcomeBoardBase); reintroduce;
    /// <summary>Menü „Layout“ bzw. „Bereich hinzufügen“ füllen, ohne es zu zeigen (auch für Tests).</summary>
    procedure BuildLayoutMenu;
    procedure BuildAddMenu;
    /// <summary>Kontextmenü für den Bereich AId vorbereiten (auch für Tests).</summary>
    procedure PrepareSectionMenu(const AId: string);
    /// <summary>Rechtsklick „Ausblenden“ (#628-Weg) an Titel und Fläche von AFrame; AOn = False nimmt es ab.
    /// </summary>
    procedure AttachTo(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean);
    property SectionMenu: TPopupMenu read FSectionMenu;
    property BarMenu: TPopupMenu read FBarMenu;
    property OnAskName: TAtlasWelcomeAskName read FOnAskName write FOnAskName;
    property OnConfirm: TAtlasWelcomeConfirm read FOnConfirm write FOnConfirm;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Atlas.IDE.Welcome.Page.Contract.Sources;

const
  // Tag der Einträge im Kontextmenü eines Bereichs.
  cTagHide = 1;
  cTagSettings = 2;
  cTagCustomize = 3;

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


{ TAtlasWelcomeBoardMenus }

constructor TAtlasWelcomeBoardMenus.Create(ABoard: TAtlasWelcomeBoardBase);
begin
  inherited Create(ABoard);
  FBoard := ABoard;
  FSectionMenu := TPopupMenu.Create(Self);
  FSectionMenu.OnPopup := SectionMenuPopup;
  AddSectionItem(TAtlasWelcomeTextId.WelcomeArrangeHide, cTagHide, SectionMenuHide);
  AddSectionItem(TAtlasWelcomeTextId.WelcomeArrangeSettings, cTagSettings, SectionMenuSettings);
  AddSectionItem(TAtlasWelcomeTextId.WelcomeArrangeCustomize, cTagCustomize, SectionMenuCustomize);
  FBarMenu := TPopupMenu.Create(Self);
end;

procedure TAtlasWelcomeBoardMenus.AddSectionItem(AId: TAtlasWelcomeTextId; ATag: Integer;
  const AOnClick: TNotifyEvent);
var
  mItem: TMenuItem;
begin
  // „Seite anpassen“ steht hinter einem Trennstrich (Eintrag 2).
  if ATag = cTagCustomize then
  begin
    mItem := TMenuItem.Create(FSectionMenu);
    mItem.Caption := '-';
    FSectionMenu.Items.Add(mItem);
  end;
  mItem := TMenuItem.Create(FSectionMenu);
  mItem.Caption := TAtlasWelcomeStrings.Text(AId);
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
    mItem := AddBarItem(mName, LayoutMenuSwitch);
    mItem.RadioItem := True;
    mItem.Checked := SameText(mName, FBoard.State.ActiveLayout);
    mItem.Tag := mIndex;
  end;
  AddBarItem('-', nil);
  AddBarItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeNewLayout), LayoutMenuNew);
  AddBarItem(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeRenameLayout), LayoutMenuRename);
  mItem := AddBarItem(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeDeleteLayout,
    [FBoard.State.ActiveLayout]), LayoutMenuDelete);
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
    mItem := AddBarItem(mEntry.Title + ' – ' + mEntry.Description, AddMenuClick);
    mItem.Checked := mEntry.Shown;
    mItem.Enabled := not mEntry.Shown;
    mItem.Tag := mIndex;
  end;
end;

procedure TAtlasWelcomeBoardMenus.PrepareSectionMenu(const AId: string);
var
  mItem: TMenuItem;
  mIndex: Integer;
begin
  FMenuId := AId;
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
    end;
  end;
  // Trennstrich nur mit „Seite anpassen“ dahinter.
  FSectionMenu.Items[2].Visible := FBoard.State.CanCustomize;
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
