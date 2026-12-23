/// <summary>Globale Symbolnamen je Stelle einer Unit und die externen Symbole eines SCIP-Exports.</summary>
/// <remarks>
/// Platform-Feature Scip (#3959): Je Unit entsteht einmal eine Tabelle Stelle → Symbolname (TScipUnitTargets), die sich
/// danach nicht mehr ändert; die Dokumente mehrerer Threads lesen sie gemeinsam. Symbole aus Include-Dateien gehören
/// zur einbindenden Unit und stehen unter ihrer Datei. Was kein Dokument des Exports definiert (Bibliotheken, Units
/// außerhalb des Ziels, Include-Dateien außerhalb der Wurzel), ist extern und bekommt nur Name und Art, nichts aus dem
/// Quelltext. Units mit demselben Namen (Main zweier Programme) unterscheiden sich über den Paketnamen
/// (TScipSymbols.UnitSymbol), den nur die Dokumente bekommen: Externe Symbole heißen in jedem Export gleich. Das
/// Ergebnis hängt nicht von der Reihenfolge der Dokumente ab.</remarks>
unit Atlas.Common.Scip.Targets;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract;

type
  /// <summary>Globales Ziel eines Vorkommens: Symbolname, Name und Art im Index.</summary>
  TScipTarget = record
    /// <summary>Symbolname; '' bei lokalen Namen.</summary>
    Symbol: string;
    /// <summary>Name des Symbols, wie es deklariert ist; '' bei lokalen Namen.</summary>
    Name: string;
    Kind: TIndexSymbolKind;
    /// <summary>Steht das Ziel an der Deklaration des Symbols (TScipUnitTargets.IsDeclaration)?</summary>
    IsDeclaration: Boolean;
  end;

  /// <summary>Pfade im SCIP-Index.</summary>
  TScipPaths = class
  public
    /// <summary>Datei als Schlüssel: Schrägstriche angeglichen, Groß-/Kleinschreibung egal.</summary>
    class function KeyOf(const AFileName: string): string; static;
    /// <summary>Stelle als Schlüssel innerhalb einer Datei.</summary>
    class function PositionKey(const APosition: TTextPosition): Int64; static;
    /// <summary>AFileName relativ zu ARoot mit Schrägstrichen nach APath; False und der ganze Pfad außerhalb von
    /// ARoot.</summary>
    class function Relative(const ARoot, AFileName: string; out APath: string): Boolean; static;
  end;

  /// <summary>Symbolnamen einer Unit nach Stelle; nach dem Aufbau unverändert und von mehreren Threads lesbar.
  /// </summary>
  TScipUnitTargets = class
  private
    FUnit: TUnitIndex;
    /// <summary>Paketname der Symbole (TScipSymbols.UnitSymbol).</summary>
    FPackage: string;
    FNames: TArray<string>;
    /// <summary>Stellen der eigenen Datei (TScipPaths.PositionKey) → Position in den Symbolen.</summary>
    FOwn: TDictionary<Int64, Integer>;
    /// <summary>Stellen in Include-Dateien (IncludeKey) → Position in den Symbolen.</summary>
    FIncluded: TDictionary<string, Integer>;
    /// <summary>Je Symbol: Ist es die Deklaration seines Namens?</summary>
    FDeclarations: TArray<Boolean>;
    /// <summary>Bildet FNames: Überladungen mit Parametertypen, der Rumpf wie seine Deklaration.</summary>
    procedure ReadNames;
    /// <summary>Rang des Symbols AIndex unter den Fundstellen derselben Routine: 0 = Deklaration (im
    /// interface-Abschnitt, im Typ, mit forward), 2 = Rumpf (hinter seinem Typ), 1 = nicht zu entscheiden. Alles
    /// außer Routinen hat Rang 0.</summary>
    function RankOf(AIndex: Integer): Integer;
    /// <summary>Bildet FDeclarations aus FNames: je Name der kleinste Rang, bei gleichem der erste. Die Reihenfolge
    /// allein genügt nicht, weil Symbole aus Include-Dateien hinter denen der Unit stehen.</summary>
    procedure ReadDeclarations;
  public
    /// <summary>Tabelle der Symbole von AUnit mit dem Paketnamen APackage.</summary>
    constructor Create(const AUnit: TUnitIndex; const APackage: string);
    destructor Destroy; override;
    /// <summary>Position des Symbols, dessen Name in AFileName an APosition beginnt; -1 ohne. AContainer: sein
    /// umgebender Typ; er entscheidet, wenn mehrere Typen der Unit dieselbe Include-Datei einbinden.</summary>
    function IndexOf(const AFileName: string; const APosition: TTextPosition; const AContainer: string): Integer;
    /// <summary>Steht an AIndex die eine Deklaration des Symbols Names[AIndex], also kein Rumpf und keine
    /// Wiederholung?</summary>
    function IsDeclaration(AIndex: Integer): Boolean;
    /// <summary>Die Unit der Tabelle.</summary>
    property UnitIndex: TUnitIndex read FUnit;
    /// <summary>Globale Namen der Symbole von UnitIndex in deren Reihenfolge.</summary>
    property Names: TArray<string> read FNames;
  end;

  /// <summary>Tabellen aller Units eines Exports und seine externen Symbole; von mehreren Threads benutzbar.</summary>
  TScipTargets = class
  private
    FIndex: ISymbolIndex;
    FRoot: string;
    /// <summary>Schützt FTables, FByFile, FByUnit und FExternals.</summary>
    FLock: TObject;
    /// <summary>Dateien, die Dokumente werden (TScipPaths.KeyOf) → Symbolname ihrer Unit.</summary>
    FDocumentFiles: TDictionary<string, string>;
    /// <summary>Paketnamen der Dokumente, deren Unit nicht als einzige so heißt, nach Datei
    /// (TScipPaths.KeyOf).</summary>
    FPackages: TDictionary<string, string>;
    /// <summary>Units mit Dokument und eindeutigem Namen: Name groß → Symbolname.</summary>
    FDocumentUnits: TDictionary<string, string>;
    FUnitChoice: TUnitChoiceFunc;
    FOutsideCount: Integer;
    /// <summary>In uses-Listen genannte Units: Name groß → eine Schreibweise, für alle Dokumente gleich.</summary>
    FWritten: TDictionary<string, string>;
    /// <summary>Tabellen nach Datei (TScipPaths.KeyOf).</summary>
    FTables: TObjectDictionary<string, TScipUnitTargets>;
    /// <summary>Tabellen nach dem Dateinamen, wie ihn die Namensauflösung nennt; nil, wenn der Index die Datei nicht
    /// als Unit kennt.</summary>
    FByFile: TDictionary<string, TScipUnitTargets>;
    /// <summary>Tabellen nach Unit-Name (groß) und gewählter Datei (UnitChoice), für Ziele in Include-Dateien; nil
    /// ohne Unit.</summary>
    FByUnit: TDictionary<string, TScipUnitTargets>;
    /// <summary>Externe Symbole nach Symbolname.</summary>
    FExternals: TDictionary<string, TScipSymbolInformation>;
    /// <summary>Zahl der Dateien je Unit-Name (groß): die aus AFiles mit dem Namen ANames und die übrigen Units im
    /// Index; gehört dem Aufrufer.</summary>
    function NameCounts(const AFiles, ANames: TArray<string>): TDictionary<string, Integer>;
    /// <summary>Trägt AFiles unter der Wurzel als Dokumente ein; ANames: ihre Unit-Namen.</summary>
    procedure AddDocuments(const AFiles, ANames: TArray<string>);
    /// <summary>Trägt die Schreibweisen der Units in den uses-Listen von AUnit ein.</summary>
    procedure AddWritten(const AUnit: TUnitIndex);
    /// <summary>Tabelle zu AUnit; legt sie beim ersten Mal an. Nur unter FLock.</summary>
    function LockedTable(const AUnit: TUnitIndex): TScipUnitTargets;
    /// <summary>Tabelle, die ein Ziel in AFileName aus der Unit AUnitName enthält; nil ohne. AFromFile: Datei, die
    /// darauf verweist. Nur unter FLock.</summary>
    function LockedTableOf(const AFileName, AUnitName, AFromFile: string): TScipUnitTargets;
    /// <summary>Merkt das externe Symbol ASymbol; bei verschiedenen Angaben gilt unabhängig von der Reihenfolge die
    /// kleinere Art, dann der kleinere Name. Nur unter FLock.</summary>
    procedure LockedExternal(const ASymbol: string; AKind: Integer; const ADisplayName: string);
    /// <summary>Definiert kein Dokument das Symbol AIndex von ATable?</summary>
    function IsExternal(ATable: TScipUnitTargets; AIndex: Integer): Boolean;
  public
    /// <summary>Ziele über AIndex; Dokumente werden die Dateien aus AFiles unter ARoot und Include-Dateien dort.
    /// </summary>
    constructor Create(const AIndex: ISymbolIndex; const AFiles: TArray<string>; const ARoot: string);
    destructor Destroy; override;
    /// <summary>Tabelle der Unit AUnit, die ein Dokument wird.</summary>
    function TableOf(const AUnit: TUnitIndex): TScipUnitTargets;
    /// <summary>Globales Ziel ADefinition eines Vorkommens in der Unit von AOwn; merkt es, wenn es extern ist. False,
    /// wenn dort kein Symbol des Index steht.</summary>
    function Find(AOwn: TScipUnitTargets; const ADefinition: TDefinitionTarget; out ATarget: TScipTarget): Boolean;
    /// <summary>Wie Find für das Ergebnis AResolved der Namensauflösung.</summary>
    function FindResolved(AOwn: TScipUnitTargets; const AResolved: TResolvedSymbol; out ATarget: TScipTarget): Boolean;
    /// <summary>Symbolname der Unit AUnitName aus der Datei AFileName im Index; merkt sie als extern, wenn sie kein
    /// Dokument wird.</summary>
    function OfUnit(const AFileName, AUnitName: string): string;
    /// <summary>Symbolname der Unit AName aus einer uses-Liste, die der Index nicht kennt; in jeder Schreibweise
    /// derselbe.</summary>
    function OfWrittenUnit(const AName: string): string;
    /// <summary>Wird die Include-Datei AFileName ein Dokument (unter der Wurzel und keine Unit des Exports)? APath:
    /// ihr Pfad darin.</summary>
    function IsIncludeDocument(const AFileName: string; out APath: string): Boolean;
    /// <summary>Bisher gemerkte externe Symbole, nach Namen sortiert.</summary>
    function ExternalSymbols: TArray<TScipSymbolInformation>;
    /// <summary>Wahl unter gleichnamigen Units wie bei der Namensauflösung; vor dem ersten Dokument setzen.</summary>
    property UnitChoice: TUnitChoiceFunc read FUnitChoice write FUnitChoice;
    /// <summary>Zahl der Dateien, die außerhalb der Wurzel liegen und darum keine Dokumente werden: Ein Pfad im Index
    /// muss relativ zur Wurzel sein, ohne „..“.</summary>
    property OutsideCount: Integer read FOutsideCount;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  Atlas.Common.Scip.Symbols;

const
  /// <summary>Symbole mit Deklaration und Rumpf.</summary>
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  /// <summary>Typen mit Methoden.</summary>
  cOwnerKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType];

{ TScipPaths }

class function TScipPaths.KeyOf(const AFileName: string): string;
begin
  Result := AnsiUpperCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

class function TScipPaths.PositionKey(const APosition: TTextPosition): Int64;
begin
  Result := (Int64(APosition.Line) shl 32) or Int64(APosition.Character);
end;

class function TScipPaths.Relative(const ARoot, AFileName: string; out APath: string): Boolean;
var
  mRoot: string;
begin
  APath := StringReplace(AFileName, '\', '/', [rfReplaceAll]);
  mRoot := StringReplace(ARoot, '\', '/', [rfReplaceAll]);
  if (mRoot <> '') and not mRoot.EndsWith('/') then
  begin
    mRoot := mRoot + '/';
  end;
  Result := (mRoot <> '') and SameText(Copy(APath, 1, Length(mRoot)), mRoot);
  if Result then
  begin
    APath := Copy(APath, Length(mRoot) + 1, MaxInt);
  end;
end;

{ TScipUnitTargets }

/// <summary>Schlüssel einer Stelle in einer Include-Datei; mit AContainer als umgebendem Typ, weil zwei Typen einer
/// Unit dieselbe Datei einbinden können.</summary>
function IncludeKey(const AFileName: string; const APosition: TTextPosition; const AContainer: string): string;
begin
  Result := TScipPaths.KeyOf(AFileName) + '|' + IntToStr(TScipPaths.PositionKey(APosition)) + '|' +
    AnsiUpperCase(AContainer);
end;

constructor TScipUnitTargets.Create(const AUnit: TUnitIndex; const APackage: string);
var
  mIndex: Integer;
  mStart: TTextPosition;
begin
  inherited Create;
  FUnit := AUnit;
  FPackage := APackage;
  FOwn := TDictionary<Int64, Integer>.Create;
  FIncluded := TDictionary<string, Integer>.Create;
  ReadNames;
  ReadDeclarations;
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    mStart := AUnit.Symbols[mIndex].SelectionRange.StartPos;
    if AUnit.Symbols[mIndex].FileName = '' then
    begin
      FOwn.AddOrSetValue(TScipPaths.PositionKey(mStart), mIndex);
    end
    else
    begin
      FIncluded.AddOrSetValue(IncludeKey(AUnit.Symbols[mIndex].FileName, mStart, AUnit.Symbols[mIndex].Container),
        mIndex);
    end;
  end;
end;

destructor TScipUnitTargets.Destroy;
begin
  FIncluded.Free;
  FOwn.Free;
  inherited;
end;

procedure TScipUnitTargets.ReadNames;
var
  mOverloaded: TDictionary<string, Boolean>;
  mSpelled: TDictionary<string, string>;
  mSymbol: TIndexSymbol;
  mKey, mName: string;
  mIndex: Integer;
begin
  mOverloaded := TDictionary<string, Boolean>.Create;
  mSpelled := TDictionary<string, string>.Create;
  try
    for mIndex := 0 to High(FUnit.Symbols) do
    begin
      if FUnit.Symbols[mIndex].HasDirective('overload') then
      begin
        mOverloaded.AddOrSetValue(AnsiUpperCase(FUnit.Symbols[mIndex].QualifiedName), True);
      end;
    end;
    SetLength(FNames, Length(FUnit.Symbols));
    for mIndex := 0 to High(FUnit.Symbols) do
    begin
      mSymbol := FUnit.Symbols[mIndex];
      // Der Rumpf trägt overload nicht; er bekommt dieselbe Unterscheidung wie seine Deklaration.
      if mOverloaded.ContainsKey(AnsiUpperCase(mSymbol.QualifiedName)) and not mSymbol.HasDirective('overload') then
      begin
        mSymbol.Directives := mSymbol.Directives + ['overload'];
      end;
      mName := TScipSymbols.Global(FPackage, FUnit.UnitName, mSymbol);
      // Der Rumpf darf anders geschrieben sein als die Deklaration; es bleibt dasselbe Symbol.
      mKey := AnsiUpperCase(mName);
      if not mSpelled.TryGetValue(mKey, FNames[mIndex]) then
      begin
        mSpelled.Add(mKey, mName);
        FNames[mIndex] := mName;
      end;
    end;
  finally
    mSpelled.Free;
    mOverloaded.Free;
  end;
end;

function TScipUnitTargets.RankOf(AIndex: Integer): Integer;
var
  mSymbol, mType: TIndexSymbol;
  mPosition: Integer;
begin
  mSymbol := FUnit.Symbols[AIndex];
  if not (mSymbol.Kind in cRoutineKinds) or mSymbol.InInterface or mSymbol.HasDirective('forward') then
  begin
    Exit(0);
  end;
  Result := 1;
  // Ohne umgebenden Typ findet sich nichts: Rang 1.
  for mPosition in FUnit.SymbolsNamed(Copy(mSymbol.Container, LastDelimiter('.', mSymbol.Container) + 1, MaxInt)) do
  begin
    mType := FUnit.Symbols[mPosition];
    if (mType.Kind in cOwnerKinds) and SameText(mType.QualifiedName, mSymbol.Container) and
      SameText(mType.FileName, mSymbol.FileName) then
    begin
      if mType.Range.Encloses(mSymbol.SelectionRange.StartPos) then
      begin
        Exit(0);
      end;
      Result := 2;
    end;
  end;
end;

procedure TScipUnitTargets.ReadDeclarations;
var
  mFound: TDictionary<string, Integer>;
  mIndex, mKnown: Integer;
begin
  SetLength(FDeclarations, Length(FNames));
  mFound := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(FNames) do
    begin
      if not mFound.TryGetValue(FNames[mIndex], mKnown) then
      begin
        mFound.Add(FNames[mIndex], mIndex);
        FDeclarations[mIndex] := True;
      end
      // Den bekannten zuerst: Er ist meist die Deklaration, dann erübrigt sich der andere.
      else if (RankOf(mKnown) > 0) and (RankOf(mIndex) < RankOf(mKnown)) then
      begin
        mFound[FNames[mIndex]] := mIndex;
        FDeclarations[mIndex] := True;
        FDeclarations[mKnown] := False;
      end;
    end;
  finally
    mFound.Free;
  end;
end;

function TScipUnitTargets.IsDeclaration(AIndex: Integer): Boolean;
begin
  Result := FDeclarations[AIndex];
end;

function TScipUnitTargets.IndexOf(const AFileName: string; const APosition: TTextPosition;
  const AContainer: string): Integer;
var
  mFound: Integer;
begin
  Result := -1;
  // Meist derselbe String: der Vergleich ohne Groß-/Kleinschreibung läuft sonst je Bezeichner.
  if (AFileName = FUnit.FileName) or SameText(AFileName, FUnit.FileName) then
  begin
    if FOwn.TryGetValue(TScipPaths.PositionKey(APosition), mFound) then
    begin
      Result := mFound;
    end;
  end
  else if (FIncluded.Count > 0) and FIncluded.TryGetValue(IncludeKey(AFileName, APosition, AContainer), mFound) then
  begin
    Result := mFound;
  end;
end;

{ TScipTargets }

constructor TScipTargets.Create(const AIndex: ISymbolIndex; const AFiles: TArray<string>; const ARoot: string);
var
  mNames: TArray<string>;
  mUnit: TUnitIndex;
  mIndex: Integer;
begin
  inherited Create;
  FIndex := AIndex;
  FRoot := ARoot;
  FLock := TObject.Create;
  FDocumentFiles := TDictionary<string, string>.Create;
  FPackages := TDictionary<string, string>.Create;
  FDocumentUnits := TDictionary<string, string>.Create;
  FWritten := TDictionary<string, string>.Create;
  FTables := TObjectDictionary<string, TScipUnitTargets>.Create([doOwnsValues]);
  FByFile := TDictionary<string, TScipUnitTargets>.Create;
  FByUnit := TDictionary<string, TScipUnitTargets>.Create;
  FExternals := TDictionary<string, TScipSymbolInformation>.Create;
  SetLength(mNames, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    // Eine Datei, die der Index nicht kennt, heißt wie ihre Unit.
    mNames[mIndex] := ChangeFileExt(ExtractFileName(StringReplace(AFiles[mIndex], '/', PathDelim, [rfReplaceAll])), '');
    if FIndex.FindFile(AFiles[mIndex], mUnit) then
    begin
      mNames[mIndex] := mUnit.UnitName;
      AddWritten(mUnit);
    end;
  end;
  AddDocuments(AFiles, mNames);
end;

destructor TScipTargets.Destroy;
begin
  FExternals.Free;
  FByUnit.Free;
  FByFile.Free;
  FTables.Free;
  FWritten.Free;
  FDocumentUnits.Free;
  FPackages.Free;
  FDocumentFiles.Free;
  FLock.Free;
  inherited;
end;

function TScipTargets.NameCounts(const AFiles, ANames: TArray<string>): TDictionary<string, Integer>;
var
  mFiles: TDictionary<string, string>;
  mUnit: TUnitIndex;
  mName: string;
  mIndex, mCount: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  mFiles := TDictionary<string, string>.Create;
  try
    for mUnit in FIndex.Units do
    begin
      mFiles.AddOrSetValue(TScipPaths.KeyOf(mUnit.FileName), mUnit.UnitName);
    end;
    for mIndex := 0 to High(AFiles) do
    begin
      mFiles.AddOrSetValue(TScipPaths.KeyOf(AFiles[mIndex]), ANames[mIndex]);
    end;
    for mName in mFiles.Values do
    begin
      if not Result.TryGetValue(AnsiUpperCase(mName), mCount) then
      begin
        mCount := 0;
      end;
      Result.AddOrSetValue(AnsiUpperCase(mName), mCount + 1);
    end;
  finally
    mFiles.Free;
  end;
end;

procedure TScipTargets.AddDocuments(const AFiles, ANames: TArray<string>);
var
  mCounts: TDictionary<string, Integer>;
  mPath, mSymbol, mKey: string;
  mIndex, mCount: Integer;
begin
  mCounts := NameCounts(AFiles, ANames);
  try
    for mIndex := 0 to High(AFiles) do
    begin
      mKey := TScipPaths.KeyOf(AFiles[mIndex]);
      if not TScipPaths.Relative(FRoot, AFiles[mIndex], mPath) then
      begin
        Inc(FOutsideCount);
      end
      else if mCounts.TryGetValue(AnsiUpperCase(ANames[mIndex]), mCount) and (mCount > 1) then
      begin
        FPackages.AddOrSetValue(mKey, mPath);
        FDocumentFiles.AddOrSetValue(mKey, TScipSymbols.UnitSymbol(mPath, ANames[mIndex]));
      end
      else
      begin
        mSymbol := TScipSymbols.UnitSymbol('', ANames[mIndex]);
        FDocumentFiles.AddOrSetValue(mKey, mSymbol);
        FDocumentUnits.AddOrSetValue(AnsiUpperCase(ANames[mIndex]), mSymbol);
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

procedure TScipTargets.AddWritten(const AUnit: TUnitIndex);
var
  mName, mKnown: string;
begin
  for mName in AUnit.InterfaceUses + AUnit.ImplementationUses do
  begin
    // Von mehreren Schreibweisen die kleinste: unabhängig davon, welches Dokument zuerst fertig ist.
    if not FWritten.TryGetValue(AnsiUpperCase(mName), mKnown) or (CompareStr(mName, mKnown) < 0) then
    begin
      FWritten.AddOrSetValue(AnsiUpperCase(mName), mName);
    end;
  end;
end;

function TScipTargets.LockedTable(const AUnit: TUnitIndex): TScipUnitTargets;
var
  mPackage: string;
begin
  if not FTables.TryGetValue(TScipPaths.KeyOf(AUnit.FileName), Result) then
  begin
    if not FPackages.TryGetValue(TScipPaths.KeyOf(AUnit.FileName), mPackage) then
    begin
      mPackage := '';
    end;
    Result := TScipUnitTargets.Create(AUnit, mPackage);
    FTables.Add(TScipPaths.KeyOf(AUnit.FileName), Result);
  end;
end;

function TScipTargets.LockedTableOf(const AFileName, AUnitName, AFromFile: string): TScipUnitTargets;
var
  mUnit: TUnitIndex;
  mChosen, mKey: string;
begin
  if not FByFile.TryGetValue(AFileName, Result) then
  begin
    Result := nil;
    if FIndex.FindFile(AFileName, mUnit) then
    begin
      Result := LockedTable(mUnit);
    end;
    FByFile.Add(AFileName, Result);
  end;
  if (Result <> nil) or (AUnitName = '') then
  begin
    Exit;
  end;
  // Include-Datei: Ihre Symbole gehören zur einbindenden Unit.
  mChosen := '';
  if Assigned(FUnitChoice) then
  begin
    mChosen := FUnitChoice(AUnitName, AFromFile);
  end;
  mKey := AnsiUpperCase(AUnitName) + '|' + mChosen;
  if not FByUnit.TryGetValue(mKey, Result) then
  begin
    Result := nil;
    if ((mChosen <> '') and FIndex.FindFile(mChosen, mUnit)) or
      ((mChosen = '') and FIndex.FindUnit(AUnitName, mUnit)) then
    begin
      Result := LockedTable(mUnit);
    end;
    FByUnit.Add(mKey, Result);
  end;
end;

procedure TScipTargets.LockedExternal(const ASymbol: string; AKind: Integer; const ADisplayName: string);
var
  mInfo: TScipSymbolInformation;
begin
  if FExternals.TryGetValue(ASymbol, mInfo) and
    ((mInfo.Kind < AKind) or ((mInfo.Kind = AKind) and (CompareStr(mInfo.DisplayName, ADisplayName) <= 0))) then
  begin
    Exit;
  end;
  mInfo := Default(TScipSymbolInformation);
  mInfo.Symbol := ASymbol;
  mInfo.Kind := AKind;
  mInfo.DisplayName := ADisplayName;
  FExternals.AddOrSetValue(ASymbol, mInfo);
end;

function TScipTargets.IsExternal(ATable: TScipUnitTargets; AIndex: Integer): Boolean;
var
  mPath: string;
begin
  // Library_ zählt nicht: Der Index führt auch nachgeladene Units des Ziels so, die in keinem Projekt stehen.
  Result := not FDocumentFiles.ContainsKey(TScipPaths.KeyOf(ATable.UnitIndex.FileName)) or
    ((ATable.UnitIndex.Symbols[AIndex].FileName <> '') and
    not IsIncludeDocument(ATable.UnitIndex.Symbols[AIndex].FileName, mPath));
end;

function TScipTargets.TableOf(const AUnit: TUnitIndex): TScipUnitTargets;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := LockedTable(AUnit);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TScipTargets.Find(AOwn: TScipUnitTargets; const ADefinition: TDefinitionTarget;
  out ATarget: TScipTarget): Boolean;
var
  mTable: TScipUnitTargets;
  mIndex: Integer;
begin
  ATarget := Default(TScipTarget);
  // Die meisten Ziele stehen in der eigenen Unit: ohne Sperre.
  mTable := AOwn;
  mIndex := AOwn.IndexOf(ADefinition.FileName, ADefinition.SelectionRange.StartPos, ADefinition.Container);
  if (mIndex < 0) and not SameText(ADefinition.FileName, AOwn.UnitIndex.FileName) then
  begin
    System.TMonitor.Enter(FLock);
    try
      mTable := LockedTableOf(ADefinition.FileName, ADefinition.UnitName, AOwn.UnitIndex.FileName);
    finally
      System.TMonitor.Exit(FLock);
    end;
    if mTable <> nil then
    begin
      mIndex := mTable.IndexOf(ADefinition.FileName, ADefinition.SelectionRange.StartPos, ADefinition.Container);
    end;
  end;
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  ATarget.Symbol := mTable.Names[mIndex];
  ATarget.Name := mTable.UnitIndex.Symbols[mIndex].Name;
  ATarget.Kind := mTable.UnitIndex.Symbols[mIndex].Kind;
  ATarget.IsDeclaration := mTable.IsDeclaration(mIndex);
  if ((mTable <> AOwn) or (mTable.UnitIndex.Symbols[mIndex].FileName <> '')) and IsExternal(mTable, mIndex) then
  begin
    System.TMonitor.Enter(FLock);
    try
      LockedExternal(ATarget.Symbol, TScipSymbols.KindOf(ATarget.Kind), ATarget.Name);
    finally
      System.TMonitor.Exit(FLock);
    end;
  end;
end;

function TScipTargets.FindResolved(AOwn: TScipUnitTargets; const AResolved: TResolvedSymbol;
  out ATarget: TScipTarget): Boolean;
var
  mDefinition: TDefinitionTarget;
begin
  mDefinition := TDefinitionTarget.Create(AResolved.FileName, AResolved.Range, AResolved.SelectionRange);
  mDefinition.UnitName := AResolved.UnitName;
  mDefinition.Container := AResolved.Container;
  Result := (AResolved.Kind = TResolvedKind.Symbol) and not AResolved.Builtin and Find(AOwn, mDefinition, ATarget);
end;

function TScipTargets.OfUnit(const AFileName, AUnitName: string): string;
begin
  if FDocumentFiles.TryGetValue(TScipPaths.KeyOf(AFileName), Result) then
  begin
    Exit;
  end;
  Result := TScipSymbols.UnitSymbol('', AUnitName);
  System.TMonitor.Enter(FLock);
  try
    LockedExternal(Result, TScipSymbols.cUnitKind, AUnitName);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TScipTargets.OfWrittenUnit(const AName: string): string;
var
  mName: string;
begin
  if FDocumentUnits.TryGetValue(AnsiUpperCase(AName), Result) then
  begin
    Exit;
  end;
  if not FWritten.TryGetValue(AnsiUpperCase(AName), mName) then
  begin
    mName := AName;
  end;
  Result := OfUnit('', mName);
end;

function TScipTargets.IsIncludeDocument(const AFileName: string; out APath: string): Boolean;
begin
  Result := TScipPaths.Relative(FRoot, AFileName, APath) and
    not FDocumentFiles.ContainsKey(TScipPaths.KeyOf(AFileName));
end;

function TScipTargets.ExternalSymbols: TArray<TScipSymbolInformation>;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FExternals.Values.ToArray;
  finally
    System.TMonitor.Exit(FLock);
  end;
  TArray.Sort<TScipSymbolInformation>(Result, TComparer<TScipSymbolInformation>.Construct(
    function(const ALeft, ARight: TScipSymbolInformation): Integer
    begin
      Result := CompareStr(ALeft.Symbol, ARight.Symbol);
    end));
end;

end.
