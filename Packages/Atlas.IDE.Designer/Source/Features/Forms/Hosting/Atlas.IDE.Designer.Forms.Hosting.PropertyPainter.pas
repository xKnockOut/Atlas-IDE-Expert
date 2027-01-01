/// <summary>Format-Pinsel (#726) in der IDE.</summary>
/// <remarks>
/// Untermenü „Eigenschaften übertragen“ im Menü „Anordnen“ und Strg+Umschalt+C/V, solange der Designer den Fokus hat.
/// - Aufnehmen: genau eine markierte Komponente ist die Quelle. Der Dialog
///   (TAtlasPaintDialog) zeigt ihre gesetzten Eigenschaften (gespeichert und
///   nicht auf dem Standardwert) nach Gruppen; verschachtelte (Font, Margins)
///   als Knoten mit Kindern. Die Häkchen merkt Atlas je Quellklasse in
///   property-painter.json neben der globalen Einstellungsdatei.
/// - Übertragen: auf alle markierten Komponenten außer der Quelle, im selben
///   Formular. Übertragen wird über RTTI, was das Ziel unter demselben Pfad
///   mit demselben Typ veröffentlicht; Ereignisse bekommen denselben Handler.
///   Was fehlt, steht in der Meldungsansicht („lblName: BevelKind
///   übersprungen“). Verweise auf Komponenten und TStrings werden übertragen,
///   andere Objekte nur über ihre Eigenschaften.
/// - „Übertragen rückgängig“ setzt alle Werte des letzten Strichs zurück.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.PropertyPainter;

interface

uses
  System.SysUtils,
  System.Classes,
  System.TypInfo,
  Atlas.IDE.Designer.Forms.Contract.PropertyPainter,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.PaintUndo,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
{$SCOPEDENUMS ON}
  TAtlasPaintCommand = (PickUp, Apply, Undo);
{$SCOPEDENUMS OFF}

  TAtlasIdePropertyPainter = class;

  /// <summary>Strg+Umschalt+C (aufnehmen) und Strg+Umschalt+V (übertragen) im Designer.</summary>
  TAtlasPaintKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdePropertyPainter;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  TAtlasIdePropertyPainter = class(TAtlasIdeDesignerTool)
  private
    FSourceFile: string;
    FSourceName: string;
    FSourceProperties: TArray<TAtlasPaintProperty>;
    FChosen: TArray<string>;
    FUndoFile: string;
    FUndo: TAtlasPaintUndo;
    /// <summary>Nimmt die Eigenschaften der markierten Komponente auf.</summary>
    procedure PickUp;
    /// <summary>Überträgt die aufgenommenen Eigenschaften auf die Auswahl.</summary>
    procedure Apply;
    /// <summary>Stellt die Werte vor dem letzten Übertragen wieder her.</summary>
    procedure Undo;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Meldet die Tasten an (AWanted), wenn eingestellt, sonst ab.</summary>
    procedure UpdateKeys(AWanted: Boolean);
    /// <summary>Führt den Befehl ACommand aus.</summary>
    procedure Execute(ACommand: TAtlasPaintCommand);
    /// <summary>Gibt es aufgenommene Eigenschaften für das aktive Formular?</summary>
    function CanApply: Boolean;
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular rückgängig machen?</summary>
    function CanUndo: Boolean;
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.PaintDialog,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  cKeyPriority = 50;
  cMaxDepth = 2;
  cMemoryFile = 'property-painter.json';
  cNoDefault = Integer($80000000);

{ RTTI }

function HasProperties(AObject: TObject): Boolean;
var
  mList: PPropList;
  mCount: Integer;
begin
  mCount := GetPropList(AObject, mList);
  FreeMem(mList);
  Result := mCount > 0;
end;

/// <summary>Gesetzt: gespeichert und nicht auf dem Standardwert.</summary>
function IsSet(AInstance: TObject; AProp: PPropInfo): Boolean;
begin
  Result := IsStoredProp(AInstance, AProp);
  if not Result then
  begin
    Exit;
  end;
  case AProp.PropType^.Kind of
    tkInteger, tkChar, tkWChar, tkEnumeration, tkSet:
      Result := (AProp.Default = cNoDefault) or (GetOrdProp(AInstance, AProp) <> AProp.Default);
    tkString, tkLString, tkWString, tkUString:
      Result := GetStrProp(AInstance, AProp) <> '';
    tkMethod:
      Result := GetMethodProp(AInstance, AProp).Code <> nil;
    tkClass:
      Result := GetObjectProp(AInstance, AProp) <> nil;
  end;
end;

/// <summary>Als Ganzes übertragbares Objekt: Verweis auf eine Komponente oder TStrings.</summary>
function WholeObject(AProp: PPropInfo): Boolean;
var
  mClass: TClass;
begin
  mClass := GetTypeData(AProp.PropType^).ClassType;
  Result := mClass.InheritsFrom(TComponent) or mClass.InheritsFrom(TStrings);
end;

procedure Collect(AInstance: TObject; const APrefix: string; AOnlySet: Boolean; ADepth: Integer;
  var AList: TArray<TAtlasPaintProperty>);
var
  mList: PPropList;
  mCount, mIndex: Integer;
  mProp: PPropInfo;
  mName: string;
  mChild: TObject;
begin
  mCount := GetPropList(AInstance, mList);
  try
    for mIndex := 0 to mCount - 1 do
    begin
      mProp := mList[mIndex];
      mName := string(mProp.Name);
      if (mProp.GetProc = nil) or SameText(mName, 'Name') or (AOnlySet and not IsSet(AInstance, mProp)) then
      begin
        Continue;
      end;
      if (mProp.PropType^.Kind = tkClass) and not WholeObject(mProp) then
      begin
        mChild := GetObjectProp(AInstance, mProp);
        if (mChild is TPersistent) and (ADepth < cMaxDepth) and HasProperties(mChild) then
        begin
          Collect(mChild, APrefix + mName + '.', AOnlySet, ADepth + 1, AList);
        end;
        Continue;
      end;
      if mProp.SetProc <> nil then
      begin
        AList := AList + [TAtlasPaintProperty.Create(APrefix + mName, string(mProp.PropType^.Name),
          mProp.PropType^.Kind = tkMethod)];
      end;
    end;
  finally
    FreeMem(mList);
  end;
end;

function PropertiesOf(AComponent: TComponent; AOnlySet: Boolean): TArray<TAtlasPaintProperty>;
begin
  Result := nil;
  Collect(AComponent, '', AOnlySet, 0, Result);
end;

function MemoryPath: string;
begin
  Result := '';
  if TAtlasSettingsFiles.GlobalFile(TAppData.Roaming) <> '' then
  begin
    Result := TPath.Combine(ExtractFilePath(TAtlasSettingsFiles.GlobalFile(TAppData.Roaming)),
      cMemoryFile);
  end;
end;

function LoadMemory(AContext: TAtlasDesignerContext): IAtlasPaintMemory;
begin
  Result := AContext.Tool.PaintMemories.New;
  if (MemoryPath = '') or not FileExists(MemoryPath) then
  begin
    Exit;
  end;
  try
    Result.LoadJson(TFile.ReadAllText(MemoryPath, TEncoding.UTF8));
  except
    on EInOutError do
      Result.LoadJson('');
    on EFileStreamError do
      Result.LoadJson('');
  end;
end;

procedure SaveMemory(AMemory: IAtlasPaintMemory);
begin
  if MemoryPath = '' then
  begin
    Exit;
  end;
  try
    TFile.WriteAllText(MemoryPath, AMemory.ToJson, TEncoding.UTF8);
  except
    // Merken ist eine Bequemlichkeit: Ohne Schreibrecht bleibt die Vorauswahl der Gruppen.
    on EInOutError do
      Exit;
    on EFileStreamError do
      Exit;
  end;
end;

{ TAtlasPaintKeys }

function TAtlasPaintKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := TAtlasDesignerSettings.Current.DesignerPropertyPainter and (AShift = [ssCtrl, ssShift]) and
    ((AKey = Ord('C')) or (AKey = Ord('V'))) and TAtlasDesignerAccess.Focused;
end;

procedure TAtlasPaintKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdePropertyPainter;
  mPick: Boolean;
begin
  mOwner := FOwner;
  mPick := AKey = Ord('C');
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mPick then
      begin
        mOwner.Execute(TAtlasPaintCommand.PickUp);
      end
      else
      begin
        mOwner.Execute(TAtlasPaintCommand.Apply);
      end;
    end);
end;

{ TAtlasIdePropertyPainter }

constructor TAtlasIdePropertyPainter.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
var
  mKeys: TAtlasPaintKeys;
begin
  inherited Create(AContext, AOnMessage);
  FUndo := TAtlasPaintUndo.Create(nil);
  mKeys := TAtlasPaintKeys.Create(cKeyPriority);
  mKeys.FOwner := Self;
  OwnKeys(mKeys);
end;

destructor TAtlasIdePropertyPainter.Destroy;
begin
  FUndo.Free;
  inherited Destroy;
end;

procedure TAtlasIdePropertyPainter.PickUp;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mSettings: TAtlasDesignerValues;
  mMemory: IAtlasPaintMemory;
  mProperties: TArray<TAtlasPaintProperty>;
  mRows: TArray<TAtlasPaintRow>;
  mChecked: TArray<Boolean>;
  mRemembered: TArray<string>;
  mHas: Boolean;
  mKept: TAtlasDesignerKept;
begin
  mSettings := TAtlasDesignerSettings.Current;
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  if Length(mSelected) <> 1 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPaintNeedOne));
    Exit;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mSelected);
  mProperties := PropertiesOf(mSelected[0], True);
  mRows := Context.Tool.PropertyPainter.Rows(mProperties);
  mMemory := LoadMemory(Context);
  try
    mHas := mSettings.DesignerPropertyPainterRememberPerClass and mMemory.TryGet(mSelected[0].ClassName, mRemembered);
    mChecked := Context.Tool.PropertyPainter.Preselect(mRows,
      Context.Tool.PropertyPainter.ParseGroups(mSettings.DesignerPropertyPainterDefaultGroups), mRemembered, mHas);
    if not TAtlasPaintDialog.Execute(mSelected[0].Name, mRows, mChecked) then
    begin
      Exit;
    end;
    if not mKept.Holds then
    begin
      Say(TAtlasDesignerKept.LostText);
      Exit;
    end;
    // Erst nach OK und gemeinsam: Nach einem Abbruch gilt die vorige Aufnahme ganz weiter.
    FSourceProperties := mProperties;
    FChosen := Context.Tool.PropertyPainter.Chosen(mRows, mChecked);
    FSourceFile := mEditor.FileName;
    FSourceName := mSelected[0].Name;
    if mSettings.DesignerPropertyPainterRememberPerClass then
    begin
      mMemory.Put(mSelected[0].ClassName, FChosen);
      SaveMemory(mMemory);
    end;
  finally
    mMemory := nil;
  end;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPaintPicked, [FSourceName, Length(FChosen)]));
end;

function SameForm(const AFile: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := (AFile <> '') and TAtlasDesignerAccess.Current(mEditor, mRoot) and TPathKeys.Same(mEditor.FileName, AFile);
end;

procedure TAtlasIdePropertyPainter.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSurface: IAtlasDesignSurface;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSurface := Context.Surfaces.Make(TAtlasDesignerAccess.DesignerOf(mEditor), mEditor);
  if mSurface = nil then
  begin
    Exit;
  end;
  FUndo.Restore(mSurface);
  mSurface.Modified;
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPaintUndone));
end;

procedure TAtlasIdePropertyPainter.UpdateKeys(AWanted: Boolean);
begin
  HookKeys(AWanted and TAtlasDesignerSettings.Current.DesignerPropertyPainter);
end;

procedure TAtlasIdePropertyPainter.Execute(ACommand: TAtlasPaintCommand);
begin
  if not TAtlasDesignerSettings.Current.DesignerPropertyPainter then
  begin
    Exit;
  end;
  case ACommand of
    TAtlasPaintCommand.PickUp:
      PickUp;
    TAtlasPaintCommand.Apply:
      Apply;
    TAtlasPaintCommand.Undo:
      Undo;
  end;
end;

/// <summary>APaths von ASource auf ATarget übertragen; die alten Werte in AUndo merken.</summary>
procedure Transfer(AContext: TAtlasDesignerContext; ASource, ATarget: TComponent; const APaths: TArray<string>;
  AUndo: TAtlasPaintUndo);
var
  mSurface: IAtlasDesignSurface;
  mPath: string;
  mFrom, mTo: TObject;
  mFromProp, mToProp: PPropInfo;
begin
  mSurface := AContext.Surfaces.Active;
  for mPath in APaths do
  begin
    if not TAtlasPaintValue.Resolve(ASource, mPath, mFrom, mFromProp) or
      not TAtlasPaintValue.Resolve(ATarget, mPath, mTo, mToProp) then
    begin
      Continue;
    end;
    AUndo.Keep(mSurface, ATarget, mPath);
    TAtlasPaintValue.Read(mFrom, mFromProp).Write(mTo, mToProp);
  end;
end;

procedure TAtlasIdePropertyPainter.Apply;
var
  mEditor: IOTAFormEditor;
  mRoot, mSource, mTarget: TComponent;
  mApply, mSkipped: TArray<string>;
  mCount: Integer;
begin
  if not CanApply or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPaintNothing));
    Exit;
  end;
  mSource := mRoot.FindComponent(FSourceName);
  if mSource = nil then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerPaintNothing));
    Exit;
  end;
  FUndo.Clear;
  FUndoFile := mEditor.FileName;
  mCount := 0;
  for mTarget in TAtlasDesignerAccess.Selection(mEditor, mRoot) do
  begin
    if mTarget = mSource then
    begin
      Continue;
    end;
    mApply := Context.Tool.PropertyPainter.Match(FSourceProperties, FChosen, PropertiesOf(mTarget, False), mSkipped);
    Transfer(Context, mSource, mTarget, mApply, FUndo);
    Inc(mCount);
    if Length(mSkipped) > 0 then
    begin
      Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPaintSkipped, [mTarget.Name,
        string.Join(', ', mSkipped)]));
    end;
  end;
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPaintDone, [mCount]));
end;

function TAtlasIdePropertyPainter.CanApply: Boolean;
begin
  Result := (Length(FChosen) > 0) and SameForm(FSourceFile);
end;

function TAtlasIdePropertyPainter.CanUndo: Boolean;
begin
  Result := (FUndo.Count > 0) and SameForm(FUndoFile);
end;

end.
