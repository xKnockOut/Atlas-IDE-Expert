/// <summary>Rechnungen und Sitzung von „Bezeichner live mitziehen“ als IAtlasLinkedEditingRules.</summary>
/// <remarks>
/// Tasten aus Atlas.IDE.Editor.LinkedEditing.Internals.Keys, Sitzung aus .Internals.Session (#658); die Composition
/// reicht sie beim Anmelden an Atlas.IDE.Editor.LinkedEditing.Hosting.Editor.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Providers.Rules;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.LinkedEditing.Contract;

type
  TAtlasLinkedEditingRules = class(TInterfacedObject, IAtlasLinkedEditingRules)
  public
    /// <inheritdoc/>
    function KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
    /// <inheritdoc/>
    function CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
    /// <inheritdoc/>
    function NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasLinkedEditingRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.LinkedEditing.Internals.Keys,
  Atlas.IDE.Editor.LinkedEditing.Internals.Session;

{ TAtlasLinkedEditingRules }

class function TAtlasLinkedEditingRules.New: IAtlasLinkedEditingRules;
begin
  Result := TAtlasLinkedEditingRules.Create;
end;

function TAtlasLinkedEditingRules.KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
begin
  Result := TAtlasLinkedKeys.KeyStep(AKey, AModified, AActive, AProblem);
end;

function TAtlasLinkedEditingRules.CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
begin
  Result := TAtlasLinkedKeys.CharStep(ATyped, AHighPending);
end;

function TAtlasLinkedEditingRules.NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
begin
  Result := TAtlasLinkedSession.Create(AOnRefresh, AOnFinish);
end;

end.
