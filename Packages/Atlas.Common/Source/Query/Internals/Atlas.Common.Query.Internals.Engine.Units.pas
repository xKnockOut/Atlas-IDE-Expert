/// <summary>Daten der Code-Abfragen je Unit und je Element (Mitglieder, Metriken, Länge, Token, Formular), erst bei
/// Bedarf geladen.</summary>
/// <remarks>
/// Daten der Code-Abfragen (Query.Engine) je Unit im Umfang und je Element der abgefragten Menge: Mitglieder je
/// Typ, Metriken je Routine, Länge, Token und Formular, jeweils erst geladen, wenn eine Bedingung sie
/// braucht.</remarks>
unit Atlas.Common.Query.Internals.Engine.Units;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Internals.Engine.Usages;

type
  TIndexSymbolKinds = set of TIndexSymbolKind;

  /// <summary>Mitglieder je Typ einer Unit.</summary>
  TTypeCounts = record
    Methods: Integer;
    Fields: Integer;
    Properties: Integer;
    Overrides: Integer;
  end;

  /// <summary>Eine Unit im Umfang mit ihren bei Bedarf ermittelten Daten.</summary>
  TQueryUnit = class
  public
    Data: TUnitIndex;
    Path: string;
    HasCounts: Boolean;
    Counts: TDictionary<string, TTypeCounts>;
    /// <summary>Qualifizierter Typname (groß) → Stelle in Data.Symbols.</summary>
    Types: TDictionary<string, Integer>;
    ClassCount: Integer;
    /// <summary>Methoden der Typen und Routinen der Unit, jede einmal.</summary>
    RoutineCount: Integer;
    /// <summary>Je Symbol: eine Deklaration und kein Rumpf im implementation-Teil (TFoo.Bar).</summary>
    Declared: TArray<Boolean>;
    HasMetrics: Boolean;
    Metrics: TArray<TRoutineMetrics>;
    /// <summary>Stelle in Data.Symbols → Stelle in Metrics.</summary>
    MetricOf: TDictionary<Integer, Integer>;
    HasLength: Boolean;
    UnitLength: Integer;
    HasTokens: Boolean;
    Tokens: TArray<TPascalToken>;
    Ancestry: TAncestry;
    HasForm: Boolean;
    FormClass: string;
    FormComponents: Integer;
    /// <summary>Unit im Umfang mit ihren Indexdaten AData (bleibt beim Index) und dem Pfad der Quelldatei; alle
    /// weiteren Daten werden erst mit den Load-Methoden geladen.</summary>
    constructor Create(const AData: TUnitIndex; const APath: string);
    destructor Destroy; override;
    /// <summary>Länge der Unit (UnitLength); -1 ohne Text.</summary>
    procedure LoadLength(const ASource: TQuerySource);
    /// <summary>Types, Declared, Counts, ClassCount und RoutineCount.</summary>
    procedure LoadCounts;
    /// <summary>Metriken je Routine aus ACollector; Überladungen ordnet die Parameterzahl zu.</summary>
    procedure LoadMetrics(const ASource: TQuerySource; ACollector: TMetricsCollector);
    /// <summary>Token ohne Kommentare und Direktiven.</summary>
    procedure LoadTokens(const ASource: TQuerySource);
    /// <summary>Verwendungsstellen des Namens AName (Kurzname). Zerlegt die Unit nur, wenn ihr Text den Namen enthält,
    /// und hält die Token nicht fest: Eine Abfrage läuft über alle Units des Umfangs.</summary>
    function UsagesOf(const ASource: TQuerySource; const AName: string): TArray<TQueryUsage>;
    /// <summary>Formularklasse und Zahl der Komponenten aus der Formulardatei.</summary>
    procedure LoadForm(const ASource: TQuerySource);
  end;

  /// <summary>Ein Element der abgefragten Menge.</summary>
  TQueryElement = class
  public
    Owner: TQueryUnit;
    /// <summary>-1 = die Unit selbst bzw. eine Verwendungsstelle.</summary>
    SymbolIndex: Integer;
    /// <summary>Verwendungsstelle der Menge usages (#3924) statt eines Symbols.</summary>
    IsUsage: Boolean;
    Usage: TQueryUsage;
    HasCallers: Boolean;
    Callers: TArray<TQueryCall>;
    HasCallees: Boolean;
    Callees: TArray<TQueryCall>;
    Inferred: Boolean;
    InferredDetail: string;
    Values: TArray<TQueryValue>;
    /// <summary>Symbol des Elements aus dem Index; ein leeres Symbol für die Unit selbst und für Verwendungsstellen
    /// (SymbolIndex -1).</summary>
    function Symbol: TIndexSymbol;
    /// <summary>True, wenn das Element die Unit selbst ist (kein Symbol und keine Verwendungsstelle).</summary>
    function IsUnit: Boolean;
    /// <summary>Angezeigter Name: Text der Verwendungsstelle, Unit-Name bzw. Name des Symbols.</summary>
    function Name: string;
    /// <summary>Ort des Elements: Unit und Datei der Unit, bei einem Symbol dessen Datei (Include-Dateien) und
    /// Position; für die Unit und Verwendungsstellen ohne Symbol.</summary>
    function Location: TSymbolLocation;
  end;

const
  cTypeKinds: TIndexSymbolKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
    TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType];
  cMethodKinds: TIndexSymbolKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];
  cRoutineKinds: TIndexSymbolKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_,
    TIndexSymbolKind.Routine];

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Metrics.Calculator,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Dfm.FormFiles,
  Atlas.Common.Dfm.BinaryForm;

{ TQueryUnit }

constructor TQueryUnit.Create(const AData: TUnitIndex; const APath: string);
begin
  inherited Create;
  Data := AData;
  Path := APath;
  Counts := TDictionary<string, TTypeCounts>.Create;
  Types := TDictionary<string, Integer>.Create;
  MetricOf := TDictionary<Integer, Integer>.Create;
end;

destructor TQueryUnit.Destroy;
begin
  Ancestry.Free;
  MetricOf.Free;
  Types.Free;
  Counts.Free;
  inherited;
end;

{ TQueryElement }

function TQueryElement.Symbol: TIndexSymbol;
begin
  if SymbolIndex < 0 then
  begin
    Result := Default(TIndexSymbol);
  end
  else
  begin
    Result := Owner.Data.Symbols[SymbolIndex];
  end;
end;

function TQueryElement.IsUnit: Boolean;
begin
  Result := (SymbolIndex < 0) and not IsUsage;
end;

function TQueryElement.Name: string;
begin
  if IsUsage then
  begin
    Result := Usage.Text;
  end
  else if SymbolIndex < 0 then
  begin
    Result := Owner.Data.UnitName;
  end
  else
  begin
    Result := Owner.Data.Symbols[SymbolIndex].Name;
  end;
end;

function TQueryElement.Location: TSymbolLocation;
begin
  Result.UnitName := Owner.Data.UnitName;
  Result.FileName := Owner.Data.FileName;
  Result.Symbol := Symbol;
  if SymbolIndex >= 0 then
  begin
    Result.FileName := Owner.Data.SymbolFile(Result.Symbol);
  end;
end;

procedure TQueryUnit.LoadLength(const ASource: TQuerySource);
var
  mText: string;
  mItem: TStructureMetrics;
begin
  if HasLength then
  begin
    Exit;
  end;
  HasLength := True;
  UnitLength := -1;
  if not (Assigned(ASource.ReadText) and ASource.ReadText(Data.FileName, mText)) then
  begin
    Exit;
  end;
  for mItem in TMetricsCalculator.StructureForText(mText) do
  begin
    if mItem.Kind = TStructureKind.UnitLength then
    begin
      UnitLength := mItem.Value;
    end;
  end;
end;

/// <summary>Trägt die Typen der Unit in Types ein und zählt die Klassen.</summary>
procedure CollectTypes(AUnit: TQueryUnit);
var
  mIndex: Integer;
  mSymbol: TIndexSymbol;
  mClasses: TDictionary<string, Boolean>;
begin
  mClasses := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(AUnit.Data.Symbols) do
    begin
      mSymbol := AUnit.Data.Symbols[mIndex];
      if not (mSymbol.Kind in cTypeKinds) then
      begin
        Continue;
      end;
      // Vorwärtsdeklaration und Deklaration: die spätere zählt.
      AUnit.Types.AddOrSetValue(UpperCase(mSymbol.QualifiedName), mIndex);
      if mSymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType] then
      begin
        mClasses.AddOrSetValue(UpperCase(mSymbol.QualifiedName), True);
      end;
    end;
    AUnit.ClassCount := mClasses.Count;
  finally
    mClasses.Free;
  end;
end;

/// <summary>Steht das Symbol AIndex (kein Typ) als Mitglied im Rumpf seines Typs oder ohne Typ in der Unit?
/// </summary>
function IsDeclaredMember(AUnit: TQueryUnit; AIndex: Integer): Boolean;
var
  mSymbol: TIndexSymbol;
  mType: Integer;
begin
  mSymbol := AUnit.Data.Symbols[AIndex];
  // Der Index führt auch die Rümpfe im implementation-Teil (procedure TFoo.Bar) als Methode von TFoo; Mitglied
  // ist nur, was im Rumpf des Typs steht.
  Result := (mSymbol.Container = '') or (mSymbol.FileName <> '') or
    (AUnit.Types.TryGetValue(UpperCase(mSymbol.Container), mType) and
    AUnit.Data.Symbols[mType].Range.Encloses(mSymbol.Range.StartPos));
end;

/// <summary>Zählt das deklarierte Mitglied ASymbol bei seinem Typ.</summary>
procedure CountMember(AUnit: TQueryUnit; const ASymbol: TIndexSymbol);
var
  mKey: string;
  mCounts: TTypeCounts;
begin
  mKey := UpperCase(ASymbol.Container);
  if not AUnit.Counts.TryGetValue(mKey, mCounts) then
  begin
    mCounts := Default(TTypeCounts);
  end;
  if ASymbol.Kind in cMethodKinds then
  begin
    Inc(mCounts.Methods);
    Inc(AUnit.RoutineCount);
    if ASymbol.HasDirective('override') then
    begin
      Inc(mCounts.Overrides);
    end;
  end
  else if ASymbol.Kind = TIndexSymbolKind.Field then
  begin
    Inc(mCounts.Fields);
  end
  else
  begin
    Inc(mCounts.Properties);
  end;
  AUnit.Counts.AddOrSetValue(mKey, mCounts);
end;

procedure TQueryUnit.LoadCounts;
var
  mIndex: Integer;
  mSymbol: TIndexSymbol;
begin
  if HasCounts then
  begin
    Exit;
  end;
  HasCounts := True;
  CollectTypes(Self);
  SetLength(Declared, Length(Data.Symbols));
  for mIndex := 0 to High(Data.Symbols) do
  begin
    mSymbol := Data.Symbols[mIndex];
    if mSymbol.Kind in cTypeKinds then
    begin
      Continue;
    end;
    Declared[mIndex] := IsDeclaredMember(Self, mIndex);
    if Declared[mIndex] and (mSymbol.Container <> '') and
      (mSymbol.Kind in cMethodKinds + [TIndexSymbolKind.Field, TIndexSymbolKind.Property_]) then
    begin
      CountMember(Self, mSymbol);
    end;
  end;
end;

/// <summary>Stellen in AMetrics je Name (groß, ohne Typargumente).</summary>
function MetricsByName(const AMetrics: TArray<TRoutineMetrics>): TObjectDictionary<string, TList<Integer>>;
var
  mIndex: Integer;
  mKey: string;
  mList: TList<Integer>;
begin
  Result := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  for mIndex := 0 to High(AMetrics) do
  begin
    mKey := UpperCase(TRoutineSignatures.WithoutTypeParams(AMetrics[mIndex].Name));
    if not Result.TryGetValue(mKey, mList) then
    begin
      mList := TList<Integer>.Create;
      Result.Add(mKey, mList);
    end;
    mList.Add(mIndex);
  end;
end;

/// <summary>Erste freie Stelle aus ACandidates, zuerst mit AParameters Parametern; -1 = keine.</summary>
function ChooseMetric(AUnit: TQueryUnit; ACandidates: TList<Integer>; AUsed: TDictionary<Integer, Boolean>;
  AParameters: Integer): Integer;
var
  mCandidate: Integer;
begin
  Result := -1;
  for mCandidate in ACandidates do
  begin
    if AUsed.ContainsKey(mCandidate) then
    begin
      Continue;
    end;
    if AUnit.Metrics[mCandidate].Values[TMetricKind.ParameterCount] = AParameters then
    begin
      Exit(mCandidate);
    end;
    if Result < 0 then
    begin
      Result := mCandidate;
    end;
  end;
end;

procedure TQueryUnit.LoadMetrics(const ASource: TQuerySource; ACollector: TMetricsCollector);
var
  mText: string;
  mByName: TObjectDictionary<string, TList<Integer>>;
  mList: TList<Integer>;
  mIndex, mChosen: Integer;
  mUsed: TDictionary<Integer, Boolean>;
  mSymbol: TIndexSymbol;
begin
  if HasMetrics then
  begin
    Exit;
  end;
  HasMetrics := True;
  if not (Assigned(ASource.ReadText) and ASource.ReadText(Data.FileName, mText)) then
  begin
    Exit;
  end;
  Metrics := ACollector.FileRoutines(Data.FileName, mText);
  mByName := MetricsByName(Metrics);
  mUsed := TDictionary<Integer, Boolean>.Create;
  try
    // Alle Routinen der Unit auf einmal zuordnen, damit Überladungen unabhängig von der Reihenfolge der Abfrage
    // dieselbe Implementierung bekommen: zuerst die mit gleicher Parameterzahl, sonst die erste freie.
    for mIndex := 0 to High(Data.Symbols) do
    begin
      mSymbol := Data.Symbols[mIndex];
      if not (mSymbol.Kind in cRoutineKinds) or (mSymbol.FileName <> '') or
        not mByName.TryGetValue(UpperCase(TRoutineSignatures.WithoutTypeParams(mSymbol.QualifiedName)), mList) then
      begin
        Continue;
      end;
      mChosen := ChooseMetric(Self, mList, mUsed, mSymbol.MaxArgs);
      if mChosen >= 0 then
      begin
        mUsed.Add(mChosen, True);
        MetricOf.AddOrSetValue(mIndex, mChosen);
      end;
    end;
  finally
    mUsed.Free;
    mByName.Free;
  end;
end;

/// <summary>Token von AText ohne Kommentare und Direktiven.</summary>
function CodeTokens(const AText: string): TArray<TPascalToken>;
var
  mToken: TPascalToken;
  mCount: Integer;
begin
  Result := TPascalLexer.Tokenize(AText);
  mCount := 0;
  for mToken in Result do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      Result[mCount] := mToken;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TQueryUnit.LoadTokens(const ASource: TQuerySource);
var
  mText: string;
begin
  if HasTokens then
  begin
    Exit;
  end;
  HasTokens := True;
  if Assigned(ASource.ReadText) and ASource.ReadText(Data.FileName, mText) then
  begin
    Tokens := CodeTokens(mText);
  end;
end;

function TQueryUnit.UsagesOf(const ASource: TQuerySource; const AName: string): TArray<TQueryUsage>;
var
  mText: string;
begin
  Result := nil;
  if Assigned(ASource.ReadText) and ASource.ReadText(Data.FileName, mText) and ContainsText(mText, AName) then
  begin
    Result := TQueryUsages.Find(AName, CodeTokens(mText), Data.Symbols);
  end;
end;

function CountComponents(AObject: TDfmObject): Integer;
var
  mChild: TDfmObject;
begin
  Result := 0;
  for mChild in AObject.Children do
  begin
    // Collection-Einträge (item) haben keinen Namen und sind keine Komponenten.
    if mChild.Name <> '' then
    begin
      Inc(Result);
    end;
    Inc(Result, CountComponents(mChild));
  end;
end;

procedure TQueryUnit.LoadForm(const ASource: TQuerySource);
var
  mText, mFormText, mDecoded, mFile: string;
  mDocument: TDfmDocument;
begin
  if HasForm then
  begin
    Exit;
  end;
  HasForm := True;
  if not Assigned(ASource.ReadText) or not ASource.ReadText(Data.FileName, mText) then
  begin
    Exit;
  end;
  for mFile in TFormFiles.FormFiles(Data.FileName, mText) do
  begin
    if not ASource.ReadText(mFile, mFormText) then
    begin
      Continue;
    end;
    // Binäre Formulardateien erst in Text umwandeln.
    if TDfmBinary.FromDecodedText(mFormText, mDecoded) then
    begin
      mFormText := mDecoded;
    end;
    mDocument := TDfmParser.Parse(mFormText);
    try
      if mDocument.Root = nil then
      begin
        Continue;
      end;
      FormClass := mDocument.Root.TypeName;
      FormComponents := CountComponents(mDocument.Root);
      Exit;
    finally
      mDocument.Free;
    end;
  end;
end;

end.
