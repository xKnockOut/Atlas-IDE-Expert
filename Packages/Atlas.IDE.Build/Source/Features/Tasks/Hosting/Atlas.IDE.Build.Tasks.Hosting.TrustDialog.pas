/// <summary>Frage nach der Zustimmung für eine selbst startende Projektaufgabe.</summary>
/// <remarks>
/// Frage nach der Zustimmung für eine selbst startende Projektaufgabe (F-13): zeigt Titel und Text (Name,
/// Auslöser, Befehl, Argumente, Arbeitsordner; setzt die Shell zusammen) mit „Erlauben“, „Nicht jetzt“ (Vorgabe)
/// und „Für dieses Projekt nie“. Esc und das Kreuz gelten als „Nicht jetzt“. Was die Antwort bewirkt, entscheidet
/// TAtlasTaskTrust (Atlas.IDE.Build.Tasks.Trust). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Hosting.TrustDialog;

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Beschriftungen der drei Antworten.</summary>
  TAtlasTaskTrustCaptions = array[TAtlasTaskTrustAnswer] of string;

  TAtlasIdeTaskTrustDialog = class
  public
    /// <summary>Fragt mit ATitle und AText; ACaptions beschriften die Antworten.</summary>
    class function Ask(const ATitle, AText: string; const ACaptions: TAtlasTaskTrustCaptions):
      TAtlasTaskTrustAnswer; static;
  end;

implementation

uses
  Vcl.Dialogs;

const
  cAnswerBase = 100;

procedure AddButton(ADialog: TTaskDialog; const ACaption: string; AAnswer: TAtlasTaskTrustAnswer;
  ADefault: Boolean);
var
  mButton: TTaskDialogBaseButtonItem;
begin
  mButton := ADialog.Buttons.Add;
  mButton.Caption := ACaption;
  mButton.ModalResult := cAnswerBase + Ord(AAnswer);
  mButton.Default := ADefault;
end;

{ TAtlasIdeTaskTrustDialog }

class function TAtlasIdeTaskTrustDialog.Ask(const ATitle, AText: string; const ACaptions: TAtlasTaskTrustCaptions):
  TAtlasTaskTrustAnswer;
var
  mDialog: TTaskDialog;
begin
  Result := TAtlasTaskTrustAnswer.NotNow;
  mDialog := TTaskDialog.Create(nil);
  try
    mDialog.Caption := 'Atlas';
    mDialog.Title := ATitle;
    mDialog.Text := AText;
    mDialog.CommonButtons := [];
    mDialog.Flags := [tfAllowDialogCancellation];
    AddButton(mDialog, ACaptions[TAtlasTaskTrustAnswer.Allow], TAtlasTaskTrustAnswer.Allow, False);
    AddButton(mDialog, ACaptions[TAtlasTaskTrustAnswer.NotNow], TAtlasTaskTrustAnswer.NotNow, True);
    AddButton(mDialog, ACaptions[TAtlasTaskTrustAnswer.Never], TAtlasTaskTrustAnswer.Never, False);
    if mDialog.Execute and (mDialog.ModalResult >= cAnswerBase) and
      (mDialog.ModalResult <= cAnswerBase + Ord(High(TAtlasTaskTrustAnswer))) then
    begin
      Result := TAtlasTaskTrustAnswer(mDialog.ModalResult - cAnswerBase);
    end;
  finally
    mDialog.Free;
  end;
end;

end.
