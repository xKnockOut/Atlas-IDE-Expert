/// <summary>Gemerkter Zustand des Fensters „Units suchen“ als JSON-Datei, ohne VCL.</summary>
/// <remarks>
/// Gemerkter Zustand des Fensters „Units suchen“ (#777), Teil ohne VCL:
///   - je Projektgruppe: eingeklappte Gruppen (je Gruppierung), gewählte
///     Herkunft und Art der Filterchips;
///   - fürs Fenster: Lage und Größe, Breite und Sichtbarkeit der Vorschau;
///   - nur für die Sitzung, nicht gespeichert: von Hand auf- oder zugeklappte
///     Abschnitte der Vorschau (#876).
/// Gespeichert als JSON (Datei unter %LOCALAPPDATA%\Atlas, setzt die IDE-Schicht),
/// gelesen und atomar geschrieben über TAtlasDataFile: Eine
/// unbrauchbare Datei liegt danach als .defekt daneben, eine gesperrte bleibt
/// unverändert und wird nicht überschrieben.</remarks>
unit Atlas.IDE.Search.UnitSearch.Internals.State;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.Plugin.Files.DataFile;

type
  TAtlasUnitSearchState = class(TInterfacedObject, IAtlasUnitSearchState)
  private type
    TGroupState = record
      /// <summary>Eingeklappte Gruppen als "project:schlüssel" bzw. "folder:schlüssel" in Kleinschrift.</summary>
      Collapsed: TArray<string>;
      HasFilters: Boolean;
      Origins: TAtlasUnitOrigins;
      Kinds: TAtlasUnitKinds;
    end;
  private
    FGroups: TDictionary<string, TGroupState>;
    /// <summary>Vorhandene Datei, die LoadFromFile nicht lesen konnte: Save überschreibt sie nicht.</summary>
    FKept: string;
    FLeft: Integer;
    FTop: Integer;
    FWidth: Integer;
    FHeight: Integer;
    FPreviewWidth: Integer;
    FPreviewVisible: Boolean;
    FSections: TAtlasSectionChoices;
    /// <summary>Zustand der Projektgruppe AGroupFile; ohne Eintrag die Vorgaben.</summary>
    function GroupState(const AGroupFile: string): TGroupState;
    /// <inheritdoc/>
    function GetLeft: Integer;
    /// <inheritdoc/>
    procedure SetLeft(AValue: Integer);
    /// <inheritdoc/>
    function GetTop: Integer;
    /// <inheritdoc/>
    procedure SetTop(AValue: Integer);
    /// <inheritdoc/>
    function GetWidth: Integer;
    /// <inheritdoc/>
    procedure SetWidth(AValue: Integer);
    /// <inheritdoc/>
    function GetHeight: Integer;
    /// <inheritdoc/>
    procedure SetHeight(AValue: Integer);
    /// <inheritdoc/>
    function GetPreviewWidth: Integer;
    /// <inheritdoc/>
    procedure SetPreviewWidth(AValue: Integer);
    /// <inheritdoc/>
    function GetPreviewVisible: Boolean;
    /// <inheritdoc/>
    procedure SetPreviewVisible(AValue: Boolean);
    /// <inheritdoc/>
    function GetSections: TAtlasSectionChoices;
    /// <inheritdoc/>
    function GetSection(ASection: TAtlasPreviewSection): TAtlasSectionChoice;
    /// <inheritdoc/>
    procedure SetSection(ASection: TAtlasPreviewSection; AChoice: TAtlasSectionChoice);
    /// <summary>Lage, Größe und Vorschau des Fensters als JSON-Objekt.</summary>
    function WindowJson: TJSONObject;
    /// <summary>Liest Lage, Größe und Vorschau des Fensters aus AWindow; fehlende Werte bleiben.</summary>
    procedure LoadWindow(AWindow: TJSONObject);
    /// <summary>Liest die Zustände der Projektgruppen aus AGroups.</summary>
    procedure LoadGroups(AGroups: TJSONObject);
  public
    /// <summary>Leerer Zustand mit sichtbarer Vorschau.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Collapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping): TArray<string>;
    /// <inheritdoc/>
    procedure SetCollapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping; const AKeys: TArray<string>);
    /// <inheritdoc/>
    function Filters(const AGroupFile: string; out AOrigins: TAtlasUnitOrigins; out AKinds: TAtlasUnitKinds): Boolean;
    /// <inheritdoc/>
    procedure SetFilters(const AGroupFile: string; AOrigins: TAtlasUnitOrigins; AKinds: TAtlasUnitKinds);
    /// <summary>Ganzer Zustand als JSON-Text: Fenster und Projektgruppen.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Zustand durch AText; False (und Vorgaben), wenn AText kein Objekt ist.</summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Liest über TAtlasDataFile.Load; fehlt die Datei oder ist sie unbrauchbar, gelten die Vorgaben.
    /// Ergebnis Kept: Die Datei bleibt unverändert, Save schreibt sie nicht.</summary>
    function LoadFromFile(const AFileName: string): TAtlasDataLoad;
    /// <inheritdoc/>
    procedure Load(const AFileName: string);
    /// <summary>Schreibt atomar; False, wenn LoadFromFile die vorhandene Datei nicht lesen konnte.</summary>
    function Save(const AFileName: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Search.UnitSearch.Internals.Model,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  cOriginTexts: array[TAtlasUnitOrigin] of string = ('active', 'group', 'searchPath', 'library');

function GroupingPrefix(AGrouping: TAtlasUnitGrouping): string;
begin
  Result := TAtlasUnitSearch.GroupingText(AGrouping) + ':';
end;

{ TAtlasUnitSearchState }

constructor TAtlasUnitSearchState.Create;
begin
  inherited Create;
  FGroups := TDictionary<string, TGroupState>.Create;
  FPreviewVisible := True;
end;

destructor TAtlasUnitSearchState.Destroy;
begin
  FGroups.Free;
  inherited Destroy;
end;

function TAtlasUnitSearchState.GetLeft: Integer;
begin
  Result := FLeft;
end;

procedure TAtlasUnitSearchState.SetLeft(AValue: Integer);
begin
  FLeft := AValue;
end;

function TAtlasUnitSearchState.GetTop: Integer;
begin
  Result := FTop;
end;

procedure TAtlasUnitSearchState.SetTop(AValue: Integer);
begin
  FTop := AValue;
end;

function TAtlasUnitSearchState.GetWidth: Integer;
begin
  Result := FWidth;
end;

procedure TAtlasUnitSearchState.SetWidth(AValue: Integer);
begin
  FWidth := AValue;
end;

function TAtlasUnitSearchState.GetHeight: Integer;
begin
  Result := FHeight;
end;

procedure TAtlasUnitSearchState.SetHeight(AValue: Integer);
begin
  FHeight := AValue;
end;

function TAtlasUnitSearchState.GetPreviewWidth: Integer;
begin
  Result := FPreviewWidth;
end;

procedure TAtlasUnitSearchState.SetPreviewWidth(AValue: Integer);
begin
  FPreviewWidth := AValue;
end;

function TAtlasUnitSearchState.GetPreviewVisible: Boolean;
begin
  Result := FPreviewVisible;
end;

procedure TAtlasUnitSearchState.SetPreviewVisible(AValue: Boolean);
begin
  FPreviewVisible := AValue;
end;

function TAtlasUnitSearchState.GetSections: TAtlasSectionChoices;
begin
  Result := FSections;
end;

function TAtlasUnitSearchState.GetSection(ASection: TAtlasPreviewSection): TAtlasSectionChoice;
begin
  Result := FSections[ASection];
end;

procedure TAtlasUnitSearchState.SetSection(ASection: TAtlasPreviewSection; AChoice: TAtlasSectionChoice);
begin
  FSections[ASection] := AChoice;
end;

function TAtlasUnitSearchState.GroupState(const AGroupFile: string): TGroupState;
begin
  if not FGroups.TryGetValue(TPathKeys.KeyOf(AGroupFile), Result) then
  begin
    Result := Default(TGroupState);
  end;
end;

function TAtlasUnitSearchState.WindowJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('left', TJSONNumber.Create(FLeft));
  Result.AddPair('top', TJSONNumber.Create(FTop));
  Result.AddPair('width', TJSONNumber.Create(FWidth));
  Result.AddPair('height', TJSONNumber.Create(FHeight));
  Result.AddPair('previewWidth', TJSONNumber.Create(FPreviewWidth));
  Result.AddPair('previewVisible', TJSONBool.Create(FPreviewVisible));
end;

procedure TAtlasUnitSearchState.LoadWindow(AWindow: TJSONObject);
begin
  AWindow.TryGetValue<Integer>('left', FLeft);
  AWindow.TryGetValue<Integer>('top', FTop);
  AWindow.TryGetValue<Integer>('width', FWidth);
  AWindow.TryGetValue<Integer>('height', FHeight);
  AWindow.TryGetValue<Integer>('previewWidth', FPreviewWidth);
  AWindow.TryGetValue<Boolean>('previewVisible', FPreviewVisible);
end;

function TAtlasUnitSearchState.Collapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping): TArray<string>;
var
  mItem, mPrefix: string;
begin
  Result := nil;
  mPrefix := GroupingPrefix(AGrouping);
  for mItem in GroupState(AGroupFile).Collapsed do
  begin
    if mItem.StartsWith(mPrefix) then
    begin
      Result := Result + [Copy(mItem, Length(mPrefix) + 1, MaxInt)];
    end;
  end;
end;

procedure TAtlasUnitSearchState.SetCollapsed(const AGroupFile: string; AGrouping: TAtlasUnitGrouping;
  const AKeys: TArray<string>);
var
  mState: TGroupState;
  mKept: TArray<string>;
  mItem, mPrefix: string;
begin
  mState := GroupState(AGroupFile);
  mPrefix := GroupingPrefix(AGrouping);
  mKept := nil;
  for mItem in mState.Collapsed do
  begin
    if not mItem.StartsWith(mPrefix) then
    begin
      mKept := mKept + [mItem];
    end;
  end;
  for mItem in AKeys do
  begin
    mKept := mKept + [mPrefix + LowerCase(mItem)];
  end;
  mState.Collapsed := mKept;
  FGroups.AddOrSetValue(TPathKeys.KeyOf(AGroupFile), mState);
end;

function OriginsToJson(AOrigins: TAtlasUnitOrigins): TJSONArray;
var
  mOrigin: TAtlasUnitOrigin;
begin
  Result := TJSONArray.Create;
  for mOrigin in AOrigins do
  begin
    Result.Add(cOriginTexts[mOrigin]);
  end;
end;

function KindsToJson(AKinds: TAtlasUnitKinds): TJSONArray;
var
  mKind: TAtlasUnitKind;
begin
  Result := TJSONArray.Create;
  for mKind in AKinds do
  begin
    Result.Add(TAtlasUnitSearch.KindText(mKind));
  end;
end;

function GroupToJson(const AState: TAtlasUnitSearchState.TGroupState): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('collapsed', TJsonBuild.Strings(AState.Collapsed));
  if AState.HasFilters then
  begin
    Result.AddPair('origins', OriginsToJson(AState.Origins));
    Result.AddPair('kinds', KindsToJson(AState.Kinds));
  end;
end;

function TAtlasUnitSearchState.Filters(const AGroupFile: string; out AOrigins: TAtlasUnitOrigins;
  out AKinds: TAtlasUnitKinds): Boolean;
var
  mState: TGroupState;
begin
  mState := GroupState(AGroupFile);
  AOrigins := mState.Origins;
  AKinds := mState.Kinds;
  Result := mState.HasFilters;
end;

procedure TAtlasUnitSearchState.SetFilters(const AGroupFile: string; AOrigins: TAtlasUnitOrigins;
  AKinds: TAtlasUnitKinds);
var
  mState: TGroupState;
begin
  mState := GroupState(AGroupFile);
  mState.HasFilters := True;
  mState.Origins := AOrigins;
  mState.Kinds := AKinds;
  FGroups.AddOrSetValue(TPathKeys.KeyOf(AGroupFile), mState);
end;

function OriginsFromJson(AList: TJSONArray): TAtlasUnitOrigins;
var
  mValue: TJSONValue;
  mOrigin: TAtlasUnitOrigin;
begin
  Result := [];
  for mValue in AList do
  begin
    for mOrigin := Low(TAtlasUnitOrigin) to High(TAtlasUnitOrigin) do
    begin
      if SameText(mValue.Value, cOriginTexts[mOrigin]) then
      begin
        Include(Result, mOrigin);
      end;
    end;
  end;
end;

function KindsFromJson(AList: TJSONArray): TAtlasUnitKinds;
var
  mValue: TJSONValue;
  mKind: TAtlasUnitKind;
begin
  Result := [];
  for mValue in AList do
  begin
    if TAtlasUnitSearch.KindFromText(mValue.Value, mKind) then
    begin
      Include(Result, mKind);
    end;
  end;
end;

function GroupFromJson(AItem: TJSONObject): TAtlasUnitSearchState.TGroupState;
var
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasUnitSearchState.TGroupState);
  if AItem.TryGetValue<TJSONArray>('collapsed', mList) then
  begin
    for mValue in mList do
    begin
      Result.Collapsed := Result.Collapsed + [LowerCase(mValue.Value)];
    end;
  end;
  if AItem.TryGetValue<TJSONArray>('origins', mList) then
  begin
    Result.HasFilters := True;
    Result.Origins := OriginsFromJson(mList);
  end;
  if AItem.TryGetValue<TJSONArray>('kinds', mList) then
  begin
    Result.Kinds := KindsFromJson(mList);
  end;
end;

procedure TAtlasUnitSearchState.LoadGroups(AGroups: TJSONObject);
var
  mPair: TJSONPair;
begin
  for mPair in AGroups do
  begin
    if mPair.JsonValue is TJSONObject then
    begin
      FGroups.AddOrSetValue(TPathKeys.KeyOf(mPair.JsonString.Value), GroupFromJson(TJSONObject(mPair.JsonValue)));
    end;
  end;
end;

function TAtlasUnitSearchState.ToJson: string;
var
  mRoot, mGroups: TJSONObject;
  mPair: TPair<string, TGroupState>;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('window', WindowJson);
    mGroups := TJSONObject.Create;
    for mPair in FGroups do
    begin
      mGroups.AddPair(mPair.Key, GroupToJson(mPair.Value));
    end;
    mRoot.AddPair('groups', mGroups);
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function TAtlasUnitSearchState.LoadJson(const AText: string): Boolean;
var
  mRoot: TJSONValue;
  mSection: TJSONObject;
begin
  FGroups.Clear;
  FLeft := 0;
  FTop := 0;
  FWidth := 0;
  FHeight := 0;
  FPreviewWidth := 0;
  FPreviewVisible := True;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONObject;
    if Result and TJSONObject(mRoot).TryGetValue<TJSONObject>('window', mSection) then
    begin
      LoadWindow(mSection);
    end;
    if Result and TJSONObject(mRoot).TryGetValue<TJSONObject>('groups', mSection) then
    begin
      LoadGroups(mSection);
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasUnitSearchState.LoadFromFile(const AFileName: string): TAtlasDataLoad;
begin
  FKept := '';
  Result := TAtlasDataFile.Load(AFileName, cUnitSearchStateKind,
    function(const AText: string): Boolean
    begin
      Result := LoadJson(AText);
    end);
  if not TAtlasDataFile.Writable(Result) then
  begin
    FKept := AFileName;
  end;
  // Ohne gelesene Datei gelten die Vorgaben.
  if Result <> TAtlasDataLoad.Loaded then
  begin
    LoadJson('');
  end;
end;

procedure TAtlasUnitSearchState.Load(const AFileName: string);
begin
  LoadFromFile(AFileName);
end;

function TAtlasUnitSearchState.Save(const AFileName: string): Boolean;
begin
  Result := TAtlasDataFile.WriteUnlessKept(AFileName, FKept, ToJson);
end;

end.
