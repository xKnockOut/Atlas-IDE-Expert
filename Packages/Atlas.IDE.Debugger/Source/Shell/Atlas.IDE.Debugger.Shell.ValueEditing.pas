/// <summary>Modul Debugger, Teil der Komposition: Werte ändern und Objekte markieren.</summary>
/// <remarks>
/// „Werte ändern“ (#868, F2 und Hover) und „Objekte markieren“ (#839): ihre Teile der Feature-Tabelle, Befehle,
/// Menüeinträge und die Taste. Atlas.IDE.Debugger.Shell.Values reiht die Teile in die Startreihenfolge der Werte ein.
/// </remarks>
unit Atlas.IDE.Debugger.Shell.ValueEditing;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Teile, Befehle und Taste für „Werte ändern“ und „Objekte markieren“.</summary>
  TAtlasDebugValueEditingShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Nach dem Ändern eines Werts (#868): Werte im Editor, angeheftete Werte und das Fenster „Variablen“ im
    /// selben Halt neu auswerten.</summary>
    procedure ValuesChanged;
    /// <summary>Start von „Werte ändern“ (#868) mit Serverbefehlen über Base und den Scope AScope.</summary>
    function EditValueStarter(const AScope: IAtlasModuleScope): TProc;
    /// <summary>Objekte markieren (#839): Etiketten im Hover über IAtlasDebugValueDetails.</summary>
    procedure StartDebugObjectMarks;
    /// <summary>Ende der markierten Objekte; ihre Etiketten verschwinden aus Editor und Fenster „Auswerten“.</summary>
    procedure ReleaseDebugObjectMarks;
    /// <summary>Läuft „Werte ändern“ (#868)?</summary>
    function EditValueVisible: Boolean;
    /// <summary>Läuft „Objekte markieren“ (#839)?</summary>
    function ObjectMarksVisible: Boolean;
    /// <summary>Befehle „Objekt markieren …“ und Fenster „Markierte Objekte“ (#839).</summary>
    function ObjectMarkCommands: TArray<TAtlasModuleCommand>;
    /// <summary>F2 unter der Sicherung des Debuggers (#493); nach einem Fehler geht die Taste an die IDE.</summary>
    function TryEditValue: Boolean;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Teil „Werte ändern“ (#868); Serverbefehle über AScope.</summary>
    function EditValuePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
    /// <summary>Teil „Objekte markieren“ (#839).</summary>
    function ObjectMarksPart: IAtlasFeaturePart;
    /// <summary>Befehle „Wert ändern“ und „Geänderten Wert zurücksetzen“ (#868), noch ohne Sicherung.</summary>
    function ValueCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Taste F2 für „Wert ändern“ (#868), nur im angehaltenen Zustand.</summary>
    function ValueKeys: TArray<TAtlasModuleKey>;
  end;

/// <summary>Einträge im Kontextmenü des Editors für Werte ändern (#868).</summary>
function ValueMenuEntries: TArray<TAtlasMenuEntry>;

implementation

uses
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValues,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksTexts,
  Atlas.IDE.Debugger.Shell.Entries;

const
  /// <summary>F2 (VK_F2): nur im angehaltenen Zustand mit Bezeichner an der Schreibmarke, sonst geht sie an die IDE.
  /// </summary>
  cEditValueKey = $71;

{ TAtlasDebugValueEditingShell }

constructor TAtlasDebugValueEditingShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

procedure TAtlasDebugValueEditingShell.ValuesChanged;
begin
  ReevaluateInlineValues(FObjects.Values.InlineValues);
  FObjects.Values.Pins.Reevaluate;
  // Fenster „Variablen“ (#853): F2 dort ändert über denselben Weg.
  FObjects.Values.Variables.Reevaluate;
  FObjects.Values.ConditionBreakdown.Reevaluate;
end;

function TAtlasDebugValueEditingShell.EditValueStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Values.EditValue.Start(
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end, TAtlasIdeHost.Messages(), ValuesChanged);
        end;
end;

procedure TAtlasDebugValueEditingShell.StartDebugObjectMarks;
begin
  FObjects.Values.ObjectMarks.Start(TAtlasIdeHost.Messages());
  FObjects.Values.InlineValues.OnMarked :=
    function(const AName, AText, AFileName: string; ALine: Integer): string
    begin
      Result := FObjects.Values.ObjectMarks.DecorateInline(AName, AText, AFileName, ALine);
    end;
  FObjects.Values.Evaluate.Decoration.OnValueSuffix :=
    function(const AExpression, AValue, AFileName: string; ALine: Integer): string
    begin
      Result := FObjects.Values.ObjectMarks.Suffix(AExpression, AValue, AFileName, ALine);
    end;
end;

procedure TAtlasDebugValueEditingShell.ReleaseDebugObjectMarks;
begin
  FObjects.Values.InlineValues.OnMarked := nil;
  FObjects.Values.Evaluate.Decoration.OnValueSuffix := nil;
  FObjects.Values.ObjectMarks.Release;
end;

function TAtlasDebugValueEditingShell.EditValuePart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugEditValues',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugEditValues;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.EditValue.Started;
    end, EditValueStarter(AScope), FObjects.Values.EditValue.Release);
end;

function TAtlasDebugValueEditingShell.ObjectMarksPart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DebugObjectMarks',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugObjectMarks;
    end,
    function: Boolean
    begin
      Result := FObjects.Values.ObjectMarks.Started;
    end, StartDebugObjectMarks, ReleaseDebugObjectMarks);
end;

function TAtlasDebugValueEditingShell.EditValueVisible: Boolean;
begin
  Result := FObjects.Values.EditValue.Started;
end;

function EditValueKey: Integer;
begin
  Result := cEditValueKey;
end;

{ TAtlasDebugValueEditingShell }

function TAtlasDebugValueEditingShell.ObjectMarksVisible: Boolean;
begin
  Result := FObjects.Values.ObjectMarks.Started;
end;

function TAtlasDebugValueEditingShell.ObjectMarkCommands: TArray<TAtlasModuleCommand>;
var
  mMark, mWindow: TAtlasModuleCommand;
begin
  mMark := Default(TAtlasModuleCommand);
  mMark.Id := 'Atlas.DebugMarkObject';
  mMark.Caption := TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectCommand);
  mMark.Run := FObjects.Values.ObjectMarks.MarkAtCursor;
  mMark.Visible := ObjectMarksVisible;
  mWindow := Default(TAtlasModuleCommand);
  mWindow.Id := 'Atlas.DebugObjectMarks';
  mWindow.Caption := TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksCommand);
  mWindow.Run := FObjects.Values.ObjectMarks.ShowWindow;
  mWindow.Visible := ObjectMarksVisible;
  Result := [mMark, mWindow];
end;

function TAtlasDebugValueEditingShell.ValueCommands: TArray<TAtlasModuleCommand>;
var
  mEdit, mUndo: TAtlasModuleCommand;
begin
  mEdit := Default(TAtlasModuleCommand);
  mEdit.Id := 'Atlas.DebugEditValue';
  mEdit.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueCommand);
  mEdit.Run := FObjects.Values.EditValue.EditAtCursor;
  mEdit.Visible := EditValueVisible;
  mEdit.Key := EditValueKey;
  mUndo := Default(TAtlasModuleCommand);
  mUndo.Id := 'Atlas.DebugUndoValue';
  mUndo.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueUndoCommand);
  mUndo.Run := FObjects.Values.EditValue.UndoAtCursor;
  mUndo.Visible := EditValueVisible;
  Result := [mEdit, mUndo] + ObjectMarkCommands;
end;

/// <summary>Ist das Programm angehalten?</summary>
function WhileStopped(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.Debugging and (TAtlasIdeDebugValues.StoppedThread <> nil);
end;

function ValueMenuEntries: TArray<TAtlasMenuEntry>;
var
  mId: string;
begin
  Result := nil;
  for mId in TArray<string>.Create('Atlas.DebugEditValue', 'Atlas.DebugUndoValue', 'Atlas.DebugMarkObject') do
  begin
    Result := Result + [ContextEntry(mId, WhileStopped)];
  end;
end;

{ TAtlasDebugValueEditingShell }

function TAtlasDebugValueEditingShell.TryEditValue: Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      mDone := FObjects.Values.EditValue.TryEditAtCursor;
    end);
  Result := mDone;
end;

function TAtlasDebugValueEditingShell.ValueKeys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  if not TAtlasDebuggerSettings.Current.DebugEditValues then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.DebugEditValue';
  mKey.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.EditValueCommand);
  mKey.Key := cEditValueKey;
  mKey.Attempt :=
    function: Boolean
    begin
      Result := TryEditValue;
    end;
  Result := [mKey];
end;

end.
