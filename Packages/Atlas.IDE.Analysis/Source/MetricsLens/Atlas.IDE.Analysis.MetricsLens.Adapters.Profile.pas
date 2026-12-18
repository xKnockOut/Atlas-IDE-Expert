/// <summary>Abschnitte „Kopf“ und „Metriken“ des Reiters „Atlas“ als IAtlasUnitProfileSection mit einer Anfrage je
/// Unit.</summary>
/// <remarks>
/// Abschnitte „Kopf“ und „Metriken“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection. Beide teilen sich eine
/// Anfrage atlas.server.metrics je Unit (kommen beide zugleich, fragt nur der erste). Die Anfrage geht über Run (die
/// Composition reicht TAtlasIdeHost.RunServerCommandAsync herein: Antwort im Hauptthread, nach dem Abmelden des
/// Moduls keine mehr). Läuft kein Server, antworten die Abschnitte sofort mit Hinweis.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Adapters.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  /// <summary>Serverbefehl mit Text-Antwort ('' ohne); False, wenn er nicht abging.</summary>
  TAtlasMetricsProfileRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  TAtlasMetricsProfileSections = record
  public const
    cCommand = 'atlas.server.metrics';
    cTimeoutMs = 8000;
  public
    /// <summary>Kopf und Metriken; AUriOf: Datei → URI des Servers.</summary>
    class function All(const ARun: TAtlasMetricsProfileRun;
      const AUriOf: TFunc<string, string>): TArray<IAtlasUnitProfileSection>; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Analysis.MetricsLens.Profile;

type
  /// <summary>Antwort auf atlas.server.metrics: Werte und ob eine kam.</summary>
  TMetricsAnswer = reference to procedure(const AMetrics: TAtlasFileMetrics; AAnswered: Boolean);

  /// <summary>Eine Anfrage je Datei, alle Wartenden bekommen dieselbe Antwort.</summary>
  TMetricsFetch = class
  private
    FRun: TAtlasMetricsProfileRun;
    FUriOf: TFunc<string, string>;
    FWaiting: TObjectDictionary<string, TList<TMetricsAnswer>>;
    procedure Answer(const AKey, AText: string);
    function Send(const AFileName, AKey: string): Boolean;
  public
    constructor Create(const ARun: TAtlasMetricsProfileRun; const AUriOf: TFunc<string, string>);
    destructor Destroy; override;
    procedure Ask(const AFileName: string; const AAnswer: TMetricsAnswer);
  end;

  /// <summary>Hält TMetricsFetch für die Abschnitte, die es teilen.</summary>
  IMetricsFetch = interface
    ['{E1B7F3A2-5C49-4D86-9A0E-3F62C8D14B75}']
    function Fetch: TMetricsFetch;
  end;

  TMetricsFetchRef = class(TInterfacedObject, IMetricsFetch)
  private
    FFetch: TMetricsFetch;
  public
    constructor Create(const ARun: TAtlasMetricsProfileRun; const AUriOf: TFunc<string, string>);
    destructor Destroy; override;
    function Fetch: TMetricsFetch;
  end;

  TMetricsKind = (mkHead, mkMetrics);

  TMetricsSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  private
    FFetch: IMetricsFetch;
    FKind: TMetricsKind;
  public
    constructor Create(const AFetch: IMetricsFetch; AKind: TMetricsKind);
    function Info: TAtlasUnitProfileSectionInfo;
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    procedure Act(const AFileName: string);
  end;

function UriArguments(const AUri: string): string;
var
  mList: TJSONArray;
begin
  mList := TJSONArray.Create;
  try
    mList.Add(AUri);
    Result := mList.ToJSON([]);
  finally
    mList.Free;
  end;
end;

function MetricsOf(const AText: string; out AMetrics: TAtlasFileMetrics): Boolean;
var
  mValue: TJSONValue;
begin
  AMetrics := Default(TAtlasFileMetrics);
  mValue := nil;
  if AText <> '' then
  begin
    mValue := TJSONValue.ParseJSONValue(AText);
  end;
  try
    Result := mValue is TJSONObject;
    if Result then
    begin
      AMetrics := TAtlasFileMetrics.FromJson(mValue);
    end;
  finally
    mValue.Free;
  end;
end;

{ TMetricsFetch }

constructor TMetricsFetch.Create(const ARun: TAtlasMetricsProfileRun; const AUriOf: TFunc<string, string>);
begin
  inherited Create;
  FRun := ARun;
  FUriOf := AUriOf;
  FWaiting := TObjectDictionary<string, TList<TMetricsAnswer>>.Create([doOwnsValues]);
end;

destructor TMetricsFetch.Destroy;
begin
  FWaiting.Free;
  inherited Destroy;
end;

function TMetricsFetch.Send(const AFileName, AKey: string): Boolean;
var
  mSelf: TMetricsFetch;
  mKey: string;
begin
  Result := Assigned(FRun) and Assigned(FUriOf);
  if not Result then
  begin
    Exit;
  end;
  mSelf := Self;
  mKey := AKey;
  Result := FRun(TAtlasMetricsProfileSections.cCommand, UriArguments(FUriOf(AFileName)),
    TAtlasMetricsProfileSections.cTimeoutMs,
    procedure(AText: string)
    begin
      mSelf.Answer(mKey, AText);
    end);
end;

procedure TMetricsFetch.Ask(const AFileName: string; const AAnswer: TMetricsAnswer);
var
  mList: TList<TMetricsAnswer>;
  mKey: string;
begin
  mKey := AFileName.ToLower;
  if FWaiting.TryGetValue(mKey, mList) then
  begin
    mList.Add(AAnswer);
    Exit;
  end;
  mList := TList<TMetricsAnswer>.Create;
  mList.Add(AAnswer);
  FWaiting.Add(mKey, mList);
  if not Send(AFileName, mKey) then
  begin
    Answer(mKey, '');
  end;
end;

procedure TMetricsFetch.Answer(const AKey, AText: string);
var
  mList: TList<TMetricsAnswer>;
  mAnswers: TArray<TMetricsAnswer>;
  mAnswer: TMetricsAnswer;
  mMetrics: TAtlasFileMetrics;
  mAnswered: Boolean;
begin
  if not FWaiting.TryGetValue(AKey, mList) then
  begin
    Exit;
  end;
  mAnswers := mList.ToArray;
  FWaiting.Remove(AKey);
  mAnswered := MetricsOf(AText, mMetrics);
  for mAnswer in mAnswers do
  begin
    mAnswer(mMetrics, mAnswered);
  end;
end;

{ TMetricsFetchRef }

constructor TMetricsFetchRef.Create(const ARun: TAtlasMetricsProfileRun; const AUriOf: TFunc<string, string>);
begin
  inherited Create;
  FFetch := TMetricsFetch.Create(ARun, AUriOf);
end;

destructor TMetricsFetchRef.Destroy;
begin
  FFetch.Free;
  inherited Destroy;
end;

function TMetricsFetchRef.Fetch: TMetricsFetch;
begin
  Result := FFetch;
end;

{ TMetricsSection }

constructor TMetricsSection.Create(const AFetch: IMetricsFetch; AKind: TMetricsKind);
begin
  inherited Create;
  FFetch := AFetch;
  FKind := AKind;
end;

function TMetricsSection.Info: TAtlasUnitProfileSectionInfo;
begin
  if FKind = mkHead then
  begin
    Result := TAtlasUnitProfileSectionInfo.Create(TAtlasMetricsProfile.cHeadId, TAtlasMetricsProfile.cHeadOrder);
  end
  else
  begin
    Result := TAtlasUnitProfileSectionInfo.Create(TAtlasMetricsProfile.cMetricsId,
      TAtlasMetricsProfile.cMetricsOrder);
  end;
end;

procedure TMetricsSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
var
  mKind: TMetricsKind;
  mFileName: string;
begin
  mKind := FKind;
  mFileName := AFileName;
  FFetch.Fetch.Ask(AFileName,
    procedure(const AMetrics: TAtlasFileMetrics; AAnswered: Boolean)
    begin
      if mKind = mkHead then
      begin
        ADone(TAtlasMetricsProfile.Head(AMetrics, AAnswered, mFileName));
      end
      else
      begin
        ADone(TAtlasMetricsProfile.Metrics(AMetrics, AAnswered));
      end;
    end);
end;

procedure TMetricsSection.Act(const AFileName: string);
begin
  // Kein Knopf.
end;

{ TAtlasMetricsProfileSections }

class function TAtlasMetricsProfileSections.All(const ARun: TAtlasMetricsProfileRun;
  const AUriOf: TFunc<string, string>): TArray<IAtlasUnitProfileSection>;
var
  mFetch: IMetricsFetch;
begin
  mFetch := TMetricsFetchRef.Create(ARun, AUriOf);
  Result := nil;
  SetLength(Result, 2);
  Result[0] := TMetricsSection.Create(mFetch, mkHead);
  Result[1] := TMetricsSection.Create(mFetch, mkMetrics);
end;

end.
