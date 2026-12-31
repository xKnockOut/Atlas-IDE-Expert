/// <summary>Logik von „Werte ändern“ für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.EditValue;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.EditValue;

type
  /// <summary>Setzt IAtlasDebugEditValueLogic um.</summary>
  TAtlasDebugEditValueLogic = class(TInterfacedObject, IAtlasDebugEditValueLogic)
  public
    /// <inheritdoc/>
    function CanEdit(const AValue: TAtlasDebugValue): Boolean;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine: Integer; const AExpression: string): string;
    /// <inheritdoc/>
    function ReadAnswerText(const AText, AExpression: string): TAtlasEditInfo;
    /// <inheritdoc/>
    function Check(const AInfo: TAtlasEditInfo; const AInput: string): TAtlasEditCheck;
    /// <inheritdoc/>
    function SetItems(const AValue: string): TArray<string>;
    /// <inheritdoc/>
    function SetText(const AInfo: TAtlasEditInfo; const ANames: TArray<string>): string;
    /// <inheritdoc/>
    function Toggled(const AValue: string; out ANew: string): Boolean;
    /// <inheritdoc/>
    function ColorOf(const AValue: string; out AColor: Integer): Boolean;
    /// <inheritdoc/>
    function ColorText(AColor: Integer): string;
    /// <inheritdoc/>
    function SetterCall(const AInfo: TAtlasEditInfo; const AValue: string): string;
    /// <inheritdoc/>
    function OwnAction(AAction: Integer): Boolean;
    /// <inheritdoc/>
    function Current(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean;
    /// <inheritdoc/>
    function Final(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string;
    /// <inheritdoc/>
    function Refused(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean;
    /// <inheritdoc/>
    procedure ApplyUndo(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange);
    /// <inheritdoc/>
    function ChangeOf(const APlace: TAtlasEditPlace; const ANew, AOutcome: string): TAtlasEditChange;
    /// <inheritdoc/>
    function NewChanges: IAtlasEditChanges;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.EditValue,
  Atlas.IDE.Debugger.Debug.Internals.EditValueFlow;

{ TAtlasDebugEditValueLogic }

function TAtlasDebugEditValueLogic.CanEdit(const AValue: TAtlasDebugValue): Boolean;
begin
  Result := TAtlasEditValueFlow.CanEdit(AValue);
end;

function TAtlasDebugEditValueLogic.Arguments(const AUri: string; ALine: Integer; const AExpression: string): string;
begin
  Result := TAtlasEditValue.Arguments(AUri, ALine, AExpression);
end;

function TAtlasDebugEditValueLogic.ReadAnswerText(const AText, AExpression: string): TAtlasEditInfo;
begin
  Result := TAtlasEditValue.ReadAnswerText(AText, AExpression);
end;

function TAtlasDebugEditValueLogic.Check(const AInfo: TAtlasEditInfo; const AInput: string): TAtlasEditCheck;
begin
  Result := TAtlasEditValue.Check(AInfo, AInput);
end;

function TAtlasDebugEditValueLogic.SetItems(const AValue: string): TArray<string>;
begin
  Result := TAtlasEditValue.SetItems(AValue);
end;

function TAtlasDebugEditValueLogic.SetText(const AInfo: TAtlasEditInfo; const ANames: TArray<string>): string;
begin
  Result := TAtlasEditValue.SetText(AInfo, ANames);
end;

function TAtlasDebugEditValueLogic.Toggled(const AValue: string; out ANew: string): Boolean;
begin
  Result := TAtlasEditValue.Toggled(AValue, ANew);
end;

function TAtlasDebugEditValueLogic.ColorOf(const AValue: string; out AColor: Integer): Boolean;
begin
  Result := TAtlasEditValue.ColorOf(AValue, AColor);
end;

function TAtlasDebugEditValueLogic.ColorText(AColor: Integer): string;
begin
  Result := TAtlasEditValue.ColorText(AColor);
end;

function TAtlasDebugEditValueLogic.SetterCall(const AInfo: TAtlasEditInfo; const AValue: string): string;
begin
  Result := TAtlasEditValue.SetterCall(AInfo, AValue);
end;

function TAtlasDebugEditValueLogic.OwnAction(AAction: Integer): Boolean;
begin
  Result := TAtlasEditValueFlow.OwnAction(AAction);
end;

function TAtlasDebugEditValueLogic.Current(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean;
begin
  Result := TAtlasEditValueFlow.Current(ARequest, ACurrent, AStopped);
end;

function TAtlasDebugEditValueLogic.Final(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string;
begin
  Result := TAtlasEditValueFlow.Final(ADirect, ANew, ACheck);
end;

function TAtlasDebugEditValueLogic.Refused(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean;
begin
  Result := TAtlasEditValueFlow.Refused(ADirect, ACheck);
end;

procedure TAtlasDebugEditValueLogic.ApplyUndo(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange);
begin
  TAtlasEditValueFlow.ApplyUndo(APlace, AChange);
end;

function TAtlasDebugEditValueLogic.ChangeOf(const APlace: TAtlasEditPlace;
  const ANew, AOutcome: string): TAtlasEditChange;
begin
  Result := TAtlasEditValueFlow.ChangeOf(APlace, ANew, AOutcome);
end;

function TAtlasDebugEditValueLogic.NewChanges: IAtlasEditChanges;
begin
  Result := TAtlasEditChanges.Create;
end;

end.
