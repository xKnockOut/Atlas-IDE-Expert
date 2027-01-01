/// <summary>Werte im angehaltenen Programm und ihre Ergänzungen aus den Teilen des Debuggers.</summary>
/// <remarks>
/// Setzt die Verträge aus Atlas.IDE.Debugger.Debug.Contract.ValueAccess um: die Auswertung über eine eigene
/// TAtlasIdeDebugValues und je Teil des Hovers (Baum #895, Pins #526, Ändern #868, markierte Objekte #839) einen
/// IAtlasDebugHoverPart. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValueAccess;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate;

type
  /// <summary>Auswertung im angehaltenen Programm.</summary>
  TAtlasIdeDebugValueAccess = class(TInterfacedObject, IAtlasDebugValueAccess)
  private
    FValues: TAtlasIdeDebugValues;
  public
    /// <summary>Legt die eigene Auswertung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Stopped: Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <inheritdoc/>
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Erklärung, Zeilen des Baums und Erlaubnis für Aufrufe.</summary>
  TAtlasIdeDebugHoverAccess = class(TInterfacedObject, IAtlasDebugHoverAccess)
  private
    FHoverTree: TAtlasIdeDebugHoverTree;
    FUnavailable: TAtlasIdeDebugUnavailable;
    FEvaluateDecoration: TAtlasIdeEvaluateDecoration;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(AHoverTree: TAtlasIdeDebugHoverTree; AUnavailable: TAtlasIdeDebugUnavailable;
      AEvaluateDecoration: TAtlasIdeEvaluateDecoration);
    /// <summary>Teile des Hovers in der Reihenfolge ihrer Aktionen: Kopieren und Überwachen, Anheften, Ändern; dazu
    /// die markierten Objekte.</summary>
    class function Parts(AEditValue: TAtlasIdeDebugEditValue; AHoverTree: TAtlasIdeDebugHoverTree;
      AObjectMarks: TAtlasIdeDebugObjectMarks; APins: TAtlasIdeDebugPins): TArray<IAtlasDebugHoverPart>; static;
    /// <inheritdoc/>
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    /// <inheritdoc/>
    procedure Row(ARow: Integer);
    /// <inheritdoc/>
    function SideEffectsAllowed: Boolean;
  end;

implementation

type
  /// <summary>Teil ohne Aktionen und Ergänzungen; die Ableitungen überschreiben, was sie beitragen.</summary>
  THoverPart = class(TInterfacedObject, IAtlasDebugHoverPart)
  public
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; virtual;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; virtual;
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue; virtual;
  end;

  /// <summary>Baum des Werts (#895).</summary>
  TTreePart = class(THoverPart)
  private
    FHoverTree: TAtlasIdeDebugHoverTree;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(AHoverTree: TAtlasIdeDebugHoverTree);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue; override;
  end;

  /// <summary>Angeheftete Werte (#526).</summary>
  TPinPart = class(THoverPart)
  private
    FPins: TAtlasIdeDebugPins;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(APins: TAtlasIdeDebugPins);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
  end;

  /// <summary>Wert ändern (#868).</summary>
  TEditPart = class(THoverPart)
  private
    FEditValue: TAtlasIdeDebugEditValue;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(AEditValue: TAtlasIdeDebugEditValue);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
  end;

  /// <summary>Etiketten markierter Objekte (#839).</summary>
  TMarkPart = class(THoverPart)
  private
    FObjectMarks: TAtlasIdeDebugObjectMarks;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(AObjectMarks: TAtlasIdeDebugObjectMarks);
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue; override;
  end;

{ THoverPart }

function THoverPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := nil;
end;

function THoverPart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := False;
end;

function THoverPart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
end;

{ TTreePart }

constructor TTreePart.Create(AHoverTree: TAtlasIdeDebugHoverTree);
begin
  inherited Create;
  FHoverTree := AHoverTree;
end;

function TTreePart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := FHoverTree.Actions(AValue);
end;

function TTreePart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := FHoverTree.Act(AValue, AAction);
end;

function TTreePart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  if FHoverTree.Started then
  begin
    Result := FHoverTree.Decorate(AValue, AFileName, ALine, ARefresh);
  end;
end;

{ TPinPart }

constructor TPinPart.Create(APins: TAtlasIdeDebugPins);
begin
  inherited Create;
  FPins := APins;
end;

function TPinPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := FPins.Actions(AValue);
end;

function TPinPart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := AAction = TAtlasIdeDebugPinsView.cPinAction;
  if Result then
  begin
    FPins.Act(AValue, AFileName, ALine, AAction);
  end;
end;

{ TEditPart }

constructor TEditPart.Create(AEditValue: TAtlasIdeDebugEditValue);
begin
  inherited Create;
  FEditValue := AEditValue;
end;

function TEditPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := FEditValue.Actions(AValue);
end;

function TEditPart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := FEditValue.Act(AValue, AFileName, ALine, AAction);
end;

{ TMarkPart }

constructor TMarkPart.Create(AObjectMarks: TAtlasIdeDebugObjectMarks);
begin
  inherited Create;
  FObjectMarks := AObjectMarks;
end;

function TMarkPart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  if FObjectMarks.Started then
  begin
    Result := FObjectMarks.DecorateHover(AValue, AFileName, ALine);
  end;
end;

{ TAtlasIdeDebugValueAccess }

constructor TAtlasIdeDebugValueAccess.Create;
begin
  inherited Create;
  FValues := TAtlasIdeDebugValues.Create;
end;

destructor TAtlasIdeDebugValueAccess.Destroy;
begin
  FValues.Cancel;
  FValues.Free;
  inherited;
end;

function TAtlasIdeDebugValueAccess.Stopped: Boolean;
begin
  Result := TAtlasIdeDebugValues.Stopped;
end;

function TAtlasIdeDebugValueAccess.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FValues.Evaluate(AExpression, AFileName, ALine, ASideEffects, AOnDone);
end;

function TAtlasIdeDebugValueAccess.EvaluateNow(const AExpression, AFileName: string;
  ALine: Integer): TAtlasDebugValue;
begin
  Result := TAtlasIdeDebugValues.EvaluateNow(AExpression, AFileName, ALine);
end;

procedure TAtlasIdeDebugValueAccess.Cancel;
begin
  FValues.Cancel;
end;

{ TAtlasIdeDebugHoverAccess }

constructor TAtlasIdeDebugHoverAccess.Create(AHoverTree: TAtlasIdeDebugHoverTree;
  AUnavailable: TAtlasIdeDebugUnavailable; AEvaluateDecoration: TAtlasIdeEvaluateDecoration);
begin
  inherited Create;
  FHoverTree := AHoverTree;
  FUnavailable := AUnavailable;
  FEvaluateDecoration := AEvaluateDecoration;
end;

class function TAtlasIdeDebugHoverAccess.Parts(AEditValue: TAtlasIdeDebugEditValue; AHoverTree: TAtlasIdeDebugHoverTree;
  AObjectMarks: TAtlasIdeDebugObjectMarks; APins: TAtlasIdeDebugPins): TArray<IAtlasDebugHoverPart>;
begin
  Result := TArray<IAtlasDebugHoverPart>.Create(TTreePart.Create(AHoverTree), TPinPart.Create(APins),
    TEditPart.Create(AEditValue),
    TMarkPart.Create(AObjectMarks));
end;

function TAtlasIdeDebugHoverAccess.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FUnavailable.Explain(AValue, ADone);
end;

procedure TAtlasIdeDebugHoverAccess.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  FUnavailable.Fix(AValue, AFix);
end;

procedure TAtlasIdeDebugHoverAccess.Row(ARow: Integer);
begin
  FHoverTree.Row(ARow);
end;

function TAtlasIdeDebugHoverAccess.SideEffectsAllowed: Boolean;
begin
  Result := FEvaluateDecoration.SideEffectsAllowed;
end;

end.
