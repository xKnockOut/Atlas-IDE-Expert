/// <summary>„Verwendungen im Code“ aus dem Designer.</summary>
/// <remarks>
/// Einstellung designer.usages (#750):
/// - Knopf der Designer-Leiste, Befehl im Atlas-Menü und Taste
///   designer.usages.key (Vorgabe Umschalt+Alt+F7), solange der Designer den
///   Fokus hat. Für jede markierte Komponente fragt Atlas die Referenzsuche an
///   ihrer Felddeklaration in der Formular-Klasse (offene Puffer vorher
///   abgeglichen), behält die Fundorte im Bereich designer.usages.scope und
///   ordnet jeden ein (TAtlasDesignerUsages). Ergebnisfenster: je Komponente,
///   Unit und Methode eine Gruppe, je Fundort Zeile, Art und Vorschau; die
///   Handler aus der DFM in der Gruppe „Ereignisse (DFM)“. Doppelklick
///   springt zur Stelle.
/// - Zähler im Atlas-Statusfeld (designer.usages.statusCount) für genau eine
///   markierte Komponente: nach einem Auswahlwechsel entprellt im Hintergrund
///   über die laufende Sitzung (ohne Abgleich der Puffer und ohne den Server
///   zu starten); bis zur Antwort „…“. Klick öffnet die Liste.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Usages;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Contract.Usages,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.ToolsApi.Keys.Hook;

type
  TAtlasIdeDesignerUsages = class
  public const
    cId = 'usages';
    cOwner = 'designerUsages';
  private
    FContext: TAtlasDesignerContext;
    FOnMessage: TProc<string>;
    FScopeOf: TFunc<IAtlasModuleScope>;
    FKeys: TAtlasKeyClient;
    /// <summary>Entprellte Auswahl des Zählers.</summary>
    FWatch: TAtlasUsageWatch;
    /// <summary>Offene Frage des Zählers; eine neue Frage, eine andere Auswahl und die Freigabe beenden sie.</summary>
    FQuestion: IAtlasLifeMark;
    FShown: Boolean;
    /// <summary>Meldungen des Designers: Auswahl nur nach einer Änderung neu lesen (#3504); ab dem ersten Takt mit
    /// Zähler.</summary>
    FChanges: TAtlasDesignerChanges;
    /// <summary>Einzige markierte Komponente beim letzten Lesen der Auswahl; nil bei keiner oder mehreren.</summary>
    FSingle: TComponent;
    /// <summary>Zeile in der Meldungsansicht, zusätzlich im Protokoll.</summary>
    procedure Say(AText: string);
    /// <summary>Klick auf den Zähler im Statusfeld: Liste öffnen.</summary>
    procedure StatusClicked(APoint: TPoint);
    /// <summary>Beendet die offene Frage des Zählers; ihre Antwort fällt weg.</summary>
    procedure DropQuestion;
    /// <summary>Antwort des Zählers für AName: zeigt die Zahlen in der Statuszeile.</summary>
    procedure ShowCount(const AName: string; const AJson: string; AEvents, ABindings: Integer);
    /// <summary>Leert das Feld in der Statuszeile.</summary>
    procedure ClearStatus;
    /// <summary>Meldet die Taste nach ASettings an oder ab.</summary>
    procedure UpdateKeys(const ASettings: TAtlasPluginSettings);
    /// <summary>Zähler für AComponent im Hintergrund erfragen; bis zur Antwort „…“.</summary>
    procedure AskCount(const AEditor: IOTAFormEditor; ARoot, AComponent: TComponent);
    /// <summary>Liest die Auswahl nach einer Meldung des Designers neu ein (FSingle).</summary>
    procedure ReadSelection(const AEditor: IOTAFormEditor; ARoot: TComponent);
  public
    /// <summary>AScopeOf: Scope des Moduls für Anfragen im Hintergrund; AOnMessage: Zeile in der
    /// Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AScopeOf: TFunc<IAtlasModuleScope>;
      const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Taste ab, Zähler weg, Treffer im Ergebnisfenster frei; der nächste Takt beginnt neu.</summary>
    procedure Release;
    /// <summary>Ist „Verwendungen im Code“ eingeschaltet?</summary>
    class function Available(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Knopf der Leiste; der Hinweis nennt die Taste.</summary>
    class function Button: TAtlasDesignerButton; static;
    /// <summary>Verwendungen der markierten Komponenten ins Ergebnisfenster.</summary>
    procedure Run;
    /// <summary>Takt der Designer-Leiste: Taste anmelden, Zähler nachführen.</summary>
    procedure Tick;
    /// <summary>Leiste weg: Taste ab, Zähler weg.</summary>
    procedure Hide;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Vcl.Menus,
  DesignIntf,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.SearchItems;

const
  cKeyPriority = 44;
  cCountTimeoutMs = 10000;
  cStatusField = 'designer.usages';

type
  /// <summary>Taste für „Verwendungen im Code“, solange der Designer den Fokus hat.</summary>
  TUsagesKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeDesignerUsages;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  public
    /// <summary>Taste, die AOwner.Run ruft; AOwner lebt länger als sie.</summary>
    constructor Create(AOwner: TAtlasIdeDesignerUsages);
  end;

  /// <summary>Komponente mit Fundort ihrer Felddeklaration.</summary>
  TTarget = record
    Component: TComponent;
    UnitFile: string;
    Line: Integer;
    Character: Integer;
  end;

{ TUsagesKeys }

constructor TUsagesKeys.Create(AOwner: TAtlasIdeDesignerUsages);
begin
  inherited Create(cKeyPriority);
  FOwner := AOwner;
end;

function TUsagesKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.DesignerUsages and (mSettings.DesignerUsagesKey <> 0) and
    (ShortCut(AKey, AShift) = TShortCut(mSettings.DesignerUsagesKey)) and TAtlasDesignerAccess.Focused;
end;

procedure TUsagesKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, FOwner.Run);
end;

function ScopeOf(AContext: TAtlasDesignerContext; const ASettings: TAtlasDesignerValues): TAtlasUsageScope;
begin
  Result := AContext.Model.DesignerUsages.ScopeOf(ASettings.DesignerUsagesScope,
    TAtlasDesignerSettings.cDesignerUsagesUnit, TAtlasDesignerSettings.cDesignerUsagesGroup);
end;

function KindText(AKind: TAtlasUsageKind): string;
begin
  case AKind of
    TAtlasUsageKind.Writes: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesKindWrites);
    TAtlasUsageKind.Passes: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesKindPasses);
    TAtlasUsageKind.Event: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesKindEvent);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesKindReads);
  end;
end;

type
  /// <summary>Zeilen von Dateien, je Datei einmal gelesen (Editorpuffer oder Platte).</summary>
  TLineCache = class
  private
    FContext: TAtlasDesignerContext;
    FFiles: TDictionary<string, TArray<string>>;
  public
    constructor Create(AContext: TAtlasDesignerContext);
    destructor Destroy; override;
    function Lines(const AFileName: string): TArray<string>;
  end;

{ TLineCache }

constructor TLineCache.Create(AContext: TAtlasDesignerContext);
begin
  inherited Create;
  FContext := AContext;
  FFiles := TDictionary<string, TArray<string>>.Create;
end;

destructor TLineCache.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

function TLineCache.Lines(const AFileName: string): TArray<string>;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if not FFiles.TryGetValue(mKey, Result) then
  begin
    Result := TTextLines.SplitLines(FContext.Services.CurrentText(AFileName));
    FFiles.Add(mKey, Result);
  end;
end;

/// <summary>Felddeklaration von AComponent in der Unit des Formulars; False ohne Feld.</summary>
function TargetOf(const AEditor: IOTAFormEditor; ARoot, AComponent: TComponent; ACache: TLineCache;
  out ATarget: TTarget): Boolean;
begin
  ATarget := Default(TTarget);
  ATarget.Component := AComponent;
  if AEditor.Module <> nil then
  begin
    ATarget.UnitFile := AEditor.Module.FileName;
  end;
  ATarget.Line := ACache.FContext.Model.DesignerUsages.FieldLine(ACache.Lines(ATarget.UnitFile), ARoot.ClassName,
    AComponent.Name, ATarget.Character);
  Result := (ATarget.UnitFile <> '') and (ATarget.Line >= 0);
end;

function UsagesOf(const ATarget: TTarget; const ALocations: TArray<TLspLocation>; ACache: TLineCache;
  AScope: TAtlasUsageScope; const AProjectFiles: TArray<string>): TArray<TAtlasUsage>;
var
  mLocation: TLspLocation;
begin
  Result := nil;
  for mLocation in ALocations do
  begin
    if not ACache.FContext.Model.DesignerUsages.InScope(AScope, mLocation.FileName, ATarget.UnitFile,
      AProjectFiles) then
    begin
      Continue;
    end;
    Result := Result + [ACache.FContext.Model.DesignerUsages.UsageAt(ATarget.Component.Name, mLocation.FileName,
      ACache.Lines(mLocation.FileName), mLocation.Line, mLocation.Character)];
  end;
end;

function Item(const AId, ACaption, AFileName: string; ALine: Integer): TAtlasResultsItem;
begin
  Result := Default(TAtlasResultsItem);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

/// <summary>Gruppen je Komponente, Unit und Methode.</summary>
procedure AddUsageGroups(AContext: TAtlasDesignerContext; var AList: TAtlasResultsItemList;
  const AUsages: TArray<TAtlasUsage>);
var
  mUsages: TAtlasUsageGroup;
  mGroup: TAtlasResultsItemGroup;
  mUsage: TAtlasUsage;
begin
  for mUsages in AContext.Model.DesignerUsages.Groups(AUsages,
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesOutside)) do
  begin
    mGroup := Default(TAtlasResultsItemGroup);
    mGroup.Caption := mUsages.Caption;
    mGroup.FileName := mUsages.FileName;
    for mUsage in mUsages.Usages do
    begin
      mGroup.Items := mGroup.Items + [Item(mUsage.FileName + ':' + IntToStr(mUsage.Line),
        IntToStr(mUsage.Line + 1) + ': [' + KindText(mUsage.Kind) + '] ' + mUsage.Preview, mUsage.FileName,
        mUsage.Line)];
    end;
    AList.Groups := AList.Groups + [mGroup];
  end;
end;

/// <summary>Gruppe „Ereignisse (DFM)“: je Handler ein Eintrag mit Sprung zur Implementierung.</summary>
function EventGroup(const ATargets: TArray<TTarget>; ARoot: TComponent; const ADesigner: IDesigner;
  ACache: TLineCache): TAtlasResultsItemGroup;
var
  mTarget: TTarget;
  mEvent, mMethod: string;
  mLine: Integer;
begin
  Result := Default(TAtlasResultsItemGroup);
  Result.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesEventsGroup);
  for mTarget in ATargets do
  begin
    for mEvent in TAtlasDesignerSearchItems.Events(mTarget.Component, ADesigner) do
    begin
      mMethod := ACache.FContext.Model.DesignerUsages.HandlerOf(mEvent);
      // Ohne Implementierung (Handler gelöscht) an den Anfang der Unit.
      mLine := ACache.FContext.Model.DesignerUsages.HandlerLine(ACache.Lines(mTarget.UnitFile), ARoot.ClassName,
        mMethod);
      if mLine < 0 then
      begin
        mLine := 0;
      end;
      Result.Items := Result.Items + [Item('dfm:' + mTarget.Component.Name + '.' + mEvent,
        mTarget.Component.Name + '.' + mEvent, mTarget.UnitFile, mLine)];
    end;
  end;
end;

/// <summary>Gruppe „Bindungen (DFM)“: Eigenschaften anderer Komponenten, die auf ein Ziel zeigen; Sprung zur
/// Felddeklaration der bindenden Komponente bzw. an den Anfang der Unit.</summary>
function BindingGroup(const ATargets: TArray<TTarget>; ARoot: TComponent; ACache: TLineCache): TAtlasResultsItemGroup;
var
  mTarget: TTarget;
  mBinding: string;
  mLine, mCharacter: Integer;
begin
  Result := Default(TAtlasResultsItemGroup);
  Result.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesBindingsGroup);
  for mTarget in ATargets do
  begin
    for mBinding in ACache.FContext.Model.DesignerUsages.Bindings(ARoot, mTarget.Component) do
    begin
      mLine := ACache.FContext.Model.DesignerUsages.FieldLine(ACache.Lines(mTarget.UnitFile), ARoot.ClassName,
        ACache.FContext.Model.DesignerUsages.BindingOwner(mBinding), mCharacter);
      if mLine < 0 then
      begin
        mLine := 0;
      end;
      Result.Items := Result.Items + [Item('bind:' + mTarget.Component.Name + ':' + mBinding,
        mBinding + ' = ' + mTarget.Component.Name, mTarget.UnitFile, mLine)];
    end;
  end;
end;

{ TAtlasIdeDesignerUsages }

constructor TAtlasIdeDesignerUsages.Create(AContext: TAtlasDesignerContext; const AScopeOf: TFunc<IAtlasModuleScope>;
  const AOnMessage: TProc<string>);
begin
  inherited Create;
  FContext := AContext;
  FScopeOf := AScopeOf;
  FOnMessage := AOnMessage;
  FKeys := TUsagesKeys.Create(Self);
end;

destructor TAtlasIdeDesignerUsages.Destroy;
begin
  Release;
  FKeys.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerUsages.Release;
begin
  Hide;
  FreeAndNil(FChanges);
  FSingle := nil;
  FContext.Services.ReleaseItems(cOwner);
end;

procedure TAtlasIdeDesignerUsages.Say(AText: string);
begin
  TAtlasGuard.Log('Verwendungen im Code: ' + AText);
  if Assigned(FOnMessage) then
  begin
    FOnMessage(AText);
  end;
end;

procedure TAtlasIdeDesignerUsages.ClearStatus;
begin
  if FShown then
  begin
    FContext.Services.SetStatusField(cStatusField, '', '', nil);
    FShown := False;
  end;
  FWatch.Clear;
  DropQuestion;
end;

procedure TAtlasIdeDesignerUsages.DropQuestion;
begin
  if FQuestion <> nil then
  begin
    FQuestion.Finish;
    FQuestion := nil;
  end;
end;

procedure TAtlasIdeDesignerUsages.UpdateKeys(const ASettings: TAtlasPluginSettings);
begin
  if ASettings.DesignerUsages and (ASettings.DesignerUsagesKey <> 0) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
end;

/// <summary>Felddeklarationen der Auswahl; ANames listet die Komponenten mit Feld. Ohne Feld eine Meldung an
/// ASay.</summary>
function TargetsOf(const AEditor: IOTAFormEditor; ARoot: TComponent; ACache: TLineCache;
  const ASay: TProc<string>; out ANames: string): TArray<TTarget>;
var
  mComponent: TComponent;
  mTarget: TTarget;
  mNames: TArray<string>;
begin
  Result := nil;
  mNames := nil;
  for mComponent in TAtlasDesignerAccess.Selection(AEditor, ARoot) do
  begin
    if not TargetOf(AEditor, ARoot, mComponent, ACache, mTarget) then
    begin
      ASay(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.UsagesNoField, [mComponent.Name]));
      Continue;
    end;
    Result := Result + [mTarget];
    mNames := mNames + [mComponent.Name];
  end;
  ANames := string.Join(', ', mNames);
end;

/// <summary>Referenzsuche für alle Ziele, gefiltert und eingeordnet; False (mit Meldung an ASay) bei
/// Fehler.</summary>
function QueryUsages(ASession: TLspSession; const ATargets: TArray<TTarget>; ACache: TLineCache;
  const ASay: TProc<string>; out AUsages: TArray<TAtlasUsage>): Boolean;
var
  mTarget: TTarget;
  mScope: TAtlasUsageScope;
  mProjectFiles: TArray<string>;
begin
  AUsages := nil;
  mScope := ScopeOf(ACache.FContext, TAtlasDesignerSettings.Current);
  mProjectFiles := TAtlasDesignerAccess.ProjectUnits(False, False);
  ACache.FContext.Services.SyncOpenBuffers;
  try
    for mTarget in ATargets do
    begin
      AUsages := AUsages + UsagesOf(mTarget, ASession.References(mTarget.UnitFile, mTarget.Line,
        mTarget.Character), ACache, mScope, mProjectFiles);
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      ASay(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.UsagesFailed, [E.Message]));
      Result := False;
    end;
  end;
end;

/// <summary>Liste fürs Ergebnisfenster: Zugriffe, danach die Handler aus der DFM.</summary>
function UsageList(AContext: TAtlasDesignerContext; const ANames: string; const AUsages: TArray<TAtlasUsage>;
  const AEvents, ABindings: TAtlasResultsItemGroup): TAtlasResultsItemList;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := TAtlasIdeDesignerUsages.cOwner;
  Result.Title := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.UsagesTitle, [ANames, Length(AUsages)]);
  AddUsageGroups(AContext, Result, AUsages);
  if AEvents.Items <> nil then
  begin
    Result.Groups := Result.Groups + [AEvents];
  end;
  if ABindings.Items <> nil then
  begin
    Result.Groups := Result.Groups + [ABindings];
  end;
end;

class function TAtlasIdeDesignerUsages.Available(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.DesignerUsages;
end;

/// <summary>„1 Verwendung, 2 Ereignisse, 3 Bindungen“ bzw. „keine Verwendung, keine Ereignisse“.</summary>
function CountText(AContext: TAtlasDesignerContext; AUsages, AEvents, ABindings: Integer): string;
var
  mWords: TAtlasUsageWords;
begin
  mWords.Nothing := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesNone);
  mWords.UsageOne := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesOne);
  mWords.UsageMany := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesMany);
  mWords.EventOne := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesEventOne);
  mWords.EventMany := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesEventMany);
  mWords.BindingOne := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesBindingOne);
  mWords.BindingMany := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesBindingMany);
  Result := AContext.Model.DesignerUsages.CountText(AUsages, AEvents, ABindings, mWords);
end;

procedure TAtlasIdeDesignerUsages.StatusClicked(APoint: TPoint);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, Run);
end;

procedure TAtlasIdeDesignerUsages.ShowCount(const AName: string; const AJson: string;
  AEvents, ABindings: Integer);
var
  mValue: TJSONValue;
  mLocations: TArray<TLspLocation>;
  mLocation: TLspLocation;
  mFiles: TArray<string>;
  mCount: Integer;
begin
  if AJson = '' then
  begin
    // Keine Antwort (Zeitgrenze, Fehler): lieber nichts als ein falscher Zähler.
    FContext.Services.SetStatusField(cStatusField, '', '', nil);
    FShown := False;
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    mLocations := TLspSessionJson.LocationsOf(mValue);
  finally
    mValue.Free;
  end;
  mFiles := nil;
  for mLocation in mLocations do
  begin
    mFiles := mFiles + [mLocation.FileName];
  end;
  mCount := FContext.Model.DesignerUsages.CountInScope(ScopeOf(FContext, TAtlasDesignerSettings.Current), mFiles,
    FWatch.AskedUnit, TAtlasDesignerAccess.ProjectUnits(False, False));
  FContext.Services.SetStatusField(cStatusField, AName + ' · ' + CountText(FContext, mCount, AEvents, ABindings),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesStatusHint), StatusClicked);
  FShown := True;
end;

class function TAtlasIdeDesignerUsages.Button: TAtlasDesignerButton;
var
  mHint: string;
  mKey: Integer;
begin
  mHint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesHint);
  mKey := TAtlasSettings.Current.DesignerUsagesKey;
  if mKey <> 0 then
  begin
    mHint := mHint + ' (' + ShortCutToText(TShortCut(mKey)) + ')';
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.Usages, mHint);
end;

/// <summary>Parameter für textDocument/references an der Felddeklaration.</summary>
function ReferenceParams(const ATarget: TTarget): string;
var
  mParams, mDocument, mPosition, mContext: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mDocument := TJSONObject.Create;
    mDocument.AddPair('uri', TLspSessionJson.PathToUri(ATarget.UnitFile));
    mParams.AddPair('textDocument', mDocument);
    mPosition := TJSONObject.Create;
    mPosition.AddPair('line', TJSONNumber.Create(ATarget.Line));
    mPosition.AddPair('character', TJSONNumber.Create(ATarget.Character));
    mParams.AddPair('position', mPosition);
    mContext := TJSONObject.Create;
    mContext.AddPair('includeDeclaration', TJSONBool.Create(False));
    mParams.AddPair('context', mContext);
    Result := mParams.ToJSON([]);
  finally
    mParams.Free;
  end;
end;

procedure TAtlasIdeDesignerUsages.AskCount(const AEditor: IOTAFormEditor; ARoot, AComponent: TComponent);
var
  mCache: TLineCache;
  mTarget: TTarget;
  mFound: Boolean;
  mName: string;
  mEvents, mBindings: Integer;
  mQuestion: IAtlasLifeMark;
begin
  DropQuestion;
  mQuestion := TAtlasLifeMark.Create;
  FQuestion := mQuestion;
  mName := AComponent.Name;
  mEvents := Length(TAtlasDesignerSearchItems.Events(AComponent, TAtlasDesignerAccess.DesignerOf(AEditor)));
  mBindings := Length(FContext.Model.DesignerUsages.Bindings(ARoot, AComponent));
  mCache := TLineCache.Create(FContext);
  try
    mFound := TargetOf(AEditor, ARoot, AComponent, mCache, mTarget);
  finally
    mCache.Free;
  end;
  FShown := True;
  if not mFound then
  begin
    FContext.Services.SetStatusField(cStatusField, mName + ' · ' + CountText(FContext, 0, mEvents, mBindings), '', nil);
    Exit;
  end;
  FContext.Services.SetStatusField(cStatusField, mName + ' · …', '', nil);
  if not FContext.Services.RunRequestAsync(FScopeOf(), 'textDocument/references',
    ReferenceParams(mTarget), cCountTimeoutMs,
    function: Boolean
    begin
      Result := not mQuestion.Alive;
    end,
    procedure(AJson: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          if mQuestion.Alive then
          begin
            ShowCount(mName, AJson, mEvents, mBindings);
          end;
        end);
    end) then
  begin
    // Ohne laufenden Server kein Zähler; der Befehl startet ihn. Bis zum nächsten Auswahlwechsel nicht erneut.
    FContext.Services.SetStatusField(cStatusField, '', '', nil);
    FShown := False;
  end;
end;

procedure TAtlasIdeDesignerUsages.Run;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSession: TLspSession;
  mCache: TLineCache;
  mTargets: TArray<TTarget>;
  mUsages: TArray<TAtlasUsage>;
  mNames: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (Length(TAtlasDesignerAccess.Selection(mEditor, mRoot)) = 0) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesNoSelection));
    Exit;
  end;
  mSession := FContext.Services.Session;
  if mSession = nil then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.UsagesNoServer));
    Exit;
  end;
  mCache := TLineCache.Create(FContext);
  try
    mTargets := TargetsOf(mEditor, mRoot, mCache, Say, mNames);
    if (mTargets <> nil) and QueryUsages(mSession, mTargets, mCache, Say, mUsages) then
    begin
      FContext.Services.ShowItems(UsageList(FContext, mNames, mUsages, EventGroup(mTargets, mRoot,
        TAtlasDesignerAccess.DesignerOf(mEditor), mCache), BindingGroup(mTargets, mRoot, mCache)));
    end;
  finally
    mCache.Free;
  end;
end;

procedure TAtlasIdeDesignerUsages.ReadSelection(const AEditor: IOTAFormEditor; ARoot: TComponent);
var
  mSelected: TArray<TComponent>;
begin
  if FChanges = nil then
  begin
    FChanges := TAtlasDesignerChanges.Create;
  end;
  // Auswahl nur nach einer Meldung des Designers lesen (#3504): Mit Strg+A über einem großen Formular holte jeder
  // Takt die ganze Auswahl, nur um „nicht genau eine“ festzustellen.
  if FChanges.Changed(AEditor.FileName + #1 + ARoot.Name) then
  begin
    mSelected := TAtlasDesignerAccess.Selection(AEditor, ARoot);
    FSingle := nil;
    if Length(mSelected) = 1 then
    begin
      FSingle := mSelected[0];
    end;
  end;
end;

procedure TAtlasIdeDesignerUsages.Tick;
var
  mSettings: TAtlasPluginSettings;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mKey: string;
begin
  mSettings := TAtlasSettings.Current;
  UpdateKeys(mSettings);
  if not (mSettings.DesignerUsages and TAtlasDesignerSettings.From(mSettings).DesignerUsagesStatusCount and
    TAtlasDesignerAccess.Current(mEditor, mRoot) and (mEditor.Module <> nil)) then
  begin
    FSingle := nil;
    if FChanges <> nil then
    begin
      FChanges.Reset;
    end;
    ClearStatus;
    Exit;
  end;
  ReadSelection(mEditor, mRoot);
  if FSingle = nil then
  begin
    ClearStatus;
    Exit;
  end;
  mKey := TAtlasUsageWatch.KeyOf(mEditor.Module.FileName, FSingle.Name);
  if FWatch.Ask(mKey, TThread.GetTickCount64) then
  begin
    AskCount(mEditor, mRoot, FSingle);
  end;
end;

procedure TAtlasIdeDesignerUsages.Hide;
begin
  TAtlasKeyHook.Remove(FKeys);
  ClearStatus;
end;

end.
