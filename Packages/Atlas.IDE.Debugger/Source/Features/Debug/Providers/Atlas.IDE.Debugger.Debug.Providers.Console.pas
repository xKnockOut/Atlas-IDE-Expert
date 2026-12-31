/// <summary>Logik der Konsole im Fenster für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Konsole im Fenster (#581) für das Hosting (#3093): füllt TAtlasDebugConsoleLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Console;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Console;

/// <summary>Logik aus Root.</summary>
function ConsoleLogic: TAtlasDebugConsoleLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseConsoleLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseConsoleLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture;

function ConsoleLogic: TAtlasDebugConsoleLogic;
begin
  Result.NewBuffer :=
    function(ACodePage, AMaxLines: Integer): IAtlasConsoleBuffer
    begin
      Result := TAtlasConsoleBuffer.Create(ACodePage, AMaxLines);
    end;
  Result.KindOfFile :=
    function(const AFileName: string): TAtlasImageKind
    begin
      Result := TAtlasConsoleImage.KindOfFile(AFileName);
    end;
  Result.Choose :=
    function(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice
    begin
      Result := TAtlasConsoleLaunch.Choose(AFacts);
    end;
  Result.ExitCodeText :=
    function(ACode: Cardinal): string
    begin
      Result := TAtlasConsoleLaunch.ExitCodeText(ACode);
    end;
  Result.AttachNext :=
    function(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep
    begin
      Result := TAtlasConsoleAttach.Next(AFacts);
    end;
  Result.ColorFor :=
    function(AStream: TAtlasConsoleStream; ABackground, ADefault: Cardinal): Cardinal
    begin
      Result := TAtlasConsoleColors.ForStream(AStream, ABackground, ADefault);
    end;
  Result.FindLocation :=
    function(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean
    begin
      Result := TAtlasConsoleLocations.Find(AText, ALocation);
    end;
end;

procedure UseConsoleLogic;
begin
  TAtlasDebugConsoleSlot.Use(ConsoleLogic);
end;

procedure ReleaseConsoleLogic;
begin
  TAtlasDebugConsoleSlot.Release;
end;

end.
