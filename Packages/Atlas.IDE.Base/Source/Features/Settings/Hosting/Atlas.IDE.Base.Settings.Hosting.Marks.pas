/// <summary>Geänderte Werte auf der Optionsseite: Punkt an abweichenden Werten, Zurücksetzen und Filter.</summary>
/// <remarks>
/// Geänderte Werte auf der Optionsseite (#723), ohne Open Tools API: Jedes
/// Bedienelement ist an die Namen seiner Einstellungen gebunden (Registry-Namen
/// aus TAtlasPluginSettings.Load/Save). Weicht ein Wert vom Standard ab, steht
/// ein Punkt „● “ vor der Beschriftung (beim Kontrollkästchen vor dessen Text,
/// sonst vor der Beschriftung der Zeile) und ein Hinweis daran. Ein
/// Kontextmenü an Kontrollkästchen, Auswahllisten, Beschriftungen und Zeilen
/// setzt die Einstellung oder die ganze Seite auf den Standard zurück;
/// Textfelder behalten ihr eigenes Menü (Ausschneiden, Kopieren, Einfügen).
/// Welche Namen geändert sind, bestimmt die Seite (TAtlasSettingsTransfer);
/// diese Klasse zeigt es nur an und meldet Änderungen und Menüklicks.
/// Experimentelle Einstellungen (#834) tragen hinter ihrer Beschriftung das
/// Kennzeichen „[Experimentell]“ als Text (nicht nur Farbe, #447). Filter blendet
/// in den Reitern alles aus, was nicht geändert bzw. nicht experimentell ist.
/// Rahmen einer Funktion (#890, TAtlasSettingsGroup) zählen wie ein Reiter: Ihre
/// Zeilen werden einzeln gefiltert; angeheftete Elemente (Pin: Rahmen, Hauptschalter,
/// Grund der Sperre) bleiben immer sichtbar.
/// Abfragen nach Name und Element schlagen in Verzeichnissen nach (#2372). Fragen
/// über die Lage (NamesIn, NamesWithin, Zeile eines Elements) hängen an Parent, das
/// sich beim Aufbau noch ändert; zwischen BeginQueries und EndQueries gilt ein
/// einmal aufgebauter Stand. Sperren und Zuordnung zu den Knoten fragen das für
/// jedes Element; einzeln durch alle Bindungen dauerte das beim Öffnen jedes
/// Knotens und nach jeder Eingabe spürbar.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Marks;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Menus;

type
  /// <summary>Filter der Optionsseite (#834): alle, nur geänderte, nur experimentelle Einstellungen.</summary>
  TAtlasSettingsFilter = (sfAll, sfModified, sfExperimental);

  TAtlasSettingsBinding = record
    Control: TControl;
    /// <summary>Beschriftung, die den Punkt trägt; beim Kontrollkästchen nil (der Punkt steht in seinem
    /// Text).</summary>
    Caption: TLabel;
    Names: TArray<string>;
    /// <summary>Punkt zeigen (Listen wie die Prüfungen des Release-Wächters: nur Kontextmenü).</summary>
    Mark: Boolean;
    /// <summary>Text und Hinweis vor dem Punkt.</summary>
    Text: string;
    Hint: string;
    Marked: Boolean;
    /// <summary>Gehört zu einer experimentellen Einstellung (#834).</summary>
    Experimental: Boolean;
    /// <summary>Vorheriges OnClick bzw. OnChange; wird weiter aufgerufen.</summary>
    Changed: TNotifyEvent;
  end;

  /// <summary>Bindungen der Bedienelemente an ihre Einstellungen mit Punkt und Kennzeichen; Abfragen nach Namen
  /// und Lage. TAtlasSettingsMarks ergänzt Kontextmenü, Filter und Meldungen.</summary>
  TAtlasSettingsBindingList = class(TComponent)
  public const
    cDot = '● ';
  private
    FBindings: TList<TAtlasSettingsBinding>;
    /// <summary>Erste Bindung je Name (klein geschrieben).</summary>
    FByName: TDictionary<string, Integer>;
    /// <summary>Erste Bindung je Element bzw. Beschriftung.</summary>
    FByControl: TDictionary<TObject, Integer>;
    /// <summary>Tiefe von BeginQueries.</summary>
    FQueries: Integer;
    /// <summary>Stand der Lage während BeginQueries; nil, solange nicht gebraucht.</summary>
    FWithin: TDictionary<TControl, TArray<string>>;
    FInside: TDictionary<TControl, TArray<string>>;
    FFirstChild: TDictionary<TControl, Integer>;
    /// <summary>Namen jedes Elements samt allen Behältern darüber, einmal für den Stand.</summary>
    procedure BuildPlaces;
    /// <summary>Verwirft den Stand der Lage.</summary>
    procedure DropPlaces;
    /// <summary>Lesezugriff auf Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff auf Bindings.</summary>
    function GetBinding(AIndex: Integer): TAtlasSettingsBinding;
    /// <summary>Schreibt Beschriftung und Tooltip der Bindung AIndex mit Punkt und Kennzeichen.</summary>
    procedure Render(AIndex: Integer);
  protected
    /// <summary>Bindung zu AControl (Element, Beschriftung oder Zeile); -1 ohne.</summary>
    function IndexOfControl(AControl: TObject): Integer;
    /// <summary>Bindung anhängen und in die Verzeichnisse aufnehmen.</summary>
    procedure AddBinding(const ABinding: TAtlasSettingsBinding);
    /// <summary>Setzt oder entfernt den Punkt der Bindung AIndex.</summary>
    procedure Apply(AIndex: Integer; AMarked: Boolean);
    /// <summary>Alle Bindungen.</summary>
    property List: TList<TAtlasSettingsBinding> read FBindings;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Viele Fragen nach der Lage am Stück (#2372): NamesIn, NamesWithin und NamesOf antworten bis
    /// EndQueries aus einem einmal aufgebauten Stand. Dazwischen keine Elemente umhängen. Verschachtelbar.
    /// </summary>
    procedure BeginQueries;
    /// <summary>Beendet eine Runde von BeginQueries; am Ende wird der Stand verworfen.</summary>
    procedure EndQueries;
    /// <summary>Punkte nach AModified (Registry-Namen) setzen; AEnabled False nimmt alle weg.</summary>
    procedure Show(const AModified: TArray<string>; AEnabled: Boolean);
    /// <summary>Namen aller Bindungen, deren Element in AParent liegt (Reiter der Seite).</summary>
    function NamesIn(AParent: TWinControl): TArray<string>;
    /// <summary>Namen aller Bindungen, deren Element AControl selbst ist oder darin liegt (#890).</summary>
    function NamesWithin(AControl: TControl): TArray<string>;
    /// <summary>Erstes gebundenes Element mit dem Namen AName; nil ohne.</summary>
    function ControlOfName(const AName: string): TControl;
    /// <summary>Beschriftung der Bindung mit dem Namen AName ohne Punkt und Kennzeichen; '' ohne.</summary>
    function TextOfName(const AName: string): string;
    /// <summary>Trägt eine Bindung in AParent einen Punkt?</summary>
    function HasMarked(AParent: TWinControl): Boolean;
    /// <summary>Namen der Bindung zu AControl (Element, Beschriftung oder Zeile); leer ohne.</summary>
    function NamesOf(AControl: TObject): TArray<string>;
    /// <summary>Trägt AControl (oder seine Beschriftung) einen Punkt?</summary>
    function IsMarked(AControl: TControl): Boolean;
    /// <summary>Bindungen mit einem Namen aus ANames als experimentell kennzeichnen (#834).</summary>
    procedure MarkExperimental(const ANames: TArray<string>);
    /// <summary>Gibt es eine experimentelle Bindung?</summary>
    function HasExperimental: Boolean;
    /// <summary>Ist AControl (oder seine Beschriftung) als experimentell gekennzeichnet?</summary>
    function IsExperimental(AControl: TControl): Boolean;
    /// <summary>Zahl der Bindungen.</summary>
    property Count: Integer read GetCount;
    /// <summary>Bindung Nummer AIndex.</summary>
    property Bindings[AIndex: Integer]: TAtlasSettingsBinding read GetBinding;
  end;

  TAtlasSettingsMarks = class(TAtlasSettingsBindingList)
  private
    FMenu: TPopupMenu;
    FResetItem: TMenuItem;
    FResetPageItem: TMenuItem;
    FLoading: Integer;
    FMenuIndex: Integer;
    FOnChanged: TNotifyEvent;
    FOnReset: TProc<TArray<string>>;
    FOnResetPage: TNotifyEvent;
    FFilter: TAtlasSettingsFilter;
    FHidden: TList<TControl>;
    /// <summary>Ursprüngliche Lage der Elemente der gefilterten Reiter; der Filter rückt die sichtbaren
    /// zusammen.</summary>
    FTops: TDictionary<TControl, Integer>;
    /// <summary>Elemente, die der Filter nie ausblendet (#890).</summary>
    FPinned: TList<TControl>;
    /// <summary>Zeigt ausgeblendete Zeilen wieder und rückt sie an ihren Platz.</summary>
    procedure Restore;
    /// <summary>Schiebt die sichtbaren Zeilen in AContainer ohne Lücken zusammen.</summary>
    procedure Compact(AContainer: TWinControl);
    /// <summary>Zeilen, die AFilter zeigt (samt angehefteten), in AShown; ihre Reiter bzw. Rahmen in
    /// AContainers.</summary>
    procedure CollectRows(AFilter: TAtlasSettingsFilter; AShown, AContainers: TList<TControl>);
    /// <summary>Lage aller Elemente von AContainer merken, die nicht in AShown stehen ausblenden.</summary>
    procedure HideRows(AContainer: TWinControl; AShown: TList<TControl>);
    /// <summary>Beschriftung zu AControl in derselben Zeile; nil ohne.</summary>
    class function FindCaption(AControl: TControl): TLabel; static;
    /// <summary>Gebundenes Element geändert: meldet es über den Haken der Bindung.</summary>
    procedure ControlChanged(Sender: TObject);
    /// <summary>Kontextmenü öffnet sich: Zurücksetzen nur auf gebundenen Elementen.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Menüeintrag: setzt die Einstellungen des Elements zurück.</summary>
    procedure ResetClick(Sender: TObject);
    /// <summary>Menüeintrag: setzt die ganze Seite zurück.</summary>
    procedure ResetPageClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Bindet AControl an ANames; mit AMark False nur Kontextmenü und Zurücksetzen, kein Punkt.</summary>
    procedure Bind(AControl: TControl; const ANames: array of string; AMark: Boolean); overload;
    /// <summary>Bindet AControl an ANames, mit Punkt.</summary>
    procedure Bind(AControl: TControl; const ANames: array of string); overload;
    /// <summary>Liegt in AParent eine Bindung, die der aktuelle Filter zeigt (sfAll: irgendeine)?</summary>
    function HasMatch(AParent: TWinControl): Boolean;
    /// <summary>AControl bleibt beim Filtern immer sichtbar (Rahmen, Hauptschalter, Grund der Sperre).</summary>
    procedure Pin(AControl: TControl);
    /// <summary>Zeilen der Reiter nach AFilter zeigen; sfAll stellt alles wieder her, wie es vorher war.</summary>
    procedure ApplyFilter(AFilter: TAtlasSettingsFilter);
    /// <summary>Aktueller Filter.</summary>
    property Filter: TAtlasSettingsFilter read FFilter;
    /// <summary>Während des Ladens melden Änderungen nichts.</summary>
    procedure BeginLoad;
    /// <summary>Beendet das Laden.</summary>
    procedure EndLoad;
    /// <summary>Kontextmenü der gebundenen Elemente.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Ein gebundenes Element wurde geändert (nicht während des Ladens).</summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    /// <summary>„Auf Standard zurücksetzen“ für diese Namen.</summary>
    property OnReset: TProc<TArray<string>> read FOnReset write FOnReset;
    /// <summary>„Ganze Seite auf Standard zurücksetzen“.</summary>
    property OnResetPage: TNotifyEvent read FOnResetPage write FOnResetPage;
  end;

/// <summary>Liegt AControl in AParent (oder ist es selbst)?</summary>
function ControlInside(AControl, AParent: TControl): Boolean;

implementation

uses
  Atlas.Vcl.Options.Group,
  Atlas.IDE.Base.Settings.Hosting.Texts;

type
  TControlAccess = class(TControl);

/// <summary>Kommt ein Name aus ANames in AOthers vor (ohne Groß-/Kleinschreibung)?</summary>
function AnyNameIn(const ANames, AOthers: TArray<string>): Boolean;
var
  mName, mOther: string;
begin
  for mName in ANames do
  begin
    for mOther in AOthers do
    begin
      if SameText(mName, mOther) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Zeigt AFilter die Bindung?</summary>
function Matches(const ABinding: TAtlasSettingsBinding; AFilter: TAtlasSettingsFilter): Boolean;
begin
  case AFilter of
    sfModified:
      Result := ABinding.Marked;
    sfExperimental:
      Result := ABinding.Experimental;
  else
    Result := True;
  end;
end;

/// <summary>Element direkt im Reiter (rollbarer Inhalt) oder im Rahmen einer Funktion, das AControl trägt: die
/// Zeile oder das Element selbst.</summary>
function RowOf(AControl: TControl): TControl;
begin
  Result := AControl;
  while (Result <> nil) and (Result.Parent <> nil) and not (Result.Parent is TScrollingWinControl) and
    not (Result.Parent is TAtlasSettingsGroup) do
  begin
    Result := Result.Parent;
  end;
end;

function ControlInside(AControl, AParent: TControl): Boolean;
var
  mParent: TControl;
begin
  mParent := AControl;
  while (mParent <> nil) and (mParent <> AParent) do
  begin
    mParent := mParent.Parent;
  end;
  Result := mParent <> nil;
end;

{ TAtlasSettingsBindingList }

constructor TAtlasSettingsBindingList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBindings := TList<TAtlasSettingsBinding>.Create;
  FByName := TDictionary<string, Integer>.Create;
  FByControl := TDictionary<TObject, Integer>.Create;
end;

destructor TAtlasSettingsBindingList.Destroy;
begin
  DropPlaces;
  FByControl.Free;
  FByName.Free;
  FBindings.Free;
  inherited;
end;

procedure TAtlasSettingsBindingList.AddBinding(const ABinding: TAtlasSettingsBinding);
var
  mIndex: Integer;
  mName: string;
begin
  mIndex := FBindings.Add(ABinding);
  // Wie die frühere Suche von vorn: Die erste Bindung gewinnt.
  for mName in ABinding.Names do
  begin
    if not FByName.ContainsKey(LowerCase(mName)) then
    begin
      FByName.Add(LowerCase(mName), mIndex);
    end;
  end;
  if (ABinding.Control <> nil) and not FByControl.ContainsKey(ABinding.Control) then
  begin
    FByControl.Add(ABinding.Control, mIndex);
  end;
  if (ABinding.Caption <> nil) and not FByControl.ContainsKey(ABinding.Caption) then
  begin
    FByControl.Add(ABinding.Caption, mIndex);
  end;
  // Neue Bindung: Ein laufender Stand der Lage gilt nicht mehr.
  DropPlaces;
end;

procedure TAtlasSettingsBindingList.BeginQueries;
begin
  Inc(FQueries);
end;

procedure TAtlasSettingsBindingList.EndQueries;
begin
  Dec(FQueries);
  if FQueries <= 0 then
  begin
    FQueries := 0;
    DropPlaces;
  end;
end;

procedure TAtlasSettingsBindingList.DropPlaces;
begin
  FreeAndNil(FWithin);
  FreeAndNil(FInside);
  FreeAndNil(FFirstChild);
end;

/// <summary>Hängt ANames an den Eintrag zu AKey an.</summary>
procedure AppendNames(AMap: TDictionary<TControl, TArray<string>>; AKey: TControl; const ANames: TArray<string>);
var
  mNames: TArray<string>;
begin
  if not AMap.TryGetValue(AKey, mNames) then
  begin
    mNames := nil;
  end;
  AMap.AddOrSetValue(AKey, mNames + ANames);
end;

procedure TAtlasSettingsBindingList.BuildPlaces;
var
  mIndex: Integer;
  mBinding: TAtlasSettingsBinding;
  mParent: TControl;
begin
  FreeAndNil(FWithin);
  FWithin := TDictionary<TControl, TArray<string>>.Create;
  FreeAndNil(FInside);
  FInside := TDictionary<TControl, TArray<string>>.Create;
  FreeAndNil(FFirstChild);
  FFirstChild := TDictionary<TControl, Integer>.Create;
  for mIndex := 0 to FBindings.Count - 1 do
  begin
    mBinding := FBindings[mIndex];
    if mBinding.Control = nil then
    begin
      Continue;
    end;
    AppendNames(FWithin, mBinding.Control, mBinding.Names);
    mParent := mBinding.Control.Parent;
    if (mParent <> nil) and not FFirstChild.ContainsKey(mParent) then
    begin
      FFirstChild.Add(mParent, mIndex);
    end;
    while mParent <> nil do
    begin
      AppendNames(FWithin, mParent, mBinding.Names);
      AppendNames(FInside, mParent, mBinding.Names);
      mParent := mParent.Parent;
    end;
  end;
end;

function TAtlasSettingsBindingList.GetCount: Integer;
begin
  Result := FBindings.Count;
end;

function TAtlasSettingsBindingList.GetBinding(AIndex: Integer): TAtlasSettingsBinding;
begin
  Result := FBindings[AIndex];
end;

procedure TAtlasSettingsBindingList.Render(AIndex: Integer);
var
  mBinding: TAtlasSettingsBinding;
  mText, mHint: string;
begin
  mBinding := FBindings[AIndex];
  mText := mBinding.Text;
  mHint := mBinding.Hint;
  if mBinding.Experimental then
  begin
    mText := mText + '  [' + TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExperimentalTag) + ']';
  end;
  if mBinding.Marked then
  begin
    mText := cDot + mText;
    mHint := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModifiedHint);
  end;
  if mBinding.Control is TCheckBox then
  begin
    TCheckBox(mBinding.Control).Caption := mText;
    mBinding.Control.Hint := mHint;
    mBinding.Control.ShowHint := mHint <> '';
  end
  else if mBinding.Caption <> nil then
  begin
    mBinding.Caption.Caption := mText;
    mBinding.Caption.Hint := mHint;
    mBinding.Caption.ShowHint := mHint <> '';
  end;
end;

function TAtlasSettingsBindingList.IndexOfControl(AControl: TObject): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if AControl = nil then
  begin
    Exit;
  end;
  if FByControl.TryGetValue(AControl, mIndex) then
  begin
    Exit(mIndex);
  end;
  // Zeile: erste Bindung, deren Element darin liegt.
  if FQueries > 0 then
  begin
    if FFirstChild = nil then
    begin
      BuildPlaces;
    end;
    if (AControl is TControl) and FFirstChild.TryGetValue(TControl(AControl), mIndex) then
    begin
      Result := mIndex;
    end;
    Exit;
  end;
  for mIndex := 0 to FBindings.Count - 1 do
  begin
    if FBindings[mIndex].Control.Parent = AControl then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasSettingsBindingList.Apply(AIndex: Integer; AMarked: Boolean);
var
  mBinding: TAtlasSettingsBinding;
begin
  mBinding := FBindings[AIndex];
  if mBinding.Marked = AMarked then
  begin
    Exit;
  end;
  mBinding.Marked := AMarked;
  FBindings[AIndex] := mBinding;
  Render(AIndex);
end;

procedure TAtlasSettingsBindingList.Show(const AModified: TArray<string>; AEnabled: Boolean);
var
  mIndex: Integer;
begin
  for mIndex := 0 to FBindings.Count - 1 do
  begin
    Apply(mIndex, AEnabled and FBindings[mIndex].Mark and AnyNameIn(FBindings[mIndex].Names, AModified));
  end;
end;

function TAtlasSettingsBindingList.NamesIn(AParent: TWinControl): TArray<string>;
var
  mBinding: TAtlasSettingsBinding;
  mParent: TWinControl;
begin
  Result := nil;
  if FQueries > 0 then
  begin
    if FInside = nil then
    begin
      BuildPlaces;
    end;
    if (AParent = nil) or not FInside.TryGetValue(AParent, Result) then
    begin
      Result := nil;
    end;
    Exit;
  end;
  for mBinding in FBindings do
  begin
    mParent := mBinding.Control.Parent;
    while (mParent <> nil) and (mParent <> AParent) do
    begin
      mParent := mParent.Parent;
    end;
    if mParent <> nil then
    begin
      Result := Result + mBinding.Names;
    end;
  end;
end;

function TAtlasSettingsBindingList.NamesWithin(AControl: TControl): TArray<string>;
var
  mBinding: TAtlasSettingsBinding;
begin
  Result := nil;
  if FQueries > 0 then
  begin
    if FWithin = nil then
    begin
      BuildPlaces;
    end;
    if (AControl = nil) or not FWithin.TryGetValue(AControl, Result) then
    begin
      Result := nil;
    end;
    Exit;
  end;
  for mBinding in FBindings do
  begin
    if ControlInside(mBinding.Control, AControl) then
    begin
      Result := Result + mBinding.Names;
    end;
  end;
end;

function TAtlasSettingsBindingList.ControlOfName(const AName: string): TControl;
var
  mIndex: Integer;
begin
  Result := nil;
  if FByName.TryGetValue(LowerCase(AName), mIndex) then
  begin
    Result := FBindings[mIndex].Control;
  end;
end;

function TAtlasSettingsBindingList.TextOfName(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  if FByName.TryGetValue(LowerCase(AName), mIndex) then
  begin
    Result := StringReplace(FBindings[mIndex].Text, '&', '', [rfReplaceAll]);
  end;
end;

function TAtlasSettingsBindingList.HasMarked(AParent: TWinControl): Boolean;
var
  mBinding: TAtlasSettingsBinding;
begin
  for mBinding in FBindings do
  begin
    if mBinding.Marked and ControlInside(mBinding.Control, AParent) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasSettingsBindingList.NamesOf(AControl: TObject): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOfControl(AControl);
  if mIndex >= 0 then
  begin
    Result := FBindings[mIndex].Names;
  end;
end;

function TAtlasSettingsBindingList.IsMarked(AControl: TControl): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOfControl(AControl);
  Result := (mIndex >= 0) and FBindings[mIndex].Marked;
end;

procedure TAtlasSettingsBindingList.MarkExperimental(const ANames: TArray<string>);
var
  mIndex: Integer;
  mBinding: TAtlasSettingsBinding;
  mFound: Boolean;
begin
  for mIndex := 0 to FBindings.Count - 1 do
  begin
    mBinding := FBindings[mIndex];
    mFound := AnyNameIn(mBinding.Names, ANames);
    if mFound <> mBinding.Experimental then
    begin
      mBinding.Experimental := mFound;
      FBindings[mIndex] := mBinding;
      Render(mIndex);
    end;
  end;
end;

function TAtlasSettingsBindingList.HasExperimental: Boolean;
var
  mBinding: TAtlasSettingsBinding;
begin
  for mBinding in FBindings do
  begin
    if mBinding.Experimental then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasSettingsBindingList.IsExperimental(AControl: TControl): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOfControl(AControl);
  Result := (mIndex >= 0) and FBindings[mIndex].Experimental;
end;

{ TAtlasSettingsMarks }

constructor TAtlasSettingsMarks.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHidden := TList<TControl>.Create;
  FTops := TDictionary<TControl, Integer>.Create;
  FPinned := TList<TControl>.Create;
  FMenu := TPopupMenu.Create(Self);
  FMenu.OnPopup := MenuPopup;
  FResetItem := TMenuItem.Create(FMenu);
  FResetItem.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsResetKey);
  FResetItem.OnClick := ResetClick;
  FMenu.Items.Add(FResetItem);
  FResetPageItem := TMenuItem.Create(FMenu);
  FResetPageItem.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsResetPageMenu);
  FResetPageItem.OnClick := ResetPageClick;
  FMenu.Items.Add(FResetPageItem);
  FMenuIndex := -1;
end;

destructor TAtlasSettingsMarks.Destroy;
begin
  FPinned.Free;
  FTops.Free;
  FHidden.Free;
  inherited;
end;

procedure TAtlasSettingsMarks.Restore;
var
  mRow: TControl;
  mPair: TPair<TControl, Integer>;
begin
  // Vorher ausgeblendete Zeilen wieder zeigen (sie waren beim Filtern sichtbar) und an ihren Platz rücken.
  for mRow in FHidden do
  begin
    mRow.Visible := True;
  end;
  FHidden.Clear;
  for mPair in FTops do
  begin
    if (mPair.Key.Parent is TScrollingWinControl) and mPair.Key.Parent.HandleAllocated then
    begin
      TScrollingWinControl(mPair.Key.Parent).VertScrollBar.Position := 0;
    end;
  end;
  for mPair in FTops do
  begin
    mPair.Key.Top := mPair.Value;
  end;
  FTops.Clear;
end;

procedure TAtlasSettingsMarks.Compact(AContainer: TWinControl);
var
  mTops: TList<Integer>;
  mKnown: THashSet<Integer>;
  mChild, mIndex, mShift, mTop: Integer;
  mVisible: Boolean;
begin
  // Die Reiter stapeln ihre Zeilen mit festen Abständen; ausgeblendete Zeilen hinterließen Lücken.
  // Zeilen mit gleicher Oberkante gelten als eine; sie fällt nur weg, wenn alle ihre Elemente ausgeblendet sind.
  mTops := TList<Integer>.Create;
  mKnown := THashSet<Integer>.Create;
  try
    for mChild := 0 to AContainer.ControlCount - 1 do
    begin
      if mKnown.Add(FTops[AContainer.Controls[mChild]]) then
      begin
        mTops.Add(FTops[AContainer.Controls[mChild]]);
      end;
    end;
    mTops.Sort;
    mShift := 0;
    for mIndex := 0 to mTops.Count - 1 do
    begin
      mTop := mTops[mIndex];
      mVisible := False;
      for mChild := 0 to AContainer.ControlCount - 1 do
      begin
        if (FTops[AContainer.Controls[mChild]] = mTop) and AContainer.Controls[mChild].Visible then
        begin
          mVisible := True;
          AContainer.Controls[mChild].Top := mTop - mShift;
        end;
      end;
      if not mVisible and (mIndex < mTops.Count - 1) then
      begin
        Inc(mShift, mTops[mIndex + 1] - mTop);
      end;
    end;
  finally
    mKnown.Free;
    mTops.Free;
  end;
end;

procedure TAtlasSettingsMarks.CollectRows(AFilter: TAtlasSettingsFilter; AShown, AContainers: TList<TControl>);
var
  mBinding: TAtlasSettingsBinding;
  mRow: TControl;
  mKnown: THashSet<TControl>;
begin
  AShown.AddRange(FPinned);
  mKnown := THashSet<TControl>.Create(AContainers);
  try
    for mBinding in List do
    begin
      mRow := RowOf(mBinding.Control);
      if (mRow = nil) or (mRow.Parent = nil) then
      begin
        Continue;
      end;
      if mKnown.Add(mRow.Parent) then
      begin
        AContainers.Add(mRow.Parent);
      end;
      if Matches(mBinding, AFilter) then
      begin
        AShown.Add(mRow);
        // Beschriftung in eigener Zeile darüber (AddTextLine) bleibt mit sichtbar.
        if mBinding.Caption <> nil then
        begin
          AShown.Add(RowOf(mBinding.Caption));
        end;
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

procedure TAtlasSettingsMarks.HideRows(AContainer: TWinControl; AShown: TList<TControl>);
var
  mChild: Integer;
  mControl: TControl;
begin
  // Lage im nicht gerollten Zustand merken. Position braucht das Fenster; ohne Fenster ist nichts gerollt.
  if (AContainer is TScrollingWinControl) and AContainer.HandleAllocated then
  begin
    TScrollingWinControl(AContainer).VertScrollBar.Position := 0;
  end;
  for mChild := 0 to AContainer.ControlCount - 1 do
  begin
    mControl := AContainer.Controls[mChild];
    FTops.AddOrSetValue(mControl, mControl.Top);
    if mControl.Visible and not AShown.Contains(mControl) then
    begin
      mControl.Visible := False;
      FHidden.Add(mControl);
    end;
  end;
end;

class function TAtlasSettingsMarks.FindCaption(AControl: TControl): TLabel;
var
  mParent, mAbove: TWinControl;
  mIndex: Integer;
  mCandidate: TControl;
begin
  Result := nil;
  mParent := AControl.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  // Zeile mit Beschriftung links und Feld (AddNumber, AddChoice, AddKey).
  for mIndex := 0 to mParent.ControlCount - 1 do
  begin
    if (mParent.Controls[mIndex] is TLabel) and (mParent.Controls[mIndex] <> AControl) then
    begin
      Exit(TLabel(mParent.Controls[mIndex]));
    end;
  end;
  // Feld in eigener Zeile unter seiner Beschriftung (AddTextLine): die Zeile direkt darüber.
  if mParent.Parent = nil then
  begin
    Exit;
  end;
  mAbove := nil;
  for mIndex := 0 to mParent.Parent.ControlCount - 1 do
  begin
    mCandidate := mParent.Parent.Controls[mIndex];
    if (mCandidate is TWinControl) and (mCandidate <> mParent) and (mCandidate.Top < mParent.Top) and
      ((mAbove = nil) or (mCandidate.Top > mAbove.Top)) then
    begin
      mAbove := TWinControl(mCandidate);
    end;
  end;
  if (mAbove <> nil) and (mAbove.ControlCount = 1) and (mAbove.Controls[0] is TLabel) then
  begin
    Result := TLabel(mAbove.Controls[0]);
  end;
end;

procedure TAtlasSettingsMarks.ControlChanged(Sender: TObject);
var
  mIndex: Integer;
  mHandler: TNotifyEvent;
begin
  mIndex := IndexOfControl(Sender);
  if mIndex >= 0 then
  begin
    mHandler := List[mIndex].Changed;
    if Assigned(mHandler) then
    begin
      mHandler(Sender);
    end;
  end;
  if (FLoading = 0) and Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end;
end;

procedure TAtlasSettingsMarks.MenuPopup(Sender: TObject);
begin
  FMenuIndex := IndexOfControl(FMenu.PopupComponent);
  FResetItem.Enabled := FMenuIndex >= 0;
end;

procedure TAtlasSettingsMarks.ResetClick(Sender: TObject);
begin
  if (FMenuIndex >= 0) and (FMenuIndex < List.Count) and Assigned(FOnReset) then
  begin
    FOnReset(List[FMenuIndex].Names);
  end;
end;

procedure TAtlasSettingsMarks.ResetPageClick(Sender: TObject);
begin
  if Assigned(FOnResetPage) then
  begin
    FOnResetPage(Self);
  end;
end;

procedure TAtlasSettingsMarks.Bind(AControl: TControl; const ANames: array of string; AMark: Boolean);
var
  mBinding: TAtlasSettingsBinding;
  mName: string;
begin
  if AControl = nil then
  begin
    Exit;
  end;
  mBinding := Default(TAtlasSettingsBinding);
  mBinding.Control := AControl;
  for mName in ANames do
  begin
    mBinding.Names := mBinding.Names + [mName];
  end;
  mBinding.Mark := AMark;
  if AControl is TCheckBox then
  begin
    mBinding.Text := TCheckBox(AControl).Caption;
    mBinding.Hint := AControl.Hint;
    mBinding.Changed := TCheckBox(AControl).OnClick;
    TCheckBox(AControl).OnClick := ControlChanged;
    TCheckBox(AControl).PopupMenu := FMenu;
  end
  else
  begin
    mBinding.Caption := FindCaption(AControl);
    if mBinding.Caption <> nil then
    begin
      mBinding.Text := mBinding.Caption.Caption;
      mBinding.Hint := mBinding.Caption.Hint;
      mBinding.Caption.PopupMenu := FMenu;
    end;
    if AControl is TComboBox then
    begin
      mBinding.Changed := TComboBox(AControl).OnChange;
      TComboBox(AControl).OnChange := ControlChanged;
      TComboBox(AControl).PopupMenu := FMenu;
    end
    else if AControl is TEdit then
    begin
      // Textfelder behalten ihr Menü; Zurücksetzen über Beschriftung oder Zeile.
      mBinding.Changed := TEdit(AControl).OnChange;
      TEdit(AControl).OnChange := ControlChanged;
    end
    else
    begin
      TControlAccess(AControl).PopupMenu := FMenu;
    end;
    // Die Zeile (nicht der rollbare Reiter selbst) bekommt das Menü mit.
    if (AControl.Parent <> nil) and not (AControl.Parent is TScrollingWinControl) then
    begin
      TControlAccess(AControl.Parent).PopupMenu := FMenu;
    end;
  end;
  AddBinding(mBinding);
end;

procedure TAtlasSettingsMarks.Bind(AControl: TControl; const ANames: array of string);
begin
  Bind(AControl, ANames, True);
end;

function TAtlasSettingsMarks.HasMatch(AParent: TWinControl): Boolean;
var
  mBinding: TAtlasSettingsBinding;
begin
  for mBinding in List do
  begin
    if ControlInside(mBinding.Control, AParent) and Matches(mBinding, FFilter) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasSettingsMarks.Pin(AControl: TControl);
begin
  if (AControl <> nil) and not FPinned.Contains(AControl) then
  begin
    FPinned.Add(AControl);
  end;
end;

procedure TAtlasSettingsMarks.ApplyFilter(AFilter: TAtlasSettingsFilter);
var
  mShown, mContainers: TList<TControl>;
  mContainer: TControl;
begin
  Restore;
  FFilter := AFilter;
  if AFilter = sfAll then
  begin
    Exit;
  end;
  mShown := TList<TControl>.Create;
  mContainers := TList<TControl>.Create;
  try
    CollectRows(AFilter, mShown, mContainers);
    for mContainer in mContainers do
    begin
      HideRows(TWinControl(mContainer), mShown);
      Compact(TWinControl(mContainer));
    end;
  finally
    mContainers.Free;
    mShown.Free;
  end;
end;

procedure TAtlasSettingsMarks.BeginLoad;
begin
  Inc(FLoading);
end;

procedure TAtlasSettingsMarks.EndLoad;
begin
  if FLoading > 0 then
  begin
    Dec(FLoading);
  end;
end;

end.
