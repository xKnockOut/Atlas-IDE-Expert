/// <summary>Logik von „Werte ändern“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik von „Werte ändern“ für das Hosting (#3093): füllt TAtlasDebugEditValueLogic mit TAtlasEditValue,
/// TAtlasEditValueFlow und TAtlasEditChanges (Root) und legt sie in TAtlasDebugEditValueSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.EditValue;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EditValue;

/// <summary>Logik von „Werte ändern“ aus Root.</summary>
function EditValueLogic: TAtlasDebugEditValueLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseEditValueLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseEditValueLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.EditValue,
  Atlas.IDE.Debugger.Debug.Internals.EditValueFlow;

/// <summary>Anfrage, Antwort und Prüfung der Eingabe.</summary>
procedure FillInput(var ALogic: TAtlasDebugEditValueLogic);
begin
  ALogic.Arguments :=
    function(const AUri: string; ALine: Integer; const AExpression: string): string
    begin
      Result := TAtlasEditValue.Arguments(AUri, ALine, AExpression);
    end;
  ALogic.ReadAnswerText :=
    function(const AText, AExpression: string): TAtlasEditInfo
    begin
      Result := TAtlasEditValue.ReadAnswerText(AText, AExpression);
    end;
  ALogic.Check :=
    function(const AInfo: TAtlasEditInfo; const AInput: string): TAtlasEditCheck
    begin
      Result := TAtlasEditValue.Check(AInfo, AInput);
    end;
  ALogic.SetItems :=
    function(const AValue: string): TArray<string>
    begin
      Result := TAtlasEditValue.SetItems(AValue);
    end;
  ALogic.SetText :=
    function(const AInfo: TAtlasEditInfo; const ANames: TArray<string>): string
    begin
      Result := TAtlasEditValue.SetText(AInfo, ANames);
    end;
  ALogic.Toggled :=
    function(const AValue: string; out ANew: string): Boolean
    begin
      Result := TAtlasEditValue.Toggled(AValue, ANew);
    end;
  ALogic.ColorOf :=
    function(const AValue: string; out AColor: Integer): Boolean
    begin
      Result := TAtlasEditValue.ColorOf(AValue, AColor);
    end;
  ALogic.ColorText :=
    function(AColor: Integer): string
    begin
      Result := TAtlasEditValue.ColorText(AColor);
    end;
  ALogic.SetterCall :=
    function(const AInfo: TAtlasEditInfo; const AValue: string): string
    begin
      Result := TAtlasEditValue.SetterCall(AInfo, AValue);
    end;
end;

/// <summary>Ablauf im Debug-Hover und gemerkte Änderungen.</summary>
procedure FillFlow(var ALogic: TAtlasDebugEditValueLogic);
begin
  ALogic.OwnAction :=
    function(AAction: Integer): Boolean
    begin
      Result := TAtlasEditValueFlow.OwnAction(AAction);
    end;
  ALogic.Current :=
    function(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean
    begin
      Result := TAtlasEditValueFlow.Current(ARequest, ACurrent, AStopped);
    end;
  ALogic.Final :=
    function(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string
    begin
      Result := TAtlasEditValueFlow.Final(ADirect, ANew, ACheck);
    end;
  ALogic.Refused :=
    function(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean
    begin
      Result := TAtlasEditValueFlow.Refused(ADirect, ACheck);
    end;
  ALogic.ApplyUndo :=
    procedure(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange)
    begin
      TAtlasEditValueFlow.ApplyUndo(APlace, AChange);
    end;
  ALogic.ChangeOf :=
    function(const APlace: TAtlasEditPlace; const ANew, AOutcome: string): TAtlasEditChange
    begin
      Result := TAtlasEditValueFlow.ChangeOf(APlace, ANew, AOutcome);
    end;
  ALogic.NewChanges :=
    function: IAtlasEditChanges
    begin
      Result := TAtlasEditChanges.Create;
    end;
end;

function EditValueLogic: TAtlasDebugEditValueLogic;
begin
  Result := Default(TAtlasDebugEditValueLogic);
  FillInput(Result);
  FillFlow(Result);
end;

procedure UseEditValueLogic;
begin
  TAtlasDebugEditValueSlot.Use(EditValueLogic);
end;

procedure ReleaseEditValueLogic;
begin
  TAtlasDebugEditValueSlot.Release;
end;

end.
