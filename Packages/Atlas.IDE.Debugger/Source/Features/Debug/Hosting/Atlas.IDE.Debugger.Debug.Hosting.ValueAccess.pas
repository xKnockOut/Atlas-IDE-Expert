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
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues;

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
  public
    /// <summary>Teile des Hovers in der Reihenfolge ihrer Aktionen: Kopieren und Überwachen, Anheften, Ändern; dazu
    /// die markierten Objekte.</summary>
    class function Parts: TArray<IAtlasDebugHoverPart>; static;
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

uses
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate;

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
  public
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue; override;
  end;

  /// <summary>Angeheftete Werte (#526).</summary>
  TPinPart = class(THoverPart)
  public
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
  end;

  /// <summary>Wert ändern (#868).</summary>
  TEditPart = class(THoverPart)
  public
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; override;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean; override;
  end;

  /// <summary>Etiketten markierter Objekte (#839).</summary>
  TMarkPart = class(THoverPart)
  public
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

function TTreePart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := TAtlasIdeDebugHoverTree.Actions(AValue);
end;

function TTreePart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := TAtlasIdeDebugHoverTree.Act(AValue, AAction);
end;

function TTreePart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  if TAtlasIdeDebugHoverTree.Started then
  begin
    Result := TAtlasIdeDebugHoverTree.Decorate(AValue, AFileName, ALine, ARefresh);
  end;
end;

{ TPinPart }

function TPinPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := TAtlasIdeDebugPins.Actions(AValue);
end;

function TPinPart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := AAction = TAtlasIdeDebugPins.cPinAction;
  if Result then
  begin
    TAtlasIdeDebugPins.Act(AValue, AFileName, ALine, AAction);
  end;
end;

{ TEditPart }

function TEditPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := TAtlasIdeDebugEditValue.Actions(AValue);
end;

function TEditPart.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
begin
  Result := TAtlasIdeDebugEditValue.Act(AValue, AFileName, ALine, AAction);
end;

{ TMarkPart }

function TMarkPart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  if TAtlasIdeDebugObjectMarks.Started then
  begin
    Result := TAtlasIdeDebugObjectMarks.DecorateHover(AValue, AFileName, ALine);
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

class function TAtlasIdeDebugHoverAccess.Parts: TArray<IAtlasDebugHoverPart>;
begin
  Result := TArray<IAtlasDebugHoverPart>.Create(TTreePart.Create, TPinPart.Create, TEditPart.Create,
    TMarkPart.Create);
end;

function TAtlasIdeDebugHoverAccess.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := TAtlasIdeDebugUnavailable.Explain(AValue, ADone);
end;

procedure TAtlasIdeDebugHoverAccess.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  TAtlasIdeDebugUnavailable.Fix(AValue, AFix);
end;

procedure TAtlasIdeDebugHoverAccess.Row(ARow: Integer);
begin
  TAtlasIdeDebugHoverTree.Row(ARow);
end;

function TAtlasIdeDebugHoverAccess.SideEffectsAllowed: Boolean;
begin
  Result := TAtlasIdeEvaluateDecoration.SideEffectsAllowed;
end;

end.
