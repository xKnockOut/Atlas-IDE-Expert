/// <summary>Verfolger der Kosten einer Änderung im interface: Fingerabdrücke je Datei gegen den Stand des letzten
/// Builds, ohne Open Tools API und VCL.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung beim Speichern (#2636), Kern ohne Open Tools API und VCL:
/// - Der Verfolger merkt je Datei den Fingerabdruck des interface-Teils beim Stand „zuletzt übersetzt“ (Baseline)
///   und den jüngsten, den der Server meldete. Die Baseline einer Datei ist der Fingerabdruck beim ersten Sehen
///   (Öffnen oder erstes Speichern) und nach jedem erfolgreichen Build der jetzige. Näher als diese Näherung an
///   „zuletzt übersetzt“ kommt Atlas ohne Zugriff auf die .dcu nicht.
/// - Request baut das Argument des Serverbefehls atlas.interfaceChange (die gespeicherte Datei und alle noch
///   offenen Dateien mit geändertem interface, ihre Baselines, die gemessenen Builds); Apply liest die Antwort.
///   Die offenen Dateien sammeln sich bis zum nächsten Build; der Server vereinigt ihre Neuübersetzungen.
/// - BuildFinished setzt die Baselines auf den jüngsten Stand, leert die offenen Dateien (der Hinweis
///   verschwindet) und merkt sich die Messung (Dauer und neu übersetzte Units), höchstens cMaxMeasures; eine
///   Messung ohne Dauer oder ohne Units zählt nicht.
/// - Hint ist, was die Statusleiste zeigt: nur wenn mindestens eine offene Datei ein geändertes interface hat.
///   Seit Messungen vorliegen, nennt er die geschätzte Zeit samt Grundlage; bei großer Streuung nur die Stufe.
/// Messungen lesen und schreiben (Measures, LoadMeasures) als JSON-Text; wohin, bestimmt die Shell.</remarks>
unit Atlas.IDE.Build.ChangeCost.Tracking;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Build.ChangeCost.Contract;

type

  TAtlasChangeCostTracker = class
  public const
    cMaxMeasures = 20;
    cNameLimit = 10;
    cInitialCapacity = 64;
    cMsRounding = 500;
  private type
    TMeasure = record
      DurationMs: Int64;
      Units: Integer;
    end;
  private
    FBaselines: TDictionary<string, string>;
    FLatest: TDictionary<string, string>;
    /// <summary>Schlüssel (klein) → Dateiname wie gemeldet.</summary>
    FNames: TDictionary<string, string>;
    FPending: TList<string>;
    FMeasures: TList<TMeasure>;
    FHint: TAtlasChangeHint;
    /// <summary>Übernimmt den Fingerabdruck ASignature des interface-Teils von AFileName; ohne Fingerabdruck (Programm,
    /// Package, Text) verfolgt er die Datei nicht.</summary>
    procedure ApplyFile(const AFileName, ASignature, AKind: string);
    /// <summary>Liest die Antwort von atlas.interfaceChange in den Hinweis (Zahl der Dateien, Kosten, „wird
    /// ermittelt“).</summary>
    procedure ApplyCost(AAnswer: TJSONObject);
    /// <summary>Schlüssel einer Datei in den Wörterbüchern: der Pfad in Kleinbuchstaben.</summary>
    function PathKey(const AFileName: string): string;
  public
    /// <summary>Legt die leeren Wörterbücher für Baselines, jüngste Fingerabdrücke, Namen und Messwerte an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Argument für atlas.interfaceChange (ein JSON-Objekt) nach dem Speichern von AFileName.</summary>
    function Request(const AFileName: string): string;
    /// <summary>Antwort des Servers einlesen; False bei leerem oder unlesbarem Text.</summary>
    function Apply(const AJson: string): Boolean;
    /// <summary>Ein erfolgreicher Build mit Messung (ADurationMs, AUnits neu übersetzt; 0 = keine Messung).</summary>
    procedure BuildFinished(ADurationMs: Int64; AUnits: Integer);
    /// <summary>Das Feld verwerfen (Funktion aus, Projektwechsel); Baselines und Messungen bleiben.</summary>
    procedure Clear;
    /// <summary>Der zuletzt gelesene Hinweis für die Statusleiste.</summary>
    function Hint: TAtlasChangeHint;
    /// <summary>Gemessene Builds als JSON; LoadMeasures liest sie wieder und ersetzt die jetzigen.</summary>
    function MeasuresJson: string;
    /// <summary>Ersetzt die Messwerte durch die aus dem JSON AJson; ungültiges JSON lässt sie leer.</summary>
    procedure LoadMeasures(const AJson: string);
    /// <summary>Zahl der geladenen Messwerte.</summary>
    function MeasureCount: Integer;
    /// <summary>Baseline-Fingerabdruck von AFileName; '' ohne Baseline.</summary>
    function BaselineOf(const AFileName: string): string;
  end;

implementation

uses
  Atlas.Text.Json;

{ TAtlasChangeCostTracker }

constructor TAtlasChangeCostTracker.Create;
begin
  inherited Create;
  FBaselines := TDictionary<string, string>.Create(cInitialCapacity);
  FLatest := TDictionary<string, string>.Create(cInitialCapacity);
  FNames := TDictionary<string, string>.Create(cInitialCapacity);
  FPending := TList<string>.Create;
  FMeasures := TList<TMeasure>.Create;
end;

destructor TAtlasChangeCostTracker.Destroy;
begin
  FMeasures.Free;
  FPending.Free;
  FLatest.Free;
  FNames.Free;
  FBaselines.Free;
  inherited Destroy;
end;

function TAtlasChangeCostTracker.PathKey(const AFileName: string): string;
begin
  Result := LowerCase(AFileName);
end;

function TAtlasChangeCostTracker.BaselineOf(const AFileName: string): string;
begin
  if not FBaselines.TryGetValue(PathKey(AFileName), Result) then
  begin
    Result := '';
  end;
end;

function TAtlasChangeCostTracker.Request(const AFileName: string): string;
var
  mRoot, mFile, mMeasure: TJSONObject;
  mFiles, mMeasures: TJSONArray;
  mName: string;
  mItem: TMeasure;
  mSent: THashSet<string>;
begin
  mRoot := TJSONObject.Create;
  mSent := THashSet<string>.Create;
  try
    mFiles := TJSONArray.Create;
    mRoot.AddPair('files', mFiles);
    // Erst die gespeicherte Datei, dann die offenen; jede einmal.
    for mName in TArray<string>.Create(AFileName) + FPending.ToArray do
    begin
      // Add meldet False, wenn die Datei schon dabei ist.
      if not mSent.Add(PathKey(mName)) then
      begin
        Continue;
      end;
      mFile := TJSONObject.Create;
      mFile.AddPair('uri', mName);
      mFile.AddPair('baseline', BaselineOf(mName));
      mFiles.AddElement(mFile);
    end;
    mMeasures := TJSONArray.Create;
    mRoot.AddPair('measures', mMeasures);
    for mItem in FMeasures do
    begin
      mMeasure := TJSONObject.Create;
      mMeasure.AddPair('durationMs', TJSONNumber.Create(mItem.DurationMs));
      mMeasure.AddPair('units', TJSONNumber.Create(mItem.Units));
      mMeasures.AddElement(mMeasure);
    end;
    mRoot.AddPair('limit', TJSONNumber.Create(cNameLimit));
    Result := mRoot.ToJSON([]);
  finally
    mSent.Free;
    mRoot.Free;
  end;
end;

procedure TAtlasChangeCostTracker.ApplyFile(const AFileName, ASignature, AKind: string);
var
  mKey: string;
begin
  mKey := PathKey(AFileName);
  FNames.AddOrSetValue(mKey, AFileName);
  if ASignature = '' then
  begin
    // Programm, Package oder Text ohne interface: nichts zu verfolgen.
    FPending.Remove(mKey);
    Exit;
  end;
  FLatest.AddOrSetValue(mKey, ASignature);
  if not FBaselines.ContainsKey(mKey) then
  begin
    // Erstes Sehen: das ist der Stand „zuletzt übersetzt“, so gut Atlas ihn kennt.
    FBaselines.Add(mKey, ASignature);
  end;
  if AKind = 'interface' then
  begin
    if not FPending.Contains(mKey) then
    begin
      FPending.Add(mKey);
    end;
  end
  else
  begin
    FPending.Remove(mKey);
  end;
end;

procedure TAtlasChangeCostTracker.ApplyCost(AAnswer: TJSONObject);
var
  mRoot: TJSONObject;
  mNames: TJSONArray;
  mItem: TJSONValue;
  mEstimate: TJSONObject;
  mSeconds: Int64;
begin
  mRoot := AAnswer;
  FHint := Default(TAtlasChangeHint);
  FHint.Files := TJsonRead.IntOr(mRoot, 'interfaceFiles', 0);
  FHint.Pending := TJsonRead.Flag(mRoot, 'pending');
  FHint.Units := TJsonRead.IntOr(mRoot, 'recompileCount', 0);
  mNames := TJsonRead.Items(mRoot, 'units');
  if mNames <> nil then
  begin
    for mItem in mNames do
    begin
      FHint.Names := FHint.Names + [mItem.Value];
    end;
  end;
  mEstimate := TJsonRead.Obj(mRoot, 'estimate');
  if (mEstimate <> nil) and TJsonRead.Flag(mEstimate, 'known') then
  begin
    FHint.EstimateKnown := True;
    FHint.EstimateReliable := TJsonRead.Flag(mEstimate, 'reliable');
    FHint.Level := TJsonRead.Text(mEstimate, 'level');
    FHint.Basis := TJsonRead.Text(mEstimate, 'basis');
    FHint.Samples := TJsonRead.IntOr(mEstimate, 'samples', 0);
    mSeconds := (TJsonRead.Int64Or(mEstimate, 'milliseconds', 0) + cMsRounding) div 1000;
    FHint.Seconds := Integer(mSeconds);
  end;
end;

function TAtlasChangeCostTracker.Apply(const AJson: string): Boolean;
var
  mRoot: TJSONObject;
  mFiles: TJSONArray;
  mItem: TJSONValue;
  mEntry: TJSONObject;
begin
  Result := False;
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    mFiles := TJsonRead.Items(mRoot, 'files');
    if mFiles = nil then
    begin
      Exit;
    end;
    for mItem in mFiles do
    begin
      if mItem is TJSONObject then
      begin
        mEntry := TJSONObject(mItem);
        ApplyFile(TJsonRead.Text(mEntry, 'file'), TJsonRead.Text(mEntry, 'signature'),
          TJsonRead.Text(mEntry, 'kind'));
      end;
    end;
    ApplyCost(mRoot);
    FHint.Visible := FPending.Count > 0;
    if FPending.Count > 0 then
    begin
      FHint.FirstUnit := ChangeFileExt(ExtractFileName(FNames[FPending[0]]), '');
    end;
    Result := True;
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasChangeCostTracker.BuildFinished(ADurationMs: Int64; AUnits: Integer);
var
  mPair: TPair<string, string>;
  mMeasure: TMeasure;
begin
  for mPair in FLatest do
  begin
    FBaselines.AddOrSetValue(mPair.Key, mPair.Value);
  end;
  FPending.Clear;
  FHint := Default(TAtlasChangeHint);
  if (ADurationMs <= 0) or (AUnits <= 0) then
  begin
    Exit;
  end;
  mMeasure.DurationMs := ADurationMs;
  mMeasure.Units := AUnits;
  FMeasures.Add(mMeasure);
  while FMeasures.Count > cMaxMeasures do
  begin
    FMeasures.Delete(0);
  end;
end;

procedure TAtlasChangeCostTracker.Clear;
begin
  FPending.Clear;
  FHint := Default(TAtlasChangeHint);
end;

function TAtlasChangeCostTracker.Hint: TAtlasChangeHint;
begin
  Result := FHint;
end;

function TAtlasChangeCostTracker.MeasureCount: Integer;
begin
  Result := FMeasures.Count;
end;

function TAtlasChangeCostTracker.MeasuresJson: string;
var
  mList: TJSONArray;
  mEntry: TJSONObject;
  mItem: TMeasure;
begin
  mList := TJSONArray.Create;
  try
    for mItem in FMeasures do
    begin
      mEntry := TJSONObject.Create;
      mEntry.AddPair('durationMs', TJSONNumber.Create(mItem.DurationMs));
      mEntry.AddPair('units', TJSONNumber.Create(mItem.Units));
      mList.AddElement(mEntry);
    end;
    Result := mList.ToJSON([]);
  finally
    mList.Free;
  end;
end;

procedure TAtlasChangeCostTracker.LoadMeasures(const AJson: string);
var
  mValue: TJSONValue;
  mItem: TJSONValue;
  mMeasure: TMeasure;
  mDuration, mUnits: Int64;
begin
  FMeasures.Clear;
  mValue := TJsonRead.Parse(AJson);
  if mValue = nil then
  begin
    Exit;
  end;
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mValue) do
    begin
      if (mItem is TJSONObject) and TJsonRead.TryInt64(TJSONObject(mItem), 'durationMs', mDuration) and
        TJsonRead.TryInt64(TJSONObject(mItem), 'units', mUnits) and (mDuration > 0) and (mUnits > 0) then
      begin
        mMeasure.DurationMs := mDuration;
        mMeasure.Units := Integer(mUnits);
        FMeasures.Add(mMeasure);
      end;
    end;
    while FMeasures.Count > cMaxMeasures do
    begin
      FMeasures.Delete(0);
    end;
  finally
    mValue.Free;
  end;
end;

end.
