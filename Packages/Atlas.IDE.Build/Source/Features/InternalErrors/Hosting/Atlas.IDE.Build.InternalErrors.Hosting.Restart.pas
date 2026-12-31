/// <summary>Neustart der IDE als Schritt der Hilfe bei internen Compilerfehlern.</summary>
/// <remarks>
/// Hilfe bei internen Compilerfehlern (#566), Schritt „IDE neu starten“: Ungespeichertes nach Rückfrage speichern, eine
/// Batchdatei starten, die auf das Ende dieses Prozesses wartet und die IDE mit dem Projekt neu startet, und das
/// Hauptfenster schließen. Die IDE fragt selbst, wenn noch etwas offen ist; bricht der Benutzer ab, läuft die
/// Batchdatei nach drei Minuten ohne Start aus. Die geöffneten Dateien und die Gruppe reicht die Shell als
/// TAtlasInternalOpenFiles herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.Restart;

interface

uses
  Atlas.IDE.Build.InternalErrors.Contract;

type
  TAtlasInternalRestarter = class
  public
    /// <summary>Speichert nach Rückfrage geänderte Dateien und startet die IDE neu mit der offenen Gruppe, sonst
    /// AProject; False bei Abbruch und ohne Hauptfenster.</summary>
    class function Restart(const AProject: string; const AFiles: TAtlasInternalOpenFiles): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ShellAPI,
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.InternalError,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

const
  /// <summary>ShellExecute meldet Werte bis 32 als Fehler.</summary>
  cShellExecuteMaxError = 32;

{ TAtlasInternalRestarter }

class function TAtlasInternalRestarter.Restart(const AProject: string;
  const AFiles: TAtlasInternalOpenFiles): Boolean;
var
  mTarget, mScript: string;
begin
  Result := False;
  if (Application = nil) or (Application.MainForm = nil) then
  begin
    Exit;
  end;
  if AFiles.AnyModified() then
  begin
    if not TAtlasDialog.Confirmed(nil, TAtlasInternalStrings.Text(TAtlasInternalTextId.AskSave)) then
    begin
      Exit;
    end;
    AFiles.SaveAll();
  end;
  // Die Gruppe, wenn eine offen ist, sonst das Projekt.
  mTarget := AFiles.GroupFile();
  if mTarget = '' then
  begin
    mTarget := AProject;
  end;
  mScript := TPath.Combine(TPath.GetTempPath, 'atlas-ide-restart-' + IntToStr(GetCurrentProcessId) + '.cmd');
  try
    // UTF-8 ohne BOM: Die Batchdatei stellt die Codepage selbst um.
    TFile.WriteAllBytes(mScript, TEncoding.UTF8.GetBytes(
      TAtlasInternalErrors.RestartScript(GetCurrentProcessId, ParamStr(0), mTarget)));
    if NativeInt(ShellExecute(0, 'open', PChar(mScript), nil, nil, SW_HIDE)) <= cShellExecuteMaxError then
    begin
      Exit;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
      Exit;
    end;
  end;
  PostMessage(Application.MainForm.Handle, WM_CLOSE, 0, 0);
  Result := True;
end;

end.
