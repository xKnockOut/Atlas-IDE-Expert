/// <summary>Wirksame Compiler-Schalter (#558) in der IDE: Ansicht, Statusfeld und laufender Server zusammengesetzt.
/// </summary>
/// <remarks>
/// Den Server fragt der Teil nur, wenn er ohnehin läuft. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.CompilerSwitches;

interface

type
  TAtlasBuildShellCompilerSwitches = class
  public
    /// <summary>Teil starten: Schalter an der Schreibmarke in der Statuszeile, Fenster auf Wunsch.</summary>
    class procedure Start; static;
    /// <summary>Teil abbauen und das Statusfeld leeren.</summary>
    class procedure Stop; static;
    /// <summary>True zwischen Start und Stop.</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Compiler-Schalter“: Fenster zeigen und sofort fragen.</summary>
    class procedure Show; static;
    /// <summary>Geänderte Einstellungen anwenden.</summary>
    class procedure ApplySettings; static;
    /// <summary>Farben nach einem Themenwechsel neu setzen.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.CompilerSwitches.Contract,
  Atlas.IDE.Build.CompilerSwitches.Providers.View,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Service;

const
  /// <summary>Kennung des Felds in der Statuszeile.</summary>
  cStatusExtra = 'compilerSwitches';

var
  /// <summary>Fenster und Statusfeld; nil, solange der Teil nicht läuft.</summary>
  GSwitches: TAtlasIdeCompilerSwitches;

/// <summary>Zeigt AText mit Hinweis in der Statuszeile; ein Klick öffnet das Fenster, '' leert das Feld.</summary>
procedure ShowStatus(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusExtra, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusExtra, AText, AHint,
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellCompilerSwitches.Show;
    end);
end;

{ TAtlasBuildShellCompilerSwitches }

class procedure TAtlasBuildShellCompilerSwitches.Start;
var
  mLogic: IAtlasCompilerSwitchesLogic;
begin
  mLogic := TAtlasCompilerSwitchReader.Create;
  GSwitches := TAtlasIdeCompilerSwitches.Create(mLogic,
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, ShowStatus);
end;

class procedure TAtlasBuildShellCompilerSwitches.Stop;
begin
  FreeAndNil(GSwitches);
  TAtlasIdeHost.SetStatusExtra(cStatusExtra, '');
end;

class function TAtlasBuildShellCompilerSwitches.Started: Boolean;
begin
  Result := GSwitches <> nil;
end;

class procedure TAtlasBuildShellCompilerSwitches.Show;
begin
  if GSwitches <> nil then
  begin
    GSwitches.ShowWindow;
  end;
end;

class procedure TAtlasBuildShellCompilerSwitches.ApplySettings;
begin
  if GSwitches <> nil then
  begin
    GSwitches.ApplySettings;
  end;
end;

class procedure TAtlasBuildShellCompilerSwitches.ThemeChanged;
begin
  if GSwitches <> nil then
  begin
    GSwitches.ThemeChanged;
  end;
end;

end.
