/// <summary>Atlas-Gliederung in der Strukturansicht der IDE, angebunden über StructureViewAPI.</summary>
/// <remarks>
/// Atlas-Gliederung in der Strukturansicht der IDE (#2655), Anbindung über StructureViewAPI:
/// - Ein Takt prüft die Strukturansicht. Zeigt sie den Kontext der IDE für eine Pascal-Unit (SourceCode), entscheidet
///   IAtlasStructurePlan.Provide nach outline.structureView: replace setzt immer den eigenen Kontext, fallback erst,
///   wenn der Kontext der IDE eine Weile leer bleibt (DelphiLSP aus oder Fehler). Formulare im Designer (Designer-
///   Kontext) bleiben unberührt.
/// - Der eigene Kontext entsteht aus dem gemeinsamen Gliederungsstand (TAtlasIdeOutlineCache) und den Befunden
///   (IAtlasProblemStore); neu gesetzt wird er nur, wenn sich Stand, Datei oder Befunde ändern. Die Auswahl folgt
///   der Einfügemarke nur bei einem Wechsel des Eintrags, damit nichts flackert.
/// - Klick und Eingabe auf einem Knoten springen an seine Stelle; die eigene Auswahl beim Folgen springt nicht.
/// - Füllt die IDE ihren ersetzten Kontext bei fallback doch noch, bei off und beim Entladen kommt ihr Kontext zurück.
/// Einstellungen liest jeder Takt neu; geänderte Befundzahlen ändern den Schlüssel des Kontexts. Das
/// Objekt gehört der Composition des Features. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Outline.Hosting.StructureView;

interface

uses
  Vcl.ExtCtrls,
  ToolsAPI,
  StructureViewAPI,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Outline.Contract.Structure;

type
  /// <summary>Zeigt die Atlas-Gliederung in der Strukturansicht der IDE; beim Freigeben kommt deren Kontext zurück.
  /// </summary>
  TAtlasIdeStructureView = class
  private
    FTimer: TTimer;
    FProblems: IAtlasProblemStore;
    FPlan: IAtlasStructurePlan;
    /// <summary>Eigener Kontext (TStructureContext), solange er in der Strukturansicht steht. Er kennt dieses Objekt
    /// nicht und darf es in der IDE überleben.</summary>
    FContext: IOTAStructureContext;
    /// <summary>Kontext der IDE, den der eigene ersetzt hat.</summary>
    FIdeContext: IOTAStructureContext;
    FTree: TAtlasStructureTree;
    FKey: string;
    FItem: Integer;
    /// <summary>Seit wann der Kontext der IDE für FEmptyFile leer ist (GetTickCount64); 0 nicht leer.</summary>
    FEmptySince: UInt64;
    FEmptyFile: string;
    /// <summary>Takt des Zeitgebers: führt Step in der Sicherung der Gliederung aus.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ein Takt: prüft Einstellung, Datei und Kontext der IDE und zeigt die Gliederung oder gibt die
    /// Strukturansicht zurück.</summary>
    procedure Step;
    /// <summary>Eigenen Kontext zurückziehen: keine Pascal-Unit mehr oder bei fallback hat die IDE ihre Struktur
    /// doch geliefert.</summary>
    function GiveBack(AMode: TAtlasStructureMode; APascal: Boolean): Boolean;
    /// <summary>Seit wie vielen Millisekunden AContext für AFileName keine Knoten hat; 0, sobald er welche
    /// hat.</summary>
    function EmptyMs(const AContext: IOTAStructureContext; const AFileName: string): UInt64;
    /// <summary>Schlüssel des gezeigten Stands: Datei, Stand der Gliederung und der Befunde (-1 ohne
    /// Befunde).</summary>
    function KeyOf(const ASnapshot: TAtlasOutlineSnapshot): string;
    /// <summary>Baum aus ASnapshot bauen und als eigenen Kontext in AView setzen; nichts, solange der Schlüssel gleich
    /// ist.</summary>
    procedure Show(const AView: IOTAStructureView; const ASnapshot: TAtlasOutlineSnapshot);
    /// <summary>Eintrag an der Schreibmarke von AEditView in AView auswählen, nur bei Wechsel.</summary>
    procedure Follow(const AView: IOTAStructureView; const AEditView: IOTAEditView);
    /// <summary>Strukturansicht übernehmen oder nachführen, sobald die Gliederung bereit ist; ACurrent wird beim
    /// Übernehmen als Kontext der IDE gemerkt.</summary>
    procedure Take(const AView: IOTAStructureView; const AEditView: IOTAEditView;
      const ACurrent: IOTAStructureContext);
    /// <summary>Kontext der IDE zurück, eigenen vergessen.</summary>
    procedure Restore;
    /// <summary>Gezeigten Stand vergessen: Der nächste Takt baut den Baum neu.</summary>
    procedure Invalidate;
    /// <summary>outline.structureView; off, solange die Gliederung aus oder abgeschaltet ist.</summary>
    function CurrentMode: TAtlasStructureMode;
  public
    /// <summary>Startet den Takt; AProblems (darf nil sein) liefert die Befundzahlen, APlan den Baum.</summary>
    constructor Create(const AProblems: IAtlasProblemStore; const APlan: IAtlasStructurePlan);
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Outline.Hosting.Settings,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

const
  cTickMs = 300;
  /// <summary>Kennung des eigenen Kontexts vor Datei und Stand.</summary>
  cContextPrefix = 'Atlas.Outline:';

type
  /// <summary>IDispatch ohne Typbibliothek: Die Strukturansicht ruft die Methoden früh gebunden.</summary>
  TStructureDispatch = class(TInterfacedObject, IDispatch)
  protected
    function GetTypeInfoCount(out ACount: Integer): HResult; stdcall;
    function GetTypeInfo(AIndex, ALocaleID: Integer; out ATypeInfo): HResult; stdcall;
    function GetIDsOfNames(const AIID: TGUID; ANames: Pointer; ANameCount, ALocaleID: Integer; ADispIDs: Pointer):
      HResult; stdcall;
    function Invoke(ADispID: Integer; const AIID: TGUID; ALocaleID: Integer; AFlags: Word; var AParams; AVarResult,
      AExcepInfo, AArgErr: Pointer): HResult; stdcall;
  end;

  TStructureNode = class(TStructureDispatch, IOTAStructureNode, IOTANavigableStructureNode)
  private
    FCaption: string;
    FHint: string;
    FName: string;
    FFileName: string;
    FLine: Integer;
    FCharacter: Integer;
    FExpanded: Boolean;
    FSelected: Boolean;
    FFocused: Boolean;
    FData: IntPtr;
    /// <summary>Eltern halten ihre Kinder; der Verweis nach oben ist schwach und wird beim Freigeben gelöscht.
    /// </summary>
    FParent: TStructureNode;
    FChildren: TArray<IOTAStructureNode>;
  public
    /// <summary>Knoten zu AItem; ABadge ist das Zeichen der Befunde, leer ohne.</summary>
    constructor Create(const AItem: TAtlasStructureItem; const AFileName, ABadge: string);
    destructor Destroy; override;
    procedure Add(ANode: TStructureNode);
    // IOTAStructureNode
    function AddChildNode(const ANode: IOTAStructureNode; AIndex: Integer): Integer; safecall;
    function Get_Caption: WideString; safecall;
    function Get_ChildCount: Integer; safecall;
    function Get_Child(AIndex: Integer): IOTAStructureNode; safecall;
    function Get_Expanded: WordBool; safecall;
    procedure Set_Expanded(AValue: WordBool); safecall;
    function Get_Focused: WordBool; safecall;
    procedure Set_Focused(AValue: WordBool); safecall;
    function Get_Hint: WideString; safecall;
    function Get_ImageIndex: Integer; safecall;
    function Get_Name: WideString; safecall;
    function Get_Parent: IOTAStructureNode; safecall;
    function Get_Selected: WordBool; safecall;
    procedure Set_Selected(AValue: WordBool); safecall;
    function Get_StateIndex: Integer; safecall;
    function Get_Data: IntPtr; safecall;
    procedure Set_Data(AValue: IntPtr); safecall;
    procedure RemoveChildNode(AIndex: Integer); safecall;
    // IOTANavigableStructureNode
    function Navigate: Boolean; safecall;
  end;

  TStructureContext = class(TStructureDispatch, IOTAStructureContext)
  private
    FIdent: string;
    FRoots: TArray<IOTAStructureNode>;
    /// <summary>Knoten je Eintrag des Baums (schwach, die Wurzeln halten sie).</summary>
    FNodes: TArray<TStructureNode>;
    /// <summary>Gesetzt, während Atlas selbst auswählt: dann kein Sprung.</summary>
    FFollowing: Boolean;
    procedure Jump(const ANode: IOTAStructureNode);
  public
    /// <summary>Kontext aus ATree für AFileName; APlan liefert die Zeichen der Befunde.</summary>
    constructor Create(const APlan: IAtlasStructurePlan; const ATree: TAtlasStructureTree;
      const AFileName, AIdent: string);
    procedure Select(const AView: IOTAStructureView; AItem: Integer);
    // IOTAStructureContext
    function Get_ContextIdent: WideString; safecall;
    function Get_StructureType: WideString; safecall;
    function Get_ViewOptions: Integer; safecall;
    function Get_RootNodeCount: Integer; safecall;
    function GetRootStructureNode(AIndex: Integer): IOTAStructureNode; safecall;
    procedure NodeEdited(const ANode: IOTAStructureNode); safecall;
    procedure NodeFocused(const ANode: IOTAStructureNode); safecall;
    procedure NodeSelected(const ANode: IOTAStructureNode); safecall;
    procedure DefaultNodeAction(const ANode: IOTAStructureNode); safecall;
    function SameContext(const AContext: IOTAStructureContext): WordBool; safecall;
    procedure InitPopupMenu(const ANode: IOTAStructureNode; const APopupMenu: IOTAStructureNodeMenuItem); safecall;
    procedure AddRootNode(const ANode: IOTAStructureNode; AIndex: Integer); safecall;
    procedure RemoveRootNode(const ANode: IOTAStructureNode); safecall;
  end;

/// <summary>Strukturansicht der IDE; nil ohne.</summary>
function StructureView: IOTAStructureView;
begin
  if not Supports(BorlandIDEServices, IOTAStructureView, Result) then
  begin
    Result := nil;
  end;
end;

{ TStructureDispatch }

function TStructureDispatch.GetTypeInfoCount(out ACount: Integer): HResult;
begin
  ACount := 0;
  Result := S_OK;
end;

function TStructureDispatch.GetTypeInfo(AIndex, ALocaleID: Integer; out ATypeInfo): HResult;
begin
  Pointer(ATypeInfo) := nil;
  Result := E_NOTIMPL;
end;

function TStructureDispatch.GetIDsOfNames(const AIID: TGUID; ANames: Pointer; ANameCount, ALocaleID: Integer;
  ADispIDs: Pointer): HResult;
begin
  Result := E_NOTIMPL;
end;

// Die Signatur gibt IDispatch vor.
// lsp-ignore: metric-parameter-count
function TStructureDispatch.Invoke(ADispID: Integer; const AIID: TGUID; ALocaleID: Integer; AFlags: Word;
  var AParams; AVarResult, AExcepInfo, AArgErr: Pointer): HResult;
begin
  Result := E_NOTIMPL;
end;

{ TStructureNode }

constructor TStructureNode.Create(const AItem: TAtlasStructureItem; const AFileName, ABadge: string);
begin
  inherited Create;
  FCaption := AItem.Caption;
  FName := AItem.Name;
  FFileName := AFileName;
  FLine := AItem.Line;
  FCharacter := AItem.Character;
  FExpanded := AItem.Expanded;
  if ABadge <> '' then
  begin
    FCaption := FCaption + '  ' + ABadge;
    FHint := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineStructureFindings, [AItem.Findings]);
  end;
end;

destructor TStructureNode.Destroy;
var
  mChild: IOTAStructureNode;
begin
  for mChild in FChildren do
  begin
    (mChild as TStructureNode).FParent := nil;
  end;
  FChildren := nil;
  inherited Destroy;
end;

procedure TStructureNode.Add(ANode: TStructureNode);
begin
  ANode.FParent := Self;
  SetLength(FChildren, Length(FChildren) + 1);
  FChildren[High(FChildren)] := ANode;
end;

function TStructureNode.AddChildNode(const ANode: IOTAStructureNode; AIndex: Integer): Integer;
begin
  // Die Strukturansicht fügt in fremde Kontexte nichts ein; der Baum entsteht vollständig in Atlas.
  Result := -1;
end;

function TStructureNode.Get_Caption: WideString;
begin
  Result := FCaption;
end;

function TStructureNode.Get_ChildCount: Integer;
begin
  Result := Length(FChildren);
end;

function TStructureNode.Get_Child(AIndex: Integer): IOTAStructureNode;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex <= High(FChildren)) then
  begin
    Result := FChildren[AIndex];
  end;
end;

function TStructureNode.Get_Expanded: WordBool;
begin
  Result := FExpanded;
end;

procedure TStructureNode.Set_Expanded(AValue: WordBool);
begin
  FExpanded := AValue;
end;

function TStructureNode.Get_Focused: WordBool;
begin
  Result := FFocused;
end;

procedure TStructureNode.Set_Focused(AValue: WordBool);
begin
  FFocused := AValue;
end;

function TStructureNode.Get_Hint: WideString;
begin
  Result := FHint;
end;

function TStructureNode.Get_ImageIndex: Integer;
begin
  Result := -1;
end;

function TStructureNode.Get_Name: WideString;
begin
  Result := FName;
end;

function TStructureNode.Get_Parent: IOTAStructureNode;
begin
  Result := FParent;
end;

function TStructureNode.Get_Selected: WordBool;
begin
  Result := FSelected;
end;

procedure TStructureNode.Set_Selected(AValue: WordBool);
begin
  FSelected := AValue;
end;

function TStructureNode.Get_StateIndex: Integer;
begin
  Result := -1;
end;

function TStructureNode.Get_Data: IntPtr;
begin
  Result := FData;
end;

procedure TStructureNode.Set_Data(AValue: IntPtr);
begin
  FData := AValue;
end;

procedure TStructureNode.RemoveChildNode(AIndex: Integer);
begin
  // Siehe AddChildNode.
end;

function TStructureNode.Navigate: Boolean;
begin
  Result := FFileName <> '';
  if Result then
  begin
    TAtlasIdeNavigation.GoToLocation(FFileName, FLine, FCharacter);
  end;
end;

{ TStructureContext }

constructor TStructureContext.Create(const APlan: IAtlasStructurePlan; const ATree: TAtlasStructureTree;
  const AFileName, AIdent: string);
var
  mIndex, mRoot: Integer;
  mChild: Integer;
begin
  inherited Create;
  FIdent := AIdent;
  SetLength(FNodes, Length(ATree.Items));
  for mIndex := 0 to High(ATree.Items) do
  begin
    FNodes[mIndex] := TStructureNode.Create(ATree.Items[mIndex], AFileName, APlan.Badge(ATree.Items[mIndex]));
  end;
  // Kinder an ihre Eltern hängen, bevor eine Wurzel die Zählung übernimmt.
  for mIndex := 0 to High(ATree.Items) do
  begin
    for mChild in ATree.Items[mIndex].Children do
    begin
      FNodes[mIndex].Add(FNodes[mChild]);
    end;
  end;
  SetLength(FRoots, Length(ATree.Roots));
  for mIndex := 0 to High(ATree.Roots) do
  begin
    mRoot := ATree.Roots[mIndex];
    FRoots[mIndex] := FNodes[mRoot];
  end;
end;

procedure TStructureContext.Jump(const ANode: IOTAStructureNode);
var
  mNavigable: IOTANavigableStructureNode;
begin
  if not FFollowing and Supports(ANode, IOTANavigableStructureNode, mNavigable) then
  begin
    mNavigable.Navigate;
  end;
end;

procedure TStructureContext.Select(const AView: IOTAStructureView; AItem: Integer);
begin
  if (AItem < 0) or (AItem > High(FNodes)) then
  begin
    AView.ClearSelection;
    Exit;
  end;
  FFollowing := True;
  try
    AView.SelectNode(FNodes[AItem]);
  finally
    FFollowing := False;
  end;
end;

function TStructureContext.Get_ContextIdent: WideString;
begin
  Result := FIdent;
end;

function TStructureContext.Get_StructureType: WideString;
begin
  Result := SourceCodeStructureType;
end;

function TStructureContext.Get_ViewOptions: Integer;
begin
  Result := 0;
end;

function TStructureContext.Get_RootNodeCount: Integer;
begin
  Result := Length(FRoots);
end;

function TStructureContext.GetRootStructureNode(AIndex: Integer): IOTAStructureNode;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex <= High(FRoots)) then
  begin
    Result := FRoots[AIndex];
  end;
end;

procedure TStructureContext.NodeEdited(const ANode: IOTAStructureNode);
begin
  // Knoten sind nicht editierbar.
end;

procedure TStructureContext.NodeFocused(const ANode: IOTAStructureNode);
begin
  // Fokus allein springt nicht (Pfeiltasten im Baum).
end;

procedure TStructureContext.NodeSelected(const ANode: IOTAStructureNode);
begin
  Jump(ANode);
end;

procedure TStructureContext.DefaultNodeAction(const ANode: IOTAStructureNode);
begin
  Jump(ANode);
end;

function TStructureContext.SameContext(const AContext: IOTAStructureContext): WordBool;
begin
  Result := (AContext <> nil) and (AContext.ContextIdent = FIdent);
end;

procedure TStructureContext.InitPopupMenu(const ANode: IOTAStructureNode;
  const APopupMenu: IOTAStructureNodeMenuItem);
begin
  // Kein eigenes Kontextmenü: Bearbeiten bietet das Fenster Gliederung.
end;

procedure TStructureContext.AddRootNode(const ANode: IOTAStructureNode; AIndex: Integer);
begin
  // Siehe TStructureNode.AddChildNode.
end;

procedure TStructureContext.RemoveRootNode(const ANode: IOTAStructureNode);
begin
  // Siehe TStructureNode.AddChildNode.
end;

{ TAtlasIdeStructureView }

constructor TAtlasIdeStructureView.Create(const AProblems: IAtlasProblemStore; const APlan: IAtlasStructurePlan);
begin
  inherited Create;
  FProblems := AProblems;
  FPlan := APlan;
  FItem := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeStructureView.Destroy;
begin
  FreeAndNil(FTimer);
  Restore;
  FProblems := nil;
  FPlan := nil;
  FTree := Default(TAtlasStructureTree);
  inherited Destroy;
end;

function TAtlasIdeStructureView.CurrentMode: TAtlasStructureMode;
begin
  Result := FPlan.ModeOf(TAtlasEditorSettings.Current.OutlineStructureView);
  if not TAtlasEditorSettings.Current.Outline or TAtlasGuard.Disabled(TAtlasFeature.Outline) then
  begin
    Result := TAtlasStructureMode.Off;
  end;
end;

function TAtlasIdeStructureView.GiveBack(AMode: TAtlasStructureMode; APascal: Boolean): Boolean;
begin
  Result := not APascal or ((AMode = TAtlasStructureMode.Fallback) and (FIdeContext <> nil) and
    (FIdeContext.RootNodeCount > 0));
end;

procedure TAtlasIdeStructureView.Restore;
var
  mView: IOTAStructureView;
begin
  mView := StructureView;
  if (mView <> nil) and (FContext <> nil) and (mView.GetStructureContext = FContext) then
  begin
    mView.SetStructureContext(FIdeContext);
  end;
  FContext := nil;
  FIdeContext := nil;
  Invalidate;
end;

procedure TAtlasIdeStructureView.Invalidate;
begin
  FKey := '';
  FItem := -1;
end;

procedure TAtlasIdeStructureView.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Outline,
    procedure
    begin
      Step;
    end);
end;

function TAtlasIdeStructureView.EmptyMs(const AContext: IOTAStructureContext; const AFileName: string): UInt64;
begin
  Result := 0;
  if (AContext <> nil) and (AContext.RootNodeCount > 0) then
  begin
    FEmptySince := 0;
    Exit;
  end;
  if (FEmptySince = 0) or not TPathKeys.Same(FEmptyFile, AFileName) then
  begin
    FEmptySince := GetTickCount64;
    FEmptyFile := AFileName;
  end;
  Result := GetTickCount64 - FEmptySince;
end;

function TAtlasIdeStructureView.KeyOf(const ASnapshot: TAtlasOutlineSnapshot): string;
var
  mVersion: Integer;
begin
  mVersion := -1;
  if (FProblems <> nil) and FProblems.Available and TAtlasOutlineSettings.Current.OutlineStructureViewFindings then
  begin
    mVersion := FProblems.Version;
  end;
  Result := Format('%s%s|%d|%d', [cContextPrefix, ASnapshot.FileName, ASnapshot.Stamp, mVersion]);
end;

procedure TAtlasIdeStructureView.Show(const AView: IOTAStructureView; const ASnapshot: TAtlasOutlineSnapshot);
var
  mInput: TAtlasStructureInput;
  mKey: string;
begin
  mKey := KeyOf(ASnapshot);
  if (mKey = FKey) and (FContext <> nil) then
  begin
    Exit;
  end;
  mInput := Default(TAtlasStructureInput);
  mInput.Nodes := ASnapshot.Nodes;
  mInput.Lines := ASnapshot.Text.Split([#13#10, #10, #13]);
  mInput.Findings := (FProblems <> nil) and FProblems.Available and
    TAtlasOutlineSettings.Current.OutlineStructureViewFindings;
  if mInput.Findings then
  begin
    mInput.Problems := FProblems.ForFile(ASnapshot.FileName);
  end;
  FTree := FPlan.Build(mInput);
  FContext := TStructureContext.Create(FPlan, FTree, ASnapshot.FileName, mKey);
  FKey := mKey;
  FItem := -1;
  AView.SetStructureContext(FContext);
end;

procedure TAtlasIdeStructureView.Follow(const AView: IOTAStructureView; const AEditView: IOTAEditView);
var
  mCursor: TOTAEditPos;
  mCharacter, mItem: Integer;
begin
  mCursor := AEditView.CursorPos;
  if (FContext = nil) or (mCursor.Line < 1) then
  begin
    Exit;
  end;
  mCharacter := TLspSession.ColumnToIndex(TAtlasEditorBuffer.LineText(AEditView, mCursor.Line), mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AEditView.Buffer));
  mItem := FPlan.ItemAt(FTree, mCursor.Line - 1, mCharacter);
  if mItem <> FItem then
  begin
    FItem := mItem;
    (FContext as TStructureContext).Select(AView, mItem);
  end;
end;

procedure TAtlasIdeStructureView.Take(const AView: IOTAStructureView; const AEditView: IOTAEditView;
  const ACurrent: IOTAStructureContext);
var
  mSnapshot: TAtlasOutlineSnapshot;
begin
  mSnapshot := TAtlasIdeOutlineCache.Refresh(AEditView);
  if mSnapshot.Status <> TAtlasOutlineStatus.Ready then
  begin
    Exit;
  end;
  if (FContext = nil) or (ACurrent <> FContext) then
  begin
    // Neu übernommen: den Kontext der IDE merken, um ihn zurückzugeben.
    FIdeContext := ACurrent;
    Invalidate;
  end;
  Show(AView, mSnapshot);
  Follow(AView, AEditView);
end;

procedure TAtlasIdeStructureView.Step;
var
  mView: IOTAStructureView;
  mEditView: IOTAEditView;
  mCurrent: IOTAStructureContext;
  mMode: TAtlasStructureMode;
  mFileName: string;
  mOurs, mPascal: Boolean;
  mRoots: Integer;
begin
  mMode := CurrentMode;
  mView := StructureView;
  mEditView := TAtlasEditorBuffer.ActiveView;
  if (mMode = TAtlasStructureMode.Off) or (mView = nil) or (mEditView = nil) or (mEditView.Buffer = nil) then
  begin
    Restore;
    Exit;
  end;
  mCurrent := mView.GetStructureContext;
  mOurs := (FContext <> nil) and (mCurrent = FContext);
  if not mOurs and (mCurrent <> nil) and (mCurrent.StructureType <> SourceCodeStructureType) then
  begin
    Exit;
  end;
  mFileName := mEditView.Buffer.FileName;
  mPascal := TAtlasIdeOutlineCache.IsPascal(mFileName);
  mRoots := 0;
  if mCurrent <> nil then
  begin
    mRoots := mCurrent.RootNodeCount;
  end;
  if mOurs and GiveBack(mMode, mPascal) then
  begin
    Restore;
  end
  else if mOurs or FPlan.Provide(mMode, mPascal, mRoots, EmptyMs(mCurrent, mFileName)) then
  begin
    Take(mView, mEditView, mCurrent);
  end;
end;

end.
