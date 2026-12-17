/// <summary>Auswahlsätze im Designer, ohne VCL und Windows.</summary>
/// <remarks>
/// Auswahlsätze im Designer (#739), ohne VCL und Windows: benannte Auswahlen
/// je Formular, die sich per Menü oder Taste wiederherstellen lassen.
/// - Je Formular (Schlüssel vom Aufrufer, z. B. der Dateipfad) eine geordnete
///   Liste; die ersten neun Sätze haben die Tasten 1…9 in dieser Reihenfolge.
/// - Namensvorschlag aus dem gemeinsamen Wortteil der Komponentennamen
///   (edtAdresseStrasse, edtAdressePlz → „Adresse“), sonst leer.
/// - Umbenannte Komponenten bleiben im Satz, gelöschte fallen heraus; ein
///   leerer Satz bleibt stehen.
/// - Ablage als JSON {"version":1,"forms":{"&lt;Schlüssel&gt;":[{"name":…,
///   "members":[…]}]}}; die DFM bleibt unberührt. StorePath und FormKey
///   wählen Datei und Schlüssel (lokal je Pfad, gemeinsam je Dateiname).
/// - TAtlasSetMenu: Aktionen im Untermenü eines Satzes (Tag, gesperrt,
///   Trennlinie), Umschalt/Strg beim Klick, Tasten 1…9 und die neue Auswahl
///   beim Wiederherstellen, Hinzufügen und Entfernen.</remarks>
unit Atlas.IDE.Designer.Forms.SelectionSets;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.IDE.Designer.Forms.Instances;

type
  TAtlasSelectionSets = class
  public const
    /// <summary>Sätze mit Taste (1…9).</summary>
    cShortcutCount = 9;
  private
    FForms: TDictionary<string, TArray<TAtlasSelectionSet>>;
    FChanged: Boolean;
    /// <summary>Schlüssel des Formulars AForm (groß geschrieben).</summary>
    function Key(const AForm: string): string;
    /// <summary>Legt die Sätze ASets für AForm ab; ohne Sätze fällt das Formular weg.</summary>
    procedure Store(const AForm: string; const ASets: TArray<TAtlasSelectionSet>);
    /// <summary>Gibt es den Satz AIndex für AForm?</summary>
    function Valid(const AForm: string; AIndex: Integer): Boolean;
  public
    /// <summary>Legt eine leere Ablage an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Auswahlsätze des Formulars AForm.</summary>
    function SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    /// <summary>Neuer Satz am Ende; gibt es den Namen schon, ersetzt er dessen Mitglieder. Ergebnis: Index.
    /// </summary>
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    /// <summary>Mitglieder ersetzen („Mit aktueller Auswahl überschreiben“).</summary>
    procedure Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <summary>Fehlende Mitglieder anhängen („Aktuelle Auswahl hinzufügen“).</summary>
    procedure Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <summary>Benennt den Satz AIndex in AName um; leere Namen wirken nicht.</summary>
    procedure Rename(const AForm: string; AIndex: Integer; const AName: string);
    /// <summary>Löscht den Satz AIndex.</summary>
    procedure Delete(const AForm: string; AIndex: Integer);
    /// <summary>Satz um ADelta verschieben (−1 nach oben); ändert die Tasten.</summary>
    procedure Move(const AForm: string; AIndex, ADelta: Integer);
    /// <summary>Komponente umbenannt: in allen Sätzen des Formulars mitziehen.</summary>
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    /// <summary>Komponente gelöscht: aus allen Sätzen des Formulars entfernen.</summary>
    procedure ComponentDeleted(const AForm, AName: string);
    /// <summary>Auswahlsätze als JSON.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Inhalt; False bei unbrauchbarem Text (Inhalt dann leer).</summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Seit dem letzten Speichern geändert.</summary>
    property Changed: Boolean read FChanged write FChanged;
    /// <summary>Taste 1…9 des Satzes AIndex; 0 ohne.</summary>
    class function ShortcutOf(AIndex: Integer): Integer; static;
    /// <summary>Gemeinsamer Wortteil der Namen (ohne Kleinbuchstaben-Präfix wie edt); '' ohne.</summary>
    class function SuggestName(const AMembers: TArray<string>): string; static;
    /// <summary>Mitglieder von ASet, die in AExisting fehlen (ohne Groß-/Kleinschreibung).</summary>
    class function Missing(const ASet: TAtlasSelectionSet; const AExisting: TArray<string>): TArray<string>; static;
    /// <summary>Ablagedatei: gemeinsam im Ordner des Formulars, sonst unter ALocalData\Atlas (ohne ALocalData
    /// unter ATemp).</summary>
    class function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
      static;
    /// <summary>Schlüssel des Formulars: gemeinsam nur der Dateiname, sonst der Pfad.</summary>
    class function FormKey(const AFormFile: string; AShared: Boolean): string; static;
  end;

  TAtlasSetMenu = class
  public const
    cSaveTag = TAtlasSetMenuConsts.cSaveTag;
  public
    /// <summary>Tag eines Eintrags: Index · Zahl der Aktionen + Aktion.</summary>
    class function TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer; static;
    /// <summary>Satz und Aktion aus einem Tag; False für cSaveTag und Unbekanntes.</summary>
    class function TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean; static;
    /// <summary>Klick auf „Wiederherstellen“: Umschalt fügt hinzu, Strg entfernt; sonst AAction.</summary>
    class function ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction; static;
    /// <summary>Ändert die Aktion die Auswahl (statt den Satz)?</summary>
    class function Selects(AAction: TAtlasSetAction): Boolean; static;
    /// <summary>Leerer Satz: grau, nur noch pflegen.</summary>
    class function Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean; static;
    /// <summary>Trennlinie vor der Aktion.</summary>
    class function BreakBefore(AAction: TAtlasSetAction): Boolean; static;
    /// <summary>Satz zur Taste Strg+Umschalt+1…9 (AKey = Ord('1') …); -1 ohne.</summary>
    class function ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer; static;
    /// <summary>Neue Auswahl: Satz allein, dazu oder ohne ihn; für die Pflege-Aktionen ACurrent ohne ASet.</summary>
    class function Combined(const ACurrent, ASet: TArray<TComponent>; AAction: TAtlasSetAction): TArray<TComponent>;
      static;
  end;

  /// <summary>IAtlasSetMenu über die Klassenmethoden von TAtlasSetMenu (für das Hosting).</summary>
  TAtlasSetMenuService = class(TInterfacedObject, IAtlasSetMenu)
  public
    /// <inheritdoc/>
    function TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer;
    /// <inheritdoc/>
    function TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean;
    /// <inheritdoc/>
    function ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction;
    /// <inheritdoc/>
    function Selects(AAction: TAtlasSetAction): Boolean;
    /// <inheritdoc/>
    function Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean;
    /// <inheritdoc/>
    function BreakBefore(AAction: TAtlasSetAction): Boolean;
    /// <inheritdoc/>
    function ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer;
    /// <inheritdoc/>
    function Combined(const ACurrent, ASet: TArray<TComponent>; AAction: TAtlasSetAction): TArray<TComponent>;
  end;

  /// <summary>TAtlasSelectionSets als IAtlasSelectionSets für das Hosting.</summary>
  TAtlasSelectionSetsInstance = class(TAtlasHeldInstance<TAtlasSelectionSets>, IAtlasSelectionSets)
  public
    /// <inheritdoc/>
    function SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    /// <inheritdoc/>
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    /// <inheritdoc/>
    procedure Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <inheritdoc/>
    procedure Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <inheritdoc/>
    procedure Rename(const AForm: string; AIndex: Integer; const AName: string);
    /// <inheritdoc/>
    procedure Delete(const AForm: string; AIndex: Integer);
    /// <inheritdoc/>
    procedure Move(const AForm: string; AIndex, ADelta: Integer);
    /// <inheritdoc/>
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    /// <inheritdoc/>
    procedure ComponentDeleted(const AForm, AName: string);
    /// <inheritdoc/>
    function ToJson: string;
    /// <inheritdoc/>
    function LoadJson(const AText: string): Boolean;
    /// <inheritdoc/>
    function GetChanged: Boolean;
    /// <inheritdoc/>
    procedure SetChanged(const AValue: Boolean);
  end;

  /// <summary>IAtlasSelectionSetStores über die Klassen dieser Unit.</summary>
  TAtlasSelectionSetStoresService = class(TInterfacedObject, IAtlasSelectionSetStores)
  public
    /// <inheritdoc/>
    function New: IAtlasSelectionSets;
    /// <inheritdoc/>
    function ShortcutOf(AIndex: Integer): Integer;
    /// <inheritdoc/>
    function SuggestName(const AMembers: TArray<string>): string;
    /// <inheritdoc/>
    function Missing(const ASet: TAtlasSelectionSet; const AExisting: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
    /// <inheritdoc/>
    function FormKey(const AFormFile: string; AShared: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.IDE.Designer.Forms.Names,
  Atlas.IDE.Designer.Forms.FormStore;

const
  cLocalFile = 'designer-selection-sets.json';
  cSharedFile = '.atlas-selection-sets.json';

function IndexOfText(const AList: TArray<string>; const AText: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AList) do
  begin
    if SameText(AList[mIndex], AText) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Namen ohne doppelte und leere Einträge, in der gegebenen Reihenfolge.</summary>
function Distinct(const ANames: TArray<string>): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in ANames do
  begin
    if (mName <> '') and (IndexOfText(Result, mName) < 0) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

{ TAtlasSelectionSets }

constructor TAtlasSelectionSets.Create;
begin
  inherited Create;
  FForms := TDictionary<string, TArray<TAtlasSelectionSet>>.Create;
end;

destructor TAtlasSelectionSets.Destroy;
begin
  FForms.Free;
  inherited Destroy;
end;

function TAtlasSelectionSets.Key(const AForm: string): string;
begin
  Result := UpperCase(AForm);
end;

procedure TAtlasSelectionSets.Store(const AForm: string; const ASets: TArray<TAtlasSelectionSet>);
begin
  if Length(ASets) = 0 then
  begin
    FForms.Remove(Key(AForm));
  end
  else
  begin
    FForms.AddOrSetValue(Key(AForm), ASets);
  end;
  FChanged := True;
end;

function TAtlasSelectionSets.Valid(const AForm: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(SetsOf(AForm)));
end;

function TAtlasSelectionSets.SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
begin
  if not FForms.TryGetValue(Key(AForm), Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasSelectionSets.Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
var
  mSets: TArray<TAtlasSelectionSet>;
  mIndex: Integer;
begin
  mSets := SetsOf(AForm);
  for mIndex := 0 to High(mSets) do
  begin
    if SameText(mSets[mIndex].Name, Trim(AName)) then
    begin
      mSets[mIndex].Members := Distinct(AMembers);
      Store(AForm, mSets);
      Exit(mIndex);
    end;
  end;
  mSets := mSets + [TAtlasSelectionSet.Create(Trim(AName), Distinct(AMembers))];
  Store(AForm, mSets);
  Result := High(mSets);
end;

procedure TAtlasSelectionSets.Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
var
  mSets: TArray<TAtlasSelectionSet>;
begin
  if not Valid(AForm, AIndex) then
  begin
    Exit;
  end;
  mSets := SetsOf(AForm);
  mSets[AIndex].Members := Distinct(AMembers);
  Store(AForm, mSets);
end;

procedure TAtlasSelectionSets.Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
var
  mSets: TArray<TAtlasSelectionSet>;
begin
  if not Valid(AForm, AIndex) then
  begin
    Exit;
  end;
  mSets := SetsOf(AForm);
  mSets[AIndex].Members := Distinct(mSets[AIndex].Members + AMembers);
  Store(AForm, mSets);
end;

procedure TAtlasSelectionSets.Rename(const AForm: string; AIndex: Integer; const AName: string);
var
  mSets: TArray<TAtlasSelectionSet>;
begin
  if not Valid(AForm, AIndex) or (Trim(AName) = '') then
  begin
    Exit;
  end;
  mSets := SetsOf(AForm);
  mSets[AIndex].Name := Trim(AName);
  Store(AForm, mSets);
end;

procedure TAtlasSelectionSets.Delete(const AForm: string; AIndex: Integer);
var
  mSets: TArray<TAtlasSelectionSet>;
begin
  if not Valid(AForm, AIndex) then
  begin
    Exit;
  end;
  mSets := SetsOf(AForm);
  System.Delete(mSets, AIndex, 1);
  Store(AForm, mSets);
end;

procedure TAtlasSelectionSets.Move(const AForm: string; AIndex, ADelta: Integer);
var
  mSets: TArray<TAtlasSelectionSet>;
  mTarget: Integer;
  mSet: TAtlasSelectionSet;
begin
  mTarget := AIndex + ADelta;
  if not Valid(AForm, AIndex) or not Valid(AForm, mTarget) or (ADelta = 0) then
  begin
    Exit;
  end;
  mSets := SetsOf(AForm);
  mSet := mSets[AIndex];
  System.Delete(mSets, AIndex, 1);
  Insert(mSet, mSets, mTarget);
  Store(AForm, mSets);
end;

procedure TAtlasSelectionSets.ComponentRenamed(const AForm, AOldName, ANewName: string);
var
  mSets: TArray<TAtlasSelectionSet>;
  mIndex, mMember: Integer;
  mFound: Boolean;
begin
  mSets := SetsOf(AForm);
  mFound := False;
  for mIndex := 0 to High(mSets) do
  begin
    mMember := IndexOfText(mSets[mIndex].Members, AOldName);
    if mMember >= 0 then
    begin
      mSets[mIndex].Members[mMember] := ANewName;
      mSets[mIndex].Members := Distinct(mSets[mIndex].Members);
      mFound := True;
    end;
  end;
  if mFound then
  begin
    Store(AForm, mSets);
  end;
end;

procedure TAtlasSelectionSets.ComponentDeleted(const AForm, AName: string);
var
  mSets: TArray<TAtlasSelectionSet>;
  mIndex, mMember: Integer;
  mFound: Boolean;
begin
  mSets := SetsOf(AForm);
  mFound := False;
  for mIndex := 0 to High(mSets) do
  begin
    mMember := IndexOfText(mSets[mIndex].Members, AName);
    if mMember >= 0 then
    begin
      System.Delete(mSets[mIndex].Members, mMember, 1);
      mFound := True;
    end;
  end;
  if mFound then
  begin
    Store(AForm, mSets);
  end;
end;

function TAtlasSelectionSets.ToJson: string;
var
  mRoot, mForms, mItem: TJSONObject;
  mList, mMembers: TJSONArray;
  mPair: TPair<string, TArray<TAtlasSelectionSet>>;
  mSet: TAtlasSelectionSet;
  mMember: string;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('version', TJSONNumber.Create(1));
    mForms := TJSONObject.Create;
    mRoot.AddPair('forms', mForms);
    for mPair in FForms do
    begin
      mList := TJSONArray.Create;
      mForms.AddPair(mPair.Key, mList);
      for mSet in mPair.Value do
      begin
        mItem := TJSONObject.Create;
        mList.AddElement(mItem);
        mItem.AddPair('name', mSet.Name);
        mMembers := TJSONArray.Create;
        mItem.AddPair('members', mMembers);
        for mMember in mSet.Members do
        begin
          mMembers.Add(mMember);
        end;
      end;
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Sätze aus einem JSON-Array; unbrauchbare Einträge fallen weg.</summary>
function SetsFromJson(AList: TJSONArray): TArray<TAtlasSelectionSet>;
var
  mValue, mMember: TJSONValue;
  mName: string;
  mMembers: TJSONArray;
  mNames: TArray<string>;
begin
  Result := nil;
  for mValue in AList do
  begin
    if not (mValue is TJSONObject) or not TJSONObject(mValue).TryGetValue<string>('name', mName) or
      (Trim(mName) = '') then
    begin
      Continue;
    end;
    mNames := nil;
    if TJSONObject(mValue).TryGetValue<TJSONArray>('members', mMembers) then
    begin
      for mMember in mMembers do
      begin
        // TJSONNumber erbt von TJSONString: Zahlen sind keine Namen.
        if (mMember is TJSONString) and not (mMember is TJSONNumber) then
        begin
          mNames := mNames + [TJSONString(mMember).Value];
        end;
      end;
    end;
    Result := Result + [TAtlasSelectionSet.Create(mName, Distinct(mNames))];
  end;
end;

function TAtlasSelectionSets.LoadJson(const AText: string): Boolean;
var
  mRoot: TJSONValue;
  mForms: TJSONObject;
  mPair: TJSONPair;
  mSets: TArray<TAtlasSelectionSet>;
begin
  FForms.Clear;
  FChanged := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := (mRoot is TJSONObject) and TJSONObject(mRoot).TryGetValue<TJSONObject>('forms', mForms);
    if not Result then
    begin
      Exit;
    end;
    for mPair in mForms do
    begin
      if mPair.JsonValue is TJSONArray then
      begin
        mSets := SetsFromJson(TJSONArray(mPair.JsonValue));
        if Length(mSets) > 0 then
        begin
          FForms.AddOrSetValue(Key(mPair.JsonString.Value), mSets);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasSelectionSets.ShortcutOf(AIndex: Integer): Integer;
begin
  Result := 0;
  if (AIndex >= 0) and (AIndex < cShortcutCount) then
  begin
    Result := AIndex + 1;
  end;
end;

/// <summary>Wörter eines Namens: Kleinbuchstaben-Präfix (edt, btn) weg, dann an Großbuchstaben, Ziffern und „_“
/// getrennt.</summary>
function WordsOf(const AName: string): TArray<string>;
var
  mIndex, mStart: Integer;
  mChar: Char;
begin
  Result := nil;
  mIndex := 1;
  // Präfix: führende Kleinbuchstaben, sofern danach noch etwas kommt.
  while (mIndex <= Length(AName)) and CharInSet(AName[mIndex], ['a'..'z']) do
  begin
    Inc(mIndex);
  end;
  if mIndex > Length(AName) then
  begin
    mIndex := 1;
  end;
  // Ein Wort ist ein zusammenhängender Lauf ohne _ und Ziffern; ein Großbuchstabe beginnt ein neues.
  mStart := 0;
  while mIndex <= Length(AName) do
  begin
    mChar := AName[mIndex];
    if CharInSet(mChar, ['A'..'Z', '_', '0'..'9']) and (mStart > 0) then
    begin
      Result := Result + [Copy(AName, mStart, mIndex - mStart)];
      mStart := 0;
    end;
    if (mStart = 0) and not CharInSet(mChar, ['_', '0'..'9']) then
    begin
      mStart := mIndex;
    end;
    Inc(mIndex);
  end;
  if mStart > 0 then
  begin
    Result := Result + [Copy(AName, mStart, MaxInt)];
  end;
end;

class function TAtlasSelectionSets.SuggestName(const AMembers: TArray<string>): string;
var
  mWord, mMember: string;
  mCommon: Boolean;
begin
  Result := '';
  if Length(AMembers) < 2 then
  begin
    Exit;
  end;
  for mWord in WordsOf(AMembers[0]) do
  begin
    mCommon := True;
    for mMember in AMembers do
    begin
      if IndexOfText(WordsOf(mMember), mWord) < 0 then
      begin
        mCommon := False;
        Break;
      end;
    end;
    if mCommon then
    begin
      Exit(mWord);
    end;
  end;
end;

class function TAtlasSelectionSets.Missing(const ASet: TAtlasSelectionSet;
  const AExisting: TArray<string>): TArray<string>;
var
  mMember: string;
begin
  Result := nil;
  for mMember in ASet.Members do
  begin
    if IndexOfText(AExisting, mMember) < 0 then
    begin
      Result := Result + [mMember];
    end;
  end;
end;

class function TAtlasSelectionSets.StorePath(const AFormFile: string; AShared: Boolean;
  const ALocalData, ATemp: string): string;
begin
  Result := TAtlasDesignerFormStore.StorePath(AFormFile, AShared, ALocalData, ATemp, cSharedFile, cLocalFile);
end;

class function TAtlasSelectionSets.FormKey(const AFormFile: string; AShared: Boolean): string;
begin
  Result := TAtlasDesignerFormStore.FormKey(AFormFile, AShared);
end;

{ TAtlasSetMenu }

class function TAtlasSetMenu.TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer;
begin
  Result := AIndex * (Ord(High(TAtlasSetAction)) + 1) + Ord(AAction);
end;

class function TAtlasSetMenu.TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean;
var
  mCount: Integer;
begin
  mCount := Ord(High(TAtlasSetAction)) + 1;
  AIndex := -1;
  AAction := TAtlasSetAction.Restore;
  Result := ATag >= 0;
  if Result then
  begin
    AIndex := ATag div mCount;
    AAction := TAtlasSetAction(ATag mod mCount);
  end;
end;

class function TAtlasSetMenu.ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction;
begin
  Result := AAction;
  if AAction <> TAtlasSetAction.Restore then
  begin
    Exit;
  end;
  if AShift then
  begin
    Result := TAtlasSetAction.Add;
  end
  else if ACtrl then
  begin
    Result := TAtlasSetAction.Remove;
  end;
end;

class function TAtlasSetMenu.Selects(AAction: TAtlasSetAction): Boolean;
begin
  Result := AAction in [TAtlasSetAction.Restore, TAtlasSetAction.Add, TAtlasSetAction.Remove];
end;

class function TAtlasSetMenu.Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean;
begin
  Result := (AMemberCount > 0) or not Selects(AAction);
end;

class function TAtlasSetMenu.BreakBefore(AAction: TAtlasSetAction): Boolean;
begin
  Result := AAction in [TAtlasSetAction.Overwrite, TAtlasSetAction.Up];
end;

class function TAtlasSetMenu.ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer;
begin
  Result := -1;
  if ACtrlShift and (AKey >= Ord('1')) and (AKey <= Ord('9')) then
  begin
    Result := AKey - Ord('1');
  end;
end;

class function TAtlasSetMenu.Combined(const ACurrent, ASet: TArray<TComponent>;
  AAction: TAtlasSetAction): TArray<TComponent>;
var
  mComponent: TComponent;
begin
  if AAction = TAtlasSetAction.Restore then
  begin
    Result := ASet;
    Exit;
  end;
  Result := nil;
  for mComponent in ACurrent do
  begin
    if (AAction = TAtlasSetAction.Add) or not TAtlasDesignerNames.ContainsComponent(ASet, mComponent) then
    begin
      Result := Result + [mComponent];
    end;
  end;
  if AAction = TAtlasSetAction.Add then
  begin
    for mComponent in ASet do
    begin
      if not TAtlasDesignerNames.ContainsComponent(Result, mComponent) then
      begin
        Result := Result + [mComponent];
      end;
    end;
  end;
end;

{ TAtlasSetMenuService }

function TAtlasSetMenuService.TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer;
begin
  Result := TAtlasSetMenu.TagOf(AIndex, AAction);
end;

function TAtlasSetMenuService.TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean;
begin
  Result := TAtlasSetMenu.TryDecode(ATag, AIndex, AAction);
end;

function TAtlasSetMenuService.ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction;
begin
  Result := TAtlasSetMenu.ClickAction(AAction, AShift, ACtrl);
end;

function TAtlasSetMenuService.Selects(AAction: TAtlasSetAction): Boolean;
begin
  Result := TAtlasSetMenu.Selects(AAction);
end;

function TAtlasSetMenuService.Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean;
begin
  Result := TAtlasSetMenu.Enabled(AAction, AMemberCount);
end;

function TAtlasSetMenuService.BreakBefore(AAction: TAtlasSetAction): Boolean;
begin
  Result := TAtlasSetMenu.BreakBefore(AAction);
end;

function TAtlasSetMenuService.ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer;
begin
  Result := TAtlasSetMenu.ShortcutIndex(AKey, ACtrlShift);
end;

function TAtlasSetMenuService.Combined(const ACurrent, ASet: TArray<TComponent>;
    AAction: TAtlasSetAction): TArray<TComponent>;
begin
  Result := TAtlasSetMenu.Combined(ACurrent, ASet, AAction);
end;

{ TAtlasSelectionSetsInstance }

function TAtlasSelectionSetsInstance.SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
begin
  Result := FImpl.SetsOf(AForm);
end;

function TAtlasSelectionSetsInstance.Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
begin
  Result := FImpl.Add(AForm, AName, AMembers);
end;

procedure TAtlasSelectionSetsInstance.Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
begin
  FImpl.Replace(AForm, AIndex, AMembers);
end;

procedure TAtlasSelectionSetsInstance.Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
begin
  FImpl.Extend(AForm, AIndex, AMembers);
end;

procedure TAtlasSelectionSetsInstance.Rename(const AForm: string; AIndex: Integer; const AName: string);
begin
  FImpl.Rename(AForm, AIndex, AName);
end;

procedure TAtlasSelectionSetsInstance.Delete(const AForm: string; AIndex: Integer);
begin
  FImpl.Delete(AForm, AIndex);
end;

procedure TAtlasSelectionSetsInstance.Move(const AForm: string; AIndex, ADelta: Integer);
begin
  FImpl.Move(AForm, AIndex, ADelta);
end;

procedure TAtlasSelectionSetsInstance.ComponentRenamed(const AForm, AOldName, ANewName: string);
begin
  FImpl.ComponentRenamed(AForm, AOldName, ANewName);
end;

procedure TAtlasSelectionSetsInstance.ComponentDeleted(const AForm, AName: string);
begin
  FImpl.ComponentDeleted(AForm, AName);
end;

function TAtlasSelectionSetsInstance.ToJson: string;
begin
  Result := FImpl.ToJson;
end;

function TAtlasSelectionSetsInstance.LoadJson(const AText: string): Boolean;
begin
  Result := FImpl.LoadJson(AText);
end;

function TAtlasSelectionSetsInstance.GetChanged: Boolean;
begin
  Result := FImpl.Changed;
end;

procedure TAtlasSelectionSetsInstance.SetChanged(const AValue: Boolean);
begin
  FImpl.Changed := AValue;
end;

{ TAtlasSelectionSetStoresService }

function TAtlasSelectionSetStoresService.New: IAtlasSelectionSets;
begin
  Result := TAtlasSelectionSetsInstance.Create(TAtlasSelectionSets.Create, True);
end;

function TAtlasSelectionSetStoresService.ShortcutOf(AIndex: Integer): Integer;
begin
  Result := TAtlasSelectionSets.ShortcutOf(AIndex);
end;

function TAtlasSelectionSetStoresService.SuggestName(const AMembers: TArray<string>): string;
begin
  Result := TAtlasSelectionSets.SuggestName(AMembers);
end;

function TAtlasSelectionSetStoresService.Missing(const ASet: TAtlasSelectionSet;
  const AExisting: TArray<string>): TArray<string>;
begin
  Result := TAtlasSelectionSets.Missing(ASet, AExisting);
end;

function TAtlasSelectionSetStoresService.StorePath(const AFormFile: string; AShared: Boolean;
  const ALocalData, ATemp: string): string;
begin
  Result := TAtlasSelectionSets.StorePath(AFormFile, AShared, ALocalData, ATemp);
end;

function TAtlasSelectionSetStoresService.FormKey(const AFormFile: string; AShared: Boolean): string;
begin
  Result := TAtlasSelectionSets.FormKey(AFormFile, AShared);
end;

end.
