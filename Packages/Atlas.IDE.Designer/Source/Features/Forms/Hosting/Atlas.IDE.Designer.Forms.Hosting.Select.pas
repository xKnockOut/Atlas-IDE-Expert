/// <summary>Knopf „Gleiche auswählen“ der Designer-Leiste (#738) in der IDE.</summary>
/// <remarks>
/// Menü mit gleicher Klasse, Klasse und Nachfahren, gleichem Elternelement, Kindern, allen Nachkommen, gleichem
/// Eigenschaftswert und Handler (Untermenüs mit den Werten des Bezugs) und „Auswahl umkehren“; jeder Eintrag nennt die
/// Trefferzahl. Bezug ist die zuerst gewählte Komponente. Die Komponenten kommen aus dem Designer (Klassenkette über
/// RTTI, Elternelement), Werte und Handler aus dem Formulartext (nur gespeicherte, also keine Vorgaben). Die Treffer
/// merkt sich das Menü als Namen: Beim Klick sucht Atlas die Komponenten neu, mit Umschalt ergänzt das Ergebnis die
/// Auswahl. Darunter die Auswahlsätze des Formulars (#739, TAtlasIdeSelectionSets); sie stehen auch ohne Auswahl und
/// ohne designer.selectSimilar im Menü. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Select;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Contract.Similar,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.SelectionSets,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeDesignerSelect = class(TAtlasIdeDesignerTool)
  private
    FMenu: TPopupMenu;
    /// <summary>Treffer je Menüeintrag (Tag) als Komponentennamen.</summary>
    FHits: TArray<TArray<string>>;
    FSets: TAtlasIdeSelectionSets;
    /// <summary>Eintrag ACaption unter AParent mit den Treffern der Abfrage.</summary>
    procedure Add(AParent: TMenuItem; const ACaption: string; const AItems: TArray<TAtlasSimilarItem>;
      const AQuery: TAtlasSimilarQuery);
    /// <summary>Untermenü für gleiche Eigenschaftswerte zum Bezug AReference.</summary>
    procedure AddValues(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer; AScope: TAtlasSimilarScope);
    /// <summary>Untermenü für gleiche Ereignis-Handler zum Bezug AReference.</summary>
    procedure AddHandlers(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer;
      AScope: TAtlasSimilarScope);
    procedure AddSimilar(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer;
      const ASettings: TAtlasDesignerValues);
    /// <summary>Hinweis zum Erweitern der Auswahl am Ende des Menüs.</summary>
    procedure AddNote;
    /// <summary>Klick auf einen Eintrag: wählt die Treffer, mit Umschalt zusätzlich.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Wählt die Komponenten ANames im Designer; AExtend: zur Auswahl hinzu.</summary>
    procedure Apply(const ANames: TArray<string>; AExtend: Boolean);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Menü für das Formular im aktiven Designer an APoint (Bildschirm).</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Tasten der Auswahlsätze an- oder abmelden (Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
    /// <summary>Komponenten des Formulars mit Klassenkette, Elternelement, Werten, Handlern und Auswahl.</summary>
    class function ItemsOf(AContext: TAtlasDesignerContext; ARoot: TComponent; const AText: string;
      const ASelected: TArray<TComponent>): TArray<TAtlasSimilarItem>; static;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Controls,
  ToolsAPI,
  DesignIntf,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.Plugin.Settings.Access;

/// <summary>Beschriftung im Menü: lange Werte (Hint, Text) gekürzt, „&amp;“ verdoppelt.</summary>
function MenuText(const AText: string): string;
const
  cMaxLength = 60;
begin
  Result := AText;
  if Length(Result) > cMaxLength then
  begin
    Result := Copy(Result, 1, cMaxLength - 1) + '…';
  end;
  // Ein einzelnes & würde im Menü zum Zugriffsbuchstaben.
  Result := Result.Replace('&', '&&');
end;

/// <summary>Gespeicherte Werte und Handler (jeder einmal) aus dem Formulartext.</summary>
procedure TakeValues(AContext: TAtlasDesignerContext; var AItem: TAtlasSimilarItem; const AObject: TAtlasFormObject);
var
  mValue: TAtlasFormValue;
begin
  for mValue in AObject.Values do
  begin
    AItem.Values := AItem.Values + [mValue.Text];
  end;
  for mValue in AObject.Events do
  begin
    if not AContext.Model.DesignerNames.Contains(AItem.Handlers, mValue.Value) then
    begin
      AItem.Handlers := AItem.Handlers + [mValue.Value];
    end;
  end;
end;

function ScopeOf(const ASettings: TAtlasDesignerValues): TAtlasSimilarScope;
begin
  Result := TAtlasSimilarScope.Form;
  if SameText(ASettings.DesignerSelectScope, TAtlasDesignerSettings.cDesignerScopeParent) then
  begin
    Result := TAtlasSimilarScope.Parent;
  end;
end;

{ TAtlasIdeDesignerSelect }

constructor TAtlasIdeDesignerSelect.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FMenu := TPopupMenu.Create(nil);
  FSets := TAtlasIdeSelectionSets.Create(AContext, AOnMessage);
end;

destructor TAtlasIdeDesignerSelect.Destroy;
begin
  FSets.Free;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerSelect.Add(AParent: TMenuItem; const ACaption: string;
  const AItems: TArray<TAtlasSimilarItem>; const AQuery: TAtlasSimilarQuery);
var
  mHits: TArray<Integer>;
  mNames: TArray<string>;
  mIndex: Integer;
  mItem: TMenuItem;
begin
  mHits := Context.Model.Similar.Find(AItems, AQuery);
  mNames := nil;
  for mIndex in mHits do
  begin
    mNames := mNames + [AItems[mIndex].Name];
  end;
  FHits := FHits + [mNames];
  mItem := TMenuItem.Create(FMenu);
  mItem.Caption := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectCount, [ACaption, Length(mHits)]);
  mItem.Tag := High(FHits);
  mItem.Enabled := Length(mHits) > 0;
  mItem.OnClick := ItemClick;
  AParent.Add(mItem);
end;

/// <summary>Einträge „Gleiche auswählen“ zum Bezug AReference.</summary>
procedure TAtlasIdeDesignerSelect.AddSimilar(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer;
  const ASettings: TAtlasDesignerValues);
var
  mScope: TAtlasSimilarScope;
begin
  mScope := ScopeOf(ASettings);
  Add(FMenu.Items, TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectSameClass,
    [AItems[AReference].Classes[0]]), AItems, TAtlasSimilarQuery.Create(TAtlasSimilarKind.SameClass, AReference,
    mScope, ''));
  if ASettings.DesignerSelectDescendants then
  begin
    Add(FMenu.Items, TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectDescendants,
      [Context.Model.Similar.CommonBase(AItems, AReference)]), AItems,
      TAtlasSimilarQuery.Create(TAtlasSimilarKind.ClassAndDescendants, AReference, mScope, ''));
  end;
  Add(FMenu.Items, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectSameParent), AItems,
    TAtlasSimilarQuery.Create(TAtlasSimilarKind.SameParent, AReference, mScope, ''));
  Add(FMenu.Items, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectChildren), AItems,
    TAtlasSimilarQuery.Create(TAtlasSimilarKind.Children, AReference, mScope, ''));
  Add(FMenu.Items, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectAllChildren), AItems,
    TAtlasSimilarQuery.Create(TAtlasSimilarKind.AllChildren, AReference, mScope, ''));
  FMenu.Items.Add(NewLine);
  AddValues(AItems, AReference, mScope);
  AddHandlers(AItems, AReference, mScope);
  FMenu.Items.Add(NewLine);
  Add(FMenu.Items, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectInvert), AItems,
    TAtlasSimilarQuery.Create(TAtlasSimilarKind.Invert, AReference, mScope, ''));
end;

/// <summary>Untermenü mit einem Eintrag je Wert bzw. Handler; ohne Werte ein gesperrter Eintrag „(keine)“.</summary>
function SubMenu(AMenu: TPopupMenu; const ACaption: string; AEmpty: Boolean): TMenuItem;
var
  mNone: TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := ACaption;
  AMenu.Items.Add(Result);
  if AEmpty then
  begin
    mNone := TMenuItem.Create(AMenu);
    mNone.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectNone);
    mNone.Enabled := False;
    Result.Add(mNone);
  end;
end;

procedure TAtlasIdeDesignerSelect.AddValues(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer;
  AScope: TAtlasSimilarScope);
var
  mParent: TMenuItem;
  mValue: string;
  mValues: TArray<string>;
begin
  mValues := Context.Model.Similar.OfferedValues(AItems[AReference]);
  mParent := SubMenu(FMenu, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectSameValue),
    Length(mValues) = 0);
  for mValue in mValues do
  begin
    Add(mParent, MenuText(mValue), AItems, TAtlasSimilarQuery.Create(TAtlasSimilarKind.SameValue, AReference, AScope,
      mValue));
  end;
end;

procedure TAtlasIdeDesignerSelect.AddHandlers(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer;
  AScope: TAtlasSimilarScope);
var
  mParent: TMenuItem;
  mHandler: string;
begin
  mParent := SubMenu(FMenu, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectSameHandler),
    Length(AItems[AReference].Handlers) = 0);
  for mHandler in AItems[AReference].Handlers do
  begin
    Add(mParent, mHandler, AItems, TAtlasSimilarQuery.Create(TAtlasSimilarKind.SameHandler, AReference, AScope,
      mHandler));
  end;
end;

procedure TAtlasIdeDesignerSelect.AddNote;
var
  mNote: TMenuItem;
begin
  FMenu.Items.Add(NewLine);
  mNote := TMenuItem.Create(FMenu);
  mNote.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectExtendHint);
  mNote.Enabled := False;
  FMenu.Items.Add(mNote);
end;

procedure TAtlasIdeDesignerSelect.ItemClick(Sender: TObject);
var
  mTag: Integer;
  mExtend: Boolean;
begin
  mTag := TMenuItem(Sender).Tag;
  // Umschalt beim Klick: zur bisherigen Auswahl hinzufügen.
  mExtend := GetKeyState(VK_SHIFT) < 0;
  if (mTag < 0) or (mTag > High(FHits)) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      Apply(FHits[mTag], mExtend);
    end);
end;

procedure TAtlasIdeDesignerSelect.Apply(const ANames: TArray<string>; AExtend: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mDesigner: IDesigner;
  mWanted: TArray<TComponent>;
  mName: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if mDesigner = nil then
  begin
    Exit;
  end;
  mWanted := nil;
  if AExtend then
  begin
    mWanted := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  end;
  // Umbenannt oder gelöscht, seit das Menü offen war: fällt heraus.
  for mName in ANames do
  begin
    mComponent := mRoot.FindComponent(mName);
    if (mComponent <> nil) and not Context.Model.DesignerNames.ContainsComponent(mWanted, mComponent) then
    begin
      mWanted := mWanted + [mComponent];
    end;
  end;
  if Length(mWanted) = 0 then
  begin
    Exit;
  end;
  TAtlasDesignerAccess.Select(mDesigner, mRoot, mWanted);
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectDone, [Length(mWanted)]));
end;

procedure TAtlasIdeDesignerSelect.Popup(const APoint: TPoint);
var
  mDesigner: TAtlasDesignerValues;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mItems: TArray<TAtlasSimilarItem>;
  mReference: Integer;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mDesigner := TAtlasDesignerSettings.From(mSettings);
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mReference := -1;
  if mDesigner.DesignerSelectSimilar then
  begin
    mItems := ItemsOf(Context, mRoot, TAtlasDesignerAccess.FormText(mRoot, TAtlasDesignerAccess.DesignerOf(mEditor)),
      TAtlasDesignerAccess.Selection(mEditor, mRoot));
    mReference := Context.Model.Similar.Reference(mItems);
  end;
  if (mReference < 0) and not mSettings.DesignerSelectionSets then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNoSelection));
    Exit;
  end;
  FMenu.Items.Clear;
  FHits := nil;
  if mReference >= 0 then
  begin
    AddSimilar(mItems, mReference, mDesigner);
    FMenu.Items.Add(NewLine);
  end;
  // Auswahlsätze (#739) gehen auch ohne Auswahl: wiederherstellen.
  FSets.FillMenu(FMenu.Items);
  AddNote;
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeDesignerSelect.UpdateKeys(AWanted: Boolean);
begin
  FSets.UpdateKeys(AWanted);
end;

class function TAtlasIdeDesignerSelect.ItemsOf(AContext: TAtlasDesignerContext; ARoot: TComponent; const AText: string;
  const ASelected: TArray<TComponent>): TArray<TAtlasSimilarItem>;
var
  mObjects: TArray<TAtlasFormObject>;
  mIndex, mObject: Integer;
  mComponent: TComponent;
  mItem: TAtlasSimilarItem;
begin
  mObjects := AContext.Model.FormModel.Parse(AText);
  Result := nil;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    mComponent := ARoot.Components[mIndex];
    if mComponent.Name = '' then
    begin
      Continue;
    end;
    mItem := TAtlasSimilarItem.Create(mComponent.Name, TAtlasDesignerAccess.ClassChain(mComponent), '',
      mComponent is TControl);
    if mComponent is TControl then
    begin
      mItem.ParentName := TAtlasDesignerAccess.ParentNameOf(TControl(mComponent), ARoot);
    end;
    mItem.Selected := AContext.Model.DesignerNames.ContainsComponent(ASelected, mComponent);
    mObject := AContext.Model.FormModel.IndexOf(mObjects, mComponent.Name);
    if mObject > 0 then
    begin
      TakeValues(AContext, mItem, mObjects[mObject]);
    end;
    Result := Result + [mItem];
  end;
end;

end.
