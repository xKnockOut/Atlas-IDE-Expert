/// <summary>Sprungziele für Gehe zu Definition, Deklaration und Typ über die Namensauflösung.</summary>
/// <remarks>
/// Sprungziele für Gehe zu Definition, Deklaration und Typ über die Namensauflösung;
/// die Anfragen des Sprachservers beantwortet Lsp.Adapters.Definition.
///
/// Bei Routinen und Methoden mit getrennter Deklaration und Implementierung:
///   - declaration springt immer zur Deklaration (interface bzw. Klasse),
///   - definition springt zur Implementierung; steht der Cursor bereits auf
///     dem Namen der Implementierung, zurück zur Deklaration. So wechselt
///     dieselbe Taste zwischen beiden.
/// Bei Überladungen gehören nur Deklaration und Implementierung derselben
/// Variante (gleiche Parametertypen) zusammen; steht der Cursor auf einer
/// Routine der Datei, gilt deren Variante. Eine Überladung ohne Rumpf
/// (Interface, abstrakt) führt zu sich selbst.
/// Unit-Namen (z. B. in uses) führen an den Anfang der Unit-Datei.
/// Das Typziel führt von Variablen, Feldern, Parametern, Properties und
/// Funktionen zur Deklaration ihres Typs.</remarks>
unit Atlas.Common.Semantics.Definitions;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  /// <summary>Sprungziel: Datei, ganzer Bereich und Name.</summary>
  TDefinitionTarget = record
    FileName: string;
    Range: TTextRange;
    SelectionRange: TTextRange;
    /// <summary>Unit, in der das Ziel deklariert ist; bei einem Ziel in einer Include-Datei die einbindende, bei
    /// einem Unit-Namen diese Unit. '' bei Zielen, die der Index nicht kennt (Parameter, lokale Namen).</summary>
    UnitName: string;
    /// <summary>Umgebender Typ wie im Index (TFoo bei TFoo.Bar); '' auf Unit-Ebene und bei Zielen, die der Index
    /// nicht kennt. Unterscheidet die Mitglieder, die zwei Typen aus derselben Include-Datei haben.</summary>
    Container: string;
    /// <summary>Ziel in AFileName mit dem ganzen Bereich ARange und dem Namensbereich ASelectionRange.</summary>
    class function Create(const AFileName: string; const ARange, ASelectionRange: TTextRange): TDefinitionTarget;
      static;
    /// <summary>Meint das Ziel eine ganze Unit (Unit.Name) statt einer Deklaration? Dann ist der Namensbereich
    /// leer.</summary>
    function IsWholeUnit: Boolean;
  end;

  /// <summary>Stelle einer Sprungabfrage: Baum, Datei, Position und ob zur Deklaration.</summary>
  TDefinitionQuery = record
    Tree: TSyntaxTree;
    FileName: string;
    Position: TTextPosition;
    /// <summary>Immer zur Deklaration springen (sonst wechselt die Taste zwischen beiden).</summary>
    Declaration: Boolean;
    /// <summary>Anfrage an APosition in AFileName mit dessen Baum ATree; ADeclaration: Deklaration statt
    /// Definition.</summary>
    class function Create(ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition;
      ADeclaration: Boolean): TDefinitionQuery; static;
  end;

  TDefinitions = class
  public
    /// <summary>Sprungziele für den Bezeichner an APosition; leer, wenn er nicht auflösbar ist.</summary>
    class function Targets(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const AFileName: string; const APosition: TTextPosition; ADeclaration: Boolean): TArray<TDefinitionTarget>;
        static;
    /// <summary>Wie Targets, für ein schon aufgelöstes Symbol (etwa einen Kandidaten aus ResolveAll, #1119).
    /// </summary>
    class function TargetsOf(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AQuery: TDefinitionQuery;
      const AResolved: TResolvedSymbol): TArray<TDefinitionTarget>; static;
    /// <summary>Deklaration des Typs des Bezeichners an APosition; leer, wenn er keinen bekannten Typ hat.</summary>
    class function TypeTargets(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
      const APosition: TTextPosition): TArray<TDefinitionTarget>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Files,
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];

/// <summary>Ziel in AFileName mit dem ganzen Bereich ARange und dem Namensbereich ASelectionRange, deklariert in der
/// Unit AUnitName.</summary>
function Target(const AFileName: string; const ARange, ASelectionRange: TTextRange;
  const AUnitName: string): TDefinitionTarget;
begin
  Result.FileName := AFileName;
  Result.Range := ARange;
  Result.SelectionRange := ASelectionRange;
  Result.UnitName := AUnitName;
end;

{ TDefinitionQuery }

class function TDefinitionQuery.Create(ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition;
  ADeclaration: Boolean): TDefinitionQuery;
begin
  Result.Tree := ATree;
  Result.FileName := AFileName;
  Result.Position := APosition;
  Result.Declaration := ADeclaration;
end;

/// <summary>Die Deklaration unter dem Cursor in der eigenen Datei; Kind None, wenn dort keine steht.</summary>
function DeclarationAt(AResolver: TNameResolver; const AQuery: TDefinitionQuery): TResolvedSymbol;
var
  mOwnerUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mIndex: Integer;
begin
  Result := Default(TResolvedSymbol);
  // Über den Resolver: bei gepinntem Baum ohne neue Auswertung.
  mOwnerUnit := AResolver.ExtractedUnit(AQuery.Tree, AQuery.FileName);
  // Nur die Symbole der Zeile: Die Suche läuft je Bezeichner einer Datei (--export-scip, Referenzsuche).
  for mIndex in AResolver.SymbolsOnLine(AQuery.Tree, AQuery.FileName, AQuery.Position.Line) do
  begin
    if mOwnerUnit.Symbols[mIndex].SelectionRange.Encloses(AQuery.Position) and
      TPathKeys.Same(mOwnerUnit.SymbolFile(mOwnerUnit.Symbols[mIndex]), AQuery.FileName) then
    begin
      mSymbol := mOwnerUnit.Symbols[mIndex];
      Result.Kind := TResolvedKind.Symbol;
      Result.Name := mSymbol.Name;
      Result.UnitName := mOwnerUnit.UnitName;
      Result.Container := mSymbol.Container;
      Result.SymbolKind := mSymbol.Kind;
      Result.FileName := AQuery.FileName;
      Result.Range := mSymbol.Range;
      Result.SelectionRange := mSymbol.SelectionRange;
      Result.ParamTypes := mSymbol.ParamTypes;
      Exit;
    end;
  end;
end;

/// <summary>Parametertypen der gemeinten Variante: die der Routine unter dem Cursor von AQuery in AHere, der Unit aus
/// deren Baum, sonst die von AResolved.</summary>
function VariantParams(AResolver: TNameResolver; const AHere: TUnitIndex; const AQuery: TDefinitionQuery;
  const AResolved: TResolvedSymbol): TArray<string>;
var
  mIndex: Integer;
begin
  for mIndex in AResolver.SymbolsOnLine(AQuery.Tree, AQuery.FileName, AQuery.Position.Line) do
  begin
    if AHere.Symbols[mIndex].SelectionRange.Encloses(AQuery.Position) and
      (AHere.Symbols[mIndex].Kind in cRoutineKinds) and
      SameText(AHere.Symbols[mIndex].Name, AResolved.Name) then
    begin
      Exit(AHere.Symbols[mIndex].ParamTypes);
    end;
  end;
  Result := AResolved.ParamTypes;
end;

/// <summary>Sind die gleichnamigen Routinen AFirst und ASecond zwei Überladungen statt Deklaration und Rumpf? Der
/// Rumpf einer Methode trägt overload nicht. Der einer freien Routine darf es wiederholen; dort hat nur das Paar
/// eine Deklaration im interface-Abschnitt oder mit forward.</summary>
function AreOverloads(const AFirst, ASecond: TIndexSymbol): Boolean;
begin
  Result := AFirst.HasDirective('overload') and ASecond.HasDirective('overload') and
    ((AFirst.Container <> '') or ((AFirst.InInterface = ASecond.InInterface) and
    not AFirst.HasDirective('forward') and not ASecond.HasDirective('forward')));
end;

/// <summary>Fundstellen der Routine AResolved in AOwner: erst die Variante mit AParams, ohne zweite Fundstelle
/// das einzige Paar ohne Überladungen (die Implementierung darf ihre Parameter weglassen). False ohne Paar.
/// </summary>
function RoutinePair(AOwner: TUnitIndex; const AResolved: TResolvedSymbol; const AParams: TArray<string>;
  out AVariant: TArray<TIndexSymbol>): Boolean;
var
  mSymbol: TIndexSymbol;
  mSame: TArray<TIndexSymbol>;
  mPosition: Integer;
begin
  mSame := nil;
  AVariant := nil;
  for mPosition in AOwner.SymbolsNamed(AResolved.Name) do
  begin
    mSymbol := AOwner.Symbols[mPosition];
    if (mSymbol.Kind in cRoutineKinds) and SameText(mSymbol.Container, AResolved.Container) then
    begin
      mSame := mSame + [mSymbol];
      if TTextArrays.SameTexts(mSymbol.ParamTypes, AParams) then
      begin
        AVariant := AVariant + [mSymbol];
      end;
    end;
  end;
  if (Length(AVariant) < 2) and (Length(mSame) = 2) and not AreOverloads(mSame[0], mSame[1]) then
  begin
    AVariant := mSame;
  end;
  Result := Length(AVariant) >= 2;
end;

/// <summary>Ziel einer Routine: Deklaration und Implementierung derselben Variante. Steht der Cursor auf einer
/// Routine dieser Datei (Deklaration oder Implementierung), gilt deren Variante. Ohne Paar das Symbol selbst.
/// </summary>
function RoutineTargets(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AQuery: TDefinitionQuery;
  const AResolved: TResolvedSymbol): TArray<TDefinitionTarget>;
var
  mHere, mOwnerUnit: TUnitIndex;
  mVariant: TArray<TIndexSymbol>;
  mFirst, mLast, mChosen: TIndexSymbol;
  mFound: Boolean;
begin
  Result := [Target(AResolved.FileName, AResolved.Range, AResolved.SelectionRange, AResolved.UnitName)];
  mHere := AResolver.ExtractedUnit(AQuery.Tree, AQuery.FileName);
  mOwnerUnit := mHere;
  mFound := TPathKeys.Same(AResolved.FileName, AQuery.FileName) or TIndexFiles.UnitOf(AIndex, AResolved.FileName,
    mOwnerUnit);
  if not mFound or not RoutinePair(mOwnerUnit, AResolved, VariantParams(AResolver, mHere, AQuery, AResolved),
    mVariant) then
  begin
    Exit;
  end;
  mFirst := mVariant[0];
  mLast := mVariant[High(mVariant)];
  // Mit Include-Dateien (#500) kann jede Fundstelle in einer anderen Datei stehen.
  mChosen := mLast;
  if AQuery.Declaration or (TPathKeys.Same(mOwnerUnit.SymbolFile(mLast), AQuery.FileName) and
    mLast.SelectionRange.Encloses(AQuery.Position)) then
  begin
    mChosen := mFirst;
  end;
  Result := [Target(mOwnerUnit.SymbolFile(mChosen), mChosen.Range, mChosen.SelectionRange, mOwnerUnit.UnitName)];
end;

class function TDefinitions.Targets(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
  const AFileName: string; const APosition: TTextPosition; ADeclaration: Boolean): TArray<TDefinitionTarget>;
begin
  Result := TargetsOf(AResolver, AIndex, TDefinitionQuery.Create(ATree, AFileName, APosition, ADeclaration),
    AResolver.Resolve(ATree, AFileName, APosition));
end;

class function TDefinitions.TargetsOf(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AQuery: TDefinitionQuery; const AResolved: TResolvedSymbol): TArray<TDefinitionTarget>;
var
  mResolved: TResolvedSymbol;
  mEmpty: TTextRange;
begin
  // Namen in Deklarationen (z. B. Methoden in der Klasse) sind keine Verwendungen:
  // dann gilt die Deklaration unter dem Cursor selbst. Zuerst prüfen: Die
  // Namensauflösung liest einen solchen Namen sonst wie eine Verwendung und nimmt
  // bei Überladungen die erste (Hover auf der zweiten zeigte die erste).
  // Das Ergebnis erst zuweisen statt Exit([...]): In der früheren Form brach dcc64 (Delphi 13) ohne Meldung ab.
  mResolved := DeclarationAt(AResolver, AQuery);
  // Sonst die schon aufgelöste Verwendung des Aufrufers (TargetsOf, #1119).
  if mResolved.Kind = TResolvedKind.None then
  begin
    mResolved := AResolved;
  end;
  case mResolved.Kind of
    TResolvedKind.None:
      Result := nil;
    TResolvedKind.UnitName:
      begin
        mEmpty := TTextRange.Create(TTextPosition.Create(0, 0), TTextPosition.Create(0, 0));
        Result := [Target(mResolved.FileName, mEmpty, mEmpty, mResolved.UnitName)];
      end;
    TResolvedKind.Local:
      Result := [Target(AQuery.FileName, mResolved.Range, mResolved.SelectionRange, '')];
  else
    if mResolved.SymbolKind in cRoutineKinds then
    begin
      Result := RoutineTargets(AResolver, AIndex, AQuery, mResolved);
    end
    else
    begin
      Result := [Target(mResolved.FileName, mResolved.Range, mResolved.SelectionRange, mResolved.UnitName)];
    end;
    Result[0].Container := mResolved.Container;
  end;
end;

class function TDefinitions.TypeTargets(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition): TArray<TDefinitionTarget>;
var
  mTypeInfo: TResolvedSymbol;
begin
  mTypeInfo := AResolver.ResolveType(ATree, AFileName, APosition);
  if mTypeInfo.Kind = TResolvedKind.Symbol then
  begin
    Result := [Target(mTypeInfo.FileName, mTypeInfo.Range, mTypeInfo.SelectionRange, mTypeInfo.UnitName)];
  end
  else
  begin
    Result := nil;
  end;
end;


{ TDefinitionTarget }

class function TDefinitionTarget.Create(const AFileName: string; const ARange,
  ASelectionRange: TTextRange): TDefinitionTarget;
begin
  Result := Target(AFileName, ARange, ASelectionRange, '');
end;

function TDefinitionTarget.IsWholeUnit: Boolean;
begin
  Result := (UnitName <> '') and (SelectionRange.StartPos = SelectionRange.EndPos);
end;

end.
