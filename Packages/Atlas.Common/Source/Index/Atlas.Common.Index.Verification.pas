/// <summary>Vergleicht den Symbolindex mit der Deklarationsliste des Compilers (#2996) und meldet
/// Abweichungen.</summary>
/// <remarks>
/// Vergleich des Symbolindex mit der Ausgabe des Compilers (#2996). Der Index entsteht aus eigenem Parsen, dcc kennt
/// die Deklarationen einer Unit selbst und ist damit der Maßstab: Fehler im Extraktor (#2991 deprecated an der
/// falschen Stelle, #846 Felder varianter Records, platform als Bezeichner) fielen bisher nur zufällig auf.
///
/// Verglichen wird je Unit, Schlüssel ist "Umgebender Typ.Name" ohne Groß-/Kleinschreibung und ohne Typparameter-
/// marke. Abweichungen:
///   MissingInIndex     dcc kennt das Symbol, der Index nicht
///   OnlyInIndex        der Index kennt es im interface-Abschnitt, dcc nicht (mit Bedingung: {$IFDEF}-Zweig, der
///                      dcc in dieser Konfiguration nicht gilt; Typabkürzungen und Variablen gibt dcc nicht aus
///                      und werden nicht verglichen)
///   KindDiffers        andere Art (Record statt Klasse, Konstante statt Feld)
///   VisibilityDiffers  andere Sichtbarkeit eines Mitglieds
///   ParamCountDiffers  Überladungen mit anderer Parameterzahl
///   ParamTypesDiffer   gleiche Parameterzahl, andere Typen (nur bei genau einer Routine dieses Namens)
///   HintDiffers        deprecated, platform oder experimental stimmen nicht überein (der Text hinter deprecated
///                      steht nicht in der Ausgabe von dcc und wird nicht verglichen)
/// Aus der Konfiguration, mit der der Index gelesen wurde (Defines), und der von dcc kommen Unterschiede, die keine
/// Fehler sind: Der Index legt Symbole aus inaktiven Zweigen unter Unavailable ab; sie gelten hier als vorhanden.
/// Frei von Windows und ohne Compiler: Die XML-Dateien dürfen gespeichert sein.</remarks>
unit Atlas.Common.Index.Verification;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Verification.Doc;

type
  TIndexDeviationKind = (MissingInIndex, OnlyInIndex, KindDiffers, VisibilityDiffers, ParamCountDiffers,
    ParamTypesDiffer, HintDiffers);

  TIndexDeviation = record
    UnitName: string;
    /// <summary>Qualifizierter Name, z. B. TFoo.Bar.</summary>
    Symbol: string;
    Kind: TIndexDeviationKind;
    /// <summary>Zeile in der Quelle laut dcc bzw. Index (ab 1); 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Was dcc sagt ('' = nichts).</summary>
    Compiler: string;
    /// <summary>Was der Index sagt ('' = nichts).</summary>
    Index: string;
  end;

  TIndexVerificationResult = record
    UnitName: string;
    /// <summary>Zahl der verglichenen Schlüssel (Namen mit Umgebung), die der Compiler nennt.</summary>
    Compared: Integer;
    /// <summary>Davon Schlüssel ohne jede Abweichung.</summary>
    Matching: Integer;
    Deviations: TArray<TIndexDeviation>;
  end;

  /// <summary>Ergebnis eines Laufs über alle XML-Dateien eines Ordners.</summary>
  TIndexVerificationRun = record
    Results: TArray<TIndexVerificationResult>;
    /// <summary>Units aus dcc-Dateien, die der Index nicht kennt (nichts zu vergleichen).</summary>
    NotInIndex: TArray<string>;
    /// <summary>Dateien, die sich nicht als XML von dcc lesen ließen, mit der Meldung ("Foo.xml: ...").</summary>
    Unreadable: TArray<string>;
    /// <summary>Zahl der verglichenen Units (Einträge in Results).</summary>
    function UnitCount: Integer;
    /// <summary>Summe der verglichenen Schlüssel aller Units.</summary>
    function ComparedCount: Integer;
    /// <summary>Summe der Schlüssel ohne Abweichung aller Units.</summary>
    function MatchingCount: Integer;
    /// <summary>Summe der Abweichungen aller Units.</summary>
    function DeviationCount: Integer;
    /// <summary>Zahl der Abweichungen einer Art.</summary>
    function CountOf(AKind: TIndexDeviationKind): Integer;
    /// <summary>Erste Abweichung einer Art; False ohne.</summary>
    function FirstOf(AKind: TIndexDeviationKind; out ADeviation: TIndexDeviation): Boolean;
  end;

  TIndexVerification = class
  public
    /// <summary>Vergleicht AIndex mit der Ausgabe von dcc zu derselben Unit.</summary>
    class function Compare(const AIndex: TUnitIndex; const ACompiler: TCompilerUnit): TIndexVerificationResult;
      static;
    /// <summary>Kennung der Art im JSON ("missingInIndex").</summary>
    class function KindName(AKind: TIndexDeviationKind): string; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults;

type
  TCompilerList = TList<TCompilerSymbol>;
  TIndexList = TList<TIndexSymbol>;

  TUnitComparison = class
  strict private
    FUnitName: string;
    FDeviations: TList<TIndexDeviation>;
    FCompiler: TObjectDictionary<string, TCompilerList>;
    FIndex: TObjectDictionary<string, TIndexList>;
    FInactive: TStringList;
    FMatching: Integer;
    procedure Report(const ASymbol: string; AKind: TIndexDeviationKind; ALine: Integer; const ACompiler,
      AIndex: string);
    procedure AddCompiler(const ASymbol: TCompilerSymbol);
    procedure AddIndex(const ASymbol: TIndexSymbol);
    function Compatible(AGroup: TCompilerList; AIndex: TIndexList): TIndexList;
    procedure CheckVisibility(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
    procedure CheckParams(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
    procedure CheckHints(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
    procedure CompareGroup(AGroup: TCompilerList; AIndex: TIndexList);
    procedure ReportOnlyInIndex;
  public
    constructor Create(const AUnitName: string);
    destructor Destroy; override;
    procedure Load(const AIndex: TUnitIndex; const ACompiler: TCompilerUnit);
    function Run: TIndexVerificationResult;
  end;

const
  cKindNames: array[TIndexDeviationKind] of string = ('missingInIndex', 'onlyInIndex', 'kindDiffers',
    'visibilityDiffers', 'paramCountDiffers', 'paramTypesDiffer', 'hintDiffers');
  cCompilerKindText: array[TCompilerSymbolKind] of string = ('class', 'record', 'enum', 'set/reference', 'helper',
    'const', 'enum value', 'field', 'property', 'routine');
  cIndexKindText: array[TIndexSymbolKind] of string = ('class', 'object', 'record', 'interface', 'helper', 'enum',
    'type alias', 'enum value', 'const', 'var', 'field', 'property', 'method', 'constructor', 'routine');
  cVisibilityText: array[TIndexVisibility] of string = ('public', 'published', 'protected', 'strict protected',
    'private', 'strict private');
  cHints: array[0..2] of string = ('deprecated', 'platform', 'experimental');

function LastSegment(const AName: string): string;
var
  mParts: TArray<string>;
begin
  // Delphi liefert für '' ein leeres Array (FPC '' als ein Element).
  mParts := AName.Split(['.']);
  if Length(mParts) = 0 then
  begin
    Result := '';
    Exit;
  end;
  Result := mParts[High(mParts)];
end;

function KeyOf(const AContainer, AName: string): string;
begin
  Result := LowerCase(TCompilerDoc.PlainName(LastSegment(AContainer))) + '.' +
    LowerCase(TCompilerDoc.PlainName(AName));
end;

function Qualified(const AContainer, AName: string): string;
begin
  Result := TCompilerDoc.PlainName(AName);
  if AContainer <> '' then
  begin
    Result := TCompilerDoc.PlainName(AContainer) + '.' + Result;
  end;
end;

function KindsMatch(ACompiler: TCompilerSymbolKind; AIndex: TIndexSymbolKind): Boolean;
begin
  case ACompiler of
    TCompilerSymbolKind.ClassType:
      Result := AIndex in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.InterfaceType];
    TCompilerSymbolKind.RecordType:
      Result := AIndex = TIndexSymbolKind.RecordType;
    TCompilerSymbolKind.EnumType:
      Result := AIndex = TIndexSymbolKind.EnumType;
    TCompilerSymbolKind.SetOrReference:
      Result := AIndex in [TIndexSymbolKind.TypeAlias, TIndexSymbolKind.EnumType];
    TCompilerSymbolKind.HelperType:
      Result := AIndex = TIndexSymbolKind.HelperType;
    TCompilerSymbolKind.Constant:
      Result := AIndex = TIndexSymbolKind.Constant;
    TCompilerSymbolKind.EnumMember:
      Result := AIndex = TIndexSymbolKind.EnumMember;
    TCompilerSymbolKind.Field:
      Result := AIndex in [TIndexSymbolKind.Field, TIndexSymbolKind.Variable];
    TCompilerSymbolKind.Property_:
      Result := AIndex = TIndexSymbolKind.Property_;
  else
    Result := AIndex in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  end;
end;

/// <summary>Arten, die dcc nicht ausgibt oder die der Vergleich nicht deckt (Variablen, Typabkürzungen).</summary>
function IsCompared(AKind: TIndexSymbolKind): Boolean;
begin
  Result := not (AKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.TypeAlias]);
end;

function NormalizedType(const AType: string): string;
begin
  Result := LowerCase(StringReplace(Trim(AType), ' ', '', [rfReplaceAll]));
  if (Pos('<', Result) = 0) and (LastDelimiter('.', Result) > 0) then
  begin
    Result := LastSegment(Result);
  end;
  if Result = 'unicodestring' then
  begin
    Result := 'string';
  end;
end;

function JoinInts(const AValues: TArray<Integer>): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mParts, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    mParts[mIndex] := IntToStr(AValues[mIndex]);
  end;
  Result := string.Join(', ', mParts);
end;

function SortedCounts(const AValues: TArray<Integer>): TArray<Integer>;
begin
  Result := Copy(AValues, 0, Length(AValues));
  TArray.Sort<Integer>(Result);
end;

function SameCounts(const ALeft, ARight: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ALeft) do
  begin
    if ALeft[mIndex] <> ARight[mIndex] then
    begin
      Exit(False);
    end;
  end;
end;

function IndexHints(const ASymbols: TIndexList): TArray<string>;
var
  mHint: string;
  mSymbol: TIndexSymbol;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    for mHint in cHints do
    begin
      for mSymbol in ASymbols do
      begin
        if mSymbol.HasDirective(mHint) then
        begin
          mList.Add(mHint);
          Break;
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function CompilerHints(const ASymbols: TCompilerList): TArray<string>;
var
  mHint, mNote: string;
  mSymbol: TCompilerSymbol;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    for mHint in cHints do
    begin
      for mSymbol in ASymbols do
      begin
        for mNote in mSymbol.Notes do
        begin
          if (mNote = mHint) and not mList.Contains(mHint) then
          begin
            mList.Add(mHint);
          end;
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function HintText(const AHints: TArray<string>): string;
begin
  if Length(AHints) = 0 then
  begin
    Result := '-';
  end
  else
  begin
    Result := string.Join(' ', AHints);
  end;
end;

constructor TUnitComparison.Create(const AUnitName: string);
begin
  inherited Create;
  FUnitName := AUnitName;
  FDeviations := TList<TIndexDeviation>.Create;
  FCompiler := TObjectDictionary<string, TCompilerList>.Create([doOwnsValues]);
  FIndex := TObjectDictionary<string, TIndexList>.Create([doOwnsValues]);
  FInactive := TStringList.Create;
  FInactive.CaseSensitive := True;
end;

destructor TUnitComparison.Destroy;
begin
  FInactive.Free;
  FIndex.Free;
  FCompiler.Free;
  FDeviations.Free;
  inherited Destroy;
end;

procedure TUnitComparison.Report(const ASymbol: string; AKind: TIndexDeviationKind; ALine: Integer; const ACompiler,
  AIndex: string);
var
  mDeviation: TIndexDeviation;
begin
  mDeviation.UnitName := FUnitName;
  mDeviation.Symbol := ASymbol;
  mDeviation.Kind := AKind;
  mDeviation.Line := ALine;
  mDeviation.Compiler := ACompiler;
  mDeviation.Index := AIndex;
  FDeviations.Add(mDeviation);
end;

procedure TUnitComparison.AddCompiler(const ASymbol: TCompilerSymbol);
var
  mKey: string;
  mList: TCompilerList;
begin
  mKey := KeyOf(ASymbol.Container, ASymbol.Name);
  if not FCompiler.TryGetValue(mKey, mList) then
  begin
    mList := TCompilerList.Create;
    FCompiler.Add(mKey, mList);
  end;
  mList.Add(ASymbol);
end;

procedure TUnitComparison.AddIndex(const ASymbol: TIndexSymbol);
var
  mKey: string;
  mList: TIndexList;
begin
  mKey := KeyOf(ASymbol.Container, ASymbol.Name);
  if not FIndex.TryGetValue(mKey, mList) then
  begin
    mList := TIndexList.Create;
    FIndex.Add(mKey, mList);
  end;
  mList.Add(ASymbol);
end;

procedure TUnitComparison.Load(const AIndex: TUnitIndex; const ACompiler: TCompilerUnit);
var
  mCompiler: TCompilerSymbol;
  mSymbol: TIndexSymbol;
begin
  for mCompiler in ACompiler.Symbols do
  begin
    AddCompiler(mCompiler);
  end;
  for mSymbol in AIndex.Symbols do
  begin
    if mSymbol.InInterface then
    begin
      AddIndex(mSymbol);
    end;
  end;
  // Symbole aus Zweigen, die der Index als inaktiv liest: dcc kann sie unter anderen Defines sehen
  for mSymbol in AIndex.Unavailable do
  begin
    AddIndex(mSymbol);
    FInactive.Add(KeyOf(mSymbol.Container, mSymbol.Name));
  end;
end;

function TUnitComparison.Compatible(AGroup: TCompilerList; AIndex: TIndexList): TIndexList;
var
  mSymbol: TIndexSymbol;
  mCompiler: TCompilerSymbol;
begin
  Result := TIndexList.Create;
  for mSymbol in AIndex do
  begin
    for mCompiler in AGroup do
    begin
      if KindsMatch(mCompiler.Kind, mSymbol.Kind) then
      begin
        Result.Add(mSymbol);
        Break;
      end;
    end;
  end;
end;

procedure TUnitComparison.CheckVisibility(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
var
  mCompiler: TCompilerSymbol;
  mSymbol: TIndexSymbol;
  mFound: Boolean;
begin
  for mCompiler in AGroup do
  begin
    if (mCompiler.Container = '') or not mCompiler.HasVisibility then
    begin
      Continue;
    end;
    mFound := False;
    for mSymbol in AIndex do
    begin
      mFound := mFound or (mSymbol.Visibility = mCompiler.Visibility);
    end;
    if not mFound then
    begin
      Report(AName, TIndexDeviationKind.VisibilityDiffers, mCompiler.Line, cVisibilityText[mCompiler.Visibility],
        cVisibilityText[AIndex[0].Visibility]);
    end;
  end;
end;

procedure TUnitComparison.CheckParams(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
var
  mFromCompiler, mFromIndex: TArray<Integer>;
  mSymbol: TIndexSymbol;
  mCompiler: TCompilerSymbol;
  mIndex: Integer;
begin
  if AGroup[0].Kind <> TCompilerSymbolKind.Routine then
  begin
    Exit;
  end;
  SetLength(mFromCompiler, AGroup.Count);
  for mIndex := 0 to AGroup.Count - 1 do
  begin
    mFromCompiler[mIndex] := Length(AGroup[mIndex].ParamTypes);
  end;
  SetLength(mFromIndex, AIndex.Count);
  for mIndex := 0 to AIndex.Count - 1 do
  begin
    mFromIndex[mIndex] := AIndex[mIndex].MaxArgs;
  end;
  mFromCompiler := SortedCounts(mFromCompiler);
  mFromIndex := SortedCounts(mFromIndex);
  if not SameCounts(mFromCompiler, mFromIndex) then
  begin
    Report(AName, TIndexDeviationKind.ParamCountDiffers, AGroup[0].Line, JoinInts(mFromCompiler),
      JoinInts(mFromIndex));
    Exit;
  end;
  if (AGroup.Count <> 1) or (AIndex.Count <> 1) then
  begin
    Exit;
  end;
  mCompiler := AGroup[0];
  mSymbol := AIndex[0];
  for mIndex := 0 to High(mCompiler.ParamTypes) do
  begin
    if (mIndex <= High(mSymbol.ParamTypes)) and (mSymbol.ParamTypes[mIndex] <> '') and
      (NormalizedType(mSymbol.ParamTypes[mIndex]) <> NormalizedType(mCompiler.ParamTypes[mIndex])) then
    begin
      Report(AName, TIndexDeviationKind.ParamTypesDiffer, mCompiler.Line,
        string.Join(', ', mCompiler.ParamTypes), string.Join(', ', mSymbol.ParamTypes));
      Exit;
    end;
  end;
end;

procedure TUnitComparison.CheckHints(const AName: string; AGroup: TCompilerList; AIndex: TIndexList);
var
  mFromCompiler, mFromIndex: TArray<string>;
begin
  mFromCompiler := CompilerHints(AGroup);
  mFromIndex := IndexHints(AIndex);
  if string.Join(' ', mFromCompiler) <> string.Join(' ', mFromIndex) then
  begin
    Report(AName, TIndexDeviationKind.HintDiffers, AGroup[0].Line, HintText(mFromCompiler), HintText(mFromIndex));
  end;
end;

procedure TUnitComparison.CompareGroup(AGroup: TCompilerList; AIndex: TIndexList);
var
  mFiltered: TIndexList;
  mName: string;
  mBefore: Integer;
begin
  mName := Qualified(AGroup[0].Container, AGroup[0].Name);
  mBefore := FDeviations.Count;
  mFiltered := Compatible(AGroup, AIndex);
  try
    if mFiltered.Count = 0 then
    begin
      Report(mName, TIndexDeviationKind.KindDiffers, AGroup[0].Line, cCompilerKindText[AGroup[0].Kind],
        cIndexKindText[AIndex[0].Kind]);
    end
    else
    begin
      CheckVisibility(mName, AGroup, mFiltered);
      CheckParams(mName, AGroup, mFiltered);
      CheckHints(mName, AGroup, mFiltered);
    end;
  finally
    mFiltered.Free;
  end;
  if FDeviations.Count = mBefore then
  begin
    Inc(FMatching);
  end;
end;

procedure TUnitComparison.ReportOnlyInIndex;
var
  mPair: TPair<string, TIndexList>;
  mSymbol: TIndexSymbol;
  mDetail: string;
begin
  for mPair in FIndex do
  begin
    if FCompiler.ContainsKey(mPair.Key) or (FInactive.IndexOf(mPair.Key) >= 0) then
    begin
      Continue;
    end;
    mSymbol := mPair.Value[0];
    if not IsCompared(mSymbol.Kind) then
    begin
      Continue;
    end;
    mDetail := cIndexKindText[mSymbol.Kind];
    if mSymbol.Condition <> '' then
    begin
      mDetail := mDetail + ' ({$IF ' + mSymbol.Condition + '})';
    end;
    Report(Qualified(mSymbol.Container, mSymbol.Name), TIndexDeviationKind.OnlyInIndex,
      mSymbol.SelectionRange.StartPos.Line + 1, '', mDetail);
  end;
end;

function TUnitComparison.Run: TIndexVerificationResult;
var
  mPair: TPair<string, TCompilerList>;
  mIndex: TIndexList;
  mCompiler: TCompilerSymbol;
begin
  for mPair in FCompiler do
  begin
    if FIndex.TryGetValue(mPair.Key, mIndex) then
    begin
      CompareGroup(mPair.Value, mIndex);
    end
    else
    begin
      mCompiler := mPair.Value[0];
      Report(Qualified(mCompiler.Container, mCompiler.Name), TIndexDeviationKind.MissingInIndex, mCompiler.Line,
        cCompilerKindText[mCompiler.Kind], '');
    end;
  end;
  ReportOnlyInIndex;
  Result.UnitName := FUnitName;
  Result.Compared := FCompiler.Count;
  Result.Matching := FMatching;
  Result.Deviations := FDeviations.ToArray;
  TArray.Sort<TIndexDeviation>(Result.Deviations, TComparer<TIndexDeviation>.Construct(
    function(const ALeft, ARight: TIndexDeviation): Integer
    begin
      Result := CompareText(ALeft.Symbol, ARight.Symbol);
      if Result = 0 then
      begin
        Result := Ord(ALeft.Kind) - Ord(ARight.Kind);
      end;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Compiler + '|' + ALeft.Index, ARight.Compiler + '|' + ARight.Index);
      end;
    end));
end;

function TIndexVerificationRun.UnitCount: Integer;
begin
  Result := Length(Results);
end;

function TIndexVerificationRun.ComparedCount: Integer;
var
  mResult: TIndexVerificationResult;
begin
  Result := 0;
  for mResult in Results do
  begin
    Inc(Result, mResult.Compared);
  end;
end;

function TIndexVerificationRun.MatchingCount: Integer;
var
  mResult: TIndexVerificationResult;
begin
  Result := 0;
  for mResult in Results do
  begin
    Inc(Result, mResult.Matching);
  end;
end;

function TIndexVerificationRun.DeviationCount: Integer;
var
  mResult: TIndexVerificationResult;
begin
  Result := 0;
  for mResult in Results do
  begin
    Inc(Result, Length(mResult.Deviations));
  end;
end;

function TIndexVerificationRun.CountOf(AKind: TIndexDeviationKind): Integer;
var
  mResult: TIndexVerificationResult;
  mDeviation: TIndexDeviation;
begin
  Result := 0;
  for mResult in Results do
  begin
    for mDeviation in mResult.Deviations do
    begin
      if mDeviation.Kind = AKind then
      begin
        Inc(Result);
      end;
    end;
  end;
end;

function TIndexVerificationRun.FirstOf(AKind: TIndexDeviationKind; out ADeviation: TIndexDeviation): Boolean;
var
  mResult: TIndexVerificationResult;
  mDeviation: TIndexDeviation;
begin
  ADeviation := Default(TIndexDeviation);
  for mResult in Results do
  begin
    for mDeviation in mResult.Deviations do
    begin
      if mDeviation.Kind = AKind then
      begin
        ADeviation := mDeviation;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

class function TIndexVerification.KindName(AKind: TIndexDeviationKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TIndexVerification.Compare(const AIndex: TUnitIndex;
  const ACompiler: TCompilerUnit): TIndexVerificationResult;
var
  mComparison: TUnitComparison;
begin
  mComparison := TUnitComparison.Create(AIndex.UnitName);
  try
    mComparison.Load(AIndex, ACompiler);
    Result := mComparison.Run;
  finally
    mComparison.Free;
  end;
end;

end.
