/// <summary>Umsetzung von IEditingClassActions über TClassActions.</summary>
/// <remarks>
/// IEditingClassActions über TClassActions: rechnet die Anfrage in den Kontext der Klassen-Aktionen um.</remarks>
unit Editing.Providers.ClassActions;

interface

uses
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.ClassActions.Contract,
  Editing.Contract.ClassActions;

type
  TEditingClassActionsProvider = class(TInterfacedObject, IEditingClassActions)
  public
    /// <inheritdoc/>
    function OverrideMethod(const ARequest: TClassEditRequest; const AName: string;
      out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function ImplementInterface(const ARequest: TClassEditRequest; const AInterface: string;
      out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function CreateAccessor(const ARequest: TClassEditRequest; const APlan: TAccessorPlan;
      out AAction: TCodeAction): Boolean;
    /// <summary>Neue Umsetzung als Interface; ohne eigenen Zustand.</summary>
    class function New: IEditingClassActions; static;
  end;

implementation

uses
  Editing.Internals.ClassActions;

function ContextOf(const ARequest: TClassEditRequest): TClassActionContext;
begin
  Result := TClassActionContext.Default;
  Result.Index := ARequest.Index;
  Result.Namespaces := ARequest.Namespaces;
  Result.DelphiVersion := ARequest.DelphiVersion;
  Result.Style := ARequest.Style;
  Result.SourceOf := ARequest.SourceOf;
end;

{ TEditingClassActionsProvider }

function TEditingClassActionsProvider.OverrideMethod(const ARequest: TClassEditRequest; const AName: string;
  out AAction: TCodeAction): Boolean;
begin
  Result := TClassActions.OverrideMethod(ARequest.Text, ARequest.Line, AName, ContextOf(ARequest), AAction);
end;

function TEditingClassActionsProvider.ImplementInterface(const ARequest: TClassEditRequest;
  const AInterface: string; out AAction: TCodeAction): Boolean;
begin
  Result := TClassActions.ImplementInterface(ARequest.Text, ARequest.Line, AInterface, ContextOf(ARequest),
    AAction);
end;

function TEditingClassActionsProvider.CreateAccessor(const ARequest: TClassEditRequest; const APlan: TAccessorPlan;
  out AAction: TCodeAction): Boolean;
begin
  Result := TClassActions.CreateAccessor(ARequest.Text, ARequest.Line, APlan, ContextOf(ARequest), AAction);
end;

class function TEditingClassActionsProvider.New: IEditingClassActions;
begin
  Result := TEditingClassActionsProvider.Create;
end;

end.
