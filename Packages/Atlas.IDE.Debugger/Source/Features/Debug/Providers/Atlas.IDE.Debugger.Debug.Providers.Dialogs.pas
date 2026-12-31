/// <summary>Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke für das Hosting: setzt die Logik aus der Root und
/// nimmt sie beim Abmelden zurück.</summary>
/// <remarks>
/// Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke für das Hosting (#3093): füllt TAtlasDebugDialogsLogic
/// mit TAtlasDebugDialogs, TAtlasExpressionEdit, TAtlasDialogInput und TAtlasExpressionHistory (Root) und legt sie in
/// TAtlasDebugDialogsSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Dialogs;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

/// <summary>Logik der Debugger-Dialoge aus Root.</summary>
function DialogsLogic: TAtlasDebugDialogsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseDialogsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseDialogsLogic;

implementation

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Internals.DialogInput;

/// <summary>Dialog, Feld und Text im Feld.</summary>
procedure FillFields(var ALogic: TAtlasDebugDialogsLogic);
begin
  ALogic.DialogOf :=
    function(const AClassName, ACaption: string): TAtlasDebugDialog
    begin
      Result := TAtlasDebugDialogs.DialogOf(AClassName, ACaption);
    end;
  ALogic.FieldOf :=
    function(ADialog: TAtlasDebugDialog; const ALabel: string): TAtlasDebugField
    begin
      Result := TAtlasDebugDialogs.FieldOf(ADialog, ALabel);
    end;
  ALogic.Completes :=
    function(AField: TAtlasDebugField): Boolean
    begin
      Result := TAtlasDebugDialogs.Completes(AField);
    end;
  ALogic.ScopeLine :=
    function(const ALineText: string): Integer
    begin
      Result := TAtlasDebugDialogs.ScopeLine(ALineText);
    end;
  ALogic.PrefixAt :=
    function(const AText: string; ACaret: Integer): string
    begin
      Result := TAtlasExpressionEdit.PrefixAt(AText, ACaret);
    end;
  ALogic.OpensAfter :=
    function(const AOld, ANew: string; ACaret: Integer): Boolean
    begin
      Result := TAtlasExpressionEdit.OpensAfter(AOld, ANew, ACaret);
    end;
  ALogic.NewHistory :=
    function(ALimit: Integer): IAtlasExpressionHistory
    begin
      Result := TAtlasExpressionHistory.Create(ALimit);
    end;
end;

/// <summary>Eingaben im Feld und die offene Liste.</summary>
procedure FillInput(var ALogic: TAtlasDebugDialogsLogic);
begin
  ALogic.NearestLabel :=
    function(const ALabels: TAtlasDialogLabels; const AOwn: TRect): string
    begin
      Result := TAtlasDialogInput.NearestLabel(ALabels, AOwn);
    end;
  ALogic.AllSelected :=
    function(const AText: string; AStart, AStop: Integer): Boolean
    begin
      Result := TAtlasDialogInput.AllSelected(AText, AStart, AStop);
    end;
  ALogic.MemberTrigger :=
    function(const AText: string; ACharacter: Integer; const APrefix: string): Boolean
    begin
      Result := TAtlasDialogInput.MemberTrigger(AText, ACharacter, APrefix);
    end;
  ALogic.Follow :=
    function(AHistoryMode, ASameWord, ANeedsQuery: Boolean): TAtlasDialogFollow
    begin
      Result := TAtlasDialogInput.Follow(AHistoryMode, ASameWord, ANeedsQuery);
    end;
  ALogic.WantsKey :=
    function(const AInput: TAtlasDialogKeyInput): Boolean
    begin
      Result := TAtlasDialogInput.WantsKey(AInput);
    end;
  ALogic.Commit :=
    function(const AText: string; ACaret, AWordStart: Integer; const AInsert: string;
      AHistoryMode: Boolean): TAtlasDialogCommit
    begin
      Result := TAtlasDialogInput.Commit(AText, ACaret, AWordStart, AInsert, AHistoryMode);
    end;
end;

function DialogsLogic: TAtlasDebugDialogsLogic;
begin
  Result := Default(TAtlasDebugDialogsLogic);
  FillFields(Result);
  FillInput(Result);
end;

procedure UseDialogsLogic;
begin
  TAtlasDebugDialogsSlot.Use(DialogsLogic);
end;

procedure ReleaseDialogsLogic;
begin
  TAtlasDebugDialogsSlot.Release;
end;

end.
