/// <summary>Palettenfenster der Projektaufgaben: „Aufgabe ausführen …“ und Befunde je Aufgabe ein- oder
/// ausblenden.</summary>
/// <remarks>
/// Palettenfenster der Projektaufgaben (#900): „Aufgabe ausführen …“ und „Befunde je Aufgabe ein- oder
/// ausblenden“. Die Einträge und was bei einer Wahl geschieht baut der Läufer (Atlas.IDE.Build.Tasks.Runner);
/// die Stelle über dem Statusfeld reicht die Shell. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Hosting.Pickers;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasIdeTaskPickers = class
  public
    /// <summary>Palette mit ACommands und APrompt über AArea; APick bekommt die Kennung des gewählten Eintrags.
    /// </summary>
    class procedure ShowPalette(const ACommands: TArray<TAtlasCommand>; const APrompt: string;
      const APick: TProc<string>; const AArea: TRect); static;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Vcl.Commands.Palette,
  Atlas.ToolsApi.Theme.Style;

function PickHandler(const APick: TProc<string>): TProc<TAtlasCommand>;
begin
  Result :=
    procedure(ACommand: TAtlasCommand)
    begin
      APick(ACommand.Id);
    end;
end;

{ TAtlasIdeTaskPickers }

class procedure TAtlasIdeTaskPickers.ShowPalette(const ACommands: TArray<TAtlasCommand>; const APrompt: string;
  const APick: TProc<string>; const AArea: TRect);
var
  mWindow: TAtlasPaletteWindow;
begin
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, ACommands, nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.Prompt := APrompt;
  mWindow.OnExecute := PickHandler(APick);
  mWindow.ShowOver(AArea);
end;

end.
