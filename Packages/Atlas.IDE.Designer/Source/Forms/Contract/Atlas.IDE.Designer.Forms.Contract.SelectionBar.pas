/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.SelectionBar: Datentypen und die Schnittstelle der Logik, über die das
/// Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.SelectionBar (#3093): Datentypen und die Schnittstelle der Logik, über die das
/// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.SelectionBar;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasBarItem = (FontSmaller, FontSize, FontLarger, Bold, Italic, FontColor, Enabled, Visible, ParentFont,
    ParentColor, AnchorLeft, AnchorTop, AnchorRight, AnchorBottom, SameWidth, SameHeight, AlignLeft, AlignCenter,
    AlignRight, Transfer, FitText);
  /// <summary>None: keine markierte Komponente hat die Eigenschaft.</summary>
  TAtlasBarState = (None, Off, On, Mixed);
{$SCOPEDENUMS OFF}

  /// <summary>Wert einer Eigenschaft an einer Komponente; Present = False: hat sie nicht.</summary>
  TAtlasBarProp = record
    Present: Boolean;
    Value: string;
    /// <summary>Vorhandener Wert AValue.</summary>
    class function Create(const AValue: string): TAtlasBarProp; static;
    /// <summary>Eigenschaft fehlt bei der Komponente.</summary>
    class function Missing: TAtlasBarProp; static;
  end;

  TAtlasBarValue = record
    /// <summary>None (keine hat sie), On (alle gleich) oder Mixed.</summary>
    State: TAtlasBarState;
    /// <summary>Gemeinsamer Wert; leer bei Mixed oder None.</summary>
    Value: string;
    /// <summary>Komponenten mit der Eigenschaft.</summary>
    Count: Integer;
    /// <summary>Alle Komponenten.</summary>
    Total: Integer;
    /// <summary>Haben nicht alle die Eigenschaft (Tooltip „für Count von Total“)?</summary>
    function Partial: Boolean;
  end;

  /// <summary>Verfolgte Auswahl: Schlüssel aus Namen und Grenzen, seit wann sie steht und ob die Leiste
  /// angefordert ist.</summary>
  TAtlasBarTracking = record
    Names: string;
    Bounds: string;
    Since: UInt64;
    Requested: Boolean;
    /// <summary>Neue Auswahl (ANames anders): Verzögerung von vorn und Anforderung weg. Nur andere
    /// Grenzen (Ziehen): Verzögerung von vorn.</summary>
    procedure Update(const ANames, ABounds: string; ANow: UInt64);
    /// <summary>Keine Auswahl mehr: beim nächsten Update gilt jede Auswahl als neu.</summary>
    procedure Clear;
  end;

  /// <summary>Alter Wert einer Eigenschaft (Pfad wie Font.Size) einer Komponente.</summary>
  TAtlasBarChange = record
    Name: string;
    Path: string;
    Value: string;
    /// <summary>Alter Wert AValue der Eigenschaft APath der Komponente AName.</summary>
    class function Create(const AName, APath, AValue: string): TAtlasBarChange; static;
  end;

  /// <summary>Ein Klick der Leiste: alte Werte je Formulardatei.</summary>
  TAtlasBarStep = record
    FileName: string;
    Changes: TArray<TAtlasBarChange>;
  end;

  /// <summary>Schritte zum Rückgängigmachen, höchstens cMaxSteps (die ältesten fallen weg).</summary>
  TAtlasBarHistory = record
  public const
    cMaxSteps = 50;
  public
    Steps: TArray<TAtlasBarStep>;
    /// <summary>Schritt merken; ohne Änderungen nichts.</summary>
    procedure Push(const AStep: TAtlasBarStep);
    /// <summary>Gehört der letzte Schritt zur Formulardatei (ohne Groß-/Kleinschreibung)?</summary>
    function CanUndo(const AFileName: string): Boolean;
    /// <summary>Letzten Schritt herausnehmen; False ohne Schritt.</summary>
    function Pop(out AStep: TAtlasBarStep): Boolean;
  end;

  /// <summary>Konstanten von TAtlasSelectionBar, die auch das Hosting braucht.</summary>
  TAtlasSelectionBarConsts = record
  public const
    cMinFontSize = 1;
    cMaxFontSize = 1638;
  end;

  /// <summary>Logik von TAtlasBarItems für das Hosting.</summary>
  IAtlasBarItems = interface
    /// <summary>Pfad der Eigenschaft wie Font.Size; leer bei transfer.</summary>
    ['{4482DD6B-5F86-44D6-8402-0B2AD5246E8E}']
    function PathOf(AItem: TAtlasBarItem): string;
    /// <summary>Verlangter Typ der Eigenschaft; leer = jeder (TCheckBox.Alignment ist kein TAlignment).</summary>
    function PropTypeOf(AItem: TAtlasBarItem): string;
    /// <summary>Element der Menge bzw. eingeschalteter Wert der Umschalter.</summary>
    function ElementOf(AItem: TAtlasBarItem): string;
    /// <summary>Beschriftung des Knopfs.</summary>
    function TextOf(AItem: TAtlasBarItem): string;
    /// <summary>Zustand des Knopfs: Mengen und Umschalter aus den Werten, alle übrigen Off.</summary>
    function StateOf(AItem: TAtlasBarItem; const AProps: TArray<TAtlasBarProp>): TAtlasBarState;
    /// <summary>Argument des Tooltips: Name des Umschalters, Element des Ankers oder Name des ersten Steuerelements
    /// (gleiche Breite/Höhe wie AFirstName); sonst leer.</summary>
    function HintArgument(AItem: TAtlasBarItem; const AFirstName: string): string;
  end;

  /// <summary>Logik von TAtlasSelectionBar für das Hosting.</summary>
  IAtlasSelectionBar = interface
    /// <summary>Knöpfe aus „fontSmaller, bold, …“ in dieser Reihenfolge, ohne Doppelte und Unbekanntes.</summary>
    ['{ACD92477-B244-42E1-8871-249ACF6FE82C}']
    function ParseItems(const AText: string): TArray<TAtlasBarItem>;
    /// <summary>Gruppe des Knopfs (Schrift, Zustand, Layout, Text, Weitere): Trennstrich bei Wechsel.</summary>
    function GroupOf(AItem: TAtlasBarItem): Integer;
    /// <summary>Werte zusammenfassen (Vergleich ohne Groß-/Kleinschreibung).</summary>
    function Combine(const AProps: TArray<TAtlasBarProp>): TAtlasBarValue;
    /// <summary>Enthält die Menge („[a,b]“ oder „a,b“) das Element?</summary>
    function SetHas(const ASet, AElement: string): Boolean;
    /// <summary>Menge mit (AOn) oder ohne das Element, als „[a,b]“; Reihenfolge bleibt, ein neues Element kommt ans
    /// Ende.</summary>
    function SetWith(const ASet, AElement: string; AOn: Boolean): string;
    /// <summary>Wert nach dem Klick auf einen Umschalter: an außer bei On.</summary>
    function Target(AState: TAtlasBarState): Boolean;
    /// <summary>Schriftgröße um AStep Punkte, zwischen cMinFontSize und cMaxFontSize.</summary>
    function NextFontSize(ASize, AStep: Integer): Integer;
    /// <summary>Leiste der Größe ASize über ASelection (Abstand AGap), sonst darunter; waagerecht in AArea. Leeres
    /// Rechteck, wenn die Auswahl nicht in AArea liegt.</summary>
    function Place(const ASelection: TRect; const ASize: TSize; const AArea: TRect;
      AGap: Integer): TRect;
    /// <summary>Modus designer.selectionBar.mode = shortcut (nur auf Tastendruck)?</summary>
    function IsShortcut(const AMode: string): Boolean;
    /// <summary>Darf die Leiste jetzt stehen? Nur mit Fokus im Designer; im Modus shortcut erst nach dem Tastendruck,
    /// sonst erst ADelayMs nach ASince.</summary>
    function Due(AFocused, AShortcut, ARequested: Boolean; ANow, ASince: UInt64;
      ADelayMs: Integer): Boolean;
    /// <summary>Eingabe im Dialog „Schriftgröße“: ganze Zahl zwischen cMinFontSize und cMaxFontSize.</summary>
    function TryFontSize(const AText: string; out ASize: Integer): Boolean;
    /// <summary>Farben des Farbmenüs: zuerst die im Formular verwendeten (AUsed), dann die üblichen (AStandard), ohne
    /// Doppelte. AUsedCount: Zahl der verwendeten vorn (Trennstrich danach).</summary>
    function ColorChoices(const AUsed, AStandard: TArray<Integer>; out AUsedCount: Integer): TArray<Integer>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasBarProp }

class function TAtlasBarProp.Create(const AValue: string): TAtlasBarProp;
begin
  Result.Present := True;
  Result.Value := AValue;
end;

class function TAtlasBarProp.Missing: TAtlasBarProp;
begin
  Result.Present := False;
  Result.Value := '';
end;

{ TAtlasBarValue }

function TAtlasBarValue.Partial: Boolean;
begin
  Result := (Count > 0) and (Count < Total);
end;

{ TAtlasBarTracking }

procedure TAtlasBarTracking.Update(const ANames, ABounds: string; ANow: UInt64);
begin
  if ANames <> Names then
  begin
    Names := ANames;
    Bounds := ABounds;
    Since := ANow;
    Requested := False;
  end
  else if ABounds <> Bounds then
  begin
    Bounds := ABounds;
    Since := ANow;
  end;
end;

procedure TAtlasBarTracking.Clear;
begin
  Names := '';
end;

{ TAtlasBarChange }

class function TAtlasBarChange.Create(const AName, APath, AValue: string): TAtlasBarChange;
begin
  Result.Name := AName;
  Result.Path := APath;
  Result.Value := AValue;
end;

{ TAtlasBarHistory }

procedure TAtlasBarHistory.Push(const AStep: TAtlasBarStep);
begin
  if Length(AStep.Changes) = 0 then
  begin
    Exit;
  end;
  SetLength(Steps, Length(Steps) + 1);
  Steps[High(Steps)] := AStep;
  if Length(Steps) > cMaxSteps then
  begin
    Delete(Steps, 0, Length(Steps) - cMaxSteps);
  end;
end;

function TAtlasBarHistory.CanUndo(const AFileName: string): Boolean;
begin
  Result := (Length(Steps) > 0) and SameText(Steps[High(Steps)].FileName, AFileName);
end;

function TAtlasBarHistory.Pop(out AStep: TAtlasBarStep): Boolean;
begin
  Result := Length(Steps) > 0;
  if Result then
  begin
    AStep := Steps[High(Steps)];
    SetLength(Steps, Length(Steps) - 1);
  end;
end;

end.
