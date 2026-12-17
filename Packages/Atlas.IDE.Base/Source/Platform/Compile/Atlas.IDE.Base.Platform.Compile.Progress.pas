/// <summary>Fortschrittsdialog des Compilers der IDE: Solange er offen ist, startet Atlas keinen eigenen
/// Compile.</summary>
/// <remarks>
/// Fortschrittsdialog des Compilers der IDE: Ist er (oder ein anderer modaler Dialog) offen, darf Atlas keinen
/// eigenen Compile starten; nach einem eigenen Lauf drückt Atlas dort OK. Prüfen beim Speichern, das Warten auf
/// Ruhe und die Build-Läufer der Module fragen hier.</remarks>
unit Atlas.IDE.Base.Platform.Compile.Progress;

interface

uses
  Vcl.Forms;

type
  TAtlasIdeCompilerProgress = class
  private
    /// <summary>Fortschrittsdialog des Compilers sichtbar (nil ohne).</summary>
    class function ProgressForm: TForm; static;
  public
    /// <summary>Drückt OK im Fortschrittsdialog des Compilers (nur dort, nie Abbrechen). Nur während eines eigenen
    /// Laufs aufrufen (auch vom Build-Läufer, #261).</summary>
    class procedure PressOk; static;
    /// <summary>Darf Atlas jetzt keinen eigenen Compile starten? True, solange der Fortschrittsdialog des Compilers
    /// oder ein anderer modaler Dialog offen ist: Der Zeitgeber bzw. die Antwort des Servers liefe dann in dessen
    /// Nachrichtenschleife, also mitten im laufenden Compileraufruf der IDE.</summary>
    class function Busy: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.StdCtrls;

{ TAtlasIdeCompilerProgress }

class function TAtlasIdeCompilerProgress.ProgressForm: TForm;
const
  cProgressForm = 'TProgressForm';
var
  mIndex: Integer;
begin
  for mIndex := 0 to Screen.FormCount - 1 do
  begin
    Result := Screen.Forms[mIndex];
    if SameText(Result.ClassName, cProgressForm) and Result.Visible then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

class function TAtlasIdeCompilerProgress.Busy: Boolean;
begin
  Result := (Application.ModalLevel > 0) or (ProgressForm <> nil);
end;

class procedure TAtlasIdeCompilerProgress.PressOk;
var
  mChild: Integer;
  mForm: TForm;
  mButton: TButton;
begin
  // Nur der Fortschrittsdialog des Compilers, nur sein OK (nach dem Ende); Abbrechen nie.
  mForm := ProgressForm;
  if mForm = nil then
  begin
    Exit;
  end;
  for mChild := 0 to mForm.ComponentCount - 1 do
  begin
    if mForm.Components[mChild] is TButton then
    begin
      mButton := TButton(mForm.Components[mChild]);
      if mButton.Visible and mButton.Enabled and (mButton.ModalResult = mrOk) then
      begin
        mButton.Click;
        Exit;
      end;
    end;
  end;
end;

end.
