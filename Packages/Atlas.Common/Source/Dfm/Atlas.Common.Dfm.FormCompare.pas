/// <summary>Vergleich zweier Fassungen einer Formulardatei nach Komponenten (#2583): neu, entfernt, umbenannt,
/// verschoben, Eigenschaften vorher/nachher, Kollektionen je Eintrag und Binärdaten nach Größe.</summary>
/// <remarks>
/// Vergleich zweier Fassungen derselben Formulardatei (.dfm/.fmx) auf Ebene der Komponenten (#2583), ohne VCL und
/// Windows, damit IDE, Server und Kommandozeile ihn nutzen können. Beide Fassungen liest TDfmParser, binäre
/// Formulare (TPF0) also über die Umwandlung in Text.
///
/// - Komponenten werden über ihren Namen zugeordnet; in Inline-Rahmen steht der Rahmen davor (Frame1.Button1),
///   weil zwei Rahmen derselben Klasse gleich benannte Objekte enthalten.
/// - Die Reihenfolge der Objekte zählt nicht: umsortierte Objekte ohne inhaltliche Änderung ergeben keine Zeile.
/// - Umbenannt heißt: gleiche Klasse, gleiche Eltern, anderer Name und mindestens die Hälfte der Eigenschaften
///   gleich. Sonst bleiben "entfernt" und "neu" zwei Zeilen.
/// - Unterobjekte einer neuen oder entfernten Komponente erscheinen nicht eigens.
/// - Kollektionen (Columns, Items) werden je Index verglichen (Columns[2].Width).
/// - Binärdaten ({..}) erscheinen als geändert mit der Größe in Bytes, nicht als Hex.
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
    /// <summary>Name der Komponente in der neuen Fassung (bei Removed in der alten), in Inline-Rahmen mit dem
    /// Rahmen davor (Frame1.Button1).</summary>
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
    /// TEdit"); leer bei neuen Eigenschaften und Binärdaten.</summary>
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
  Atlas.Common.Dfm.Parser;

const
  /// <summary>Eigenschaften, die nur Position oder Größe beschreiben (VCL und FMX).</summary>
  cPositionNames: array[0..13] of string = ('Left', 'Top', 'Width', 'Height', 'ExplicitLeft', 'ExplicitTop',
    'ExplicitWidth', 'ExplicitHeight', 'ClientWidth', 'ClientHeight', 'Position.X', 'Position.Y', 'Size.Width',
    'Size.Height');
  /// <summary>Schlüsselwort je Objektart, wie in der Datei.</summary>
  cKeywords: array[TDfmObjectKind] of string = ('object', 'inherited', 'inline', 'item');

type
  /// <summary>Komponente einer Fassung mit Schlüssel, Eltern und zugeordneter Komponente der anderen
  /// Fassung.</summary>
  TCompareEntry = class
  public
    /// <summary>Objekt der Datei; gehört dem Dokument.</summary>
    Obj: TDfmObject;
    /// <summary>Name, in Inline-Rahmen mit dem Rahmen davor.</summary>
    Key: string;
    /// <summary>Eltern; nil direkt unter dem Formular.</summary>
    Parent: TCompareEntry;
    /// <summary>Gegenstück der anderen Fassung; nil ohne.</summary>
    Match: TCompareEntry;
  end;

  /// <summary>Objekte einer Fassung in Dateireihenfolge, über den Schlüssel auffindbar.</summary>
  TCompareSide = class
  private
    FEntries: TObjectList<TCompareEntry>;
    FKeys: TDictionary<string, TCompareEntry>;
    FRoot: TDfmObject;
    /// <summary>Nimmt die Unterobjekte von AObject auf (ohne Kollektionseinträge).</summary>
    procedure Collect(AObject: TDfmObject; const AScope: string; AParent: TCompareEntry);
  public
    /// <summary>Liest alle Komponenten unter ARoot; ARoot darf nil sein.</summary>
    constructor Create(ARoot: TDfmObject);
    /// <summary>Gibt die Einträge frei, nicht die Objekte.</summary>
    destructor Destroy; override;
    /// <summary>Komponente mit dem Schlüssel AKey (Groß-/Kleinschreibung egal); nil ohne.</summary>
    function Find(const AKey: string): TCompareEntry;
    /// <summary>Anzeigename der Eltern von AEntry: Schlüssel der Eltern oder Name des Formulars.</summary>
    function ParentName(AEntry: TCompareEntry): string;
    /// <summary>Alle Komponenten ohne das Formular, Eltern vor Kindern.</summary>
    property Entries: TObjectList<TCompareEntry> read FEntries;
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
    /// <summary>Ordnet Komponenten mit gleichem Schlüssel einander zu.</summary>
    procedure MatchByName;
    /// <summary>Ordnet übrige Komponenten als umbenannt zu, wenn sie ähnlich genug sind.</summary>
    procedure MatchRenamed;
    /// <summary>Unzugeordnete Komponente der neuen Fassung, die AOld am ähnlichsten ist; nil ohne
    /// ausreichende Ähnlichkeit.</summary>
    function RenameCandidate(AOld: TCompareEntry): TCompareEntry;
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
    /// <summary>Kollektion je Index: gemeinsame Einträge nach Eigenschaften, übrige als ganze Zeile.</summary>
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

/// <summary>Wert ohne Zeilenumbrüche: Leerraum außerhalb von Strings wird zu einem Leerzeichen, in Binärdaten
/// entfällt er.</summary>
function Normalized(const AValue: string): string;
var
  mIndex: Integer;
  mQuoted, mSpace, mData: Boolean;
begin
  Result := '';
  mQuoted := False;
  mSpace := False;
  mData := (AValue <> '') and (AValue[1] = '{');
  for mIndex := 1 to Length(AValue) do
  begin
    if AValue[mIndex] = '''' then
    begin
      mQuoted := not mQuoted;
    end;
    if not mQuoted and CharInSet(AValue[mIndex], [' ', #9, #10, #13]) then
    begin
      mSpace := not mData;
      Continue;
    end;
    if mSpace and (Result <> '') then
    begin
      Result := Result + ' ';
    end;
    mSpace := False;
    Result := Result + AValue[mIndex];
  end;
end;

/// <summary>Binärdaten ({..})?</summary>
function IsData(const AValue: string): Boolean;
begin
  Result := (AValue <> '') and (AValue[1] = '{');
end;

/// <summary>Kollektion (&lt;item .. end&gt;)?</summary>
function IsCollection(const AValue: string): Boolean;
begin
  Result := (AValue <> '') and (AValue[1] = '<');
end;

/// <summary>Größe der Binärdaten AValue ({..}) in Bytes.</summary>
function DataSize(const AValue: string): Integer;
begin
  Result := (Length(Normalized(AValue)) - 2) div 2;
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

/// <summary>Eigenschaften eines Kollektionseintrags als eine Zeile: Name = Wert; Name = Wert.</summary>
function ItemText(AItem: TDfmObject): string;
var
  mProp: TDfmProperty;
begin
  Result := '';
  for mProp in AItem.Properties do
  begin
    if Result <> '' then
    begin
      Result := Result + '; ';
    end;
    Result := Result + mProp.Name + ' = ' + Normalized(mProp.Value);
  end;
end;

/// <summary>Anzahl der Eigenschaften von AOld, die ANew mit gleichem Wert hat.</summary>
function SharedProperties(AOld, ANew: TDfmObject): Integer;
var
  mProp: TDfmProperty;
  mIndex: Integer;
begin
  Result := 0;
  for mProp in AOld.Properties do
  begin
    mIndex := IndexOfProperty(ANew, mProp.Name);
    if (mIndex >= 0) and (Normalized(ANew.Properties[mIndex].Value) = Normalized(mProp.Value)) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Klasse mit Art, z. B. "inherited TEdit".</summary>
function KindAndType(AObject: TDfmObject): string;
begin
  Result := cKeywords[AObject.Kind] + ' ' + AObject.TypeName;
end;

{ TCompareSide }

constructor TCompareSide.Create(ARoot: TDfmObject);
begin
  inherited Create;
  FEntries := TObjectList<TCompareEntry>.Create(True);
  FKeys := TDictionary<string, TCompareEntry>.Create;
  FRoot := ARoot;
  if ARoot <> nil then
  begin
    Collect(ARoot, '', nil);
  end;
end;

destructor TCompareSide.Destroy;
begin
  FKeys.Free;
  FEntries.Free;
  inherited;
end;

procedure TCompareSide.Collect(AObject: TDfmObject; const AScope: string; AParent: TCompareEntry);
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
    mEntry := TCompareEntry.Create;
    FEntries.Add(mEntry);
    mEntry.Obj := mChild;
    mEntry.Parent := AParent;
    mEntry.Key := AScope + mChild.Name;
    if mChild.Name = '' then
    begin
      // Namenlose Objekte (object TFoo) über Klasse und Stelle unter den Eltern.
      mEntry.Key := AScope + ParentName(mEntry) + '.' + mChild.TypeName + '[' +
        IntToStr(AObject.Children.IndexOf(mChild)) + ']';
    end;
    FKeys.AddOrSetValue(UpperCase(mEntry.Key), mEntry);
    mScope := AScope;
    if mChild.Kind = TDfmObjectKind.Inline_ then
    begin
      mScope := mEntry.Key + '.';
    end;
    Collect(mChild, mScope, mEntry);
  end;
end;

function TCompareSide.Find(const AKey: string): TCompareEntry;
begin
  if not FKeys.TryGetValue(UpperCase(AKey), Result) then
  begin
    Result := nil;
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
  MatchRenamed;
  CompareRoot;
  for mEntry in FNew.Entries do
  begin
    CompareEntry(mEntry);
  end;
  ReportRemoved;
  Result := FChanges.ToArray;
end;

procedure TFormComparer.MatchByName;
var
  mNew, mOld: TCompareEntry;
begin
  for mNew in FNew.Entries do
  begin
    mOld := FOld.Find(mNew.Key);
    if mOld <> nil then
    begin
      mOld.Match := mNew;
      mNew.Match := mOld;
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
        mOld.Match := mNew;
        mNew.Match := mOld;
      end;
    end;
  end;
end;

function TFormComparer.RenameCandidate(AOld: TCompareEntry): TCompareEntry;
var
  mNew: TCompareEntry;
  mShared, mBest, mCount: Integer;
begin
  Result := nil;
  mBest := 0;
  for mNew in FNew.Entries do
  begin
    if (mNew.Match <> nil) or not SameText(mNew.Obj.TypeName, AOld.Obj.TypeName) or
      (mNew.Obj.Kind <> AOld.Obj.Kind) or not SameParent(AOld, mNew) then
    begin
      Continue;
    end;
    mShared := SharedProperties(AOld.Obj, mNew.Obj);
    mCount := Length(AOld.Obj.Properties);
    if Length(mNew.Obj.Properties) > mCount then
    begin
      mCount := Length(mNew.Obj.Properties);
    end;
    // Mindestens die Hälfte der Eigenschaften gleich; im Zweifel bleiben "entfernt" und "neu".
    if (mShared > mBest) and (2 * mShared >= mCount) then
    begin
      mBest := mShared;
      Result := mNew;
    end;
  end;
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
  if IsCollection(AOldProp.Value) or IsCollection(ANewProp.Value) then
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
  else if Normalized(AOldProp.Value) <> Normalized(ANewProp.Value) then
  begin
    ReportProperty(TFormChangeKind.PropertyChanged, APrefix + mName, AOldProp.Value, ANewProp.Value);
  end;
end;

procedure TFormComparer.ReportProperty(AKind: TFormChangeKind; const AName, AOldValue, ANewValue: string);
begin
  FCurrent.IsData := IsData(AOldValue) or IsData(ANewValue);
  if FCurrent.IsData then
  begin
    FCurrent.OldDataSize := 0;
    FCurrent.NewDataSize := 0;
    if AOldValue <> '' then
    begin
      FCurrent.OldDataSize := DataSize(AOldValue);
    end;
    if ANewValue <> '' then
    begin
      FCurrent.NewDataSize := DataSize(ANewValue);
    end;
    Add(AKind, AName, '', '');
  end
  else
  begin
    Add(AKind, AName, Normalized(AOldValue), Normalized(ANewValue));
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
  mIndex := 0;
  while (mIndex < Length(mOldItems)) or (mIndex < Length(mNewItems)) do
  begin
    mName := AName + '[' + IntToStr(mIndex) + ']';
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
