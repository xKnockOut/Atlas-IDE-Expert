/// <summary>Rückfrage vor dem Build, ob das laufende Programm beendet werden soll (Ja, Nein, Immer).</summary>
/// <remarks>
/// Rückfrage „AtlasDemo.exe läuft noch. Beenden und bauen?“ vor dem Build (#551)
/// mit Ja / Nein / Immer. „Immer“ beendet und stellt build.stopRunningProgram auf
/// always (das erledigt der Aufrufer). Escape und Schließen gelten als Nein.</remarks>
unit Atlas.IDE.Build.RunningProgram.Hosting.Prompt;

interface

uses
  Atlas.IDE.Build.RunningProgram.Contract;

type
  TAtlasRunningPrompt = class
  public
    /// <summary>Fragt, ob AProgram (gefunden als AProcesses) beendet werden soll.</summary>
    class function Ask(const AProgram, AProcesses: string): TAtlasRunningPromptChoice; static;
  end;

implementation

uses
  Vcl.Dialogs,
  Atlas.IDE.Build.RunningProgram.Hosting.Texts;

{ TAtlasRunningPrompt }

class function TAtlasRunningPrompt.Ask(const AProgram, AProcesses: string): TAtlasRunningPromptChoice;
const
  cAnswerStop = 100;
  cAnswerKeep = 101;
  cAnswerAlways = 102;
var
  mDialog: TTaskDialog;
  mButton: TTaskDialogBaseButtonItem;
begin
  Result := TAtlasRunningPromptChoice.Keep;
  mDialog := TTaskDialog.Create(nil);
  try
    mDialog.Caption := 'Atlas';
    mDialog.Title := TAtlasRunningPromptTexts.Fmt(TAtlasRunningPromptTextId.Title, [AProgram]);
    mDialog.Text := TAtlasRunningPromptTexts.Fmt(TAtlasRunningPromptTextId.Text, [AProcesses]);
    mDialog.MainIcon := tdiWarning;
    mDialog.Flags := [tfAllowDialogCancellation];
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasRunningPromptTexts.Text(TAtlasRunningPromptTextId.Stop);
    mButton.ModalResult := cAnswerStop;
    mButton.Default := True;
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasRunningPromptTexts.Text(TAtlasRunningPromptTextId.Keep);
    mButton.ModalResult := cAnswerKeep;
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasRunningPromptTexts.Text(TAtlasRunningPromptTextId.Always);
    mButton.ModalResult := cAnswerAlways;
    if not mDialog.Execute then
    begin
      Exit;
    end;
    case mDialog.ModalResult of
      cAnswerStop:
        Result := TAtlasRunningPromptChoice.Stop;
      cAnswerAlways:
        Result := TAtlasRunningPromptChoice.Always;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
