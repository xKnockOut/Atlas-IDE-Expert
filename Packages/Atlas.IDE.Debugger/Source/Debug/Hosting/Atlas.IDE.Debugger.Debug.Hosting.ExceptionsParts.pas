/// <summary>Teile des Fensters „Exception-Verlauf“ neben Liste und Stapel: Meldungen an die IDE-Schicht und
/// Filterleiste.</summary>
/// <remarks>
/// Teile des Fensters „Exception-Verlauf“ (#517) neben Liste und Stapel, reine
/// VCL:
///   - TAtlasDebugExceptionsHooks: was der Frame an die IDE-Schicht meldet; ein
///     Objekt, das sich Frame und Kontextmenü teilen.
///   - TAtlasDebugExceptionsFilterBar: Leiste oben mit der Auswahl der Klasse
///     („Alle Klassen“ oder eine aus dem Verlauf) und dem Textfilter. Sie merkt
///     sich die Klassen, die die Auswahl zeigt, damit die gewählte Klasse auch
///     nach einem neuen Verlauf stimmt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionsParts;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Was der Frame an die IDE-Schicht meldet; nicht gesetzte Einträge bleiben still. Gehört dem Frame.
  /// </summary>
  TAtlasDebugExceptionsHooks = class
  private
    FOpen: TProc<TAtlasDebugException>;
    FCopy: TProc<TAtlasDebugException>;
    FIgnoreClass: TProc<string, Boolean>;
    FClear: TProc;
    FMessageRule: TProc<TAtlasDebugException, Boolean>;
    FRemoveMessageRules: TProc<string>;
    FMessageRulesOn: Boolean;
    FShowRules: TProc;
  public
    /// <summary>Zur Stelle springen; nur für Einträge mit Quelltext.</summary>
    property Open: TProc<TAtlasDebugException> read FOpen write FOpen;
    /// <summary>Eintrag kopieren.</summary>
    property Copy: TProc<TAtlasDebugException> read FCopy write FCopy;
    /// <summary>Klasse und True = künftig ignorieren, False = wieder anhalten.</summary>
    property IgnoreClass: TProc<string, Boolean> read FIgnoreClass write FIgnoreClass;
    /// <summary>Verlauf leeren.</summary>
    property Clear: TProc read FClear write FClear;
    /// <summary>Regel nach Meldungstext (#2549) im Dialog anlegen; True = ignorieren, False = nur bei solchen
    /// Meldungen anhalten. Nicht gesetzt: keine Menüeinträge.</summary>
    property MessageRule: TProc<TAtlasDebugException, Boolean> read FMessageRule write FMessageRule;
    /// <summary>Regeln mit Meldung für die Klasse entfernen.</summary>
    property RemoveMessageRules: TProc<string> read FRemoveMessageRules write FRemoveMessageRules;
    /// <summary>Menüeinträge der Regeln nach Meldungstext zeigen (debug.exceptionMessageRules).</summary>
    property MessageRulesOn: Boolean read FMessageRulesOn write FMessageRulesOn;
    /// <summary>Fenster „Exception-Regeln“ (#838); nicht gesetzt: kein Menüeintrag.</summary>
    property ShowRules: TProc read FShowRules write FShowRules;
  end;

  /// <summary>Auswahl der Klasse und Textfilter über der Liste (Filterleiste, filtert sofort).</summary>
  TAtlasDebugExceptionsFilterBar = class(TAtlasFilterBar)
  private
    FClassBox: TComboBox;
    FFilter: TEdit;
    /// <summary>Klassen in der Auswahl, ohne „Alle Klassen“.</summary>
    FClasses: TArray<string>;
  protected
    /// <summary>Schmal: Die Klassenauswahl nimmt höchstens zwei Fünftel, der Filter den Rest.</summary>
    procedure Resize; override;
  public
    /// <summary>Auch ohne Fenster anpassen (Resize kommt erst mit WM_SIZE).</summary>
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    /// <summary>AFrame ist Besitzer und Elternfenster; seine Auflösung bestimmt die Größen. AChange meldet jede
    /// Änderung von Klasse oder Filter, AKeyDown die Tasten im Filter.</summary>
    constructor CreateIn(AFrame: TWinControl; AChange: TNotifyEvent; AKeyDown: TKeyEvent);
    /// <summary>Auswahl mit AClasses füllen; die gewählte Klasse bleibt, wenn es sie noch gibt. Braucht ein Fenster
    /// (TComboBox.Items).</summary>
    procedure FillClasses(const AClasses: TArray<string>);
    /// <summary>Gewählte Klasse; '' für „Alle Klassen“.</summary>
    function SelectedClass: string;
    /// <summary>Auswahl der Klasse.</summary>
    property ClassBox: TComboBox read FClassBox;
    /// <summary>Textfilter.</summary>
    property Filter: TEdit read FFilter;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts;

const
  /// <summary>Höhe der Leiste bei 96 dpi.</summary>
  cBarHeight = 30;
  /// <summary>Breite der Auswahl der Klasse bei 96 dpi.</summary>
  cClassBoxWidth = 170;
  /// <summary>Schmal höchstens zwei Fünftel der Leiste für die Klassenauswahl.</summary>
  cClassBoxShare = 2;
  cShareBase = 5;

{ TAtlasDebugExceptionsFilterBar }

constructor TAtlasDebugExceptionsFilterBar.CreateIn(AFrame: TWinControl; AChange: TNotifyEvent;
  AKeyDown: TKeyEvent);
begin
  inherited Create(AFrame);
  Parent := AFrame;
  Align := alTop;
  Delay := 0;
  OnFilter := AChange;
  // Pfeil runter in die Liste samt erster Zeile bleibt beim Fenster.
  OnEditKeyDown := AKeyDown;
  Height := MulDiv(cBarHeight, AFrame.CurrentPPI, 96);

  FClassBox := TComboBox.Create(Self);
  FClassBox.Parent := Self;
  FClassBox.Align := alLeft;
  FClassBox.AlignWithMargins := True;
  FClassBox.Style := csDropDownList;
  FClassBox.Width := MulDiv(cClassBoxWidth, AFrame.CurrentPPI, 96);
  FClassBox.OnChange := AChange;

  FFilter := Edit;
  FFilter.TextHint := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsFilterHint);
end;

procedure TAtlasDebugExceptionsFilterBar.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
  // Ohne Parent kein ClientWidth (braucht ein Fenster).
  if Parent <> nil then
  begin
    Resize;
  end;
end;

procedure TAtlasDebugExceptionsFilterBar.Resize;
var
  mWidth: Integer;
begin
  inherited;
  if FClassBox = nil then
  begin
    Exit;
  end;
  mWidth := MulDiv(cClassBoxWidth, CurrentPPI, 96);
  if mWidth > ClientWidth * cClassBoxShare div cShareBase then
  begin
    mWidth := ClientWidth * cClassBoxShare div cShareBase;
  end;
  if FClassBox.Width <> mWidth then
  begin
    FClassBox.Width := mWidth;
  end;
end;

procedure TAtlasDebugExceptionsFilterBar.FillClasses(const AClasses: TArray<string>);
var
  mKeep, mName: string;
  mIndex: Integer;
begin
  mKeep := SelectedClass;
  FClasses := AClasses;
  FClassBox.Items.BeginUpdate;
  try
    FClassBox.Items.Clear;
    FClassBox.Items.Add(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsAllClasses));
    for mName in FClasses do
    begin
      FClassBox.Items.Add(mName);
    end;
  finally
    FClassBox.Items.EndUpdate;
  end;
  FClassBox.ItemIndex := 0;
  for mIndex := 0 to High(FClasses) do
  begin
    if SameText(FClasses[mIndex], mKeep) then
    begin
      FClassBox.ItemIndex := mIndex + 1;
    end;
  end;
end;

function TAtlasDebugExceptionsFilterBar.SelectedClass: string;
begin
  Result := '';
  if (FClassBox.ItemIndex > 0) and (FClassBox.ItemIndex <= Length(FClasses)) then
  begin
    Result := FClasses[FClassBox.ItemIndex - 1];
  end;
end;

end.
