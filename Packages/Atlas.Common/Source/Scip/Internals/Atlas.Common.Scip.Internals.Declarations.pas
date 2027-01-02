/// <summary>Deklarationen in der Datei eines SCIP-Dokuments: die des Index und die inaktiver Zweige.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959, #4336): Der Index führt nur, was mit den Symbolen des Projekts übersetzt wird; das
/// Dokument liest alle Zweige der bedingten Übersetzung. Was nur im Baum als Deklaration auf Unit- oder Typebene steht
/// (Typ, Mitglied, Routine in einem inaktiven {$IFDEF}), bekommt hier denselben Namen wie im Index, damit es auf jedem
/// Rechner ein globales Symbol ist. Steht dieselbe Deklaration auch im aktiven Zweig, ist sie dort definiert und hier
/// nur eine weitere Stelle. Andere Units finden ein Ziel in einem inaktiven Zweig weiterhin nicht, weil die
/// Namensauflösung über Units hinweg nur den Index kennt.</remarks>
unit Atlas.Common.Scip.Internals.Declarations;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Names,
  Atlas.Common.Scip.Internals.Targets;

type
  /// <summary>Deklarationen einer Datei nach der Stelle ihres Namens.</summary>
  TScipDeclarations = class
  private
    FTable: TScipUnitTargets;
    /// <summary>Symbole von FTable, dahinter die nur im Baum gefundenen; leer, wenn es keine solchen gibt.</summary>
    FAll: TUnitIndex;
    /// <summary>Namen zu FAll; nil ohne inaktive Deklarationen.</summary>
    FNames: TScipNames;
    /// <summary>Stellen der inaktiven Deklarationen (TScipPaths.PositionKey) → globales Ziel.</summary>
    FInactive: TDictionary<Int64, TScipTarget>;
    FInfos: TArray<TScipSymbolInformation>;
    /// <summary>Hängt an FAll die Symbole aus AExtracted, die FTable nicht hat.</summary>
    procedure ReadMissing(const AExtracted: TUnitIndex);
    /// <summary>Trägt die inaktiven Deklarationen aus FAll mit Namen und Symbolinformation ein.</summary>
    procedure ReadInactive;
  public
    /// <summary>Deklarationen der Datei von ATable (gehört dem Aufrufer); AExtracted: Symbole aus dem Baum mit allen
    /// Zweigen.</summary>
    constructor Create(ATable: TScipUnitTargets; const AExtracted: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Deklaration bzw. Rumpf, dessen Name in der Datei an APosition beginnt; AContainer wie bei
    /// TScipUnitTargets.IndexOf.</summary>
    function Find(const APosition: TTextPosition; const AContainer: string; out ATarget: TScipTarget): Boolean;
    /// <summary>Symbolinformationen der inaktiven Deklarationen.</summary>
    property Infos: TArray<TScipSymbolInformation> read FInfos;
    /// <summary>Tabelle der Unit.</summary>
    property Table: TScipUnitTargets read FTable;
  end;

implementation

uses
  Atlas.Common.Scip.Internals.Information;

constructor TScipDeclarations.Create(ATable: TScipUnitTargets; const AExtracted: TUnitIndex);
begin
  inherited Create;
  FTable := ATable;
  FInactive := TDictionary<Int64, TScipTarget>.Create;
  ReadMissing(AExtracted);
  if Length(FAll.Symbols) > 0 then
  begin
    FNames := TScipNames.Create(FAll, ATable.PackageName);
    ReadInactive;
  end;
end;

destructor TScipDeclarations.Destroy;
begin
  FNames.Free;
  FInactive.Free;
  inherited;
end;

procedure TScipDeclarations.ReadMissing(const AExtracted: TUnitIndex);
var
  mMissing: TList<TIndexSymbol>;
  mIndex: Integer;
begin
  FAll := Default(TUnitIndex);
  mMissing := TList<TIndexSymbol>.Create;
  try
    for mIndex := 0 to High(AExtracted.Symbols) do
    begin
      if FTable.IndexOf(FTable.UnitIndex.FileName, AExtracted.Symbols[mIndex].SelectionRange.StartPos, '') < 0 then
      begin
        mMissing.Add(AExtracted.Symbols[mIndex]);
      end;
    end;
    if mMissing.Count > 0 then
    begin
      FAll.UnitName := FTable.UnitIndex.UnitName;
      FAll.FileName := FTable.UnitIndex.FileName;
      FAll.Symbols := FTable.UnitIndex.Symbols + mMissing.ToArray;
    end;
  finally
    mMissing.Free;
  end;
end;

procedure TScipDeclarations.ReadInactive;
var
  mActive: TDictionary<string, string>;
  mOwn: TArray<string>;
  mDefined: TDictionary<string, Boolean>;
  mTarget: TScipTarget;
  mIndex: Integer;
begin
  mOwn := FTable.Names;
  mActive := TDictionary<string, string>.Create;
  mDefined := TDictionary<string, Boolean>.Create;
  try
    // Ein zweiter Zweig kann aus einer Routine eine überladene machen; die aktive behält den Namen aus dem Index.
    for mIndex := 0 to High(mOwn) do
    begin
      mActive.AddOrSetValue(FNames.Names[mIndex], mOwn[mIndex]);
      mDefined.AddOrSetValue(mOwn[mIndex], True);
    end;
    for mIndex := Length(mOwn) to High(FAll.Symbols) do
    begin
      if not mActive.TryGetValue(FNames.Names[mIndex], mTarget.Symbol) then
      begin
        mTarget.Symbol := FNames.Names[mIndex];
      end;
      mTarget.Name := FAll.Symbols[mIndex].Name;
      mTarget.Kind := FAll.Symbols[mIndex].Kind;
      mTarget.IsDeclaration := FNames.IsDeclaration(mIndex) and not mDefined.ContainsKey(mTarget.Symbol);
      FInactive.AddOrSetValue(TScipPaths.PositionKey(FAll.Symbols[mIndex].SelectionRange.StartPos), mTarget);
      if mTarget.IsDeclaration then
      begin
        FInfos := FInfos + [TScipInformation.Describe(FAll.Symbols[mIndex], mTarget.Symbol)];
      end;
    end;
  finally
    mDefined.Free;
    mActive.Free;
  end;
end;

function TScipDeclarations.Find(const APosition: TTextPosition; const AContainer: string;
  out ATarget: TScipTarget): Boolean;
var
  mIndex: Integer;
begin
  mIndex := FTable.IndexOf(FTable.UnitIndex.FileName, APosition, AContainer);
  Result := mIndex >= 0;
  if Result then
  begin
    ATarget := FTable.TargetOf(mIndex);
  end
  else
  begin
    Result := FInactive.TryGetValue(TScipPaths.PositionKey(APosition), ATarget);
  end;
end;

end.
