/// <summary>Quelle der Leiste „KI-Assistent debuggt“: Stand aus dem Debug-Eingang, Knöpfe an den Eingang.</summary>
/// <remarks>
/// Quelle der Leiste „KI-Assistent debuggt“ (#1874): liest den Stand aus dem Debug-Eingang (TAtlasDebugGate) und
/// bildet den Inhalt der Leiste; die Knöpfe gehen an den Eingang („Pause für KI“/„Fortsetzen“ an SetPaused,
/// „Übernehmen“ an TakeOver). Läuft der Eingang nicht, ist die Leiste leer und verborgen.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.DebugBarSource;

interface

uses
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Internals.DebugIntake;

type
  TAtlasDebugBarSource = class(TInterfacedObject, IAtlasDebugBarSource)
  private
    FInbox: TAtlasIdeDebugInbox;
    /// <summary>Hält FInbox am Leben, solange die Leiste die Quelle hat.</summary>
    FKeep: IInterface;
  public
    /// <summary>Stand und Knöpfe von AInbox; die Quelle hält den Eingang.</summary>
    constructor Create(AInbox: TAtlasIdeDebugInbox);
    /// <inheritdoc/>
    function Shown(ABanner: Boolean): Boolean;
    /// <inheritdoc/>
    function View: TAtlasAssistantDebugView;
    /// <inheritdoc/>
    procedure Press(AButton: TAtlasAssistantDebugButton);
    /// <summary>Text der Leiste aus dem Zustand des Eingangs.</summary>
    class function ViewOf(AInbox: TAtlasIdeDebugInbox): TAtlasAssistantDebugView; static;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Internals.Texts;

{ TAtlasDebugBarSource }

constructor TAtlasDebugBarSource.Create(AInbox: TAtlasIdeDebugInbox);
begin
  inherited Create;
  FInbox := AInbox;
  FKeep := AInbox;
end;

function TAtlasDebugBarSource.Shown(ABanner: Boolean): Boolean;
begin
  Result := FInbox.Gate.BarShown(ABanner);
end;

function TAtlasDebugBarSource.View: TAtlasAssistantDebugView;
begin
  Result := ViewOf(FInbox);
end;

procedure TAtlasDebugBarSource.Press(AButton: TAtlasAssistantDebugButton);
begin
  if AButton = TAtlasAssistantDebugButton.Pause then
  begin
    FInbox.SetPaused(not FInbox.Gate.Paused);
  end
  else
  begin
    FInbox.TakeOver;
  end;
end;

class function TAtlasDebugBarSource.ViewOf(AInbox: TAtlasIdeDebugInbox): TAtlasAssistantDebugView;
var
  mClient: string;
begin
  Result := Default(TAtlasAssistantDebugView);
  mClient := AInbox.Gate.Client;
  if mClient = '' then
  begin
    mClient := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarClient);
  end;
  if AInbox.Gate.Paused then
  begin
    Result.Text := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarPausedText);
    Result.PauseCaption := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarResume);
    Result.PauseHint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarResumeHint);
  end
  else
  begin
    Result.Text := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.DebugBarText,
      [mClient, AInbox.Gate.Steps, AInbox.Gate.LastTool]);
    Result.PauseCaption := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarPause);
    Result.PauseHint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarPauseHint);
  end;
  Result.TakeOverCaption := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarTakeOver);
  Result.TakeOverHint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.DebugBarTakeOverHint);
  Result.CanTakeOver := AInbox.Gate.Own;
end;

end.
