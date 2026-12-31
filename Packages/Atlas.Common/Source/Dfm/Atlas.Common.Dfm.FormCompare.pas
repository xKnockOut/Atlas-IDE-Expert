/// <summary>Vergleich zweier Fassungen einer Formulardatei nach Komponenten (#2583): neu, entfernt, umbenannt,
/// verschoben, Eigenschaften vorher/nachher, Kollektionen je Eintrag und Binärdaten nach Größe.</summary>
/// <remarks>
/// Vergleich zweier Fassungen derselben Formulardatei (.dfm/.fmx) auf Ebene der Komponenten (#2583), ohne VCL und
/// Windows, damit IDE, Server und Kommandozeile ihn nutzen können. Beide Fassungen liest TDfmParser, binäre
/// Formulare (TPF0) also über die Umwandlung in Text.
///
/// - Komponenten werden über ihren Namen zugeordnet, zuerst unter denselben Eltern, dann in der ganzen Datei
///   (verschoben). In Inline-Rahmen steht der Rahmen davor (Frame1.Button1), weil zwei Rahmen derselben Klasse gleich
///   benannte Objekte enthalten. Rahmen aus dem Vorfahr und Rahmen in Rahmen schreibt Delphi als inherited: Kommt ein
///   Name mehrfach vor, stehen deshalb die Eltern davor (Frame1.Edit1).
/// - Objekte ohne Namen (object TLabel) werden unter denselben Eltern zuerst über gleichen Inhalt zugeordnet, dann nach
///   Ähnlichkeit und zuletzt nach der Reihenfolge.
/// - Die Reihenfolge der Objekte zählt nicht: umsortierte Objekte ohne inhaltliche Änderung ergeben keine Zeile.
/// - Umbenannt heißt: gleiche Klasse, gleiche Eltern, anderer Name und mindestens die Hälfte der Eigenschaften
///   gleich. Sonst bleiben "entfernt" und "neu" zwei Zeilen.
/// - Unterobjekte einer neuen oder entfernten Komponente erscheinen nicht eigens.
/// - Kollektionen (Columns, Items) werden je Index verglichen (Columns[2].Width).
/// - Binärdaten ({..}) erscheinen als geändert mit der Größe in Bytes, nicht als Hex.
/// - Werte stehen lesbar da (Atlas.Common.Dfm.Internals.FormValues): 'Löschen' statt 'L'#246'schen'; Gleitkommawerte vergleicht
///   der Wert, nicht die Schreibweise.
/// - Geerbte Objekte (inherited) speichern nur Abweichungen vom Vorfahr; verglichen werden die gespeicherten
///   Werte.</remarks>
unit Atlas.Common.Dfm.FormCompare;

interface

uses
  Atlas.Common.Dfm.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung: Komponente neu, entfernt, umbenannt, in andere Eltern verschoben, Klasse oder
  /// Art (object/inherited/inline) geändert; Eigenschaft neu, entfernt oder geändert.</summary>
  TFormChangeKind = (Added, Removed, Renamed, Moved, TypeChanged, PropertyAdded, PropertyRemoved, PropertyChanged);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile des Vergleichs: Komponente · Eigenschaft · vorher · nachher.</summary>
  TFormChange = record
    /// <summary>Was sich geändert hat.</summary>
    Kind: TFormChangeKind;
    /// <summary>Name der Komponente in der neuen Fassung (bei Removed in der alten), in Inline-Rahmen und bei
    /// mehrfachen Namen mit dem Rahmen bzw. den Eltern davor (Frame1.Button1).</summary>
    Component: string;
    /// <summary>Klasse der Komponente, z. B. TButton.</summary>
    TypeName: string;
    /// <summary>object, inherited oder inline.</summary>
    ObjectKind: TDfmObjectKind;
    /// <summary>Name der Eltern (beim Formular selbst leer).</summary>
    Parent: string;
    /// <summary>Eigenschaft, in Kollektionen mit Index (Columns[2].Width); leer bei Änderungen der
    /// Komponente.</summary>
    PropertyName: string;
    /// <summary>Wert vorher (bei Renamed der alte Name, bei Moved die alten Eltern, bei TypeChanged "object
    /// TEdit"), zum Lesen aufbereitet; leer bei neuen Eigenschaften und Binärdaten.</summary>
    OldValue: string;
    /// <summary>Wert nachher, entsprechend OldValue.</summary>
    NewValue: string;
    /// <summary>Ereigniszuordnung wie OnClick.</summary>
    IsEvent: Boolean;
    /// <summary>Reine Position oder Größe (Left, Top, Width, Height, Explicit*, ClientWidth ...).</summary>
    IsPosition: Boolean;
    /// <summary>Binärdaten ({..}); dann stehen die Größen in OldDataSize und NewDataSize.</summary>
    IsData: Boolean;
    /// <summary>Größe der Binärdaten vorher in Bytes; 0 ohne.</summary>
    OldDataSize: Integer;
    /// <summary>Größe der Binärdaten nachher in Bytes; 0 ohne.</summary>
    NewDataSize: Integer;
  end;

  /// <summary>Einstieg: vergleicht zwei Fassungen einer Formulardatei.</summary>
  TFormCompare = class
  public
    /// <summary>Änderungen von AOldText nach ANewText (Text oder binär): zuerst in der Reihenfolge der neuen
    /// Fassung, dann die entfernten Komponenten; leer bei gleichem Inhalt.</summary>
    class function Compare(const AOldText, ANewText: string): TArray<TFormChange>; static;
    /// <summary>Wie Compare; False ohne Änderungen, wenn sich eine Fassung nicht als Formular lesen lässt
    /// (abgeschnitten, beschädigt, Zeiger von Git LFS). Leerer Text heißt: Die Fassung gibt es nicht.</summary>
    class function TryCompare(const AOldText, ANewText: string; out AChanges: TArray<TFormChange>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Dfm.Internals.FormValues;

const
  /// <summary>Eigenschaften, die nur Position oder Größe beschreiben (VCL und FMX).</summary>
  cPositionNames: array[0..13] of string = ('Left', 'Top', 'Width', 'Height', 'ExplicitLeft', 'ExplicitTop',
    'ExplicitWidth', 'ExplicitHeight', 'ClientWidth', 'ClientHeight', 'Position.X', 'Position.Y', 'Size.Width',
    'Size.Height');
  /// <summary>Schlüsselwort je Objektart, wie in der Datei.</summary>
  cKeywords: array[TDfmObjectKind] of string = ('object', 'inherited', 'inline', 'item');

type
  /// <summary>Komponente einer Fassung mit Schlüssel, Eltern, Unterobjekten und zugeordneter Komponente der anderen
  /// Fassung.</summary>
  TCompareEntry = class
  private
    FObject: TDfmObject;
    FName: string;
    FKey: string;
    FParent: TCompareEntry;
    FMatch: TCompareEntry;
    FChildren: TList<TCompareEntry>;
    /// <summary>Namen der Eigenschaften in Großbuchstaben, erst zum Suchen ähnlicher Komponenten gebildet.</summary>
    FNames: TArray<string>;
    /// <summary>Werte zu FNames.</summary>
    FValues: TArray<TDfmComparableValue>;
    /// <summary>Bildet FNames und FValues einmal.</summary>
    procedure Prepare;
    /// <summary>Stelle der Eigenschaft AName (Großbuchstaben), zuerst an AHint gesucht; -1 ohne.</summary>
    function IndexOf(const AName: string; AHint: Integer): Integer;
  public
    /// <summary>Komponente zu AObject; AParent ist nil direkt unter dem Formular.</summary>
    constructor Create(AObject: TDfmObject; const AName: string; AParent: TCompareEntry);
    /// <summary>Gibt die Liste der Unterobjekte frei, nicht die Unterobjekte.</summary>
    destructor Destroy; override;
    /// <summary>Anzahl der Eigenschaften, die AOther mit gleichem Wert hat.</summary>
    function SharedWith(AOther: TCompareEntry): Integer;
    /// <summary>Zahl der Eigenschaften der Komponente mit den meisten: dieser oder AOther.</summary>
    function MostProperties(AOther: TCompareEntry): Integer;
    /// <summary>Hat das Objekt keinen Namen (object TLabel)?</summary>
    function IsNameless: Boolean;
    /// <summary>Objekt der Datei; gehört dem Dokument. Nil beim obersten Eintrag einer fehlenden Fassung.</summary>
    property Obj: TDfmObject read FObject;
    /// <summary>Name, in Inline-Rahmen mit dem Rahmen davor; in geerbten Rahmen nicht eindeutig.</summary>
    property Name: string read FName;
    /// <summary>Anzeigename: Name, bei mehrfachen Namen mit den Eltern davor.</summary>
    property Key: string read FKey write FKey;
    /// <summary>Eltern; nil direkt unter dem Formular.</summary>
    property Parent: TCompareEntry read FParent;
    /// <summary>Unterobjekte in Dateireihenfolge.</summary>
    property Children: TList<TCompareEntry> read FChildren;
    /// <summary>Gegenstück der anderen Fassung; nil ohne.</summary>
    property Match: TCompareEntry read FMatch write FMatch;
  end;

  /// <summary>Objekte einer Fassung in Dateireihenfolge.</summary>
  TCompareSide = class
  private
    FEntries: TObjectList<TCompareEntry>;
    FTop: TCompareEntry;
    FRoot: TDfmObject;
    /// <summary>Nimmt die Unterobjekte von AObject auf (ohne Kollektionseinträge) und hängt sie an AOwner;
    /// AParent ist nil direkt unter dem Formular.</summary>
    procedure Collect(AObject: TDfmObject; const AScope: string; AOwner, AParent: TCompareEntry);
    /// <summary>Bildet die Anzeigenamen: mehrfach vorkommenden Namen stehen die Eltern voran, Objekte ohne Namen
    /// heißen nach Klasse und Stelle unter den Eltern (Form1.TLabel[0]).</summary>
    procedure AssignKeys;
  public
    /// <summary>Liest alle Komponenten unter ARoot; ARoot darf nil sein.</summary>
    constructor Create(ARoot: TDfmObject);
    /// <summary>Gibt die Einträge frei, nicht die Objekte.</summary>
    destructor Destroy; override;
    /// <summary>Noch nicht zugeordnete Komponenten nach Name (Großbuchstaben); nil statt der Komponente, wenn der Name
    /// mehrfach vorkommt. Der Aufrufer gibt das Verzeichnis frei.</summary>
    function UnmatchedByName: TDictionary<string, TCompareEntry>;
    /// <summary>Anzeigename der Eltern von AEntry: Schlüssel der Eltern oder Name des Formulars.</summary>
    function ParentName(AEntry: TCompareEntry): string;
    /// <summary>Alle Komponenten ohne das Formular, Eltern vor Kindern.</summary>
    property Entries: TObjectList<TCompareEntry> read FEntries;
    /// <summary>Eintrag des Formulars selbst mit den obersten Komponenten; steht nicht in Entries.</summary>
    property Top: TCompareEntry read FTop;
    /// <summary>Formular; nil bei unlesbarer Datei.</summary>
    property Root: TDfmObject read FRoot;
  end;

  /// <summary>Vergleicht zwei gelesene Fassungen und sammelt die Zeilen.</summary>
  TFormComparer = class
  private
    FOld: TCompareSide;
    FNew: TCompareSide;
    FChanges: TList<TFormChange>;
    /// <summary>Vorlage für Zeilen der Komponente, deren Eigenschaften gerade verglichen werden.</summary>
    FCurrent: TFormChange;
    /// <summary>Ordnet AOld und ANew einander zu, danach ihre Unterobjekte mit gleichem Namen.</summary>
    procedure Pair(AOld, ANew: TCompareEntry);
    /// <summary>Ordnet Komponenten mit gleichem Namen zu: zuerst unter denselben Eltern, dann in der ganzen
    /// Datei.</summary>
    procedure MatchByName;
    /// <summary>Ordnet Objekte ohne Namen in Dateireihenfolge zu; AEqual: nur solche mit gleichem Inhalt.</summary>
    procedure MatchNameless(AEqual: Boolean);
    /// <summary>Ordnet übrige Komponenten als umbenannt zu, wenn sie ähnlich genug sind.</summary>
    procedure MatchRenamed;
    /// <summary>Unzugeordnete Komponente der neuen Fassung, die AOld am ähnlichsten ist; nil ohne
    /// ausreichende Ähnlichkeit.</summary>
    function RenameCandidate(AOld: TCompareEntry): TCompareEntry;
    /// <summary>Erstes unzugeordnetes Objekt ohne Namen, das zu AOld passt; AEqual: nur mit gleichem Inhalt. Nil
    /// ohne.</summary>
    function NamelessCandidate(AOld: TCompareEntry; AEqual: Boolean): TCompareEntry;
    /// <summary>Ist ANew frei und von gleicher Klasse, Art und gleichen Eltern wie AOld?</summary>
    function IsCandidate(AOld, ANew: TCompareEntry): Boolean;
    /// <summary>Haben AOld und ANew dieselben Eltern (auch umbenannte)?</summary>
    function SameParent(AOld, ANew: TCompareEntry): Boolean;
    /// <summary>Setzt die Vorlage FCurrent auf die Komponente AObject.</summary>
    procedure Start(AObject: TDfmObject; const AComponent, AParent: string);
    /// <summary>Fügt eine Zeile nach der Vorlage FCurrent an.</summary>
    procedure Add(AKind: TFormChangeKind; const AProperty, AOldValue, ANewValue: string);
    /// <summary>Vergleicht das Formular selbst: Name, Klasse, Eigenschaften.</summary>
    procedure CompareRoot;
    /// <summary>Zeilen für eine Komponente der neuen Fassung: neu oder Vergleich mit dem Gegenstück.</summary>
    procedure CompareEntry(ANew: TCompareEntry);
    /// <summary>Umbenannt, verschoben, Klasse und Eigenschaften einer zugeordneten Komponente.</summary>
    procedure CompareMatched(ANew: TCompareEntry);
    /// <summary>Zeilen für entfernte Komponenten, ohne Unterobjekte entfernter Komponenten.</summary>
    procedure ReportRemoved;
    /// <summary>Klasse, Art und Eigenschaften zweier zugeordneter Objekte.</summary>
    procedure CompareObjects(AOld, ANew: TDfmObject);
    /// <summary>Eigenschaften in der Reihenfolge von ANew, dann die nur in AOld; APrefix steht vor den Namen
    /// (Columns[1].).</summary>
    procedure CompareProperties(AOld, ANew: TDfmObject; const APrefix: string);
    /// <summary>Eine Eigenschaft; AOld oder ANew ist nil, wenn sie nur auf einer Seite steht.</summary>
    procedure CompareProperty(AOld, ANew: TDfmObject; const AOldProp, ANewProp: TDfmProperty;
      const APrefix: string);
    /// <summary>Zeile für eine Eigenschaft; Binärdaten mit Größe statt Wert.</summary>
    procedure ReportProperty(AKind: TFormChangeKind; const AName, AOldValue, ANewValue: string);
    /// <summary>Kollektion je Index: gemeinsame Einträge nach Eigenschaften, übrige als ganze Zeile. Eine leere
    /// Kollektion (&lt;&gt;), die nur auf einer Seite steht, ist eine eigene Zeile.</summary>
    procedure CompareCollection(AOld, ANew: TDfmObject; const AOldProp, ANewProp: TDfmProperty;
      const AName: string);
  public
    /// <summary>Sammelt die Komponenten beider Fassungen; die Objekte bleiben im Besitz der Dokumente.</summary>
    constructor Create(AOldRoot, ANewRoot: TDfmObject);
    /// <summary>Gibt die gesammelten Komponenten frei.</summary>
    destructor Destroy; override;
    /// <summary>Ordnet zu und liefert alle Zeilen.</summary>
    function Run: TArray<TFormChange>;
  end;

/// <summary>Eigenschaft, die nur Position oder Größe beschreibt?</summary>
function IsPositionName(const AName: string): Boolean;
var
  mName: string;
begin
  for mName in cPositionNames do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Index der Eigenschaft AName in AObject; -1 ohne.</summary>
function IndexOfProperty(AObject: TDfmObject; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AObject.Properties) do
  begin
    if SameText(AObject.Properties[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Einträge der Kollektion AProp von AObject: Unterobjekte der Art Item innerhalb ihres Werts.</summary>
function CollectionItems(AObject: TDfmObject; const AProp: TDfmProperty): TArray<TDfmObject>;
var
  mChild: TDfmObject;
begin
  Result := nil;
  if AObject = nil then
  begin
    Exit;
  end;
  for mChild in AObject.Children do
  begin
    if (mChild.Kind = TDfmObjectKind.Item) and
      (TTextPosition.Compare(mChild.Range.StartPos, AProp.ValueRange.StartPos) > 0) and
      (TTextPosition.Compare(mChild.Range.StartPos, AProp.ValueRange.EndPos) < 0) then
    begin
      Result := Result + [mChild];
    end;
  end;
end;

function ItemsText(const AItems: TArray<TDfmObject>): string; forward;

/// <summary>Eigenschaften eines Kollektionseintrags als eine Zeile: Name = Wert; Name = Wert. Binärdaten stehen mit
/// ihrer Größe da, auch in Kollektionen des Eintrags.</summary>
function ItemText(AItem: TDfmObject): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
  mValue: string;
begin
  mParts := nil;
  SetLength(mParts, Length(AItem.Properties));
  for mIndex := 0 to High(mParts) do
  begin
    if TDfmFormValue.IsCollection(AItem.Properties[mIndex].Value) then
    begin
      mValue := '<' + ItemsText(CollectionItems(AItem, AItem.Properties[mIndex])) + '>';
    end
    else
    begin
      mValue := TDfmFormValue.DisplayText(AItem.Properties[mIndex].Value).Replace(TDfmFormValue.cLineBreak, ' ');
    end;
    mParts[mIndex] := AItem.Properties[mIndex].Name + ' = ' + mValue;
  end;
  Result := string.Join('; ', mParts);
end;

/// <summary>Mehrere Kollektionseinträge in einer Zeile, mit Komma getrennt.</summary>
function ItemsText(const AItems: TArray<TDfmObject>): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  mTexts := nil;
  SetLength(mTexts, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mTexts[mIndex] := ItemText(AItems[mIndex]);
  end;
  Result := string.Join(', ', mTexts);
end;

/// <summary>Klasse mit Art, z. B. "inherited TEdit".</summary>
function KindAndType(AObject: TDfmObject): string;
begin
  Result := cKeywords[AObject.Kind] + ' ' + AObject.TypeName;
end;

{ TCompareEntry }

constructor TCompareEntry.Create(AObject: TDfmObject; const AName: string; AParent: TCompareEntry);
begin
  inherited Create;
  FObject := AObject;
  FName := AName;
  FKey := AName;
  FParent := AParent;
  FChildren := TList<TCompareEntry>.Create;
end;

destructor TCompareEntry.Destroy;
begin
  FChildren.Free;
  inherited;
end;

procedure TCompareEntry.Prepare;
var
  mIndex: Integer;
begin
  if Length(FNames) = Length(FObject.Properties) then
  begin
    Exit;
  end;
  SetLength(FNames, Length(FObject.Properties));
  SetLength(FValues, Length(FObject.Properties));
  for mIndex := 0 to High(FNames) do
  begin
    FNames[mIndex] := UpperCase(FObject.Properties[mIndex].Name);
    FValues[mIndex] := TDfmComparableValue.Make(FObject.Properties[mIndex].Value);
  end;
end;

function TCompareEntry.IndexOf(const AName: string; AHint: Integer): Integer;
begin
  // Dieselbe Klasse speichert ihre Eigenschaften in derselben Reihenfolge: meist trifft AHint.
  Result := AHint;
  if (AHint > High(FNames)) or (FNames[AHint] <> AName) then
  begin
    Result := High(FNames);
    while (Result >= 0) and (FNames[Result] <> AName) do
    begin
      Dec(Result);
    end;
  end;
end;

function TCompareEntry.SharedWith(AOther: TCompareEntry): Integer;
var
  mIndex, mOther: Integer;
begin
  Prepare;
  AOther.Prepare;
  Result := 0;
  for mIndex := 0 to High(FNames) do
  begin
    mOther := AOther.IndexOf(FNames[mIndex], mIndex);
    if (mOther >= 0) and FValues[mIndex].SameAs(AOther.FValues[mOther]) then
    begin
      Inc(Result);
    end;
  end;
end;

function TCompareEntry.MostProperties(AOther: TCompareEntry): Integer;
begin
  Result := Length(FObject.Properties);
  if Length(AOther.FObject.Properties) > Result then
  begin
    Result := Length(AOther.FObject.Properties);
  end;
end;

function TCompareEntry.IsNameless: Boolean;
begin
  Result := FObject.Name = '';
end;

{ TCompareSide }

constructor TCompareSide.Create(ARoot: TDfmObject);
begin
  inherited Create;
  FEntries := TObjectList<TCompareEntry>.Create(True);
  FTop := TCompareEntry.Create(ARoot, '', nil);
  FRoot := ARoot;
  if ARoot <> nil then
  begin
    Collect(ARoot, '', FTop, nil);
    AssignKeys;
  end;
end;

destructor TCompareSide.Destroy;
begin
  FTop.Free;
  FEntries.Free;
  inherited;
end;

procedure TCompareSide.Collect(AObject: TDfmObject; const AScope: string; AOwner, AParent: TCompareEntry);
var
  mChild: TDfmObject;
  mEntry: TCompareEntry;
  mScope: string;
begin
  for mChild in AObject.Children do
  begin
    if mChild.Kind = TDfmObjectKind.Item then
    begin
      Continue;
    end;
    mEntry := TCompareEntry.Create(mChild, AScope + mChild.Name, AParent);
    FEntries.Add(mEntry);
    AOwner.Children.Add(mEntry);
    mScope := AScope;
    if (mChild.Kind = TDfmObjectKind.Inline_) and not mEntry.IsNameless then
    begin
      mScope := mEntry.Name + '.';
    end;
    Collect(mChild, mScope, mEntry, mEntry);
  end;
end;

procedure TCompareSide.AssignKeys;
var
  mNames: TDictionary<string, TCompareEntry>;
  mEntry, mFound: TCompareEntry;
  mSiblings: TObjectList<TDfmObject>;
begin
  // Noch ist nichts zugeordnet: nil heißt, dass der Name mehrfach vorkommt.
  mNames := UnmatchedByName;
  try
    for mEntry in FEntries do
    begin
      // Eltern vor Kindern: Der Schlüssel der Eltern steht schon fest.
      if mEntry.IsNameless then
      begin
        mSiblings := FRoot.Children;
        if mEntry.Parent <> nil then
        begin
          mSiblings := mEntry.Parent.Obj.Children;
        end;
        mEntry.Key := ParentName(mEntry) + '.' + mEntry.Obj.TypeName + '[' + IntToStr(mSiblings.IndexOf(mEntry.Obj)) +
          ']';
      end
      else if (mEntry.Parent <> nil) and mNames.TryGetValue(UpperCase(mEntry.Name), mFound) and (mFound = nil) then
      begin
        mEntry.Key := mEntry.Parent.Key + '.' + mEntry.Obj.Name;
      end;
    end;
  finally
    mNames.Free;
  end;
end;

function TCompareSide.UnmatchedByName: TDictionary<string, TCompareEntry>;
var
  mEntry: TCompareEntry;
  mName: string;
begin
  Result := TDictionary<string, TCompareEntry>.Create;
  for mEntry in FEntries do
  begin
    if (mEntry.Match <> nil) or mEntry.IsNameless then
    begin
      Continue;
    end;
    mName := UpperCase(mEntry.Name);
    if Result.ContainsKey(mName) then
    begin
      Result[mName] := nil;
    end
    else
    begin
      Result.Add(mName, mEntry);
    end;
  end;
end;

function TCompareSide.ParentName(AEntry: TCompareEntry): string;
begin
  if AEntry.Parent <> nil then
  begin
    Result := AEntry.Parent.Key;
  end
  else
  begin
    Result := FRoot.Name;
  end;
end;

{ TFormComparer }

constructor TFormComparer.Create(AOldRoot, ANewRoot: TDfmObject);
begin
  inherited Create;
  FOld := TCompareSide.Create(AOldRoot);
  FNew := TCompareSide.Create(ANewRoot);
  FChanges := TList<TFormChange>.Create;
end;

destructor TFormComparer.Destroy;
begin
  FChanges.Free;
  FNew.Free;
  FOld.Free;
  inherited;
end;

function TFormComparer.Run: TArray<TFormChange>;
var
  mEntry: TCompareEntry;
begin
  MatchByName;
  MatchNameless(True);
  MatchRenamed;
  MatchNameless(False);
  CompareRoot;
  for mEntry in FNew.Entries do
  begin
    CompareEntry(mEntry);
  end;
  ReportRemoved;
  Result := FChanges.ToArray;
end;

procedure TFormComparer.Pair(AOld, ANew: TCompareEntry);
var
  mNames: TDictionary<string, TCompareEntry>;
  mOld, mNew: TCompareEntry;
begin
  AOld.Match := ANew;
  ANew.Match := AOld;
  mNames := TDictionary<string, TCompareEntry>.Create;
  try
    for mOld in AOld.Children do
    begin
      if (mOld.Match = nil) and not mOld.IsNameless then
      begin
        mNames.AddOrSetValue(UpperCase(mOld.Obj.Name), mOld);
      end;
    end;
    for mNew in ANew.Children do
    begin
      if (mNew.Match = nil) and mNames.TryGetValue(UpperCase(mNew.Obj.Name), mOld) and (mOld.Match = nil) then
      begin
        Pair(mOld, mNew);
      end;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TFormComparer.MatchByName;
var
  mNames: TDictionary<string, TCompareEntry>;
  mNew, mOld: TCompareEntry;
begin
  Pair(FOld.Top, FNew.Top);
  mNames := FOld.UnmatchedByName;
  try
    for mNew in FNew.Entries do
    begin
      // Verschoben ist nur, was eindeutig ist: Gleiche Namen in zwei geerbten Rahmen sind verschiedene Komponenten.
      if (mNew.Match = nil) and mNames.TryGetValue(UpperCase(mNew.Name), mOld) and (mOld <> nil) and
        (mOld.Match = nil) then
      begin
        Pair(mOld, mNew);
      end;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TFormComparer.MatchNameless(AEqual: Boolean);
var
  mOld, mNew: TCompareEntry;
begin
  for mOld in FOld.Entries do
  begin
    if (mOld.Match = nil) and mOld.IsNameless then
    begin
      mNew := NamelessCandidate(mOld, AEqual);
      if mNew <> nil then
      begin
        Pair(mOld, mNew);
      end;
    end;
  end;
end;

function TFormComparer.NamelessCandidate(AOld: TCompareEntry; AEqual: Boolean): TCompareEntry;
var
  mNew: TCompareEntry;
begin
  Result := nil;
  for mNew in FNew.Entries do
  begin
    if mNew.IsNameless and IsCandidate(AOld, mNew) and
      (not AEqual or (AOld.SharedWith(mNew) = AOld.MostProperties(mNew))) then
    begin
      Exit(mNew);
    end;
  end;
end;

procedure TFormComparer.MatchRenamed;
var
  mOld, mNew: TCompareEntry;
begin
  // Dateireihenfolge: Eltern vor Kindern, damit umbenannte Eltern schon zugeordnet sind.
  for mOld in FOld.Entries do
  begin
    if mOld.Match = nil then
    begin
      mNew := RenameCandidate(mOld);
      if mNew <> nil then
      begin
        Pair(mOld, mNew);
      end;
    end;
  end;
end;

function TFormComparer.RenameCandidate(AOld: TCompareEntry): TCompareEntry;
var
  mNew: TCompareEntry;
  mShared, mBest: Integer;
begin
  Result := nil;
  mBest := 0;
  for mNew in FNew.Entries do
  begin
    if not IsCandidate(AOld, mNew) then
    begin
      Continue;
    end;
    mShared := AOld.SharedWith(mNew);
    // Mindestens die Hälfte der Eigenschaften gleich; im Zweifel bleiben "entfernt" und "neu".
    if (mShared > mBest) and (2 * mShared >= AOld.MostProperties(mNew)) then
    begin
      mBest := mShared;
      Result := mNew;
    end;
  end;
end;

function TFormComparer.IsCandidate(AOld, ANew: TCompareEntry): Boolean;
begin
  Result := (ANew.Match = nil) and (ANew.Obj.Kind = AOld.Obj.Kind) and SameParent(AOld, ANew) and
    SameText(ANew.Obj.TypeName, AOld.Obj.TypeName);
end;

function TFormComparer.SameParent(AOld, ANew: TCompareEntry): Boolean;
begin
  if (AOld.Parent = nil) or (ANew.Parent = nil) then
  begin
    Result := (AOld.Parent = nil) and (ANew.Parent = nil);
  end
  else
  begin
    Result := AOld.Parent.Match = ANew.Parent;
  end;
end;

procedure TFormComparer.Start(AObject: TDfmObject; const AComponent, AParent: string);
begin
  FCurrent := Default(TFormChange);
  FCurrent.Component := AComponent;
  FCurrent.TypeName := AObject.TypeName;
  FCurrent.ObjectKind := AObject.Kind;
  FCurrent.Parent := AParent;
end;

procedure TFormComparer.Add(AKind: TFormChangeKind; const AProperty, AOldValue, ANewValue: string);
var
  mChange: TFormChange;
begin
  mChange := FCurrent;
  mChange.Kind := AKind;
  mChange.PropertyName := AProperty;
  mChange.OldValue := AOldValue;
  mChange.NewValue := ANewValue;
  FChanges.Add(mChange);
end;

procedure TFormComparer.CompareRoot;
begin
  if (FOld.Root = nil) or (FNew.Root = nil) then
  begin
    Exit;
  end;
  Start(FNew.Root, FNew.Root.Name, '');
  if not SameText(FOld.Root.Name, FNew.Root.Name) then
  begin
    Add(TFormChangeKind.Renamed, '', FOld.Root.Name, FNew.Root.Name);
  end;
  CompareObjects(FOld.Root, FNew.Root);
end;

procedure TFormComparer.CompareEntry(ANew: TCompareEntry);
begin
  Start(ANew.Obj, ANew.Key, FNew.ParentName(ANew));
  if ANew.Match <> nil then
  begin
    CompareMatched(ANew);
  end
  else if (ANew.Parent = nil) or (ANew.Parent.Match <> nil) then
  begin
    // Unterobjekte einer neuen Komponente gehören zu deren Zeile.
    Add(TFormChangeKind.Added, '', '', '');
  end;
end;

procedure TFormComparer.CompareMatched(ANew: TCompareEntry);
var
  mOld: TCompareEntry;
begin
  mOld := ANew.Match;
  if not SameText(mOld.Obj.Name, ANew.Obj.Name) then
  begin
    Add(TFormChangeKind.Renamed, '', mOld.Obj.Name, ANew.Obj.Name);
  end;
  if not SameParent(mOld, ANew) then
  begin
    Add(TFormChangeKind.Moved, '', FOld.ParentName(mOld), FNew.ParentName(ANew));
  end;
  CompareObjects(mOld.Obj, ANew.Obj);
end;

procedure TFormComparer.CompareObjects(AOld, ANew: TDfmObject);
begin
  if (AOld.Kind <> ANew.Kind) or not SameText(AOld.TypeName, ANew.TypeName) then
  begin
    Add(TFormChangeKind.TypeChanged, '', KindAndType(AOld), KindAndType(ANew));
  end;
  CompareProperties(AOld, ANew, '');
end;

procedure TFormComparer.ReportRemoved;
var
  mOld: TCompareEntry;
begin
  for mOld in FOld.Entries do
  begin
    // Unterobjekte einer entfernten Komponente gehören zu deren Zeile.
    if (mOld.Match = nil) and ((mOld.Parent = nil) or (mOld.Parent.Match <> nil)) then
    begin
      Start(mOld.Obj, mOld.Key, FOld.ParentName(mOld));
      Add(TFormChangeKind.Removed, '', '', '');
    end;
  end;
end;

procedure TFormComparer.CompareProperties(AOld, ANew: TDfmObject; const APrefix: string);
var
  mProp, mNone: TDfmProperty;
  mIndex: Integer;
begin
  mNone := Default(TDfmProperty);
  for mProp in ANew.Properties do
  begin
    mIndex := IndexOfProperty(AOld, mProp.Name);
    if mIndex >= 0 then
    begin
      CompareProperty(AOld, ANew, AOld.Properties[mIndex], mProp, APrefix);
    end
    else
    begin
      CompareProperty(nil, ANew, mNone, mProp, APrefix);
    end;
  end;
  for mProp in AOld.Properties do
  begin
    if IndexOfProperty(ANew, mProp.Name) < 0 then
    begin
      CompareProperty(AOld, nil, mProp, mNone, APrefix);
    end;
  end;
end;

procedure TFormComparer.CompareProperty(AOld, ANew: TDfmObject; const AOldProp, ANewProp: TDfmProperty;
  const APrefix: string);
var
  mName: string;
begin
  // AOld oder ANew ist nil, wenn die Eigenschaft nur auf einer Seite steht.
  mName := ANewProp.Name;
  if ANew = nil then
  begin
    mName := AOldProp.Name;
  end;
  FCurrent.IsPosition := (APrefix = '') and IsPositionName(mName);
  FCurrent.IsEvent := TDfmProperty.IsEventName(mName);
  if TDfmFormValue.IsCollection(AOldProp.Value) or TDfmFormValue.IsCollection(ANewProp.Value) then
  begin
    CompareCollection(AOld, ANew, AOldProp, ANewProp, APrefix + mName);
  end
  else if AOld = nil then
  begin
    ReportProperty(TFormChangeKind.PropertyAdded, APrefix + mName, '', ANewProp.Value);
  end
  else if ANew = nil then
  begin
    ReportProperty(TFormChangeKind.PropertyRemoved, APrefix + mName, AOldProp.Value, '');
  end
  else if not TDfmFormValue.Same(AOldProp.Value, ANewProp.Value) then
  begin
    ReportProperty(TFormChangeKind.PropertyChanged, APrefix + mName, AOldProp.Value, ANewProp.Value);
  end;
end;

procedure TFormComparer.ReportProperty(AKind: TFormChangeKind; const AName, AOldValue, ANewValue: string);
begin
  FCurrent.IsData := TDfmFormValue.IsData(AOldValue) or TDfmFormValue.IsData(ANewValue);
  if FCurrent.IsData then
  begin
    FCurrent.OldDataSize := 0;
    FCurrent.NewDataSize := 0;
    if AOldValue <> '' then
    begin
      FCurrent.OldDataSize := TDfmFormValue.DataSize(AOldValue);
    end;
    if ANewValue <> '' then
    begin
      FCurrent.NewDataSize := TDfmFormValue.DataSize(ANewValue);
    end;
    Add(AKind, AName, '', '');
  end
  else
  begin
    Add(AKind, AName, TDfmFormValue.DisplayText(AOldValue), TDfmFormValue.DisplayText(ANewValue));
  end;
  FCurrent.IsData := False;
  FCurrent.OldDataSize := 0;
  FCurrent.NewDataSize := 0;
end;

procedure TFormComparer.CompareCollection(AOld, ANew: TDfmObject; const AOldProp, ANewProp: TDfmProperty;
  const AName: string);
var
  mOldItems, mNewItems: TArray<TDfmObject>;
  mIndex: Integer;
  mName: string;
begin
  mOldItems := CollectionItems(AOld, AOldProp);
  mNewItems := CollectionItems(ANew, ANewProp);
  // In geerbten Formularen überschreibt <> die Einträge des Vorfahren, ohne die Zeile gelten sie.
  if (AOld = nil) and (mNewItems = nil) then
  begin
    ReportProperty(TFormChangeKind.PropertyAdded, AName, '', ANewProp.Value);
  end
  else if (ANew = nil) and (mOldItems = nil) then
  begin
    ReportProperty(TFormChangeKind.PropertyRemoved, AName, AOldProp.Value, '');
  end;
  mIndex := 0;
  while (mIndex < Length(mOldItems)) or (mIndex < Length(mNewItems)) do
  begin
    mName := AName + '[' + IntToStr(mIndex) + ']';
    // Der Eintrag davor kann mit einem Ereignis geendet haben.
    FCurrent.IsEvent := False;
    FCurrent.IsPosition := False;
    if mIndex >= Length(mOldItems) then
    begin
      Add(TFormChangeKind.PropertyAdded, mName, '', ItemText(mNewItems[mIndex]));
    end
    else if mIndex >= Length(mNewItems) then
    begin
      Add(TFormChangeKind.PropertyRemoved, mName, ItemText(mOldItems[mIndex]), '');
    end
    else
    begin
      CompareProperties(mOldItems[mIndex], mNewItems[mIndex], mName + '.');
    end;
    Inc(mIndex);
  end;
end;

{ TFormCompare }

/// <summary>Änderungen von AOld nach ANew.</summary>
function ChangesBetween(AOld, ANew: TDfmDocument): TArray<TFormChange>;
var
  mComparer: TFormComparer;
begin
  mComparer := TFormComparer.Create(AOld.Root, ANew.Root);
  try
    Result := mComparer.Run;
  finally
    mComparer.Free;
  end;
end;

/// <summary>Gibt es zum Text AText das ganze Formular ADocument (oder gar keins)?</summary>
function IsReadable(const AText: string; ADocument: TDfmDocument): Boolean;
begin
  Result := (AText.Trim = '') or ((ADocument.Root <> nil) and (ADocument.Errors = nil));
end;

class function TFormCompare.TryCompare(const AOldText, ANewText: string; out AChanges: TArray<TFormChange>): Boolean;
var
  mOld, mNew: TDfmDocument;
begin
  AChanges := nil;
  mOld := TDfmParser.Parse(AOldText);
  try
    mNew := TDfmParser.Parse(ANewText);
    try
      Result := IsReadable(AOldText, mOld) and IsReadable(ANewText, mNew);
      if Result then
      begin
        AChanges := ChangesBetween(mOld, mNew);
      end;
    finally
      mNew.Free;
    end;
  finally
    mOld.Free;
  end;
end;

class function TFormCompare.Compare(const AOldText, ANewText: string): TArray<TFormChange>;
var
  mOld, mNew: TDfmDocument;
begin
  mOld := TDfmParser.Parse(AOldText);
  try
    mNew := TDfmParser.Parse(ANewText);
    try
      Result := ChangesBetween(mOld, mNew);
    finally
      mNew.Free;
    end;
  finally
    mOld.Free;
  end;
end;

end.
