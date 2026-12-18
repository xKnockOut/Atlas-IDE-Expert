/// <summary>Zwischenablage, Datei und Browser dieses Rechners für den Dialog „Fehlalarm melden …“.</summary>
/// <remarks>
/// Zwischenablage, Datei und Browser dieses Rechners für den Dialog „Fehlalarm melden …“ (#2604).</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Hosting.Actions;

interface

uses
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  TAtlasFalseAlarmHostActions = class
  public
    /// <summary>Die Handgriffe des Dialogs auf diesem Rechner: kopieren, speichern, Webadresse öffnen.</summary>
    class function Machine: TAtlasFalseAlarmActions; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.IOUtils,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.Package;

procedure CopyToClipboard(AText: string);
begin
  Clipboard.AsText := AText;
end;

procedure OpenUrl(AUrl: string);
begin
  // Nur Webadressen; der Dialog hat sie schon geprüft.
  if TAtlasDiagnosticPackage.IsWebUrl(AUrl) then
  begin
    ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  end;
end;

/// <summary>Text in eine Datei nach Wahl des Nutzers (UTF-8 ohne BOM); der Pfad, '' ohne Wahl.</summary>
function Save(AName, AText: string): string;
var
  mDialog: TSaveDialog;
begin
  Result := '';
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.FileName := AName;
    mDialog.DefaultExt := 'md';
    mDialog.Filter := 'Markdown|*.md';
    mDialog.Options := [ofOverwritePrompt, ofPathMustExist, ofHideReadOnly];
    if mDialog.Execute then
    begin
      TFile.WriteAllBytes(mDialog.FileName, TEncoding.UTF8.GetBytes(AText));
      Result := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasFalseAlarmHostActions.Machine: TAtlasFalseAlarmActions;
begin
  Result := Default(TAtlasFalseAlarmActions);
  Result.CopyText := CopyToClipboard;
  Result.SaveText := Save;
  Result.OpenUrl := OpenUrl;
end;

end.
