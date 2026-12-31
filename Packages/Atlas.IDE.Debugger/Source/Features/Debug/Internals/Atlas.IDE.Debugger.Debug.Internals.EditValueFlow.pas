/// <summary>Entscheidungen beim Ändern von Werten (#868) außerhalb von Prüfung und Ablage, ohne IDE prüfbar
/// (#1967).</summary>
/// <remarks>
/// Stelle des Werts, welche Aktion hierher gehört, ob eine Antwort noch zählt, welcher Text gesetzt wird, was
/// „Rückgängig“ setzt und was gemerkt wird. Atlas.IDE.Debugger.Debug.Hosting.EditValue fragt Editor, Debugger und
/// Server.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.EditValueFlow;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.EditValue;

type
  TAtlasEditValueFlow = class
  public const
    /// <summary>Ids der Aktionen im Debug-Hover.</summary>
    cEditAction = cAtlasEditAction;
    cToggleAction = cAtlasEditToggleAction;
    cUndoAction = cAtlasEditUndoAction;
  public
    /// <summary>Öffnet der Befehl an der Schreibmarke den Dialog zum jetzigen Wert AValue: ein Wert oder eine noch
    /// ausstehende Antwort (dann mit leerem Wert), kein Fehler?</summary>
    class function CanEdit(const AValue: TAtlasDebugValue): Boolean; static;
    /// <summary>Gehört die Aktion AAction zu „Werte ändern“?</summary>
    class function OwnAction(AAction: Integer): Boolean; static;
    /// <summary>Zählt die Antwort zur Anfrage ARequest noch: keine neuere (ACurrent), Prozess steht (AStopped)?
    /// </summary>
    class function Current(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean; static;
    /// <summary>Zu setzender Text: ANew; bei Umschalten und Rückgängig (ADirect) wie der Dialog umgesetzt, wenn die
    /// Prüfung ACheck gelingt.</summary>
    class function Final(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string; static;
    /// <summary>Gesetzt wird ohne Dialog (ADirect) nicht, wenn die Prüfung ACheck den Wert als nur lesbar ablehnt;
    /// andere Ablehnungen setzen ADirect unverändert (Final).</summary>
    class function Refused(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean; static;
    /// <summary>APlace für „Rückgängig“ aus der gemerkten Änderung AChange: alter Wert als Direct.</summary>
    class procedure ApplyUndo(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange); static;
    /// <summary>Gemerkte Änderung: ANew bzw. der Wert, den der Debugger nach dem Ändern meldet (AOutcome).</summary>
    class function ChangeOf(const APlace: TAtlasEditPlace; const ANew, AOutcome: string): TAtlasEditChange; static;
  end;

implementation

{ TAtlasEditValueFlow }

class function TAtlasEditValueFlow.CanEdit(const AValue: TAtlasDebugValue): Boolean;
begin
  Result := AValue.State in [TAtlasDebugValueState.Pending, TAtlasDebugValueState.Value];
end;

class function TAtlasEditValueFlow.OwnAction(AAction: Integer): Boolean;
begin
  Result := (AAction = cEditAction) or (AAction = cToggleAction) or (AAction = cUndoAction);
end;

class function TAtlasEditValueFlow.Current(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean;
begin
  Result := (ARequest = ACurrent) and AStopped;
end;

class function TAtlasEditValueFlow.Final(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string;
begin
  Result := ANew;
  // Umschalten und Rückgängig: wie der Dialog umsetzen (Typpräfix, Hochkommas), sonst unverändert.
  if (ADirect <> '') and ACheck.Ok then
  begin
    Result := ACheck.Value;
  end;
end;

class function TAtlasEditValueFlow.Refused(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean;
begin
  Result := (ADirect <> '') and (ACheck.Problem = TAtlasEditProblem.ReadOnly);
end;

class procedure TAtlasEditValueFlow.ApplyUndo(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange);
begin
  APlace.Line := AChange.Line;
  APlace.Value := AChange.NewValue;
  APlace.Direct := AChange.OldValue;
  APlace.Undoing := True;
end;

class function TAtlasEditValueFlow.ChangeOf(const APlace: TAtlasEditPlace; const ANew,
  AOutcome: string): TAtlasEditChange;
begin
  Result := Default(TAtlasEditChange);
  Result.FileName := APlace.FileName;
  Result.Line := APlace.Line;
  Result.Expression := APlace.Expression;
  Result.OldValue := APlace.Value;
  Result.NewValue := ANew;
  if AOutcome <> '' then
  begin
    Result.NewValue := AOutcome;
  end;
end;

end.
