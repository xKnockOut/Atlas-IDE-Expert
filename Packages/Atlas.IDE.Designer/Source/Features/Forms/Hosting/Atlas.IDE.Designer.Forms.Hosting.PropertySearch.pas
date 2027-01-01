/// <summary>Formularweite Eigenschaftssuche (#524) in der IDE.</summary>
/// <remarks>
/// - Dialog mit Bedingung und Bereich (aktuelles Formular, Projekt,
///   Projektgruppe); Knopf in der Designer-Leiste und Befehl im Atlas-Menü
///   (designer.propertySearch).
/// - Offene Formulare liest Atlas aus dem Designer (ungespeicherter Stand),
///   die anderen aus der .dfm; binäre Formulare überspringt die Suche und
///   sagt es. Vorfahrformulare findet sie über die Klasse im Quelltext unter
///   den Formularen der Projektgruppe.
/// - Treffer im Ergebnisfenster je Formular: Komponente, Klasse, gefundener
///   Wert, „geerbt“. Doppelklick bzw. Enter öffnet das Formular und wählt die
///   Komponente (TAtlasDesignerAccess.Show, #511).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.PropertySearch;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Designer.Forms.Contract.PropertySearch,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.PropertyDialog;

type
  TAtlasIdePropertySearch = class
  private
    FContext: TAtlasDesignerContext;
  public const
    cId = 'propertySearch';
    cOwner = 'propertySearch';
  private type
    /// <summary>Treffer mit Unit und Formular, in dem er steht.</summary>
    TFoundHit = record
      UnitFile: string;
      FormName: string;
      Hit: TAtlasPropertyHit;
    end;
  private
    FOnMessage: TProc<string>;
    /// <summary>Letzte Eingaben im Dialog, für das nächste Öffnen.</summary>
    FOptions: TAtlasPropertyOptions;
    /// <summary>Treffer der letzten Suche; ihre Stelle ist die Kennung im Ergebnisfenster.</summary>
    FHits: TArray<TFoundHit>;
    /// <summary>Meldet AText im Protokoll und an den Aufrufer.</summary>
    procedure Say(const AText: string);
    /// <summary>Öffnet den Treffer AItemId.</summary>
    procedure OpenHit(const AItemId: string);
    /// <summary>Suche über die Units; ASkipped zählt die nicht lesbaren Formulare.</summary>
    procedure SearchUnits(const AQuery: TAtlasPropertyQuery; const AUnits: TArray<string>; out ASkipped: Integer);
    /// <summary>Treffer je Formular für das Ergebnisfenster.</summary>
    function ResultList(const AQuery: string): TAtlasResultsItemList;
  public
    /// <summary>Meldungen gehen an AOnMessage (Meldungsansicht).</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Gibt die Treffer im Ergebnisfenster frei und vergisst sie.</summary>
    procedure Release;
    /// <summary>Ist die Suche eingeschaltet?</summary>
    class function Available(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Knopf der Designer-Leiste.</summary>
    class function Button: TAtlasDesignerButton; static;
    /// <summary>Dialog zeigen und suchen; AFromDesigner wählt das aktuelle Formular vor.</summary>
    procedure Run(AFromDesigner: Boolean);
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Designer.View,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Reveal;

const
  /// <summary>Höchste Tiefe der Vorfahrkette (Schutz vor Zyklen).</summary>
  cMaxAncestors = 10;

type
  /// <summary>Formular einer Unit mit seinem Formularmodell.</summary>
  TFormSource = record
    UnitFile: string;
    RootName: string;
    RootType: string;
    Objects: TArray<TAtlasFormObject>;
    /// <summary>Beginnt der Text mit „inherited“?</summary>
    Inherits: Boolean;
  end;

{ Formulare lesen }

/// <summary>Formulartext zur Unit: aus dem Designer, sonst aus der .dfm; False bei binärer oder fehlender Datei.
/// </summary>
function FormTextOf(const AUnitFile: string; out AText: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mFormFile: string;
begin
  AText := '';
  mEditor := TAtlasDesignerAccess.FormEditorOf(AUnitFile);
  mRoot := TAtlasIdeDesignerView.RootOf(mEditor);
  if mRoot <> nil then
  begin
    AText := TAtlasDesignerAccess.FormText(mRoot, TAtlasDesignerAccess.DesignerOf(mEditor));
    Exit(AText <> '');
  end;
  mFormFile := ChangeFileExt(AUnitFile, '.dfm');
  Result := FileExists(mFormFile) and not TAtlasTextFile.IsBinaryForm(TAtlasTextFile.ReadAllBytes(mFormFile));
  if Result then
  begin
    AText := TAtlasTextFile.LoadText(mFormFile);
  end;
end;

/// <summary>Nicht lesbare Datei ins Protokoll; immer False.</summary>
function LogSkipped(const AFileName: string; AError: Exception): Boolean;
begin
  TAtlasGuard.Log('Eigenschaftssuche: ' + AFileName + ': ' + AError.Message);
  Result := False;
end;

function LoadSource(AContext: TAtlasDesignerContext; const AUnitFile: string; out ASource: TFormSource): Boolean;
var
  mText: string;
begin
  ASource := Default(TFormSource);
  ASource.UnitFile := AUnitFile;
  // Fehlende, gesperrte oder falsch kodierte Dateien zählen als übersprungen.
  try
    Result := FormTextOf(AUnitFile, mText);
  except
    on E: EStreamError do
    begin
      Result := LogSkipped(AUnitFile, E);
    end;
    on E: EAtlasTextFileError do
    begin
      Result := LogSkipped(AUnitFile, E);
    end;
    on E: EEncodingError do
    begin
      Result := LogSkipped(AUnitFile, E);
    end;
  end;
  if not Result then
  begin
    Exit;
  end;
  ASource.Objects := AContext.Model.FormModel.Parse(mText);
  Result := Length(ASource.Objects) > 0;
  if Result then
  begin
    ASource.RootName := ASource.Objects[0].Name;
    ASource.RootType := ASource.Objects[0].TypeName;
    ASource.Inherits := LowerCase(TrimLeft(mText)).StartsWith('inherited');
  end;
end;

function UnitText(const AUnitFile: string): string;
var
  mBuffer: IOTAEditBuffer;
begin
  mBuffer := TAtlasIdeFiles.BufferOf(AUnitFile);
  if mBuffer <> nil then
  begin
    Exit(TAtlasEditorBuffer.Text(mBuffer));
  end;
  // Ohne Quelltext keine Vorfahren; die Suche läuft weiter.
  Result := '';
  try
    Result := TAtlasTextFile.LoadText(AUnitFile);
  except
    on E: EStreamError do
    begin
      LogSkipped(AUnitFile, E);
    end;
    on E: EEncodingError do
    begin
      LogSkipped(AUnitFile, E);
    end;
  end;
end;

/// <summary>Unit des aktuellen Formulars: im Designer oder die des aktiven Editors; '' ohne Formular.</summary>
function CurrentFormUnit: string;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mView: IOTAEditView;
begin
  Result := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and (mEditor.Module <> nil) then
  begin
    Exit(mEditor.Module.FileName);
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and
    (TAtlasDesignerAccess.FormEditorOf(mView.Buffer.FileName) <> nil) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

{ Vorfahren }

type
  /// <summary>Formulare der Projektgruppe nach Klasse, erst beim ersten geerbten Formular gelesen.</summary>
  TAncestorIndex = class
  private
    FContext: TAtlasDesignerContext;
    FForms: TDictionary<string, TFormSource>;
    FLoaded: Boolean;
    procedure Load;
  public
    constructor Create(AContext: TAtlasDesignerContext);
    destructor Destroy; override;
    /// <summary>AChain[0] ist ASource, danach die Vorfahren, soweit sie in der Gruppe liegen.</summary>
    function Chain(const ASource: TFormSource): TArray<TArray<TAtlasFormObject>>;
  end;

{ TAncestorIndex }

constructor TAncestorIndex.Create(AContext: TAtlasDesignerContext);
begin
  inherited Create;
  FContext := AContext;
  FForms := TDictionary<string, TFormSource>.Create;
end;

destructor TAncestorIndex.Destroy;
begin
  FForms.Free;
  inherited Destroy;
end;

procedure TAncestorIndex.Load;
var
  mUnit: string;
  mSource: TFormSource;
begin
  FLoaded := True;
  for mUnit in TAtlasDesignerAccess.ProjectUnits(True, True) do
  begin
    if LoadSource(FContext, mUnit, mSource) then
    begin
      FForms.AddOrSetValue(LowerCase(mSource.RootType), mSource);
    end;
  end;
end;

function TAncestorIndex.Chain(const ASource: TFormSource): TArray<TArray<TAtlasFormObject>>;
var
  mSource, mAncestor: TFormSource;
  mClass: string;
begin
  Result := [ASource.Objects];
  mSource := ASource;
  while mSource.Inherits and (Length(Result) <= cMaxAncestors) do
  begin
    mClass := FContext.Model.PropertySearch.AncestorOf(UnitText(mSource.UnitFile), mSource.RootType);
    // Unit-Präfix weg („Basis.TfrmBasis“).
    mClass := LowerCase(Copy(mClass, LastDelimiter('.', mClass) + 1, MaxInt));
    if not FLoaded then
    begin
      Load;
    end;
    if (mClass = '') or not FForms.TryGetValue(mClass, mAncestor) then
    begin
      Break;
    end;
    Result := Result + [mAncestor.Objects];
    mSource := mAncestor;
  end;
end;

{ Ergebnis }
/// <summary>Units im Bereich, ohne Doppelte.</summary>
function ScopeUnits(AScope: TAtlasPropertyScope): TArray<string>;
var
  mUnits: TArray<string>;
  mUnit: string;
  mSeen: THashSet<string>;
begin
  case AScope of
    TAtlasPropertyScope.Form:
      mUnits := [CurrentFormUnit];
    TAtlasPropertyScope.Project:
      mUnits := TAtlasDesignerAccess.ProjectUnits(False, True);
  else
    mUnits := TAtlasDesignerAccess.ProjectUnits(True, True);
  end;
  Result := nil;
  mSeen := THashSet<string>.Create(TIStringComparer.Ordinal);
  try
    for mUnit in mUnits do
    begin
      if (mUnit <> '') and mSeen.Add(mUnit) then
      begin
        Result := Result + [mUnit];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TAtlasIdePropertySearch }

constructor TAtlasIdePropertySearch.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create;
  FContext := AContext;
  FOnMessage := AOnMessage;
end;

destructor TAtlasIdePropertySearch.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdePropertySearch.Release;
begin
  FContext.Services.ReleaseItems(cOwner);
  FHits := nil;
end;

procedure TAtlasIdePropertySearch.Say(const AText: string);
begin
  TAtlasGuard.Log('Eigenschaftssuche: ' + AText);
  if Assigned(FOnMessage) then
  begin
    FOnMessage(AText);
  end;
end;

procedure TAtlasIdePropertySearch.OpenHit(const AItemId: string);
var
  mIndex: Integer;
  mFound: TFoundHit;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  mIndex := StrToIntDef(AItemId, -1);
  if (mIndex < 0) or (mIndex > High(FHits)) then
  begin
    Exit;
  end;
  mFound := FHits[mIndex];
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      TAtlasIdeNavigation.OpenInIde(mFound.UnitFile);
      mEditor := TAtlasDesignerAccess.FormEditorOf(mFound.UnitFile);
      if mEditor = nil then
      begin
        Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerShowNoForm));
        Exit;
      end;
      // Register „Design“; erst danach gibt es das Formular.
      mEditor.Show;
      mRoot := TAtlasIdeDesignerView.RootOf(mEditor);
      TAtlasDesignerAccess.Show(mEditor, TAtlasDesignerReveal.FindComponent(mRoot, mFound.Hit.Component));
    end);
end;

procedure TAtlasIdePropertySearch.SearchUnits(const AQuery: TAtlasPropertyQuery; const AUnits: TArray<string>;
  out ASkipped: Integer);
var
  mIndex: TAncestorIndex;
  mUnit: string;
  mSource: TFormSource;
  mHit: TAtlasPropertyHit;
  mFound: TFoundHit;
begin
  FHits := nil;
  ASkipped := 0;
  mIndex := TAncestorIndex.Create(FContext);
  try
    for mUnit in AUnits do
    begin
      if not LoadSource(FContext, mUnit, mSource) then
      begin
        Inc(ASkipped);
        Continue;
      end;
      for mHit in FContext.Model.PropertySearch.Search(AQuery, mIndex.Chain(mSource)) do
      begin
        mFound.UnitFile := mUnit;
        mFound.FormName := mSource.RootName;
        mFound.Hit := mHit;
        FHits := FHits + [mFound];
      end;
    end;
  finally
    mIndex.Free;
  end;
end;

function TAtlasIdePropertySearch.ResultList(const AQuery: string): TAtlasResultsItemList;
var
  mIndex: Integer;
  mGroup: TAtlasResultsItemGroup;
  mItem: TAtlasResultsItem;
  mFound: TFoundHit;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cOwner;
  Result.Title := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.PropertySearchResults, [AQuery, Length(FHits)]);
  Result.OnOpen := OpenHit;
  mGroup := Default(TAtlasResultsItemGroup);
  for mIndex := 0 to High(FHits) do
  begin
    mFound := FHits[mIndex];
    if not TPathKeys.Same(mGroup.FileName, mFound.UnitFile) then
    begin
      if mGroup.FileName <> '' then
      begin
        Result.Groups := Result.Groups + [mGroup];
      end;
      mGroup := Default(TAtlasResultsItemGroup);
      mGroup.FileName := mFound.UnitFile;
      mGroup.Caption := mFound.FormName + ' (' + ExtractFileName(ChangeFileExt(mFound.UnitFile, '.dfm')) + ')';
    end;
    mItem := Default(TAtlasResultsItem);
    mItem.Id := IntToStr(mIndex);
    mItem.FileName := mFound.UnitFile;
    mItem.Caption := mFound.Hit.Component + ' (' + mFound.Hit.TypeName + ')';
    if mFound.Hit.Found <> '' then
    begin
      mItem.Caption := mItem.Caption + ': ' + mFound.Hit.Found;
    end;
    if mFound.Hit.FromAncestor then
    begin
      mItem.Caption := mItem.Caption + ' · ' + TAtlasDesignerStrings.Text(TAtlasDesignerTextId.PropertySearchInherited);
    end;
    mGroup.Items := mGroup.Items + [mItem];
  end;
  if mGroup.FileName <> '' then
  begin
    Result.Groups := Result.Groups + [mGroup];
  end;
end;

class function TAtlasIdePropertySearch.Available(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := TAtlasDesignerSettings.From(ASettings).DesignerPropertySearch;
end;

class function TAtlasIdePropertySearch.Button: TAtlasDesignerButton;
begin
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.PropertySearch,
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.PropertySearchHint));
end;

procedure TAtlasIdePropertySearch.Run(AFromDesigner: Boolean);
var
  mUnits: TArray<string>;
  mSkipped: Integer;
begin
  FOptions.HasForm := CurrentFormUnit <> '';
  if AFromDesigner then
  begin
    FOptions.Scope := TAtlasPropertyScope.Form;
  end;
  if not TAtlasPropertyDialog.Execute(FContext, FOptions) then
  begin
    Exit;
  end;
  mUnits := ScopeUnits(FOptions.Scope);
  if Length(mUnits) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.PropertySearchNoForms));
    Exit;
  end;
  SearchUnits(FContext.Model.PropertySearch.ParseQuery(FOptions.Query), mUnits, mSkipped);
  if mSkipped > 0 then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.PropertySearchSkipped, [mSkipped]));
  end;
  FContext.Services.ShowItems(ResultList(FOptions.Query));
end;

end.
