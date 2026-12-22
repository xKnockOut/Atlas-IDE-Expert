/// <summary>Registry und einfache Zeilen des Atlas-Statusfelds (#591): threadsichere Liste mit Beobachtern und Zeilen
/// mit festen Daten, ohne VCL.</summary>
/// <remarks>
/// Registry und Zeilen des Atlas-Statusfelds (#591), ohne VCL:
/// - TAtlasStatusRegistry: threadsichere Liste der Zeilen, sortiert nach
///   Order und Kennung, mit Beobachtern für Änderungen. Default ist die
///   Registry des Plugins; Tests legen eigene an.
/// - TAtlasStatusLine: einfache Zeile mit Text, Kurztext, Zustand und optionaler
///   Aktion, dazu Kurzform und Zusatz für die Zustandskachel (#754,
///   IAtlasStatusBrief); Update meldet nur echte Änderungen an die Registry.
///   Gibt die Registry eine Zeile ab (Remove oder Ersetzen), löst sie sie über
///   IAtlasStatusDetach: Aktion und Schalter gehören dem anmeldenden Modul, die
///   Zeile aber lebt weiter, solange Statusfeld oder Fenster sie halten, auch
///   über das Entladen des Moduls hinaus.
/// - TAtlasOptionalStatusLine: Zeile, die nur dasteht, solange es etwas zu zeigen gibt (Index-Lücken #2993, Auflösung
///   #3958).
/// - ReleaseOwned beim Abmelden eines Moduls (Regel 3): nimmt die Zeilen heraus,
///   deren Code oder Rückrufe dem Modul gehören, auch wenn es sie selbst nie
///   abgemeldet hat, löst sie und meldet seine Beobachter ab.
/// - TAtlasStatusSummary: was das Feld zeigt: sichtbare Zeilen (ohne
///   statusField.hidden), Gesamtzustand (der schlechteste aller Zeilen), Text
///   „Atlas“ bzw. „Atlas · 2 Fehler“ und Tooltip mit den Zeilen, die nicht grün sind.
/// </remarks>
unit Atlas.Plugin.Status.Registry;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Notifications.Listeners,
  Atlas.Plugin.Notifications.OrderedItems;

type
  /// <summary>Zeile, deren Rückrufe einem anderen Modul gehören können als ihr Code (TAtlasStatusLine).</summary>
  IAtlasStatusOwned = interface
    ['{6C2B8E57-1F4A-4D93-A7B0-E5D3C9128F46}']
    /// <summary>Gehört ein Rückruf der Zeile AOwned?</summary>
    function UsesOwned(const AOwned: TAtlasOwnedCode): Boolean;
  end;

  /// <summary>Zeilen nach Order und Kennung.</summary>
  TAtlasStatusItems = class(TAtlasOrderedItems<IAtlasStatusItem>)
  protected
    function IdOf(const AItem: IAtlasStatusItem): string; override;
    function OrderOf(const AItem: IAtlasStatusItem): Integer; override;
  end;

  TAtlasStatusRegistry = class(TInterfacedObject, IAtlasStatusRegistry)
  private
    FItems: TAtlasStatusItems;
    FListeners: TAtlasNotificationListeners;
    class var FDefault: IAtlasStatusRegistry;
    class var FDefaultObject: TAtlasStatusRegistry;
  public
    /// <summary>Leere Registry ohne Beobachter.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Add(const AItem: IAtlasStatusItem);
    /// <inheritdoc/>
    procedure Remove(const AId: string);
    /// <inheritdoc/>
    function Find(const AId: string): IAtlasStatusItem;
    /// <inheritdoc/>
    function Items: TArray<IAtlasStatusItem>;
    /// <inheritdoc/>
    procedure Changed;
    /// <inheritdoc/>
    function Version: Integer;
    /// <inheritdoc/>
    function AddListener(const AListener: TProc): Integer;
    /// <inheritdoc/>
    procedure RemoveListener(AHandle: Integer);
    /// <summary>Zeilen, deren Code oder Rückrufe AOwned gehören (ein Modul meldet sich ab), herausnehmen und lösen,
    /// dazu seine Beobachter abmelden; Ergebnis: ihre Zahl. Mit einer Änderung meldet die Registry sie.</summary>
    function ReleaseOwned(const AOwned: TAtlasOwnedCode): Integer;
    /// <summary>Wie ReleaseOwned an der Registry des Plugins, falls es sie gibt; legt keine an.</summary>
    class function ReleaseOwnedInDefault(const AOwned: TAtlasOwnedCode): Integer; static;
    /// <summary>Registry des Plugins; andere Funktionen melden hier ihre Zeile an.</summary>
    class function Default: IAtlasStatusRegistry; static;
    /// <summary>Gibt die Registry des Plugins frei (Entladen).</summary>
    class procedure ReleaseDefault; static;
  end;

  /// <summary>Zeile mit festen Daten, die der Besitzer über Update setzt. Die Registry hält die Zeile;
  /// die Zeile kennt die Registry nur schwach und muss vor ihr abgemeldet werden.</summary>
  TAtlasStatusLine = class(TInterfacedObject, IAtlasStatusItem, IAtlasStatusBrief, IAtlasStatusHover,
    IAtlasStatusDetach, IAtlasStatusOwned)
  private
    FLock: TCriticalSection;
    FId: string;
    FOrder: Integer;
    FText: string;
    FSummary: string;
    FBrief: string;
    FDetail: string;
    FHover: string;
    FState: TAtlasStatusState;
    FAction: TProc;
    FEnabled: TFunc<Boolean>;
    FRegistry: Pointer;
  public
    /// <summary>Zeile ohne Aktion, angemeldet bei ARegistry unter AId mit Reihenfolge AOrder.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer); overload;
    /// <summary>Zeile mit Aktion AAction, die immer gilt.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer;
      const AAction: TProc); overload;
    /// <summary>Mit Aktion, die nur gilt, solange AEnabled True liefert (Einstellung, z. B. server.statusWindow
    /// #1356); sonst ist die Zeile nicht anklickbar.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer;
      const AAction: TProc; const AEnabled: TFunc<Boolean>); overload;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Id: string;
    /// <inheritdoc/>
    function Text: string;
    /// <inheritdoc/>
    function Summary: string;
    /// <inheritdoc/>
    function State: TAtlasStatusState;
    /// <inheritdoc/>
    function Order: Integer;
    /// <inheritdoc/>
    function HasAction: Boolean;
    /// <inheritdoc/>
    procedure Execute;
    { IAtlasStatusBrief }
    /// <inheritdoc/>
    function Brief: string;
    /// <inheritdoc/>
    function Detail: string;
    { IAtlasStatusHover }
    /// <inheritdoc/>
    function Hover: string;
    /// <summary>Setzt den Inhalt; meldet Changed nur, wenn sich etwas ändert. Aus jedem Thread. Ohne ABrief und
    /// ADetail sind beide leer (die Kachel zeigt dann AText).</summary>
    procedure Update(const AText: string; AState: TAtlasStatusState); overload;
    /// <summary>Wie Update ohne Kurzform und Zusatz, mit Kurztext ASummary.</summary>
    procedure Update(const AText: string; AState: TAtlasStatusState; const ASummary: string); overload;
    /// <summary>Mit Kurzform und Zusatz rechts für die Zustandskachel (#754).</summary>
    procedure Update(const AText: string; AState: TAtlasStatusState; const ASummary, ABrief,
      ADetail: string); overload;
    /// <summary>Text im Tooltip, wenn er mehr zeigen soll als die Zeile; '' = Text der Zeile. Meldet Changed nur
    /// bei einer Änderung. Aus jedem Thread.</summary>
    procedure SetHover(const AText: string);
    /// <summary>Löst die Verbindung zur Registry und gibt Aktion und Schalter frei; danach meldet Update nichts
    /// mehr und die Zeile ist nicht mehr anklickbar. Die Registry ruft es beim Abgeben selbst.</summary>
    procedure Detach;
    { IAtlasStatusOwned }
    /// <inheritdoc/>
    function UsesOwned(const AOwned: TAtlasOwnedCode): Boolean;
  end;

  /// <summary>Zeile, die nur im Statusfeld steht, solange es etwas zu zeigen gibt: Show meldet sie an bzw. frischt
  /// sie auf, Hide meldet sie ab. Nur aus einem Thread; ohne Registry tut sie nichts.</summary>
  TAtlasOptionalStatusLine = class
  private
    FRegistry: IAtlasStatusRegistry;
    FId: string;
    FOrder: Integer;
    FAction: TProc;
    /// <summary>Die angemeldete Zeile; nil, solange sie nicht dasteht. FItem hält sie.</summary>
    FLine: TAtlasStatusLine;
    FItem: IAtlasStatusItem;
  public
    /// <summary>Noch nicht angemeldete Zeile AId für ARegistry mit Reihenfolge AOrder und Aktion AAction.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer;
      const AAction: TProc);
    /// <summary>Meldet die Zeile ab.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt die Zeile mit Text AText, Zustand AState und Kurztext ASummary.</summary>
    procedure Show(const AText: string; AState: TAtlasStatusState; const ASummary: string);
    /// <summary>Nimmt die Zeile heraus; ohne Zeile nichts.</summary>
    procedure Hide;
    /// <summary>Steht die Zeile im Statusfeld?</summary>
    function Visible: Boolean;
  end;

  TAtlasStatusSummary = class
  public const
    cFieldCaption = 'Atlas';
    cSeparator = ' · ';
  public
    /// <summary>AItems ohne die Kennungen in AHidden (ohne Groß-/Kleinschreibung).</summary>
    class function Visible(const AItems: TArray<IAtlasStatusItem>;
      const AHidden: TArray<string>): TArray<IAtlasStatusItem>; static;
    /// <summary>Schlechtester Zustand aller Zeilen; Neutral ohne Zeilen.</summary>
    class function Overall(const AItems: TArray<IAtlasStatusItem>): TAtlasStatusState; static;
    /// <summary>Wichtigste Zeile: schlechtester Zustand, dann Reihenfolge; nil ohne Zeilen.</summary>
    class function Leading(const AItems: TArray<IAtlasStatusItem>): IAtlasStatusItem; static;
    /// <summary>„Atlas“, mit AShowSummary und gelber oder roter wichtigster Zeile mit Kurztext
    /// „Atlas · Kurztext“.</summary>
    class function FieldText(const AItems: TArray<IAtlasStatusItem>; AShowSummary: Boolean): string; overload; static;
    /// <summary>Wie oben; dazu immer der Kurztext der gelben oder roten Zeile AAlwaysId (Fortschritt des
    /// Symbol-Index), auch ohne AShowSummary und wenn eine andere Zeile wichtiger ist:
    /// „Atlas · Server langsam · Index 45 %“.</summary>
    class function FieldText(const AItems: TArray<IAtlasStatusItem>; AShowSummary: Boolean;
      const AAlwaysId: string): string; overload; static;
    /// <summary>Zeilen, die nicht grün sind, eine je Zeile; ohne solche „Atlas: alles in Ordnung“.</summary>
    class function Tooltip(const AItems: TArray<IAtlasStatusItem>): string; static;
    /// <summary>Kennungen aus einem Text mit Komma, Semikolon oder Leerzeichen.</summary>
    class function ParseIds(const AText: string): TArray<string>; static;
    /// <summary>Kennungen durch Komma und Leerzeichen getrennt.</summary>
    class function JoinIds(const AIds: TArray<string>): string; static;
  end;

implementation

uses
  Atlas.Text.Locked,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}
type
  TRegistryText = (AllGood);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TRegistryText] of string = (
    ('%s: alles in Ordnung'),
    ('%s: all good'));

function UiText(AId: TRegistryText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

{ TAtlasStatusItems }

function TAtlasStatusItems.IdOf(const AItem: IAtlasStatusItem): string;
begin
  Result := AItem.Id;
end;

function TAtlasStatusItems.OrderOf(const AItem: IAtlasStatusItem): Integer;
begin
  Result := AItem.Order;
end;

{ TAtlasStatusRegistry }

constructor TAtlasStatusRegistry.Create;
begin
  inherited Create;
  FItems := TAtlasStatusItems.Create;
  FListeners := TAtlasNotificationListeners.Create;
end;

destructor TAtlasStatusRegistry.Destroy;
begin
  FListeners.Free;
  FItems.Free;
  inherited;
end;

/// <summary>Abgegebene Zeile lösen: Ihre Rückrufe gehören dem Modul, sie selbst lebt in Kopien weiter.</summary>
procedure DetachItem(const AItem: IAtlasStatusItem);
var
  mDetach: IAtlasStatusDetach;
begin
  if Supports(AItem, IAtlasStatusDetach, mDetach) then
  begin
    mDetach.Detach;
  end;
end;

procedure TAtlasStatusRegistry.Add(const AItem: IAtlasStatusItem);
var
  mReplaced: IAtlasStatusItem;
begin
  if AItem = nil then
  begin
    Exit;
  end;
  if FItems.Put(AItem, mReplaced) and (mReplaced <> AItem) then
  begin
    DetachItem(mReplaced);
  end;
  FListeners.Changed;
end;

procedure TAtlasStatusRegistry.Remove(const AId: string);
var
  mRemoved: IAtlasStatusItem;
begin
  if FItems.Take(AId, mRemoved) then
  begin
    DetachItem(mRemoved);
    FListeners.Changed;
  end;
end;

function TAtlasStatusRegistry.Find(const AId: string): IAtlasStatusItem;
begin
  FItems.Find(AId, Result);
end;

function TAtlasStatusRegistry.Items: TArray<IAtlasStatusItem>;
begin
  Result := FItems.ToArray;
end;

procedure TAtlasStatusRegistry.Changed;
begin
  FListeners.Changed;
end;

function TAtlasStatusRegistry.Version: Integer;
begin
  Result := FListeners.Version;
end;

function TAtlasStatusRegistry.AddListener(const AListener: TProc): Integer;
begin
  Result := FListeners.Add(AListener);
end;

procedure TAtlasStatusRegistry.RemoveListener(AHandle: Integer);
begin
  FListeners.Remove(AHandle);
end;

/// <summary>Gehört AItem selbst oder einer seiner Rückrufe AOwned?</summary>
function ItemOwned(const AItem: IAtlasStatusItem; const AOwned: TAtlasOwnedCode): Boolean;
var
  mOwned: IAtlasStatusOwned;
begin
  Result := AOwned(Pointer(AItem)) or (Supports(AItem, IAtlasStatusOwned, mOwned) and mOwned.UsesOwned(AOwned));
end;

function TAtlasStatusRegistry.ReleaseOwned(const AOwned: TAtlasOwnedCode): Integer;
var
  mItem, mTaken: IAtlasStatusItem;
begin
  Result := 0;
  for mItem in FItems.ToArray do
  begin
    if ItemOwned(mItem, AOwned) and FItems.Take(mItem.Id, mTaken) then
    begin
      DetachItem(mTaken);
      Inc(Result);
    end;
  end;
  Inc(Result, FListeners.RemoveOwned(AOwned));
  if Result > 0 then
  begin
    FListeners.Changed;
  end;
end;

class function TAtlasStatusRegistry.ReleaseOwnedInDefault(const AOwned: TAtlasOwnedCode): Integer;
var
  mRegistry: IAtlasStatusRegistry;
begin
  Result := 0;
  // Eigene Referenz: Die Registry bleibt bis zum Ende bestehen, auch wenn ReleaseDefault dazwischenkommt.
  mRegistry := FDefault;
  if mRegistry <> nil then
  begin
    Result := FDefaultObject.ReleaseOwned(AOwned);
  end;
end;

class function TAtlasStatusRegistry.Default: IAtlasStatusRegistry;
begin
  if FDefault = nil then
  begin
    FDefaultObject := TAtlasStatusRegistry.Create;
    FDefault := FDefaultObject;
  end;
  Result := FDefault;
end;

class procedure TAtlasStatusRegistry.ReleaseDefault;
begin
  FDefaultObject := nil;
  FDefault := nil;
end;

{ TAtlasStatusLine }

constructor TAtlasStatusLine.Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer);
begin
  Create(ARegistry, AId, AOrder, nil);
end;

constructor TAtlasStatusLine.Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer;
  const AAction: TProc);
begin
  Create(ARegistry, AId, AOrder, AAction, nil);
end;

constructor TAtlasStatusLine.Create(const ARegistry: IAtlasStatusRegistry; const AId: string; AOrder: Integer;
  const AAction: TProc; const AEnabled: TFunc<Boolean>);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FRegistry := Pointer(ARegistry);
  FId := AId;
  FOrder := AOrder;
  FAction := AAction;
  FEnabled := AEnabled;
  FState := TAtlasStatusState.Neutral;
end;

destructor TAtlasStatusLine.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TAtlasStatusLine.Id: string;
begin
  Result := FId;
end;

function TAtlasStatusLine.Text: string;
begin
  Result := TTextLocked.Read<string>(FLock, FText);
end;

function TAtlasStatusLine.Summary: string;
begin
  Result := TTextLocked.Read<string>(FLock, FSummary);
end;

function TAtlasStatusLine.State: TAtlasStatusState;
begin
  Result := TTextLocked.Read<TAtlasStatusState>(FLock, FState);
end;

function TAtlasStatusLine.Order: Integer;
begin
  Result := FOrder;
end;

function TAtlasStatusLine.HasAction: Boolean;
var
  mAction: TProc;
  mEnabled: TFunc<Boolean>;
begin
  // Kopien unter der Sperre: Detach kann Aktion und Schalter aus einem anderen Thread freigeben.
  FLock.Enter;
  try
    mAction := FAction;
    mEnabled := FEnabled;
  finally
    FLock.Leave;
  end;
  Result := Assigned(mAction) and (not Assigned(mEnabled) or mEnabled());
end;

procedure TAtlasStatusLine.Execute;
var
  mAction: TProc;
begin
  if not HasAction then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    mAction := FAction;
  finally
    FLock.Leave;
  end;
  if Assigned(mAction) then
  begin
    mAction();
  end;
end;

function TAtlasStatusLine.Brief: string;
begin
  Result := TTextLocked.Read<string>(FLock, FBrief);
end;

function TAtlasStatusLine.Detail: string;
begin
  Result := TTextLocked.Read<string>(FLock, FDetail);
end;

procedure TAtlasStatusLine.Update(const AText: string; AState: TAtlasStatusState);
begin
  Update(AText, AState, '');
end;

procedure TAtlasStatusLine.Update(const AText: string; AState: TAtlasStatusState; const ASummary: string);
begin
  Update(AText, AState, ASummary, '', '');
end;

procedure TAtlasStatusLine.Update(const AText: string; AState: TAtlasStatusState; const ASummary, ABrief,
  ADetail: string);
var
  mDifferent: Boolean;
  mRegistry: Pointer;
begin
  FLock.Enter;
  try
    mDifferent := (FText <> AText) or (FState <> AState) or (FSummary <> ASummary) or (FBrief <> ABrief) or
      (FDetail <> ADetail);
    FText := AText;
    FState := AState;
    FSummary := ASummary;
    FBrief := ABrief;
    FDetail := ADetail;
    mRegistry := FRegistry;
  finally
    FLock.Leave;
  end;
  if mDifferent and (mRegistry <> nil) then
  begin
    IAtlasStatusRegistry(mRegistry).Changed;
  end;
end;

function TAtlasStatusLine.Hover: string;
begin
  Result := TTextLocked.Read<string>(FLock, FHover);
end;

procedure TAtlasStatusLine.SetHover(const AText: string);
var
  mDifferent: Boolean;
  mRegistry: Pointer;
begin
  FLock.Enter;
  try
    mDifferent := FHover <> AText;
    FHover := AText;
    mRegistry := FRegistry;
  finally
    FLock.Leave;
  end;
  if mDifferent and (mRegistry <> nil) then
  begin
    IAtlasStatusRegistry(mRegistry).Changed;
  end;
end;

procedure TAtlasStatusLine.Detach;
begin
  // Rückrufe jetzt freigeben, solange das Modul noch geladen ist; wer die Zeile hält, erreicht es danach nicht mehr.
  FLock.Enter;
  try
    FRegistry := nil;
    FAction := nil;
    FEnabled := nil;
  finally
    FLock.Leave;
  end;
end;

function TAtlasStatusLine.UsesOwned(const AOwned: TAtlasOwnedCode): Boolean;
var
  mAction: TProc;
  mEnabled: TFunc<Boolean>;
begin
  FLock.Enter;
  try
    mAction := FAction;
    mEnabled := FEnabled;
  finally
    FLock.Leave;
  end;
  Result := (Assigned(mAction) and AOwned(PPointer(@mAction)^)) or
    (Assigned(mEnabled) and AOwned(PPointer(@mEnabled)^));
end;

{ TAtlasOptionalStatusLine }

constructor TAtlasOptionalStatusLine.Create(const ARegistry: IAtlasStatusRegistry; const AId: string;
  AOrder: Integer; const AAction: TProc);
begin
  inherited Create;
  FRegistry := ARegistry;
  FId := AId;
  FOrder := AOrder;
  FAction := AAction;
end;

destructor TAtlasOptionalStatusLine.Destroy;
begin
  Hide;
  inherited;
end;

procedure TAtlasOptionalStatusLine.Show(const AText: string; AState: TAtlasStatusState; const ASummary: string);
begin
  if FRegistry = nil then
  begin
    Exit;
  end;
  if FLine = nil then
  begin
    FLine := TAtlasStatusLine.Create(FRegistry, FId, FOrder, FAction);
    FItem := FLine;
    FRegistry.Add(FItem);
  end;
  FLine.Update(AText, AState, ASummary);
end;

procedure TAtlasOptionalStatusLine.Hide;
begin
  if FLine = nil then
  begin
    Exit;
  end;
  // Die Registry löst die Zeile beim Abgeben selbst (Detach).
  FRegistry.Remove(FId);
  FLine := nil;
  FItem := nil;
end;

function TAtlasOptionalStatusLine.Visible: Boolean;
begin
  Result := FLine <> nil;
end;

{ TAtlasStatusSummary }

class function TAtlasStatusSummary.Visible(const AItems: TArray<IAtlasStatusItem>;
  const AHidden: TArray<string>): TArray<IAtlasStatusItem>;
var
  mItem: IAtlasStatusItem;
  mHidden: string;
  mSkip: Boolean;
begin
  Result := nil;
  for mItem in AItems do
  begin
    mSkip := False;
    for mHidden in AHidden do
    begin
      if SameText(Trim(mHidden), mItem.Id) then
      begin
        mSkip := True;
      end;
    end;
    if not mSkip then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TAtlasStatusSummary.Overall(const AItems: TArray<IAtlasStatusItem>): TAtlasStatusState;
var
  mItem: IAtlasStatusItem;
begin
  Result := TAtlasStatusState.Neutral;
  for mItem in AItems do
  begin
    if Ord(mItem.State) > Ord(Result) then
    begin
      Result := mItem.State;
    end;
  end;
end;

class function TAtlasStatusSummary.Leading(const AItems: TArray<IAtlasStatusItem>): IAtlasStatusItem;
var
  mItem: IAtlasStatusItem;
begin
  // AItems ist nach Reihenfolge sortiert: die erste Zeile mit dem schlechtesten Zustand.
  Result := nil;
  for mItem in AItems do
  begin
    if (Result = nil) or (Ord(mItem.State) > Ord(Result.State)) then
    begin
      Result := mItem;
    end;
  end;
end;

class function TAtlasStatusSummary.FieldText(const AItems: TArray<IAtlasStatusItem>;
  AShowSummary: Boolean): string;
begin
  Result := FieldText(AItems, AShowSummary, '');
end;

class function TAtlasStatusSummary.FieldText(const AItems: TArray<IAtlasStatusItem>; AShowSummary: Boolean;
  const AAlwaysId: string): string;
var
  mLead, mItem: IAtlasStatusItem;
begin
  Result := cFieldCaption;
  mLead := nil;
  if AShowSummary then
  begin
    mLead := Leading(AItems);
  end;
  if (mLead <> nil) and (Ord(mLead.State) >= Ord(TAtlasStatusState.Yellow)) and (mLead.Summary <> '') then
  begin
    Result := Result + cSeparator + mLead.Summary;
  end
  else
  begin
    mLead := nil;
  end;
  if AAlwaysId = '' then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if SameText(mItem.Id, AAlwaysId) and (mItem <> mLead) and (Ord(mItem.State) >= Ord(TAtlasStatusState.Yellow)) and
      (mItem.Summary <> '') then
    begin
      Result := Result + cSeparator + mItem.Summary;
      Exit;
    end;
  end;
end;

/// <summary>Text der Zeile AItem im Tooltip: ihr eigener Tooltip-Text, sonst die Zeile des Fensters.</summary>
function HoverText(const AItem: IAtlasStatusItem): string;
var
  mHover: IAtlasStatusHover;
begin
  Result := '';
  if Supports(AItem, IAtlasStatusHover, mHover) then
  begin
    Result := mHover.Hover;
  end;
  if Result = '' then
  begin
    Result := AItem.Text;
  end;
end;

class function TAtlasStatusSummary.Tooltip(const AItems: TArray<IAtlasStatusItem>): string;
var
  mItem: IAtlasStatusItem;
  mLines: TArray<string>;
begin
  mLines := nil;
  for mItem in AItems do
  begin
    if (mItem.State <> TAtlasStatusState.Green) and (mItem.Text <> '') then
    begin
      mLines := mLines + [HoverText(mItem)];
    end;
  end;
  if Length(mLines) = 0 then
  begin
    Result := Format(UiText(TRegistryText.AllGood), [cFieldCaption]);
  end
  else
  begin
    Result := string.Join(sLineBreak, mLines);
  end;
end;

class function TAtlasStatusSummary.ParseIds(const AText: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AText.Split([',', ';', ' ', #9, #13, #10]) do
  begin
    if Trim(mPart) <> '' then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TAtlasStatusSummary.JoinIds(const AIds: TArray<string>): string;
begin
  Result := string.Join(', ', AIds);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Status.Registry', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
