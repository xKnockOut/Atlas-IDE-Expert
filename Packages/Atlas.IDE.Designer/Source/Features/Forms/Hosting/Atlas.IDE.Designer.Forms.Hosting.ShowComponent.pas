/// <summary>„Im Designer zeigen“ in der IDE: vom Code-Editor zur Komponente im Formular-Designer.</summary>
/// <remarks>
/// „Im Designer zeigen“ (#511) in der IDE: vom Code-Editor zur Komponente im
/// Formular-Designer, die Umkehrung des Doppelklicks.
/// - Auslöser: Cursor auf einem Formularfeld (btnOk), einer Feldnutzung
///   (btnOk.Caption, frmMain.btnOk) oder in bzw. auf einem Handler, der im
///   Formular zugewiesen ist (TAtlasDesignerLink).
/// - Wechselt auf das Register „Design“, aktiviert die Registerseiten der
///   TPageControls auf dem Weg zur Komponente und wählt sie aus; der
///   Objektinspektor zeigt sie. Ein Handler mehrerer Komponenten bietet sie
///   in einem Menü am Cursor zur Auswahl an.
/// - Geerbte Komponenten stehen im Formular selbst; in einem Frame zeigt der
///   Befehl in der Unit des Frames dessen Designer.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ShowComponent;

interface

uses
  System.SysUtils,
  System.Classes,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Contract.CodeLink;

type
  TAtlasIdeShowComponent = class
  private
    FContext: TAtlasDesignerContext;
    FMenu: TComponent;
    FOnMessage: TProc<string>;
    /// <summary>Menü zur Wahl unter mehreren Zielen ATargets.</summary>
    procedure PickTarget(const AEditor: IOTAFormEditor; const ATargets: TArray<TAtlasDesignerTarget>);
    /// <summary>Meldung in der Meldungsansicht (und im Log).</summary>
    procedure Say(const AText: string);
  public
    /// <summary>Meldungen gehen an AOnMessage (Meldungsansicht).</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Komponente unter dem Cursor des aktiven Code-Editors im Designer zeigen.</summary>
    procedure Run;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Vcl.Menus,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Reveal,
  Atlas.IDE.Designer.Forms.Hosting.SearchItems,
  Atlas.ToolsApi.Designer.View,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Caret;

type
  /// <summary>Menüeintrag mit seinem Ziel.</summary>
  TTargetItem = class(TMenuItem)
  private
    FEditor: IOTAFormEditor;
    FTarget: TAtlasDesignerTarget;
  public
    procedure Click; override;
  end;

{ TTargetItem }

procedure TTargetItem.Click;
var
  mEditor: IOTAFormEditor;
  mName: string;
begin
  inherited Click;
  mEditor := FEditor;
  mName := FTarget.Component;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    var
      mRoot: TComponent;
    begin
      mRoot := TAtlasIdeDesignerView.RootOf(mEditor);
      if mRoot <> nil then
      begin
        TAtlasDesignerAccess.Show(mEditor, TAtlasDesignerReveal.FindComponent(mRoot, mName));
      end;
    end);
end;

/// <summary>Komponenten des Formulars samt Formular selbst (für dessen Ereignisse).</summary>
function ItemsWithRoot(ARoot: TComponent; const ADesigner: IDesigner): TArray<TAtlasDesignerItem>;
begin
  // Das Formular als eigener Eintrag: ItemsOf liefert nur, was ihm gehört.
  Result := [TAtlasDesignerSearchItems.RootItem(ARoot, ADesigner)] +
    TAtlasDesignerSearchItems.ItemsOf(ARoot, ADesigner);
end;

{ TAtlasIdeShowComponent }

constructor TAtlasIdeShowComponent.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create;
  FContext := AContext;
  FOnMessage := AOnMessage;
end;

destructor TAtlasIdeShowComponent.Destroy;
begin
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeShowComponent.Say(const AText: string);
begin
  TAtlasGuard.Log('Im Designer zeigen: ' + AText);
  if Assigned(FOnMessage) then
  begin
    FOnMessage(AText);
  end;
end;

procedure TAtlasIdeShowComponent.PickTarget(const AEditor: IOTAFormEditor;
  const ATargets: TArray<TAtlasDesignerTarget>);
var
  mMenu: TPopupMenu;
  mItem: TTargetItem;
  mTarget: TAtlasDesignerTarget;
  mPoint: TPoint;
begin
  FreeAndNil(FMenu);
  mMenu := TPopupMenu.Create(nil);
  FMenu := mMenu;
  for mTarget in ATargets do
  begin
    mItem := TTargetItem.Create(mMenu);
    mItem.Caption := mTarget.Text;
    mItem.FEditor := AEditor;
    mItem.FTarget := mTarget;
    mMenu.Items.Add(mItem);
  end;
  mPoint := TAtlasIdeCaret.BelowLine;
  mMenu.Popup(mPoint.X, mPoint.Y);
end;

procedure TAtlasIdeShowComponent.Run;
var
  mView: IOTAEditView;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mLines: TArray<string>;
  mLine: Integer;
  mTargets: TArray<TAtlasDesignerTarget>;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mEditor := TAtlasDesignerAccess.FormEditorOf(mView.Buffer.FileName);
  mRoot := TAtlasIdeDesignerView.RootOf(mEditor);
  if mRoot = nil then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerShowNoForm));
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  mLines := TAtlasEditorBuffer.Text(mView.Buffer).Split([#13#10, #10]);
  mLine := mView.CursorPos.Line - 1;
  if (mLine < 0) or (mLine > High(mLines)) then
  begin
    Exit;
  end;
  mTargets := FContext.Model.DesignerLink.Targets(ItemsWithRoot(mRoot, mDesigner),
    FContext.Model.DesignerLink.ChainAt(mLines[mLine], mView.CursorPos.Col - 1),
    FContext.Model.DesignerLink.MethodAt(mLines, mLine));
  case Length(mTargets) of
    0:
      Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerShowNothing));
    1:
      TAtlasDesignerAccess.Show(mEditor, TAtlasDesignerReveal.FindComponent(mRoot, mTargets[0].Component));
  else
    PickTarget(mEditor, mTargets);
  end;
end;

end.
