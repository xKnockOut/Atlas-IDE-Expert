/// <summary>Befehle der Designer-Leiste (#1442), die direkt auf der Auswahl im Designer arbeiten.</summary>
/// <remarks>
/// Elternelement wählen, Auswahl ausrichten (designer.align), Aktion aus der Komponentensuche (#539) und der Hinweis
/// des Suchknopfs. Meldungen gehen an ASay (Zeile in Protokoll und Meldungsansicht). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.BarActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Search;

type
  TAtlasDesignerBarActions = class
  public
    /// <summary>Elternelement des ersten gewählten Steuerelements wählen.</summary>
    class procedure SelectParent(const ASay: TProc<string>); static;
    /// <summary>Gewählte Steuerelemente mit demselben Elternelement wie das erste nach AKind ausrichten.</summary>
    class procedure AlignSelection(AContext: TAtlasDesignerContext; AKind: TAtlasAlignKind;
      const ASay: TProc<string>); static;
    /// <summary>Aktion AAction des Suchfensters auf die Komponente AItem anwenden; nichts, wenn es sie nicht mehr
    /// gibt.</summary>
    class procedure SearchAction(AContext: TAtlasDesignerContext; AAction: TAtlasComponentSearchAction;
      const AItem: TAtlasDesignerItem); static;
    /// <summary>Hinweis des Suchknopfs, mit der Taste AKey (editor.designerBar.searchKey, 0: ohne).</summary>
    class function SearchHint(AKey: Integer): string; static;
  end;

implementation

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  ToolsAPI,
  DesignIntf,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Reveal,
  Atlas.IDE.Designer.Forms.Hosting.SearchItems;

/// <summary>Auswahl ohne das Formular selbst und ohne AComponent, dahinter AComponent (#539).</summary>
function SelectionPlus(const AEditor: IOTAFormEditor; ARoot, AComponent: TComponent): TArray<TComponent>;
var
  mItem: TComponent;
begin
  Result := nil;
  for mItem in TAtlasDesignerAccess.Selection(AEditor, ARoot) do
  begin
    if (mItem <> ARoot) and (mItem <> AComponent) then
    begin
      Result := Result + [mItem];
    end;
  end;
  Result := Result + [AComponent];
end;

{ TAtlasDesignerBarActions }

class procedure TAtlasDesignerBarActions.SelectParent(const ASay: TProc<string>);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mDesigner: IDesigner;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  if (mDesigner = nil) or (Length(mSelected) = 0) then
  begin
    ASay(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNoSelection));
    Exit;
  end;
  if not (mSelected[0] is TControl) or (TControl(mSelected[0]).Parent = nil) then
  begin
    ASay(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNoParent));
    Exit;
  end;
  mDesigner.SelectComponent(TControl(mSelected[0]).Parent);
end;

class procedure TAtlasDesignerBarActions.AlignSelection(AContext: TAtlasDesignerContext; AKind: TAtlasAlignKind;
  const ASay: TProc<string>);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mControls: TArray<TControl>;
  mRects, mNew: TArray<TRect>;
  mIndex: Integer;
begin
  if not TAtlasDesignerSettings.Current.DesignerAlign or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if mDesigner = nil then
  begin
    Exit;
  end;
  // Nur Geschwister: Lagen in verschiedenen Elternelementen sind nicht vergleichbar.
  mControls := TAtlasDesignerAccess.SelectedSiblings(mEditor, mRoot);
  if (Length(mControls) = 0) or not AContext.Layout.DesignerAlign.Applicable(AKind, Length(mControls)) then
  begin
    ASay(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarAlignNeeds));
    Exit;
  end;
  SetLength(mRects, Length(mControls));
  for mIndex := 0 to High(mControls) do
  begin
    mRects[mIndex] := mControls[mIndex].BoundsRect;
  end;
  mNew := AContext.Layout.DesignerAlign.Apply(AKind, mRects, mControls[0].Parent.ClientRect);
  for mIndex := 0 to High(mControls) do
  begin
    if mNew[mIndex] <> mRects[mIndex] then
    begin
      mControls[mIndex].BoundsRect := mNew[mIndex];
    end;
  end;
  mDesigner.Modified;
end;

class procedure TAtlasDesignerBarActions.SearchAction(AContext: TAtlasDesignerContext;
  AAction: TAtlasComponentSearchAction; const AItem: TAtlasDesignerItem);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mDesigner: IDesigner;
  mMethod: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  // Auch in eingebetteten Frames (#539).
  mComponent := TAtlasDesignerReveal.FindComponent(mRoot, AItem.Name);
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  // Umbenannt oder gelöscht, seit das Fenster offen ist.
  if (mComponent = nil) or (mDesigner = nil) then
  begin
    Exit;
  end;
  if AAction = TAtlasComponentSearchAction.Select then
  begin
    TAtlasDesignerAccess.Show(mEditor, mComponent);
  end
  else if AAction = TAtlasComponentSearchAction.Add then
  begin
    // Ohne den Designer nach vorn zu holen: Das Suchfenster bleibt offen und behält den Fokus.
    if TAtlasDesignerReveal.Reveal(mComponent) then
    begin
      mDesigner.Modified;
    end;
    TAtlasDesignerAccess.Select(mDesigner, mRoot, SelectionPlus(mEditor, mRoot, mComponent));
  end
  else if AAction = TAtlasComponentSearchAction.Event then
  begin
    mMethod := TAtlasDesignerSearchItems.EventMethod(AContext, AItem);
    if mMethod = '' then
    begin
      Exit;
    end;
    mDesigner.SelectComponent(mComponent);
    if mDesigner.MethodExists(mMethod) then
    begin
      mDesigner.ShowMethod(mMethod);
    end;
  end;
end;

class function TAtlasDesignerBarActions.SearchHint(AKey: Integer): string;
begin
  Result := TAtlasStrings.Text(TAtlasTextId.DesignerBarSearchHint);
  if AKey <> 0 then
  begin
    Result := Result + ' (' + ShortCutToText(TShortCut(AKey)) + ')';
  end;
end;

end.
