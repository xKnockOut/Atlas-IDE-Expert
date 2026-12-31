/// <summary>Quelle der Leiste „KI-Assistent debuggt“: Stand aus dem Debug-Eingang, Knöpfe an den Eingang.</summary>
/// <remarks>
/// Quelle der Leiste „KI-Assistent debuggt“ (#1874): liest den Stand aus dem Debug-Eingang (TAtlasDebugGate) und
/// bildet den Inhalt der Leiste; die Knöpfe gehen an den Eingang („Pause für KI“/„Fortsetzen“ an SetPaused,
/// „Übernehmen“ an TakeOver). Läuft der Eingang nicht, ist die Leiste leer und verborgen.</remarks>
unit Atlas.IDE.Assistants.Access.DebugBarSource;

interface

uses
  System.SysUtils,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.DebugIntake;

type
  TAtlasDebugBarSource = class(TInterfacedObject, IAtlasDebugBarSource)
  private
    FInbox: TFunc<TAtlasIdeDebugInbox>;
  public
    /// <summary>AInbox liefert den Eingang (nil, solange er nicht läuft).</summary>
    constructor Create(const AInbox: TFunc<TAtlasIdeDebugInbox>);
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
  Atlas.IDE.Assistants.Access.Texts;

{ TAtlasDebugBarSource }

constructor TAtlasDebugBarSource.Create(const AInbox: TFunc<TAtlasIdeDebugInbox>);
begin
  inherited Create;
  FInbox := AInbox;
end;

function TAtlasDebugBarSource.Shown(ABanner: Boolean): Boolean;
var
  mInbox: TAtlasIdeDebugInbox;
begin
  mInbox := FInbox();
  Result := (mInbox <> nil) and mInbox.Gate.BarShown(ABanner);
end;

function TAtlasDebugBarSource.View: TAtlasAssistantDebugView;
begin
  Result := ViewOf(FInbox());
end;

procedure TAtlasDebugBarSource.Press(AButton: TAtlasAssistantDebugButton);
var
  mInbox: TAtlasIdeDebugInbox;
begin
  mInbox := FInbox();
  if mInbox = nil then
  begin
    Exit;
  end;
  if AButton = TAtlasAssistantDebugButton.Pause then
  begin
    mInbox.SetPaused(not mInbox.Gate.Paused);
  end
  else
  begin
    mInbox.TakeOver;
  end;
end;

class function TAtlasDebugBarSource.ViewOf(AInbox: TAtlasIdeDebugInbox): TAtlasAssistantDebugView;
var
  mClient: string;
begin
  Result := Default(TAtlasAssistantDebugView);
  if AInbox = nil then
  begin
    Exit;
  end;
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
