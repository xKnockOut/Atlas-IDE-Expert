/// <summary>Befehl atlas.server.mentionNames (#2139): welche Namen aus Issue-Texten Units, Typen oder Methoden der
/// geladenen Projekte sind.</summary>
/// <remarks>
/// Das Plugin sammelt aus den offenen Issues alles, was wie ein Unit-Name, eine Klasse oder „TKlasse.Methode“ aussieht,
/// und fragt hier einmal für alle nach. Es zählen nur Units der Projekte, keine Bibliotheken: Ein Issue, das
/// TStringList nennt, meint keine Unit des Projekts. Argument:
///   [{"names": [Name, …]}]
/// Antwort:
///   {"complete": Boolean, "units": [{"name": Name, "file": Pfad}, …],
///    "symbols": [{"name": Name, "unit": Unit, "file": Pfad der Unit, "kind": "type" oder "method"}, …]}
/// complete ist False, solange kein Projekt geladen ist oder ein Index noch aufgebaut wird; das Plugin fragt dann später
/// noch einmal. Mit file liest das Plugin den Stand, den ein Permalink meint, und erkennt gleichnamige Units anderswo;
/// kind trennt „TOuter.TInner“ (Typ) von „TKlasse.Methode“.
/// units und symbols nennen die Schreibweise aus dem Quelltext. Ein Symbol, das in mehreren Units steht, fehlt: Es ließe
/// sich keiner Unit zuordnen.</remarks>
unit Lsp.MentionNames;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract;

type
  /// <summary>Löst Namen aus Issue-Texten gegen die Indizes der Projekte auf.</summary>
  TLspMentionNames = class
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.mentionNames';
    /// <summary>Höchstens so viele Namen je Anfrage; weitere bleiben unbeantwortet.</summary>
    cMaxNames = 50000;
  public
    /// <summary>Antwort wie im Kopf beschrieben aus den Indizes AIndexes der geladenen Projekte; AComplete: Alle sind
    /// fertig aufgebaut. Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AIndexes: TArray<ISymbolIndex>;
      AComplete: Boolean): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json;

const
  /// <summary>Arten, die als Name ohne Punkt zählen; einzelne Routinen und Werte kämen auch in Prosa vor.</summary>
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
  /// <summary>Arten, die als „TKlasse.Methode“ zählen.</summary>
  cMethodKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];
  /// <summary>„kind“ eines Typs und einer Methode.</summary>
  cKindNames: array[Boolean] of string = ('type', 'method');

type
  /// <summary>Sammelt die Treffer einer Anfrage.</summary>
  TNameResolver = class
  strict private
    /// <summary>Indizes der Projekte.</summary>
    FIndexes: TArray<ISymbolIndex>;
    /// <summary>Schon beantwortete Namen in Kleinschreibung.</summary>
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Gefundene Units.</summary>
    FUnits: TJSONArray;
    /// <summary>Gefundene Symbole.</summary>
    FSymbols: TJSONArray;
    /// <summary>AIndex enthält AName als Unit AUnit des Projekts (nicht als Bibliothek).</summary>
    function IsProjectUnit(const AIndex: ISymbolIndex; const AName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>ALocation ist ein Typ oder eine Methode namens AName.</summary>
    function Fits(const ALocation: TSymbolLocation; const AName: string): Boolean;
    /// <summary>Die erste Projekt-Unit namens AName.</summary>
    function FindUnit(const AName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>Das Symbol AName (Typ oder „Typ.Methode“) in seiner Schreibweise und seine Unit AUnit, wenn genau
    /// eine Projekt-Unit es enthält. Steht sie in mehreren Projekten, zählt wie bei FindUnit das erste.</summary>
    function FindSymbol(const AName: string; out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
  public
    /// <summary>Sammler über AIndexes, der in AUnits und ASymbols schreibt.</summary>
    constructor Create(const AIndexes: TArray<ISymbolIndex>; AUnits, ASymbols: TJSONArray);
    /// <summary>Gibt die Merkliste frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst AName auf; Wiederholungen zählen einmal.</summary>
    procedure Add(const AName: string);
  end;

{ TNameResolver }

constructor TNameResolver.Create(const AIndexes: TArray<ISymbolIndex>; AUnits, ASymbols: TJSONArray);
begin
  inherited Create;
  FIndexes := AIndexes;
  FUnits := AUnits;
  FSymbols := ASymbols;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TNameResolver.Destroy;
begin
  FSeen.Free;
  inherited Destroy;
end;

function TNameResolver.IsProjectUnit(const AIndex: ISymbolIndex; const AName: string; out AUnit: TUnitIndex): Boolean;
begin
  // FindUnit folgt auch Aliasen (WinTypes); gemeint ist nur der genannte Name.
  Result := AIndex.FindUnit(AName, AUnit) and not AUnit.Library_ and SameText(AUnit.UnitName, AName);
end;

function TNameResolver.Fits(const ALocation: TSymbolLocation; const AName: string): Boolean;
begin
  Result := SameText(ALocation.Symbol.QualifiedName, AName) and ((ALocation.Symbol.Kind in cTypeKinds) or
    ((ALocation.Symbol.Container <> '') and (ALocation.Symbol.Kind in cMethodKinds)));
end;

function TNameResolver.FindUnit(const AName: string; out AUnit: TUnitIndex): Boolean;
var
  mIndex: ISymbolIndex;
begin
  for mIndex in FIndexes do
  begin
    if IsProjectUnit(mIndex, AName, AUnit) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TNameResolver.FindSymbol(const AName: string; out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
var
  mIndex: ISymbolIndex;
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
begin
  ASymbol := Default(TIndexSymbol);
  AUnit := Default(TUnitIndex);
  for mIndex in FIndexes do
  begin
    for mLocation in mIndex.FindSymbols(AName.Substring(AName.LastIndexOf('.') + 1)) do
    begin
      if not Fits(mLocation, AName) or not IsProjectUnit(mIndex, mLocation.UnitName, mUnit) then
      begin
        Continue;
      end;
      if (AUnit.UnitName <> '') and not SameText(AUnit.UnitName, mUnit.UnitName) then
      begin
        Exit(False);
      end;
      if AUnit.UnitName = '' then
      begin
        ASymbol := mLocation.Symbol;
        AUnit := mUnit;
      end;
    end;
  end;
  Result := AUnit.UnitName <> '';
end;

procedure TNameResolver.Add(const AName: string);
var
  mSymbol: TIndexSymbol;
  mUnit: TUnitIndex;
  mEntry: TJSONObject;
begin
  if (AName = '') or not FSeen.TryAdd(AnsiLowerCase(AName), True) then
  begin
    Exit;
  end;
  if FindUnit(AName, mUnit) then
  begin
    mEntry := TJSONObject.Create;
    mEntry.AddPair('name', mUnit.UnitName);
    mEntry.AddPair('file', mUnit.FileName);
    FUnits.AddElement(mEntry);
  end;
  if FindSymbol(AName, mSymbol, mUnit) then
  begin
    mEntry := TJSONObject.Create;
    mEntry.AddPair('name', mSymbol.QualifiedName);
    mEntry.AddPair('unit', mUnit.UnitName);
    mEntry.AddPair('file', mUnit.FileName);
    mEntry.AddPair('kind', cKindNames[mSymbol.Kind in cMethodKinds]);
    FSymbols.AddElement(mEntry);
  end;
end;

{ TLspMentionNames }

class function TLspMentionNames.Run(const AArguments: TJSONArray; const AIndexes: TArray<ISymbolIndex>;
  AComplete: Boolean): TJSONObject;
var
  mOptions: TJSONObject;
  mUnits, mSymbols: TJSONArray;
  mResolver: TNameResolver;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mNames := TJsonRead.TrimmedStrings(mOptions, 'names');
  Result := TJSONObject.Create;
  Result.AddPair('complete', TJSONBool.Create(AComplete));
  mUnits := TJSONArray.Create;
  Result.AddPair('units', mUnits);
  mSymbols := TJSONArray.Create;
  Result.AddPair('symbols', mSymbols);
  mResolver := TNameResolver.Create(AIndexes, mUnits, mSymbols);
  try
    for mIndex := 0 to High(mNames) do
    begin
      if mIndex >= cMaxNames then
      begin
        Break;
      end;
      mResolver.Add(mNames[mIndex]);
    end;
  finally
    mResolver.Free;
  end;
end;

end.
