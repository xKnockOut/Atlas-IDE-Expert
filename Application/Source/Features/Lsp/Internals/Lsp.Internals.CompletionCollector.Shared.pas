/// <summary>Gemeinsames des Sammlers der allgemeinen Vervollständigung (#3901): Strafpunkte, Höchstzahlen, bewertete
/// Einträge und der Kern TCompletionCollectorCore.</summary>
/// <remarks>
/// Gemeinsames des Sammlers der allgemeinen Vervollständigung (#3901): Strafpunkte und Höchstzahlen, bewertete
/// Einträge und der Kern TCompletionCollectorCore mit Anfrage, Kontext und Liste, den die Teil-Units brauchen.
/// Bindet weder die Fassade Lsp.Internals.CompletionCollector noch ihre Teile ein.</remarks>
unit Lsp.Internals.CompletionCollector.Shared;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract;

const
  /// <summary>Abzüge vom Trefferwert, die die Gruppenreihenfolge festlegen: eingebunden vor
  /// Schlüsselwörtern vor Projekt-Import vor Bibliotheks-Import vor nicht verfügbaren Einträgen.</summary>
  cPenaltyKeyword = 50;
  cPenaltyProjectImport = 100;
  cPenaltyLibraryImport = 200;
  /// <summary>Namen aus dem Namensindex der Bibliothek (#4020): hinter Index und Typen der IDE; RTL, VCL und FMX vor
  /// fremden Komponenten.</summary>
  cPenaltyLibraryName = 300;
  cPenaltyComponentName = 350;
  cPenaltyUnavailable = 500;
  /// <summary>Typen im Index (#31: Filter nach "class(", ":", "is", "as").</summary>
  cIndexTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
  /// <summary>Höchstzahl der Einträge einer Antwort (TLspCompletion.cMaxItems).</summary>
  cCompletionMaxItems = 1000;
  /// <summary>Höchstzahl der Vorschläge aus nicht eingebundenen Units (TLspCompletion.cMaxImportItems).</summary>
  cCompletionMaxImportItems = 200;
  /// <summary>So viele Zeichen muss der Name haben, bevor nicht eingebundene Units mitsuchen.</summary>
  cCompletionMinImportPrefix = 2;

type
  /// <summary>Vorfilter für Kandidaten und Symbole aus anderen Units (#465: nur Attributklassen).</summary>
  TCompletionAdmitFunc = reference to function(const ASymbol: TResolvedSymbol): Boolean;

  TScoredItem = record
    Item: TCompletionItem;
    Score: Integer;
    Order: Integer;
  end;

  TScoredItemComparer = class(TInterfacedObject, IComparer<TScoredItem>)
  public
    /// <summary>Höhere Punktzahl zuerst, bei Gleichstand die Reihenfolge der Gültigkeitsbereiche (Order
    /// aufsteigend).</summary>
    function Compare(const Left, Right: TScoredItem): Integer;
  end;

  /// <summary>Zustand des Sammlers, den die Teil-Units lesen; TCompletionCollector füllt ihn.</summary>
  TCompletionCollectorCore = class abstract
  protected
    // Nicht besessen.
    FRequest: TCompletionRequest;
    FContext: TCompletionContext;
    FExpected: string;
    FOwnUnit: string;
    FList: TList<TScoredItem>;
    // Gestaffelt (#616): Namen der schon gesendeten Einträge.
    FSentNames: TDictionary<string, Boolean>;
    FImportsCapped: Boolean;
    // Typkonvertierung (#490): Grundtyp nach Aliasen und Aufzählungstypen je Typname.
    FBaseTypes: TDictionary<string, string>;
    FUsed: TArray<string>;
    FUsedReady: Boolean;
    FAdmit: TCompletionAdmitFunc;
    FImportType: TResolvedSymbol;
    // Framework des Projekts für die Vorschläge aus anderen Units (#3503); erst beim ersten Bedarf ermittelt.
    FFramework: TUnitFramework;
    FFrameworkKnown: Boolean;
    /// <summary>Antworten von LibraryUnitUsable je Unit (klein).</summary>
    FUsable: TDictionary<string, Boolean>;
  public
    /// <summary>Leerer Sammler; Anfrage und Kontext setzt die abgeleitete Klasse. Der Destruktor gibt die Listen
    /// frei.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ein Eintrag AName; Quelle (FileName, SelectionRange) und Merkmale aus ASymbol, dessen Name ''
    /// „kein Symbol“ bedeutet (Schlüsselwörter, Units). False, wenn AName nicht zum Getippten passt.</summary>
    function Add(const AName, ADetail: string; AKind: Integer; const ASymbol: TResolvedSymbol): Boolean; overload;
    /// <summary>Wie oben, APenalty vom Trefferwert abgezogen.</summary>
    function Add(const AName, ADetail: string; AKind, APenalty: Integer;
      const ASymbol: TResolvedSymbol): Boolean; overload;
    /// <summary>Wie oben, mit weiteren Änderungen beim Annehmen (uses-Eintrag).</summary>
    function Add(const AName, ADetail: string; AKind, APenalty: Integer; const ASymbol: TResolvedSymbol;
      const AEdits: TArray<TTextEdit>): Boolean; overload; virtual; abstract;
    /// <summary>Passt die Unit AUnitName zum Framework des Projekts (keine FMX-Units im VCL-Projekt)?</summary>
    function UnitFits(const AUnitName: string): Boolean;
    /// <summary>Findet der Compiler die Bibliotheks-Unit AUnitName (TCompletionRequest.UnitUsable)? Sonst wäre ihr
    /// uses-Eintrag gleich ein Fehler. Die Frage kann Ordner durchsuchen: erst stellen, wenn der Eintrag sonst
    /// erschiene.</summary>
    function LibraryUnitUsable(const AUnitName: string): Boolean;
    /// <summary>Lässt der Vorfilter von SetAdmit ASymbol aus AUnitInfo zu? Ohne Vorfilter immer.</summary>
    function Admits(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Units aus den uses der Datei; beim ersten Bedarf ermittelt (#490).</summary>
    function UsedUnits: TArray<string>;
    /// <summary>Anfrage, Kontext am Cursor, erwarteter Typ ('' ohne) und Name der eigenen Unit, für die Teile des
    /// Sammlers.</summary>
    property Request: TCompletionRequest read FRequest;
    /// <summary>Kontext am Cursor (was vervollständigt wird).</summary>
    property Context: TCompletionContext read FContext;
    /// <summary>Erwarteter Typ an der Cursorstelle; '' ohne Erwartung.</summary>
    property Expected: string read FExpected;
    /// <summary>Name der Unit, in der vervollständigt wird.</summary>
    property OwnUnit: string read FOwnUnit;
    /// <summary>Bewertete Einträge der laufenden Stufe (gleichnamige Varianten, #475).</summary>
    property Items: TList<TScoredItem> read FList;
    /// <summary>Grundtyp je Typname (klein geschrieben) für die Typkonvertierung (#490).</summary>
    property BaseTypes: TDictionary<string, string> read FBaseTypes;
    /// <summary>Indexsymbol des gerade geprüften Imports (#3233); Empty außerhalb.</summary>
    property ImportType: TResolvedSymbol read FImportType write FImportType;
    /// <summary>Vorschläge aus anderen Units auf cCompletionMaxImportItems gekappt.</summary>
    property ImportsCapped: Boolean read FImportsCapped write FImportsCapped;
  end;

/// <summary>Eintrag aus dem nächsten Gültigkeitsbereich: lokal, Parameter, eigenes Mitglied (nicht geerbt)
/// oder eigene Unit; solche Einträge fallen beim Kürzen auf MaxItems nie heraus.</summary>
function IsNearItem(const AItem: TCompletionItem): Boolean;

/// <summary>Namen der Liste und der schon gesendeten Einträge, groß geschrieben. Der Aufrufer gibt frei.
/// </summary>
function KnownNames(ACollector: TCompletionCollectorCore): TDictionary<string, Boolean>;

/// <summary>Passt die Symbolart AKind zum Filter der Anfrage (an Typpositionen nur Typen)?</summary>
function KindAllowed(ACollector: TCompletionCollectorCore; AKind: TIndexSymbolKind): Boolean;

implementation

uses
  Atlas.Common.Pascal.UsesClauses;

function IsNearItem(const AItem: TCompletionItem): Boolean;
begin
  Result := (AItem.Scope in [1, 2, 4]) or ((AItem.Scope = 3) and (AItem.Depth = 0));
end;

{ TScoredItemComparer }

function TScoredItemComparer.Compare(const Left, Right: TScoredItem): Integer;
begin
  // Höhere Punktzahl zuerst, sonst Reihenfolge der Gültigkeitsbereiche.
  if Left.Score <> Right.Score then
  begin
    Result := Right.Score - Left.Score;
  end
  else
  begin
    Result := Left.Order - Right.Order;
  end;
end;

{ TCompletionCollectorCore }

constructor TCompletionCollectorCore.Create;
begin
  inherited Create;
  FBaseTypes := TDictionary<string, string>.Create;
  FSentNames := TDictionary<string, Boolean>.Create;
  FUsable := TDictionary<string, Boolean>.Create;
  FList := TList<TScoredItem>.Create(TScoredItemComparer.Create);
end;

destructor TCompletionCollectorCore.Destroy;
begin
  FList.Free;
  FUsable.Free;
  FSentNames.Free;
  FBaseTypes.Free;
  inherited;
end;

function TCompletionCollectorCore.Add(const AName, ADetail: string; AKind: Integer;
  const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := Add(AName, ADetail, AKind, 0, ASymbol, nil);
end;

function TCompletionCollectorCore.Add(const AName, ADetail: string; AKind, APenalty: Integer;
  const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := Add(AName, ADetail, AKind, APenalty, ASymbol, nil);
end;

function TCompletionCollectorCore.UnitFits(const AUnitName: string): Boolean;
begin
  if not FFrameworkKnown then
  begin
    FFrameworkKnown := True;
    FFramework := TUnitFramework.Unknown;
    // completion.showFmxUnits an: alle Units, wie bei den gleichnamigen Varianten.
    if (FRequest.Tree <> nil) and not FRequest.Settings.ShowFmxUnits then
    begin
      FFramework := TUnitFrameworks.OfProject(TPascalUses.UsedUnits(FRequest.Tree.Tokens), FRequest.Index);
    end;
  end;
  Result := TUnitFrameworks.Fits(AUnitName, FFramework);
end;

function TCompletionCollectorCore.LibraryUnitUsable(const AUnitName: string): Boolean;
var
  mKey: string;
begin
  if not Assigned(FRequest.UnitUsable) then
  begin
    Exit(True);
  end;
  mKey := LowerCase(AUnitName);
  if not FUsable.TryGetValue(mKey, Result) then
  begin
    Result := FRequest.UnitUsable(AUnitName);
    FUsable.Add(mKey, Result);
  end;
end;

function TCompletionCollectorCore.Admits(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
begin
  Result := not Assigned(FAdmit) or FAdmit(TResolvedSymbol.FromIndex(AUnitInfo, ASymbol));
end;

function TCompletionCollectorCore.UsedUnits: TArray<string>;
begin
  if not FUsedReady then
  begin
    FUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    FUsedReady := True;
  end;
  Result := FUsed;
end;

function KnownNames(ACollector: TCompletionCollectorCore): TDictionary<string, Boolean>;
var
  mExisting: TScoredItem;
  mName: string;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mExisting in ACollector.FList do
  begin
    Result.AddOrSetValue(UpperCase(mExisting.Item.Name), True);
  end;
  for mName in ACollector.FSentNames.Keys do
  begin
    Result.AddOrSetValue(mName, True);
  end;
end;

function KindAllowed(ACollector: TCompletionCollectorCore; AKind: TIndexSymbolKind): Boolean;
begin
  Result := (ACollector.Context.Filter <> TCompletionFilter.Types) or (AKind in cIndexTypeKinds);
end;

end.
