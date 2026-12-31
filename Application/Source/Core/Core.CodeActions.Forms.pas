/// <summary>Code-Aktion für binär gespeicherte Formulare (#122): Umwandeln in Text.</summary>
unit Core.CodeActions.Forms;

interface

uses
  Atlas.Common.CodeActions.Contract;

type
  /// <summary>Code-Aktionen zu Formulardateien.</summary>
  TCoreFormActions = record
    /// <summary>Umwandeln in Text für die Datei AUri über den Befehl ACommand; nil, wenn AText schon Text ist.
    /// </summary>
    class function ActionsFor(const AUri, AText, ACommand: string): TArray<TCodeAction>; static;
  end;

implementation

uses
  Atlas.Common.Dfm.FormModel;

{ TCoreFormActions }

class function TCoreFormActions.ActionsFor(const AUri, AText, ACommand: string): TArray<TCodeAction>;
var
  mAction: TCodeAction;
begin
  Result := nil;
  if TFormModel.IsBinary(AText) then
  begin
    mAction := Default(TCodeAction);
    mAction.Title := 'Formular in Text umwandeln';
    mAction.Kind := cQuickFixKind;
    mAction.IsPreferred := True;
    mAction.Command := ACommand;
    mAction.CommandArguments := [AUri];
    Result := [mAction];
  end;
end;

end.
