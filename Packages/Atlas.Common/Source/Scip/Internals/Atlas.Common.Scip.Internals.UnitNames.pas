/// <summary>Unit-Namen einer Datei als Symbole für den SCIP-Export.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): Der Name im Kopf (unit, program, library, package) ist die Definition der Unit, jeder
/// Eintrag einer uses- oder contains-Liste ein Import. requires nennt Packages, keine Units, und bekommt nichts. Units,
/// die der Index nicht kennt (Bibliotheken ohne Quelltext), heißen wie geschrieben; qualifizierte Zugriffe auf sie
/// (System.SysUtils.Format) löst die Namensauflösung nicht auf, deshalb zählt dort der Name aus den uses-Listen.
/// </remarks>
unit Atlas.Common.Scip.Internals.UnitNames;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Targets;

type
  /// <summary>Unit-Namen im Baum einer Datei.</summary>
  TScipUnitNames = class
  private
    FTree: TSyntaxTree;
    FTargets: TScipTargets;
    FResolver: TNameResolver;
    /// <summary>Kopf und Listeneinträge nach ihrem Anfang (TScipPaths.PositionKey).</summary>
    FEntries: TDictionary<Int64, TScipOccurrence>;
    /// <summary>Symbolinformation der Unit selbst.</summary>
    FInformation: TScipSymbolInformation;
    /// <summary>Eingebundene Units, die der Index nicht kennt: Name groß → Symbolname; dazu System.</summary>
    FUnknown: TDictionary<string, string>;
    /// <summary>Trägt den Namen im Kopf als Definition des Symbols der Unit ein; Ergebnis: Schlüsselwort des Kopfs,
    /// ohne Kopf program.</summary>
    function ReadHeader: string;
    /// <summary>Trägt die Einträge der uses- und contains-Listen ein.</summary>
    procedure ReadUses;
  public
    /// <summary>Unit-Namen in ATree, der Datei der Unit AUnit; ATree, ATargets und AResolver gehören dem
    /// Aufrufer.</summary>
    constructor Create(ATree: TSyntaxTree; ATargets: TScipTargets; AResolver: TNameResolver; const AUnit: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Beginnt am Token ATokenIndex der Name im Kopf oder ein Listeneintrag? AOccurrence: das Vorkommen,
    /// ALast: sein letztes Token.</summary>
    function EntryAt(ATokenIndex: Integer; out AOccurrence: TScipOccurrence; out ALast: Integer): Boolean;
    /// <summary>Beginnt am Token ATokenIndex, das die Namensauflösung nicht kennt, der Name einer eingebundenen
    /// unbekannten Unit vor einem Punkt? AOccurrence und ALast wie bei EntryAt.</summary>
    function UnknownAt(ATokenIndex: Integer; out AOccurrence: TScipOccurrence; out ALast: Integer): Boolean;
    /// <summary>Bezeichner hinter dem Punkt nach ATokenIndex; -1, wenn dort kein Punkt mit Namen steht.</summary>
    function PartAfter(ATokenIndex: Integer): Integer;
    /// <summary>Steht hinter dem Namen, der an ATokenIndex endet, ein Punkt?</summary>
    function IsQualifier(ATokenIndex: Integer): Boolean;
    /// <summary>Symbolinformation der Unit selbst: Art Namespace, ihr Kopf als Hover-Text.</summary>
    property Information: TScipSymbolInformation read FInformation;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Scip.Internals.Symbols;

const
  /// <summary>Jede Unit bindet System ein, ohne es zu nennen.</summary>
  cSystemUnit = 'System';

constructor TScipUnitNames.Create(ATree: TSyntaxTree; ATargets: TScipTargets; AResolver: TNameResolver;
  const AUnit: TUnitIndex);
begin
  inherited Create;
  FTree := ATree;
  FTargets := ATargets;
  FResolver := AResolver;
  FEntries := TDictionary<Int64, TScipOccurrence>.Create;
  FUnknown := TDictionary<string, string>.Create;
  FInformation := Default(TScipSymbolInformation);
  FInformation.Symbol := FTargets.OfUnit(AUnit.FileName, AUnit.UnitName);
  FInformation.Kind := TScipSymbols.cUnitKind;
  FInformation.DisplayName := AUnit.UnitName;
  FInformation.Documentation := TArray<string>.Create(TScipSymbols.CodeBlock(ReadHeader + ' ' + AUnit.UnitName + ';'));
  ReadUses;
end;

destructor TScipUnitNames.Destroy;
begin
  FUnknown.Free;
  FEntries.Free;
  inherited;
end;

function TScipUnitNames.IsQualifier(ATokenIndex: Integer): Boolean;
var
  mNext: Integer;
begin
  mNext := NextCodeAfter(FTree.Tokens, ATokenIndex);
  Result := (mNext <= High(FTree.Tokens)) and FTree.Tokens[mNext].IsSymbol('.');
end;

function TScipUnitNames.PartAfter(ATokenIndex: Integer): Integer;
begin
  if not IsQualifier(ATokenIndex) then
  begin
    Exit(-1);
  end;
  Result := NextCodeAfter(FTree.Tokens, NextCodeAfter(FTree.Tokens, ATokenIndex));
  if (Result > High(FTree.Tokens)) or (FTree.Tokens[Result].Kind <> TPascalTokenKind.Identifier) then
  begin
    Result := -1;
  end;
end;

function TScipUnitNames.ReadHeader: string;
var
  mFirst, mLast, mNext: Integer;
  mOccurrence: TScipOccurrence;
begin
  Result := 'program';
  mFirst := NextCodeAfter(FTree.Tokens, -1);
  // package ist im Lexer ein Bezeichner, die anderen drei sind Schlüsselwörter.
  if (mFirst > High(FTree.Tokens)) or not MatchText(FTree.Tokens[mFirst].Text, ['unit', 'program', 'library',
    'package']) then
  begin
    Exit;
  end;
  Result := LowerCase(FTree.Tokens[mFirst].Text);
  mFirst := NextCodeAfter(FTree.Tokens, mFirst);
  if (mFirst > High(FTree.Tokens)) or (FTree.Tokens[mFirst].Kind <> TPascalTokenKind.Identifier) then
  begin
    Exit;
  end;
  mNext := mFirst;
  repeat
    mLast := mNext;
    mNext := PartAfter(mLast);
  until mNext < 0;
  mOccurrence.Range := TTextRange.Create(FTree.Tokens[mFirst].StartPos, FTree.Tokens[mLast].EndPos);
  mOccurrence.Symbol := FInformation.Symbol;
  mOccurrence.Roles := cScipRoleDefinition;
  FEntries.AddOrSetValue(TScipPaths.PositionKey(mOccurrence.Range.StartPos), mOccurrence);
end;

procedure TScipUnitNames.ReadUses;
var
  mReference: TUsesReference;
  mUnit: TUnitIndex;
  mOccurrence: TScipOccurrence;
begin
  if not FResolver.FindUnit(cSystemUnit, mUnit) then
  begin
    FUnknown.Add(AnsiUpperCase(cSystemUnit), '');
  end;
  for mReference in TPascalUses.References(FTree.Tokens) do
  begin
    if mReference.List = TUsesListKind.RequiresList then
    begin
      Continue;
    end;
    if FResolver.FindUnit(mReference.Name, mUnit) then
    begin
      mOccurrence.Symbol := FTargets.OfUnit(mUnit.FileName, mUnit.UnitName);
    end
    else
    begin
      mOccurrence.Symbol := FTargets.OfWrittenUnit(mReference.Name);
      FUnknown.AddOrSetValue(AnsiUpperCase(mReference.Name), mOccurrence.Symbol);
    end;
    mOccurrence.Range := mReference.Range;
    mOccurrence.Roles := cScipRoleImport;
    FEntries.AddOrSetValue(TScipPaths.PositionKey(mReference.Range.StartPos), mOccurrence);
  end;
end;

function TScipUnitNames.EntryAt(ATokenIndex: Integer; out AOccurrence: TScipOccurrence;
  out ALast: Integer): Boolean;
begin
  ALast := ATokenIndex;
  Result := FEntries.TryGetValue(TScipPaths.PositionKey(FTree.Tokens[ATokenIndex].StartPos), AOccurrence);
  while Result and (ALast < High(FTree.Tokens)) and
    (TTextPosition.Compare(FTree.Tokens[ALast + 1].StartPos, AOccurrence.Range.EndPos) < 0) do
  begin
    Inc(ALast);
  end;
end;

function TScipUnitNames.UnknownAt(ATokenIndex: Integer; out AOccurrence: TScipOccurrence;
  out ALast: Integer): Boolean;
var
  mName, mSymbol: string;
  mIndex, mNext: Integer;
begin
  AOccurrence := Default(TScipOccurrence);
  ALast := -1;
  Result := False;
  if (FUnknown.Count = 0) or AfterDot(FTree.Tokens, ATokenIndex) then
  begin
    Exit;
  end;
  // Der längste Name gilt: System.SysUtils.Format meint System.SysUtils, nicht System.
  mName := '';
  mIndex := ATokenIndex;
  mNext := PartAfter(mIndex);
  while mNext >= 0 do
  begin
    mName := mName + FTree.Tokens[mIndex].Text;
    if FUnknown.TryGetValue(AnsiUpperCase(mName), mSymbol) then
    begin
      ALast := mIndex;
      AOccurrence.Symbol := mSymbol;
    end;
    mName := mName + '.';
    mIndex := mNext;
    mNext := PartAfter(mIndex);
  end;
  // Ein einzelner Name kann auch ein Mitglied eines Vorfahren sein, den der Index nicht kennt.
  if (ALast < 0) or ((ALast = ATokenIndex) and FResolver.HasUnknownAncestor) then
  begin
    Exit;
  end;
  if AOccurrence.Symbol = '' then
  begin
    AOccurrence.Symbol := FTargets.OfWrittenUnit(cSystemUnit);
  end;
  AOccurrence.Range := TTextRange.Create(FTree.Tokens[ATokenIndex].StartPos, FTree.Tokens[ALast].EndPos);
  Result := True;
end;

end.
