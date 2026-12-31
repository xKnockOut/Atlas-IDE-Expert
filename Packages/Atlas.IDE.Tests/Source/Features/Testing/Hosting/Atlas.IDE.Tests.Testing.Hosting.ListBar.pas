/// <summary>Testlisten im Fenster „Atlas-Tests“: Reiter, Kopfzeile der Liste und Einträge im Kontextmenü des
/// Baums.</summary>
/// <remarks>
/// Testlisten im Fenster „Atlas-Tests“ (#2167), reine VCL:
/// - Reiter „Alle“, je Liste ein Reiter (Listen aus atlas.json mit ◆ davor)
///   und „+“ für eine neue Liste; Rechtsklick auf einen Reiter: Umbenennen,
///   Regeln bearbeiten (nur dynamische), Duplizieren, Löschen,
/// - im Reiter einer Liste eine Kopfzeile mit Regeln, „X von Y Tests“ und
///   Ablage und dem Knopf „Liste ausführen“,
/// - im Kontextmenü des Baums „Zu Liste hinzufügen ▸“ (feste Listen und
///   „Neue Liste …“) und im Reiter einer festen Liste „Aus … entfernen“.
/// Die Steuerelemente gehören dem Frame und liegen unter den übrigen Leisten
/// oben. Was eine Liste enthält und was geschieht, entscheidet die IDE-Schicht
/// (Atlas.IDE.Tests.Testing.Internals.ListCommands) über die Ereignisse (Handlers).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ListBar;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms;

type
  TAtlasTestsListBar = class(TComponent)
  private
    FFrame: TCustomFrame;
    FTree: TTreeView;
    FTabs: TTabControl;
    FHeader: TPanel;
    FHeaderText: TLabel;
    FRun: TButton;
    FTabMenu: TPopupMenu;
    FEditRules: TMenuItem;
    FTreeMenu: TPopupMenu;
    /// <summary>Menü des Baums ohne Testlisten (Leiste anpassen, #3546).</summary>
    FFallbackMenu: TPopupMenu;
    FAddTo: TMenuItem;
    FRemove: TMenuItem;
    FLists: TArray<TAtlasTestsListTab>;
    FCurrent: Integer;
    FMenuList: Integer;
    FActive: Boolean;
    FHandlers: TAtlasTestsListHandlers;
    /// <summary>AValue (bei 96 dpi) auf die aktuelle Auflösung des Frames umrechnen.</summary>
    function Scaled96(AValue: Integer): Integer;
    /// <summary>Menüeintrag ACaption mit ATag in AMenu anlegen.</summary>
    function NewItem(AMenu: TComponent; const ACaption: string; ATag: Integer): TMenuItem;
    /// <summary>Reiter der Listen ab ATop anlegen.</summary>
    procedure BuildTabs(ATop: Integer);
    /// <summary>Kontextmenüs des Reiters und des Baums anlegen.</summary>
    procedure BuildMenus;
    /// <summary>Beschriftung des Reiters der Liste AIndex; Listen aus atlas.json mit ◆ davor.</summary>
    function TabCaption(AIndex: Integer): string;
    /// <summary>Kopfzeile nur zeigen, wenn eine Liste gewählt ist.</summary>
    procedure ShowHeader;
    /// <summary>Wechsel des Reiters melden; „+“ legt eine neue Liste an und bleibt beim bisherigen Reiter.</summary>
    procedure TabChange(Sender: TObject);
    /// <summary>Rechtsklick auf einen Reiter: Kontextmenü der Liste zeigen.</summary>
    procedure TabMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Eintrag im Kontextmenü des Reiters an den passenden Handler melden.</summary>
    procedure TabMenuClick(Sender: TObject);
    /// <summary>Kontextmenü des Baums: „Zu Liste hinzufügen“ mit den festen Listen füllen.</summary>
    procedure TreeMenuPopup(Sender: TObject);
    /// <summary>Auswahl zur gewählten Liste hinzufügen (OnAddTo).</summary>
    procedure AddToClick(Sender: TObject);
    /// <summary>Auswahl aus der aktuellen Liste entfernen (OnRemove).</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Knopf „Liste ausführen“: aktuelle Liste an OnRun melden.</summary>
    procedure RunClick(Sender: TObject);
  public
    /// <summary>Reiter und Kopfzeile unter den Leisten oben auf AFrame anlegen; Kontextmenü für ATree.</summary>
    constructor Create(AFrame: TCustomFrame; ATree: TTreeView); reintroduce;
    /// <summary>Listen und gewählter Reiter (-1 = „Alle“).</summary>
    procedure SetLists(const ALists: TArray<TAtlasTestsListTab>; ACurrent: Integer);
    /// <summary>Reiter füllen (braucht ein Fenster).</summary>
    procedure FillTabs;
    /// <summary>Text der Kopfzeile im Reiter einer Liste.</summary>
    procedure SetHeader(const AText: string);
    /// <summary>tests.lists: an zeigt Reiter und Menüs, aus nichts davon.</summary>
    procedure SetActive(AActive: Boolean);
    /// <summary>Knopf „Liste ausführen“ sperren, solange ein Lauf im Gange ist.</summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Handler der Reiter, Menüs und Knöpfe.</summary>
    property Handlers: TAtlasTestsListHandlers read FHandlers write FHandlers;
    /// <summary>Gewählte Liste; -1 = „Alle“.</summary>
    property Current: Integer read FCurrent;
    /// <summary>Kontextmenü des Baums mit Testlisten.</summary>
    property TreeMenu: TPopupMenu read FTreeMenu;
    /// <summary>Kontextmenü des Baums ohne Testlisten (beim Ausschalten der Listen gesetzt).</summary>
    property FallbackMenu: TPopupMenu read FFallbackMenu write FFallbackMenu;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

const
  cBasePpi = 96;
  cTabHeight = 26;
  cHeaderHeight = 28;
  cGap = 6;
  cRunWidth = 120;
  /// <summary>Zeichen vor Listen aus atlas.json.</summary>
  cProjectMark = #$25C6' ';
  cNewTab = '+';
  /// <summary>Kennungen der Einträge im Menü eines Reiters (Tag).</summary>
  cRename = 1;
  cEditRules = 2;
  cDuplicate = 3;
  cDelete = 4;

procedure FireIndex(const AProc: TProc<Integer>; AIndex: Integer);
begin
  if Assigned(AProc) then
  begin
    AProc(AIndex);
  end;
end;

{ TAtlasTestsListBar }

constructor TAtlasTestsListBar.Create(AFrame: TCustomFrame; ATree: TTreeView);
var
  mIndex, mTop: Integer;
  mControl: TControl;
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FTree := ATree;
  FCurrent := -1;
  FMenuList := -1;
  FActive := True;
  // Unter die Leisten, die schon oben liegen.
  mTop := 0;
  for mIndex := 0 to FFrame.ControlCount - 1 do
  begin
    mControl := FFrame.Controls[mIndex];
    if (mControl.Align = alTop) and (mControl.Top + mControl.Height > mTop) then
    begin
      mTop := mControl.Top + mControl.Height;
    end;
  end;
  BuildTabs(mTop);
  BuildMenus;
end;

function TAtlasTestsListBar.Scaled96(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FFrame.CurrentPPI, cBasePpi);
end;

function TAtlasTestsListBar.NewItem(AMenu: TComponent; const ACaption: string; ATag: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  if AMenu is TPopupMenu then
  begin
    TPopupMenu(AMenu).Items.Add(Result);
  end;
end;

procedure TAtlasTestsListBar.BuildTabs(ATop: Integer);
begin
  // alTop: Top und Height vor Align und Parent.
  FTabs := TTabControl.Create(FFrame);
  FTabs.Top := ATop;
  FTabs.Height := Scaled96(cTabHeight);
  FTabs.Align := alTop;
  FTabs.OnChange := TabChange;
  FTabs.OnMouseUp := TabMouseUp;
  FTabs.Parent := FFrame;
  FHeader := TPanel.Create(FFrame);
  FHeader.Top := ATop + FTabs.Height;
  FHeader.Height := Scaled96(cHeaderHeight);
  FHeader.BevelOuter := bvNone;
  FHeader.Align := alTop;
  FHeader.Visible := False;
  FHeader.Parent := FFrame;
  FRun := TButton.Create(FFrame);
  FRun.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsRun);
  FRun.Width := Scaled96(cRunWidth);
  FRun.AlignWithMargins := True;
  FRun.Align := alRight;
  FRun.OnClick := RunClick;
  FRun.Parent := FHeader;
  FHeaderText := TLabel.Create(FFrame);
  FHeaderText.AutoSize := False;
  FHeaderText.Layout := tlCenter;
  FHeaderText.EllipsisPosition := epEndEllipsis;
  FHeaderText.ShowHint := True;
  FHeaderText.AlignWithMargins := True;
  FHeaderText.Margins.Left := Scaled96(cGap);
  FHeaderText.Align := alClient;
  FHeaderText.Parent := FHeader;
end;

procedure TAtlasTestsListBar.BuildMenus;
begin
  FTabMenu := TPopupMenu.Create(FFrame);
  NewItem(FTabMenu, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsRename),
    cRename).OnClick := TabMenuClick;
  FEditRules := NewItem(FTabMenu, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsEditRules), cEditRules);
  FEditRules.OnClick := TabMenuClick;
  NewItem(FTabMenu, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsDuplicate),
    cDuplicate).OnClick := TabMenuClick;
  NewItem(FTabMenu, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsDelete),
    cDelete).OnClick := TabMenuClick;
  FTreeMenu := TPopupMenu.Create(FFrame);
  FTreeMenu.OnPopup := TreeMenuPopup;
  FAddTo := NewItem(FTreeMenu, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsAddTo), 0);
  FRemove := NewItem(FTreeMenu, '', 0);
  FRemove.OnClick := RemoveClick;
  FTree.PopupMenu := FTreeMenu;
end;

function TAtlasTestsListBar.TabCaption(AIndex: Integer): string;
begin
  Result := FLists[AIndex].Caption;
  if FLists[AIndex].InProject then
  begin
    Result := cProjectMark + Result;
  end;
end;

procedure TAtlasTestsListBar.ShowHeader;
begin
  FHeader.Visible := FActive and (FCurrent >= 0);
end;

procedure TAtlasTestsListBar.TabChange(Sender: TObject);
var
  mTab: Integer;
begin
  mTab := FTabs.TabIndex;
  if mTab = FTabs.Tabs.Count - 1 then
  begin
    // „+“ ist kein Reiter zum Zeigen: zurück zum bisherigen und eine neue Liste anlegen.
    FTabs.TabIndex := FCurrent + 1;
    if Assigned(FHandlers.OnNew) then
    begin
      FHandlers.OnNew();
    end;
    Exit;
  end;
  FCurrent := mTab - 1;
  ShowHeader;
  FireIndex(FHandlers.OnTab, FCurrent);
end;

procedure TAtlasTestsListBar.TabMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mPoint: TPoint;
begin
  if Button <> mbRight then
  begin
    Exit;
  end;
  FMenuList := FTabs.IndexOfTabAt(X, Y) - 1;
  if (FMenuList < 0) or (FMenuList > High(FLists)) then
  begin
    Exit;
  end;
  FEditRules.Visible := not FLists[FMenuList].Fixed;
  mPoint := FTabs.ClientToScreen(TPoint.Create(X, Y));
  FTabMenu.Popup(mPoint.X, mPoint.Y);
end;

procedure TAtlasTestsListBar.TabMenuClick(Sender: TObject);
begin
  case TMenuItem(Sender).Tag of
    cRename, cEditRules:
      FireIndex(FHandlers.OnEdit, FMenuList);
    cDuplicate:
      FireIndex(FHandlers.OnDuplicate, FMenuList);
    cDelete:
      FireIndex(FHandlers.OnDelete, FMenuList);
  end;
end;

procedure TAtlasTestsListBar.TreeMenuPopup(Sender: TObject);
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  FAddTo.Clear;
  for mIndex := 0 to High(FLists) do
  begin
    if FLists[mIndex].Fixed then
    begin
      mItem := NewItem(FAddTo, TabCaption(mIndex), mIndex);
      mItem.OnClick := AddToClick;
      FAddTo.Add(mItem);
    end;
  end;
  if FAddTo.Count > 0 then
  begin
    FAddTo.NewBottomLine;
  end;
  mItem := NewItem(FAddTo, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsAddToNew), -1);
  mItem.OnClick := AddToClick;
  FAddTo.Add(mItem);
  FRemove.Visible := (FCurrent >= 0) and (FCurrent <= High(FLists)) and FLists[FCurrent].Fixed;
  if FRemove.Visible then
  begin
    FRemove.Caption := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ListsRemoveFrom,
      [FLists[FCurrent].Caption]);
  end;
end;

procedure TAtlasTestsListBar.AddToClick(Sender: TObject);
begin
  FireIndex(FHandlers.OnAddTo, TMenuItem(Sender).Tag);
end;

procedure TAtlasTestsListBar.RemoveClick(Sender: TObject);
begin
  if Assigned(FHandlers.OnRemove) then
  begin
    FHandlers.OnRemove();
  end;
end;

procedure TAtlasTestsListBar.RunClick(Sender: TObject);
begin
  FireIndex(FHandlers.OnRun, FCurrent);
end;

procedure TAtlasTestsListBar.SetLists(const ALists: TArray<TAtlasTestsListTab>; ACurrent: Integer);
begin
  FLists := ALists;
  FCurrent := ACurrent;
  if (FCurrent < -1) or (FCurrent > High(FLists)) then
  begin
    FCurrent := -1;
  end;
  if FFrame.HandleAllocated then
  begin
    FillTabs;
  end;
end;

procedure TAtlasTestsListBar.FillTabs;
var
  mCaptions: TArray<string>;
  mIndex: Integer;
  mSame: Boolean;
begin
  if not FActive then
  begin
    Exit;
  end;
  mCaptions := TArray<string>.Create(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsAll));
  for mIndex := 0 to High(FLists) do
  begin
    mCaptions := mCaptions + [TabCaption(mIndex)];
  end;
  mCaptions := mCaptions + [cNewTab];
  FTabs.HandleNeeded;
  // Der Baum wird bei jeder Filteränderung neu gefüllt; die Reiter nur, wenn sich die Listen ändern.
  mSame := FTabs.Tabs.Count = Length(mCaptions);
  for mIndex := 0 to FTabs.Tabs.Count - 1 do
  begin
    mSame := mSame and (FTabs.Tabs[mIndex] = mCaptions[mIndex]);
  end;
  if not mSame then
  begin
    FTabs.Tabs.BeginUpdate;
    try
      FTabs.Tabs.Clear;
      for mIndex := 0 to High(mCaptions) do
      begin
        FTabs.Tabs.Add(mCaptions[mIndex]);
      end;
    finally
      FTabs.Tabs.EndUpdate;
    end;
  end;
  FTabs.TabIndex := FCurrent + 1;
  ShowHeader;
end;

procedure TAtlasTestsListBar.SetHeader(const AText: string);
begin
  FHeaderText.Caption := AText;
  FHeaderText.Hint := AText;
end;

procedure TAtlasTestsListBar.SetActive(AActive: Boolean);
begin
  FActive := AActive;
  FTabs.Visible := AActive;
  if AActive then
  begin
    FTree.PopupMenu := FTreeMenu;
  end
  else
  begin
    FTree.PopupMenu := FFallbackMenu;
    FCurrent := -1;
  end;
  ShowHeader;
end;

procedure TAtlasTestsListBar.SetBusy(ABusy: Boolean);
begin
  FRun.Enabled := not ABusy;
end;

end.
