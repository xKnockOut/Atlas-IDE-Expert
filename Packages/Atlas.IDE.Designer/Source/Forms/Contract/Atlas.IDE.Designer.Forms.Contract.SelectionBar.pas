unit Atlas.IDE.Designer.Forms.Contract.SelectionBar;

// Vertrag zu Atlas.IDE.Designer.Forms.SelectionBar (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    class function Create(const AValue: string): TAtlasBarProp; static;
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
    ['{4482DD6B-5F86-44D6-8402-0B2AD5246E8E}']
    function PathOf(AItem: TAtlasBarItem): string;
    function PropTypeOf(AItem: TAtlasBarItem): string;
    function ElementOf(AItem: TAtlasBarItem): string;
    function TextOf(AItem: TAtlasBarItem): string;
    function StateOf(AItem: TAtlasBarItem; const AProps: TArray<TAtlasBarProp>): TAtlasBarState;
    function HintArgument(AItem: TAtlasBarItem; const AFirstName: string): string;
  end;

  /// <summary>Logik von TAtlasSelectionBar für das Hosting.</summary>
  IAtlasSelectionBar = interface
    ['{ACD92477-B244-42E1-8871-249ACF6FE82C}']
    function ParseItems(const AText: string): TArray<TAtlasBarItem>;
    function GroupOf(AItem: TAtlasBarItem): Integer;
    function Combine(const AProps: TArray<TAtlasBarProp>): TAtlasBarValue;
    function SetHas(const ASet, AElement: string): Boolean;
    function SetWith(const ASet, AElement: string; AOn: Boolean): string;
    function Target(AState: TAtlasBarState): Boolean;
    function NextFontSize(ASize, AStep: Integer): Integer;
    function Place(const ASelection: TRect; const ASize: TSize; const AArea: TRect;
      AGap: Integer): TRect;
    function IsShortcut(const AMode: string): Boolean;
    function Due(AFocused, AShortcut, ARequested: Boolean; ANow, ASince: UInt64;
      ADelayMs: Integer): Boolean;
    function TryFontSize(const AText: string; out ASize: Integer): Boolean;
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
