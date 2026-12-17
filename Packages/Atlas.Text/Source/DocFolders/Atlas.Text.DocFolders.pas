/// <summary>Ordneransicht der Atlas-Doku (#3885): Units mit der Zahl ihrer (dokumentierten) Deklarationen als Baum nach
/// Ordnern, für Plugin-Fenster und Doku-Webseite des Servers.</summary>
/// <remarks>
/// Ordneransicht der Atlas-Doku (#3885), gemeinsam für das Fenster „Atlas-Doku“ im Plugin und die Doku-Webseite des
/// Servers: aus den Units (Name, Datei, Zahl der Deklarationen, davon dokumentiert) die Ordner unter dem gemeinsamen
/// Ordner aller Dateien, darunter die Units. "/" und "\" gelten gleich, Ordnernamen ohne Groß-/Kleinschreibung. Ein
/// Ordner ohne eigene Units mit genau einem Unterordner verschmilzt mit ihm ("Source/Debug"). Zahlen der Ordner sind
/// die Summen der Units darunter; Units ohne Datei stehen zuletzt in einem eigenen Ordner (NoFolder). Ergebnis ist eine
/// flache Liste in Baumreihenfolge: je Ebene erst die Ordner nach Namen, dann die Units in der Reihenfolge der Eingabe.
/// Der Unit-Name darf gekürzt erscheinen (ShortName): ohne die Teile, die alle Units des Ordners vorn gemeinsam haben
/// (bei nur einer Unit im Ordner alle Units überhaupt); der letzte Teil bleibt immer.</remarks>
unit Atlas.Text.DocFolders;

interface

type
  /// <summary>Unit der Eingabe; FileName '' = ohne bekannte Datei.</summary>
  TDocFolderUnit = record
    Name: string;
    FileName: string;
    Total: Integer;
    Documented: Integer;
  end;

  /// <summary>Ordner oder Unit der Ordneransicht.</summary>
  TDocFolderNode = record
    /// <summary>Stelle des Ordners darüber in der Ergebnisliste; -1 = oberste Ebene.</summary>
    Parent: Integer;
    /// <summary>Ebene ab 0.</summary>
    Depth: Integer;
    IsFolder: Boolean;
    /// <summary>Ordner der Units ohne Datei; Name ist dann '' (den Text wählt die Ansicht).</summary>
    NoFolder: Boolean;
    /// <summary>Ordner: Name, zusammengefasst mit "/"; Unit: voller Name.</summary>
    Name: string;
    /// <summary>Unit: gekürzter Name mit "…" vorn (oder der volle); Ordner: wie Name.</summary>
    ShortName: string;
    /// <summary>Ordner: Pfad unter dem gemeinsamen Ordner mit "/", eindeutig; Unit und NoFolder: ''.</summary>
    Path: string;
    /// <summary>Unit: Stelle in der Eingabe; Ordner: -1.</summary>
    UnitIndex: Integer;
    Total: Integer;
    Documented: Integer;
    /// <summary>Anteil dokumentierter Deklarationen 0..100 auf eine Stelle; ohne Deklarationen 100.</summary>
    function Percent: Double;
    /// <summary>Alles dokumentiert (auch ohne Deklarationen).</summary>
    function Complete: Boolean;
  end;

  TDocFolders = class
  public const
    cEllipsis = '…';
  public
    /// <summary>Ordneransicht zu AUnits. AOnlyUndocumented lässt vollständig dokumentierte Units und Ordner weg; die
    /// Zahlen der Ordner zählen weiter alle Units darunter.</summary>
    class function Build(const AUnits: TArray<TDocFolderUnit>; AOnlyUndocumented: Boolean): TArray<TDocFolderNode>;
      static;
    /// <summary>Ordner der Datei AFileName mit "/" ohne führendes "/" bzw. "./"; '' ohne Ordner.</summary>
    class function FolderOf(const AFileName: string): string; static;
    /// <summary>Anteil wie der Server ihn rechnet: 0..100 auf eine Stelle, ohne Deklarationen 100.</summary>
    class function Percent(ADocumented, ATotal: Integer): Double; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

type
  TFolderEntry = record
    Name: string;
    Path: string;
    Subs: TArray<Integer>;
    Units: TArray<Integer>;
    Total: Integer;
    Documented: Integer;
  end;

  /// <summary>Baut die Ordneransicht in einem Durchgang; nur für TDocFolders.Build.</summary>
  TFolderBuilder = class
  private
    FUnits: TArray<TDocFolderUnit>;
    FOnlyUndocumented: Boolean;
    FFolders: TArray<TFolderEntry>;
    FCount: Integer;
    FKeys: TDictionary<string, Integer>;
    FNodes: TList<TDocFolderNode>;
    /// <summary>Gemeinsamer Namensanfang aller Units (Zahl der Teile) für Ordner mit nur einer Unit.</summary>
    FAllHead: Integer;
    function NewFolder(const AName, APath: string): Integer;
    function FolderFor(const ASegments: TArray<string>; AFirst: Integer): Integer;
    procedure Place;
    procedure Compact(AIndex: Integer);
    procedure Sum(AIndex: Integer);
    procedure SortSubs(AIndex: Integer);
    function AddFolderNode(AIndex, AParent, ADepth: Integer; ANoFolder: Boolean): Integer;
    procedure Emit(AIndex, AParent, ADepth: Integer);
    procedure EmitUnits(AIndex, AParent, ADepth: Integer);
  public
    constructor Create(const AUnits: TArray<TDocFolderUnit>; AOnlyUndocumented: Boolean);
    destructor Destroy; override;
    function Run: TArray<TDocFolderNode>;
  end;

const
  cRoot = 0;
  /// <summary>Zweiter fester Ordner: Units ohne Datei.</summary>
  cNoFolder = 1;
  /// <summary>Platz für so viele Ordner mehr, wenn die Tabelle voll ist (verdoppelt sich zusätzlich).</summary>
  cFolderGrowth = 16;
  cDotSlash = './';

function Segments(const APath: string): TArray<string>;
begin
  Result := nil;
  if APath <> '' then
  begin
    Result := APath.Split(['/']);
  end;
end;

/// <summary>Zahl der vorderen Teile, die AHeads alle gemeinsam haben (ohne Groß-/Kleinschreibung).</summary>
function CommonCount(const AHeads: TArray<TArray<string>>): Integer;
var
  mHead: TArray<string>;
  mIndex: Integer;
begin
  if Length(AHeads) = 0 then
  begin
    Exit(0);
  end;
  Result := Length(AHeads[0]);
  for mHead in AHeads do
  begin
    if Length(mHead) < Result then
    begin
      Result := Length(mHead);
    end;
    for mIndex := 0 to Result - 1 do
    begin
      if not SameText(mHead[mIndex], AHeads[0][mIndex]) then
      begin
        Result := mIndex;
        Break;
      end;
    end;
  end;
end;

/// <summary>Teile des Unit-Namens ohne den letzten: Nur sie dürfen beim Kürzen wegfallen.</summary>
function NameHead(const AName: string): TArray<string>;
begin
  Result := AName.Split(['.']);
  SetLength(Result, Length(Result) - 1);
end;

/// <summary>Gemeinsamer Namensanfang der Units AIndexes in AUnits (Zahl der Teile).</summary>
function CommonHead(const AUnits: TArray<TDocFolderUnit>; const AIndexes: TArray<Integer>): Integer;
var
  mHeads: TArray<TArray<string>>;
  mIndex: Integer;
begin
  mHeads := nil;
  SetLength(mHeads, Length(AIndexes));
  for mIndex := 0 to High(AIndexes) do
  begin
    mHeads[mIndex] := NameHead(AUnits[AIndexes[mIndex]].Name);
  end;
  Result := CommonCount(mHeads);
end;

function ShortUnitName(const AName: string; AHead: Integer): string;
var
  mParts: TArray<string>;
begin
  if AHead <= 0 then
  begin
    Exit(AName);
  end;
  mParts := AName.Split(['.']);
  Result := TDocFolders.cEllipsis + string.Join('.', Copy(mParts, AHead, MaxInt));
end;

{ TDocFolderNode }

function TDocFolderNode.Percent: Double;
begin
  Result := TDocFolders.Percent(Documented, Total);
end;

function TDocFolderNode.Complete: Boolean;
begin
  Result := Documented >= Total;
end;

{ TFolderBuilder }

constructor TFolderBuilder.Create(const AUnits: TArray<TDocFolderUnit>; AOnlyUndocumented: Boolean);
begin
  inherited Create;
  FUnits := AUnits;
  FOnlyUndocumented := AOnlyUndocumented;
  FKeys := TDictionary<string, Integer>.Create;
  FNodes := TList<TDocFolderNode>.Create;
end;

destructor TFolderBuilder.Destroy;
begin
  FNodes.Free;
  FKeys.Free;
  inherited Destroy;
end;

function TFolderBuilder.NewFolder(const AName, APath: string): Integer;
begin
  if FCount = Length(FFolders) then
  begin
    SetLength(FFolders, FCount + FCount + cFolderGrowth);
  end;
  Result := FCount;
  FFolders[Result] := Default(TFolderEntry);
  FFolders[Result].Name := AName;
  FFolders[Result].Path := APath;
  Inc(FCount);
end;

function TFolderBuilder.FolderFor(const ASegments: TArray<string>; AFirst: Integer): Integer;
var
  mIndex, mChild: Integer;
  mPath: string;
begin
  Result := cRoot;
  for mIndex := AFirst to High(ASegments) do
  begin
    mPath := string.Join('/', Copy(ASegments, AFirst, mIndex - AFirst + 1));
    if not FKeys.TryGetValue(UpperCase(mPath), mChild) then
    begin
      mChild := NewFolder(ASegments[mIndex], mPath);
      FKeys.Add(UpperCase(mPath), mChild);
      FFolders[Result].Subs := FFolders[Result].Subs + [mChild];
    end;
    Result := mChild;
  end;
end;

procedure TFolderBuilder.Place;
var
  mFolders: TArray<TArray<string>>;
  mWithFile: TArray<TArray<string>>;
  mIndex, mCommon, mFolder, mCount: Integer;
begin
  mFolders := nil;
  SetLength(mFolders, Length(FUnits));
  mWithFile := nil;
  SetLength(mWithFile, Length(FUnits));
  mCount := 0;
  for mIndex := 0 to High(FUnits) do
  begin
    mFolders[mIndex] := Segments(TDocFolders.FolderOf(FUnits[mIndex].FileName));
    if FUnits[mIndex].FileName <> '' then
    begin
      mWithFile[mCount] := mFolders[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(mWithFile, mCount);
  mCommon := CommonCount(mWithFile);
  for mIndex := 0 to High(FUnits) do
  begin
    mFolder := cNoFolder;
    if FUnits[mIndex].FileName <> '' then
    begin
      mFolder := FolderFor(mFolders[mIndex], mCommon);
    end;
    FFolders[mFolder].Units := FFolders[mFolder].Units + [mIndex];
  end;
end;

procedure TFolderBuilder.Compact(AIndex: Integer);
var
  mPos, mChild, mOnly: Integer;
begin
  for mPos := 0 to High(FFolders[AIndex].Subs) do
  begin
    mChild := FFolders[AIndex].Subs[mPos];
    while (Length(FFolders[mChild].Units) = 0) and (Length(FFolders[mChild].Subs) = 1) do
    begin
      mOnly := FFolders[mChild].Subs[0];
      FFolders[mOnly].Name := FFolders[mChild].Name + '/' + FFolders[mOnly].Name;
      mChild := mOnly;
    end;
    FFolders[AIndex].Subs[mPos] := mChild;
    Compact(mChild);
  end;
end;

procedure TFolderBuilder.Sum(AIndex: Integer);
var
  mSub, mUnit: Integer;
begin
  for mSub in FFolders[AIndex].Subs do
  begin
    Sum(mSub);
    Inc(FFolders[AIndex].Total, FFolders[mSub].Total);
    Inc(FFolders[AIndex].Documented, FFolders[mSub].Documented);
  end;
  for mUnit in FFolders[AIndex].Units do
  begin
    Inc(FFolders[AIndex].Total, FUnits[mUnit].Total);
    Inc(FFolders[AIndex].Documented, FUnits[mUnit].Documented);
  end;
  SortSubs(AIndex);
end;

procedure TFolderBuilder.SortSubs(AIndex: Integer);
var
  mFolders: TArray<TFolderEntry>;
begin
  mFolders := FFolders;
  // Nach Namen ohne Groß-/Kleinschreibung, bei Gleichstand eindeutig (Sort ist nicht stabil).
  TArray.Sort<Integer>(FFolders[AIndex].Subs, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareText(mFolders[ALeft].Name, mFolders[ARight].Name);
      if Result = 0 then
      begin
        Result := CompareStr(mFolders[ALeft].Name, mFolders[ARight].Name);
      end;
    end));
end;

function TFolderBuilder.AddFolderNode(AIndex, AParent, ADepth: Integer; ANoFolder: Boolean): Integer;
var
  mNode: TDocFolderNode;
begin
  mNode := Default(TDocFolderNode);
  mNode.Parent := AParent;
  mNode.Depth := ADepth;
  mNode.IsFolder := True;
  mNode.NoFolder := ANoFolder;
  mNode.Name := FFolders[AIndex].Name;
  mNode.ShortName := mNode.Name;
  mNode.Path := FFolders[AIndex].Path;
  mNode.UnitIndex := -1;
  mNode.Total := FFolders[AIndex].Total;
  mNode.Documented := FFolders[AIndex].Documented;
  FNodes.Add(mNode);
  Result := FNodes.Count - 1;
end;

procedure TFolderBuilder.EmitUnits(AIndex, AParent, ADepth: Integer);
var
  mUnit, mHead: Integer;
  mNode: TDocFolderNode;
begin
  mHead := FAllHead;
  if Length(FFolders[AIndex].Units) > 1 then
  begin
    mHead := CommonHead(FUnits, FFolders[AIndex].Units);
  end;
  for mUnit in FFolders[AIndex].Units do
  begin
    if FOnlyUndocumented and (FUnits[mUnit].Documented >= FUnits[mUnit].Total) then
    begin
      Continue;
    end;
    mNode := Default(TDocFolderNode);
    mNode.Parent := AParent;
    mNode.Depth := ADepth;
    mNode.Name := FUnits[mUnit].Name;
    mNode.ShortName := ShortUnitName(mNode.Name, mHead);
    mNode.UnitIndex := mUnit;
    mNode.Total := FUnits[mUnit].Total;
    mNode.Documented := FUnits[mUnit].Documented;
    FNodes.Add(mNode);
  end;
end;

procedure TFolderBuilder.Emit(AIndex, AParent, ADepth: Integer);
var
  mSub: Integer;
begin
  for mSub in FFolders[AIndex].Subs do
  begin
    if FOnlyUndocumented and (FFolders[mSub].Documented >= FFolders[mSub].Total) then
    begin
      Continue;
    end;
    Emit(mSub, AddFolderNode(mSub, AParent, ADepth, False), ADepth + 1);
  end;
  EmitUnits(AIndex, AParent, ADepth);
end;

function TFolderBuilder.Run: TArray<TDocFolderNode>;
var
  mAll: TArray<Integer>;
  mIndex: Integer;
begin
  NewFolder('', '');
  NewFolder('', '');
  Place;
  Compact(cRoot);
  Sum(cRoot);
  Sum(cNoFolder);
  mAll := nil;
  SetLength(mAll, Length(FUnits));
  for mIndex := 0 to High(mAll) do
  begin
    mAll[mIndex] := mIndex;
  end;
  FAllHead := CommonHead(FUnits, mAll);
  Emit(cRoot, -1, 0);
  if (Length(FFolders[cNoFolder].Units) > 0) and
    not (FOnlyUndocumented and (FFolders[cNoFolder].Documented >= FFolders[cNoFolder].Total)) then
  begin
    EmitUnits(cNoFolder, AddFolderNode(cNoFolder, -1, 0, True), 1);
  end;
  Result := FNodes.ToArray;
end;

{ TDocFolders }

class function TDocFolders.Build(const AUnits: TArray<TDocFolderUnit>;
  AOnlyUndocumented: Boolean): TArray<TDocFolderNode>;
var
  mBuilder: TFolderBuilder;
begin
  mBuilder := TFolderBuilder.Create(AUnits, AOnlyUndocumented);
  try
    Result := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

class function TDocFolders.FolderOf(const AFileName: string): string;
var
  mSlash: Integer;
begin
  Result := AFileName.Replace('\', '/');
  while Result.StartsWith(cDotSlash) do
  begin
    Result := Copy(Result, Length(cDotSlash) + 1, MaxInt);
  end;
  while Result.StartsWith('/') do
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
  mSlash := Result.LastIndexOf('/');
  if mSlash < 0 then
  begin
    Exit('');
  end;
  Result := Copy(Result, 1, mSlash);
end;

class function TDocFolders.Percent(ADocumented, ATotal: Integer): Double;
begin
  if ATotal <= 0 then
  begin
    Exit(100);
  end;
  Result := Round(ADocumented * 1000 / ATotal) / 10;
end;

end.
