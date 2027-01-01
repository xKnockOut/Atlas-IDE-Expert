/// <summary>Datenbindung der Auswahl als Brotkrumenleiste in der IDE.</summary>
/// <remarks>
/// Datenbindung der Auswahl als Brotkrumenleiste (#610,
/// designer.dataBindings): Knopf in der Designer-Leiste, der eine Leiste
/// (TAtlasBindingBar) am unteren Rand des Designers ein- und ausschaltet.
/// - Leisten je Editorfenster über den Leisten-Host (ShowIn Designer), unten
///   neben dem Editor-Bereich (DockBottom des Hosts) über der Statusleiste,
///   wie die Designer-Leiste oben.
/// - Daten: Komponenten des Formulars im Designer und aller im Projekt
///   geöffneten Formulare und Datenmodule. Verweise (Connection,
///   SQLConnection, DataSet, MasterSource, DataSource, ListSource) und Texte
///   (ProviderName, DataField, ListField, KeyField) liest Atlas über RTTI;
///   Ziele in einem anderen Modul heißen „dmDaten.dsKunden“. Persistente
///   Felder (Komponenten mit FieldName und einer Datenmenge als Elternobjekt)
///   hängen an ihrer Datenmenge. Daraus rechnet IAtlasDataBindings.Trail die
///   Glieder zur einzigen gewählten Komponente.
/// - Ein Takt (400 ms) vergleicht eine Kennung aus Objekten, Verweisen und
///   Auswahl und zeichnet nur bei Änderung neu; er läuft nur, solange die
///   Leiste eingeschaltet ist. Die Objekte aller Formulare liest er nur nach
///   einer Meldung des Designers (TAtlasDesignerChanges) oder spätestens nach
///   3 s neu, sonst nur die Auswahl.
/// - Klick auf ein Glied wählt die Komponente im Designer; liegt sie in einem
///   anderen Modul, zeigt Atlas dessen Designer und wählt sie dort.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.DataBindings;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.IDE.Designer.Forms.Contract.DataBindings,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.BindingBar,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Designer.Forms.Hosting.PaletteImages,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

type
  TAtlasIdeDataBindings = class
  public const
    cId = 'dataBindings';
  private
    FContext: TAtlasDesignerContext;
    FHost: TAtlasEditorBarHost;
    FTimer: TTimer;
    FPalette: TAtlasPaletteImages;
    FShown: Boolean;
    FKey: string;
    FChanges: TAtlasDesignerChanges;
    FAll: TArray<TAtlasBindingObject>;
    FSignature: string;
    /// <summary>Legt eine Leiste an.</summary>
    function CreateBar: TAtlasBindingBar;
    /// <summary>Takt: aktualisiert die Leiste geschützt.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Liest Objekte und Auswahl des aktuellen Formulars und zeigt den Pfad.</summary>
    procedure Refresh;
    /// <summary>Liest die Objekte des Formulars ARoot, wenn sich etwas geändert hat (Schlüssel AKey).</summary>
    procedure ReadObjects(const AKey: string; ARoot: TComponent);
    /// <summary>Objekte von ARoot und den geöffneten Datenmodulen mit ihren Verweisen und Feldern.</summary>
    function ObjectsOf(ARoot: TComponent): TArray<TAtlasBindingObject>;
    /// <summary>Wählt das Objekt AId („Modul.Name“) im Designer.</summary>
    procedure Select(const AId: string);
    /// <summary>Blendet die Leisten aus und hält den Takt an.</summary>
    procedure Hide;
  public
    /// <summary>Legt Bilder, Änderungsverfolgung und Takt an.</summary>
    constructor Create(AContext: TAtlasDesignerContext);
    destructor Destroy; override;
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn ausgeschaltet.</summary>
    function Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
    /// <summary>Klick: Leiste ein- bzw. ausschalten.</summary>
    procedure Toggle;
    /// <summary>Übernimmt die Farben des IDE-Themas in die Leisten.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  System.TypInfo,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.IDE.Designer.Forms.Hosting.ClassProps,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.EditorBars.Order,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.ToolsApi.Designer.View,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access;

const
  cTick = 400;
  cFullMs = 3000;
  cFieldName = 'FieldName';
  cKeySeparator = '#';

{ Hilfen }

/// <summary>Formular-Editoren aller im Projekt geöffneten Formulare und Datenmodule.</summary>
function OpenFormEditors: TArray<IOTAFormEditor>;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mEditor: IOTAFormEditor;
  mIndex, mFile: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    for mFile := 0 to mModule.GetModuleFileCount - 1 do
    begin
      if Supports(mModule.GetModuleFileEditor(mFile), IOTAFormEditor, mEditor) then
      begin
        Result := Result + [mEditor];
      end;
    end;
  end;
end;

type
{$SCOPEDENUMS ON}
  /// <summary>Eigenschaften, die ObjectOf liest, in der Reihenfolge von cProps.</summary>
  TBindingProp = (Connection, SQLConnection, DataSet, MasterSource, DataSource, ListSource, ProviderName, DataField,
    ListField, KeyField, FieldName);
{$SCOPEDENUMS OFF}

const
  cProps: array[TBindingProp] of string = ('Connection', 'SQLConnection', 'DataSet', 'MasterSource', 'DataSource',
    'ListSource', 'ProviderName', 'DataField', 'ListField', 'KeyField', cFieldName);

/// <summary>Eigenschaften für TAtlasDesignerClassProps.Named.</summary>
function PropNames: TArray<string>;
var
  mProp: TBindingProp;
begin
  Result := nil;
  SetLength(Result, Length(cProps));
  for mProp := Low(TBindingProp) to High(TBindingProp) do
  begin
    Result[Ord(mProp)] := cProps[mProp];
  end;
end;

/// <summary>Wert der Eigenschaft AProp: Text, bei einem Verweis der Name des Ziels (aus einem anderen Modul
/// „Modul.Name“); leer ohne sie (nil).</summary>
function PropValue(AComponent: TComponent; AProp: PPropInfo): string;
var
  mTarget: TObject;
begin
  Result := '';
  if AProp = nil then
  begin
    Exit;
  end;
  case AProp^.PropType^.Kind of
    tkString, tkLString, tkWString, tkUString:
      Result := GetStrProp(AComponent, AProp);
    tkClass:
      begin
        mTarget := GetObjectProp(AComponent, AProp);
        if (mTarget is TComponent) and (TComponent(mTarget).Name <> '') then
        begin
          Result := TComponent(mTarget).Name;
          if (TComponent(mTarget).Owner <> nil) and (TComponent(mTarget).Owner <> AComponent.Owner) then
          begin
            Result := TComponent(mTarget).Owner.Name + '.' + Result;
          end;
        end;
      end;
  end;
end;

/// <summary>Persistentes Feld: Komponente mit FieldName, deren Elternobjekt eine Komponente ist. AProps: die
/// Eigenschaften ihrer Klasse (TAtlasDesignerClassProps.Named).</summary>
function IsField(AComponent: TComponent; const AProps: TArray<PPropInfo>; out ADataSet: TComponent;
  out AFieldName: string): Boolean;
begin
  ADataSet := nil;
  AFieldName := '';
  Result := AComponent.HasParent and (AProps[Ord(TBindingProp.FieldName)] <> nil);
  if Result then
  begin
    ADataSet := AComponent.GetParentComponent;
    AFieldName := PropValue(AComponent, AProps[Ord(TBindingProp.FieldName)]);
    Result := (ADataSet <> nil) and (AFieldName <> '');
  end;
end;

function ObjectOf(AComponent: TComponent; const AModule: string;
  const AProps: TArray<PPropInfo>): TAtlasBindingObject;
begin
  Result := Default(TAtlasBindingObject);
  Result.Module := AModule;
  Result.Name := AComponent.Name;
  Result.ClassName := AComponent.ClassName;
  Result.Connection := PropValue(AComponent, AProps[Ord(TBindingProp.Connection)]);
  Result.SQLConnection := PropValue(AComponent, AProps[Ord(TBindingProp.SQLConnection)]);
  Result.DataSet := PropValue(AComponent, AProps[Ord(TBindingProp.DataSet)]);
  Result.MasterSource := PropValue(AComponent, AProps[Ord(TBindingProp.MasterSource)]);
  Result.DataSource := PropValue(AComponent, AProps[Ord(TBindingProp.DataSource)]);
  Result.ListSource := PropValue(AComponent, AProps[Ord(TBindingProp.ListSource)]);
  Result.ProviderName := PropValue(AComponent, AProps[Ord(TBindingProp.ProviderName)]);
  Result.DataField := PropValue(AComponent, AProps[Ord(TBindingProp.DataField)]);
  Result.ListField := PropValue(AComponent, AProps[Ord(TBindingProp.ListField)]);
  Result.KeyField := PropValue(AComponent, AProps[Ord(TBindingProp.KeyField)]);
end;

/// <summary>Formular-Editor des Moduls AName samt Formular; nil ohne.</summary>
function EditorOfModule(const AName: string; out ARoot: TComponent): IOTAFormEditor;
var
  mEditor: IOTAFormEditor;
begin
  for mEditor in OpenFormEditors do
  begin
    ARoot := TAtlasIdeDesignerView.RootOf(mEditor);
    if (ARoot <> nil) and SameText(ARoot.Name, AName) then
    begin
      Exit(mEditor);
    end;
  end;
  ARoot := nil;
  Result := nil;
end;

{ TAtlasIdeDataBindings }

constructor TAtlasIdeDataBindings.Create(AContext: TAtlasDesignerContext);
begin
  inherited Create;
  FContext := AContext;
  FPalette := TAtlasPaletteImages.Create(AContext);
  FChanges := TAtlasDesignerChanges.Create;
  FHost := TAtlasEditorBarHost.Create('Datenbindung', TAtlasFeature.DesignerBar,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  // Unten neben dem Editor-Bereich direkt am Editor, über der Statusleiste; nicht im EditorPanel, dort lag die
  // Designfläche samt Bildlaufleiste darüber.
  FHost.Placement.DockBottom(TAtlasBarDock.cOrderNearest);
  FHost.Placement.ShowIn := TAtlasEditorBarView.Designer;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTick;
  FTimer.OnTimer := Tick;
  // Gemerkter Zustand (#2546): Der Takt legt die Leiste an, sobald ein Designer gezeigt wird.
  FShown := AContext.State.StoredButtons.Pressed(cId, False);
  FTimer.Enabled := FShown;
end;

destructor TAtlasIdeDataBindings.Destroy;
begin
  FTimer.Free;
  FHost.Free;
  FChanges.Free;
  FPalette.Free;
  inherited Destroy;
end;

function TAtlasIdeDataBindings.CreateBar: TAtlasBindingBar;
var
  mHost: TAtlasEditorBarHost;
  mPalette: TAtlasPaletteImages;
begin
  Result := TAtlasBindingBar.Create(nil);
  mHost := FHost;
  mPalette := FPalette;
  Result.ApplyColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  Result.Images := FPalette.Images;
  Result.OnImage :=
    function(AClassName: string): Integer
    begin
      Result := mPalette.IndexOfName(AClassName);
    end;
  Result.OnSelect :=
    procedure(AId: string)
    begin
      Select(AId);
    end;
  Result.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  // Neue Leiste: beim nächsten Takt füllen.
  FKey := '';
end;

procedure TAtlasIdeDataBindings.Tick(Sender: TObject);
begin
  if not FHost.Guard then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      FHost.Ensure;
      Refresh;
    end);
end;

procedure TAtlasIdeDataBindings.ReadObjects(const AKey: string; ARoot: TComponent);
var
  mOther: IOTAFormEditor;
  mOtherRoot: TComponent;
begin
  // Alle Formulare über RTTI lesen ist bei vielen Komponenten teuer: nur nach einer Änderung (Due).
  if not FChanges.Due(AKey, cFullMs) then
  begin
    Exit;
  end;
  FAll := ObjectsOf(ARoot);
  for mOther in OpenFormEditors do
  begin
    mOtherRoot := TAtlasIdeDesignerView.RootOf(mOther);
    if (mOtherRoot <> nil) and (mOtherRoot <> ARoot) then
    begin
      FAll := FAll + ObjectsOf(mOtherRoot);
    end;
  end;
  FSignature := FContext.Model.DataBindings.Signature(FAll);
end;

procedure TAtlasIdeDataBindings.Refresh;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mName, mKey: string;
  mTrail: TAtlasBindingTrail;
begin
  if not FShown or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  ReadObjects(TPathKeys.KeyOf(mEditor.FileName) + #0 + mRoot.Name, mRoot);
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  mName := '';
  if Length(mSelected) = 1 then
  begin
    mName := mSelected[0].Name;
  end;
  mKey := mRoot.Name + cKeySeparator + mName + cKeySeparator + FSignature;
  if mKey = FKey then
  begin
    Exit;
  end;
  FKey := mKey;
  mTrail := FContext.Model.DataBindings.Trail(FAll, mRoot.Name, mName);
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasBindingBar(ABar).ShowTrail(mTrail, mName <> '');
    end);
end;

function TAtlasIdeDataBindings.ObjectsOf(ARoot: TComponent): TArray<TAtlasBindingObject>;
var
  mIndex, mCount, mSet: Integer;
  mComponent, mDataSet: TComponent;
  mField: string;
  mProps: TAtlasDesignerClassProps;
  mFields: TList<Integer>;
  mByName: TDictionary<string, Integer>;
begin
  Result := nil;
  // Läuft in jedem Takt über alle Komponenten aller offenen Formulare: Eigenschaften je Klasse einmal suchen,
  // Felder über die Namen der Datenmengen zuordnen statt jedes Feld gegen alle Objekte zu prüfen.
  mProps := TAtlasDesignerClassProps.Create(PropNames);
  mFields := TList<Integer>.Create;
  mByName := TDictionary<string, Integer>.Create;
  try
    SetLength(Result, ARoot.ComponentCount);
    mCount := 0;
    for mIndex := 0 to ARoot.ComponentCount - 1 do
    begin
      mComponent := ARoot.Components[mIndex];
      if IsField(mComponent, mProps.Named(mComponent.ClassType), mDataSet, mField) then
      begin
        mFields.Add(mIndex);
      end
      else if mComponent.Name <> '' then
      begin
        FPalette.Remember(mComponent.ClassType);
        Result[mCount] := ObjectOf(mComponent, ARoot.Name, mProps.Named(mComponent.ClassType));
        mByName.AddOrSetValue(string(mComponent.Name).ToLower, mCount);
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
    for mIndex in mFields do
    begin
      mComponent := ARoot.Components[mIndex];
      if IsField(mComponent, mProps.Named(mComponent.ClassType), mDataSet, mField) and
        mByName.TryGetValue(string(mDataSet.Name).ToLower, mSet) then
      begin
        Result[mSet].Fields := Result[mSet].Fields + [mField];
      end;
    end;
  finally
    mByName.Free;
    mFields.Free;
    mProps.Free;
  end;
end;

procedure TAtlasIdeDataBindings.Select(const AId: string);
var
  mEditor, mCurrent: IOTAFormEditor;
  mRoot, mComponent, mCurrentRoot: TComponent;
  mModule, mName: string;
  mDot: Integer;
begin
  mDot := Pos('.', AId);
  mModule := Copy(AId, 1, mDot - 1);
  mName := Copy(AId, mDot + 1, MaxInt);
  mEditor := EditorOfModule(mModule, mRoot);
  if mEditor = nil then
  begin
    Exit;
  end;
  mComponent := mRoot.FindComponent(mName);
  if mComponent = nil then
  begin
    Exit;
  end;
  // Anderes Modul (Datenmodul): erst seinen Designer zeigen, dann dort wählen.
  if not TAtlasDesignerAccess.Current(mCurrent, mCurrentRoot) or (mCurrentRoot <> mRoot) then
  begin
    mEditor.Show;
  end;
  TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mComponent]);
end;

procedure TAtlasIdeDataBindings.Hide;
begin
  FShown := False;
  FTimer.Enabled := False;
  FKey := '';
  FAll := nil;
  if FHost.Count > 0 then
  begin
    FHost.Clear;
  end;
end;

function TAtlasIdeDataBindings.Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
begin
  if not ASettings.DesignerDataBindings then
  begin
    Hide;
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.DataBindings,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.DbHint));
  Result.Pressed := FShown;
end;

procedure TAtlasIdeDataBindings.Toggle;
begin
  FContext.State.StoredButtons.Remember(cId, not FShown);
  if FShown then
  begin
    Hide;
    Exit;
  end;
  FShown := True;
  FKey := '';
  FChanges.Reset;
  FHost.Ensure;
  Refresh;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDataBindings.ApplyTheme;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors);
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasBindingBar(ABar).ApplyColors(mColors);
    end);
end;

end.
